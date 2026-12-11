extends Node2D
## Loads any field/indoor map from Game.build_map and handles warps/doors/talk.

const TileIds = preload("res://scripts/maps/tile_ids.gd")
const MapZones = preload("res://scripts/maps/map_zones.gd")
const _Follower = preload("res://scripts/actors/follower.gd")
const _GameData = preload("res://scripts/data/game_data.gd")
const _Art = preload("res://scripts/presentation/art_catalog.gd")
const FOLLOW_GAP := 3
const FOLLOW_MAX := 16
const TALL_GRASS_TAG := "高草"

@onready var ground_layer: TileMapLayer = $Ground
@onready var wild_fill: Sprite2D = $WildFill
@onready var entities: Node2D = $Entities
@onready var player: CharacterBody2D = $Entities/Player
@onready var debug_label: Label = $"../UI/DebugLabel"
@onready var hint_label: Label = $"../UI/Hint"

var _data: Dictionary = {}
var _solid_grid: Array = [] # dense bool grid when paint_all_ground
var _solid_sparse: Dictionary = {}
var _cols: int = 0
var _rows: int = 0
var _warps: Dictionary = {}
var _doors: Dictionary = {}
var _talks: Dictionary = {}
var _battles: Dictionary = {}
var _zone_at: Dictionary = {} # Vector2i -> Array[String] tags
var _tall: Dictionary = {} # Vector2i -> true (visual: cells tagged 高草)
var _title: String = ""
var _sparse: bool = false
var _default_ground: int = TileIds.WILD
var _follow_trail: Array = [] # {x, y, dir}
var _followers: Dictionary = {} # member_id -> follower node


func _ready() -> void:
	add_to_group("field_world")
	Game.map_reload_requested.connect(_reload)
	Game.minotaur_cleared.connect(_on_minotaur_cleared)
	Game.party_changed.connect(_on_party_changed)
	_reload()


func _process(_delta: float) -> void:
	_update_follower_poses()


func _reload() -> void:
	# Entities wipe frees follower nodes; only drop the lookup table here.
	_followers.clear()
	_clear_entities_except_player()
	_data = Game.build_map(Game.map_id)
	_cols = _data.cols
	_rows = _data.rows
	_title = _data.title
	_warps = _data.warps
	_doors = _data.doors
	_talks = _data.talks
	_battles = _data.get("battles", {})
	_sparse = not _data.paint_all_ground
	_default_ground = int(_data.get("default_ground", TileIds.WILD))

	if _sparse:
		_solid_sparse = _data.solid_sparse
		_solid_grid = []
	else:
		_solid_grid = _data.solid
		_solid_sparse = {}

	_rebuild_zone_index()
	_setup_tileset()
	_paint_ground()
	_spawn_buildings(_data.get("buildings", []))
	_spawn_props(_data.get("props", []))
	_spawn_npcs(_data.get("npcs", []))
	_spawn_tall_grass()
	if _data.get("draw_town_walls", false):
		_spawn_wall_visuals()

	var spawn: Vector2i = Game.pending_spawn
	player.setup(self, spawn, Game.pending_facing)
	_seed_follow()
	_sync_followers()
	_update_debug(spawn)
	if hint_label:
		hint_label.text = "WASD 移动 · Z 交谈/进门/开战 · X 菜单 · 南门出城"


func _on_minotaur_cleared() -> void:
	var cell := Vector2i(50, 59)
	_battles.erase(cell)
	if _sparse:
		_solid_sparse.erase(cell)
	for child in entities.get_children():
		if child == player:
			continue
		if child.has_meta("map_cell") and child.get_meta("map_cell") == cell:
			child.queue_free()


func is_solid(cell: Vector2i) -> bool:
	if cell.y < 0 or cell.x < 0 or cell.y >= _rows or cell.x >= _cols:
		return true
	if _sparse:
		return _solid_sparse.has(cell)
	return _solid_grid[cell.y][cell.x]


func on_player_step_finished(from_cell: Vector2i, dir: String) -> void:
	## Legacy follow trail: remember the cell the leader just left.
	_follow_trail.push_front({"x": from_cell.x, "y": from_cell.y, "dir": dir})
	if _follow_trail.size() > FOLLOW_MAX:
		_follow_trail.resize(FOLLOW_MAX)


func on_player_cell(cell: Vector2i) -> void:
	_update_debug(cell)
	if Game.input_blocked():
		return
	if _doors.has(cell):
		Game.enter_room(_doors[cell], cell)
		return
	if _warps.has(cell):
		_trigger_warp(_warps[cell])
		return
	_try_random_encounter(cell)


func _rebuild_zone_index() -> void:
	## Prefer declarative zones[]; legacy tall{} still accepted as 高草.
	_zone_at = MapZones.index_from_zones(_data.get("zones", []))
	for key in _data.get("tall", {}).keys():
		var cell: Vector2i = key
		if is_solid(cell):
			continue
		if not _zone_at.has(cell):
			_zone_at[cell] = []
		var tags: Array = _zone_at[cell]
		if not tags.has(TALL_GRASS_TAG):
			tags.append(TALL_GRASS_TAG)
	## Drop tags on solid cells (walls / props) so zones stay walkable encounter areas.
	var cleaned: Dictionary = {}
	for cell in _zone_at.keys():
		if is_solid(cell):
			continue
		cleaned[cell] = _zone_at[cell]
	_zone_at = cleaned
	_tall = MapZones.cells_with_tag(_zone_at, TALL_GRASS_TAG)


func _zone_tags_at(cell: Vector2i) -> Array:
	## Tags drive monsters_for_zone (monster表「地图 区域名」).
	return _zone_at.get(cell, [])


func _try_random_encounter(cell: Vector2i) -> void:
	var map_rate := _GameData.encounter_rate(Game.map_id)
	if map_rate <= 0.0:
		return
	var hits: Array = []
	for tag in _zone_tags_at(cell):
		for mon in _GameData.monsters_for_zone(Game.map_id, str(tag)):
			var p := map_rate * float(mon.get("encounter_rate", 1.0))
			if randf() < p:
				hits.append(mon)
	for mon2 in _GameData.monsters_for_map_wild(Game.map_id):
		var p2 := map_rate * float(mon2.get("encounter_rate", 1.0))
		if randf() < p2:
			hits.append(mon2)
	if hits.is_empty():
		return
	var pick: Dictionary = hits[randi() % hits.size()]
	Game.start_battle(true, str(pick.get("id", "")))


func _on_party_changed() -> void:
	_seed_follow()
	_sync_followers()


func _clear_followers() -> void:
	for id in _followers.keys():
		var node = _followers[id]
		if is_instance_valid(node):
			node.queue_free()
	_followers.clear()


func _seed_follow() -> void:
	_follow_trail.clear()
	if player == null:
		return
	var back := Vector2i.ZERO
	match player.facing:
		"down":
			back = Vector2i(0, -1)
		"up":
			back = Vector2i(0, 1)
		"left":
			back = Vector2i(1, 0)
		"right":
			back = Vector2i(-1, 0)
		_:
			back = Vector2i(0, -1)
	var x: int = player.cell.x
	var y: int = player.cell.y
	for _i in 12:
		var nx: int = x + back.x
		var ny: int = y + back.y
		if is_solid(Vector2i(nx, ny)):
			break
		_follow_trail.append({"x": nx, "y": ny, "dir": player.facing})
		x = nx
		y = ny


func _sync_followers() -> void:
	var line: Array = Game.deployed_ids()
	var leader := "zoro"
	if line.size() > 0:
		leader = str(line[0])
	if player and player.has_method("set_leader"):
		player.set_leader(leader)
	# Index 0 is the leader (player sprite). Only spawn the rest.
	var want: Array = []
	for i in range(1, line.size()):
		want.append(str(line[i]))
	# Remove stale
	for id in _followers.keys():
		if id not in want:
			var node = _followers[id]
			if is_instance_valid(node):
				node.queue_free()
			_followers.erase(id)
	# Add missing
	for id in want:
		if _followers.has(id) and is_instance_valid(_followers[id]):
			continue
		var fol = _Follower.new()
		entities.add_child(fol)
		fol.setup(id)
		_followers[id] = fol
	_update_follower_poses()


func _step_facing(ax: int, ay: int, bx: int, by: int, fallback: String) -> String:
	if bx > ax:
		return "right"
	if bx < ax:
		return "left"
	if by > ay:
		return "down"
	if by < ay:
		return "up"
	return fallback


func _follower_spot(index: int) -> Dictionary:
	## Match legacy followerSpot. index 0 = leader.
	var t: float = player.move_t if player.moving else 0.0
	t = clampf(t, 0.0, 1.0)
	if index <= 0:
		if player.moving:
			return {
				"pos": player.from_pos.lerp(player.to_pos, t),
				"dir": player.facing,
			}
		return {"pos": Game.cell_to_world(player.cell), "dir": player.facing}
	if _follow_trail.is_empty():
		return {"pos": Game.cell_to_world(player.cell), "dir": player.facing}
	var want := index * FOLLOW_GAP - 1
	if want >= _follow_trail.size():
		var tail: Dictionary = _follow_trail[_follow_trail.size() - 1]
		return {
			"pos": Game.cell_to_world(Vector2i(int(tail.x), int(tail.y))),
			"dir": str(tail.get("dir", player.facing)),
		}
	var older: Dictionary = _follow_trail[want]
	if not player.moving:
		return {
			"pos": Game.cell_to_world(Vector2i(int(older.x), int(older.y))),
			"dir": str(older.get("dir", player.facing)),
		}
	var newer: Dictionary
	if want == 0:
		# Slide into the cell the leader is currently leaving.
		newer = {"x": player.cell.x, "y": player.cell.y, "dir": player.facing}
	else:
		newer = _follow_trail[want - 1]
	var a := Vector2i(int(older.x), int(older.y))
	var b := Vector2i(int(newer.x), int(newer.y))
	var face := _step_facing(a.x, a.y, b.x, b.y, str(older.get("dir", player.facing)))
	return {
		"pos": Game.cell_to_world(a).lerp(Game.cell_to_world(b), t),
		"dir": face,
	}


func _update_follower_poses() -> void:
	if player == null:
		return
	var line: Array = Game.deployed_ids()
	var frame := 0
	if player.moving and player.has_method("walk_frame"):
		frame = int(player.walk_frame())
	elif player.moving:
		frame = int(player.walk_t / Game.WALK_FRAME_SEC) % 4
	for i in range(1, line.size()):
		var id := str(line[i])
		if not _followers.has(id):
			continue
		var node = _followers[id]
		if not is_instance_valid(node):
			continue
		var spot: Dictionary = _follower_spot(i)
		node.apply_pose(spot.pos, str(spot.dir), frame)


func try_interact(from: Vector2i, facing: String) -> void:
	if Game.transitioning or Game.in_battle or Game.menu_open or Game.quest_ui_open:
		return
	if Game.dialog_open:
		Game.dialog_advance()
		return
	var dir := Vector2i.ZERO
	match facing:
		"up":
			dir = Vector2i(0, -1)
		"down":
			dir = Vector2i(0, 1)
		"left":
			dir = Vector2i(-1, 0)
		"right":
			dir = Vector2i(1, 0)
	var target := from + dir
	if _battles.has(target):
		var b: Dictionary = _battles[target]
		Game.start_battle(bool(b.get("wild", false)), str(b.get("id", "")), target)
		return
	if _doors.has(target):
		var room_id: String = _doors[target]
		Game.enter_room(room_id, target)
		return
	if _talks.has(target):
		_handle_talk(_talks[target])
		return
	# Standing on exit warp tile and pressing Z also leaves (indoor).
	if _warps.has(from):
		_trigger_warp(_warps[from])


func _handle_talk(talk) -> void:
	if typeof(talk) == TYPE_DICTIONARY:
		var open_kind := str(talk.get("open", ""))
		if open_kind != "":
			Game.open_menu_screen(open_kind)
			return
		var npc_id := str(talk.get("npc_id", talk.get("npc", "")))
		var dialog_id := str(talk.get("dialog_id", talk.get("dialog", "")))
		if npc_id != "":
			Game.notify_interact(npc_id)
		## If interact event did not open a dialog / offer (already fired / no match), fall back.
		if not Game.dialog_open and not Game.quest_offer_open and dialog_id != "":
			Game.begin_story_dialog(dialog_id)
			return
		if Game.dialog_open or Game.quest_offer_open:
			return
		var text := str(talk.get("text", talk.get("line", "")))
		if text != "":
			Game.show_dialog(text)
		return
	Game.show_dialog(str(talk))


func _trigger_warp(w: Dictionary) -> void:
	var dest: String = w.map
	if dest == "__leave__":
		Game.leave_room()
		return
	Game.goto_map(dest, Vector2i(w.x, w.y), str(w.dir))


func _update_debug(cell: Vector2i) -> void:
	if debug_label:
		debug_label.text = "%s  %d, %d" % [_title, cell.x, cell.y]


func _clear_entities_except_player() -> void:
	for child in entities.get_children():
		if child == player:
			continue
		child.queue_free()


func _setup_tileset() -> void:
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(Game.TILE, Game.TILE)
	for source_id in [TileIds.GRASS, TileIds.WILD, TileIds.COBBLE, TileIds.DIRT, TileIds.WATER, TileIds.WOOD]:
		var tex: Texture2D = TileIds.texture(source_id)
		if tex == null:
			continue
		var atlas := TileSetAtlasSource.new()
		atlas.texture = tex
		atlas.texture_region_size = Vector2i(Game.TILE, Game.TILE)
		var cols := maxi(1, tex.get_width() / Game.TILE)
		var rows := maxi(1, tex.get_height() / Game.TILE)
		for y in rows:
			for x in cols:
				atlas.create_tile(Vector2i(x, y))
		tile_set.add_source(atlas, source_id)
	ground_layer.tile_set = tile_set
	ground_layer.z_index = -10


func _paint_ground() -> void:
	ground_layer.clear()
	if _sparse:
		wild_fill.visible = true
		var wild_tex: Texture2D = TileIds.texture(TileIds.WILD)
		wild_fill.texture = wild_tex
		wild_fill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		wild_fill.centered = false
		wild_fill.position = Vector2.ZERO
		# Tile the wild texture across the whole map with a cheap region scale.
		wild_fill.region_enabled = true
		if wild_tex:
			wild_fill.region_rect = Rect2(0, 0, wild_tex.get_width(), wild_tex.get_height())
			wild_fill.scale = Vector2(
				float(_cols * Game.TILE) / float(wild_tex.get_width()),
				float(_rows * Game.TILE) / float(wild_tex.get_height())
			)
		var sparse_ground: Dictionary = _data.ground_sparse
		for key in sparse_ground.keys():
			var cell: Vector2i = key
			var sid: int = sparse_ground[key]
			var atlas_coords := Vector2i((cell.x + cell.y * 3) % 8, (cell.x * 2 + cell.y) % 8)
			ground_layer.set_cell(cell, sid, atlas_coords)
	else:
		wild_fill.visible = false
		var ground: Array = _data.ground
		for y in _rows:
			for x in _cols:
				var sid: int = ground[y][x]
				var atlas_coords := Vector2i((x + y * 3) % 8, (x * 2 + y) % 8)
				if sid == TileIds.WATER or sid == TileIds.WOOD:
					atlas_coords = Vector2i(0, 0)
				ground_layer.set_cell(Vector2i(x, y), sid, atlas_coords)


func _spawn_buildings(buildings: Array) -> void:
	for b in buildings:
		var spr := Sprite2D.new()
		var entry: Dictionary = b.duplicate()
		entry["visual_kind"] = "building"
		spr.texture = _Art.map_entry_texture(entry)
		spr.centered = true
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var max_w: float = b.w * Game.TILE + 8.0
		var max_h: float = b.h * Game.TILE + float(b.overhang)
		if spr.texture:
			var s := minf(1.0, minf(max_w / float(spr.texture.get_width()), max_h / float(spr.texture.get_height())))
			spr.scale = Vector2(s, s)
			spr.offset = Vector2(0, -spr.texture.get_height() * 0.5)
		var foot := Vector2((b.x + b.w * 0.5) * Game.TILE, (b.y + b.h) * Game.TILE)
		spr.position = foot
		spr.z_index = int(foot.y)
		entities.add_child(spr)


func _spawn_props(props: Array) -> void:
	for p in props:
		var spr := Sprite2D.new()
		var entry: Dictionary = p.duplicate()
		entry["visual_kind"] = "prop"
		spr.texture = _Art.map_entry_texture(entry)
		spr.centered = true
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var foot := Vector2(p.x * Game.TILE + Game.TILE * 0.5, p.y * Game.TILE + Game.TILE)
		spr.position = foot
		if spr.texture:
			## Prefer explicit scale_h from map data; visual-id hints are fallback only.
			var target_h := float(p.get("scale_h", 0.0))
			if target_h <= 0.0:
				target_h = _prop_default_scale_h(str(p.get("visual", p.get("tex", ""))))
			var s := minf(1.0, target_h / float(spr.texture.get_height()))
			spr.scale = Vector2(s, s)
			spr.offset = Vector2(0, -spr.texture.get_height() * 0.5)
		spr.z_index = int(foot.y)
		entities.add_child(spr)


func _prop_default_scale_h(visual_or_path: String) -> float:
	var key := visual_or_path.get_file().get_basename() if visual_or_path.contains("/") else visual_or_path
	match key:
		"bush", "barrel", "bench", "shelf", "rack":
			return 40.0
		"tree", "tree2":
			return 96.0
		_:
			return 64.0


func _spawn_npcs(npcs: Array) -> void:
	for n in npcs:
		var spr := Sprite2D.new()
		var entry: Dictionary = n.duplicate()
		if str(entry.get("monster_id", "")) == "" and str(entry.get("visual_kind", "")) == "":
			entry["visual_kind"] = "npc"
		spr.texture = _Art.map_entry_texture(entry)
		spr.centered = true
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var foot := Vector2(n.x * Game.TILE + Game.TILE * 0.5, n.y * Game.TILE + Game.TILE)
		spr.position = foot
		spr.set_meta("map_cell", Vector2i(n.x, n.y))
		if spr.texture:
			var target_h: float = float(n.get("scale_h", 56.0))
			var s := minf(1.0, target_h / float(spr.texture.get_height()))
			spr.scale = Vector2(s, s)
			spr.offset = Vector2(0, -spr.texture.get_height() * 0.5)
		spr.z_index = int(foot.y)
		entities.add_child(spr)


func _spawn_tall_grass() -> void:
	## Leaf tufts cover the lower body; sort just above the cell foot so the walker draws first.
	for key in _tall.keys():
		var cell: Vector2i = key
		var tuft := Polygon2D.new()
		var pts := PackedVector2Array([
			Vector2(-14, 0), Vector2(-8, -40), Vector2(-2, -8),
			Vector2(2, -52), Vector2(6, -10), Vector2(12, -44), Vector2(14, 0),
		])
		tuft.polygon = pts
		tuft.color = Color(0.28, 0.55, 0.22, 0.92)
		var foot := Vector2(cell.x * Game.TILE + Game.TILE * 0.5, cell.y * Game.TILE + Game.TILE)
		tuft.position = foot
		tuft.z_index = int(foot.y) + 1
		tuft.set_meta("tall_grass", true)
		entities.add_child(tuft)


func _spawn_wall_visuals() -> void:
	var wall_tex: Texture2D = _Art.load_texture(_Art.wall_h_path())
	var side_tex: Texture2D = _Art.load_texture(_Art.wall_v_path())
	for x in range(2, 72):
		_place_wall_h(Vector2i(x, 2), wall_tex)
		if x < 34 or x > 37:
			_place_wall_h(Vector2i(x, 44), wall_tex)
	for y in range(2, 45):
		_place_wall_v(Vector2i(2, y), side_tex, false)
		_place_wall_v(Vector2i(71, y), side_tex, true)


func _place_wall_h(cell: Vector2i, tex: Texture2D) -> void:
	if tex == null:
		return
	var px := cell.x * Game.TILE
	var py := cell.y * Game.TILE
	var tw := tex.get_width()
	var th := tex.get_height()
	var sx := ((px % tw) + tw) % tw
	var sw := mini(Game.TILE, tw - sx)
	_add_wall_sprite(tex, Rect2(sx, 0, sw, th), Vector2(px, py + Game.TILE - th), py + Game.TILE)
	if sw < Game.TILE:
		_add_wall_sprite(tex, Rect2(0, 0, Game.TILE - sw, th), Vector2(px + sw, py + Game.TILE - th), py + Game.TILE)


func _place_wall_v(cell: Vector2i, tex: Texture2D, east: bool) -> void:
	if tex == null:
		return
	var px := cell.x * Game.TILE
	var py := cell.y * Game.TILE
	var tw := tex.get_width()
	var th := tex.get_height()
	var sy := ((py % th) + th) % th
	var sh := mini(Game.TILE, th - sy)
	_add_wall_v_strip(tex, Rect2(0, sy, tw, sh), px, py, tw, east)
	if sh < Game.TILE:
		_add_wall_v_strip(tex, Rect2(0, 0, tw, Game.TILE - sh), px, py + sh, tw, east)


func _add_wall_v_strip(tex: Texture2D, region: Rect2, px: float, py: float, tw: int, east: bool) -> void:
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = false
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.region_enabled = true
	spr.region_rect = region
	if east:
		spr.position = Vector2(px + tw, py)
		spr.scale = Vector2(-1, 1)
	else:
		spr.position = Vector2(px + Game.TILE - tw, py)
	spr.z_index = int(py + region.size.y) + 2
	entities.add_child(spr)


func _add_wall_sprite(tex: Texture2D, region: Rect2, pos: Vector2, sort_y: float) -> void:
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = false
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.region_enabled = true
	spr.region_rect = region
	spr.position = pos
	spr.z_index = int(sort_y) + 2
	entities.add_child(spr)

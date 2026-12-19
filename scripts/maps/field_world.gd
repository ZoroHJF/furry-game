extends Node2D
## Loads any field/indoor map from Game.build_map and handles warps/doors/talk.

const TileIds = preload("res://scripts/maps/tile_ids.gd")
const MapZones = preload("res://scripts/maps/map_zones.gd")
const RoyalKeepPilot = preload("res://scripts/maps/royal_keep_pilot.gd")
const _Follower = preload("res://scripts/actors/follower.gd")
const _WalkAnimator = preload("res://scripts/presentation/walk_animator.gd")
const _GameData = preload("res://scripts/data/game_data.gd")
const _Art = preload("res://scripts/presentation/art_catalog.gd")
const DayNight = preload("res://scripts/presentation/day_night.gd")
const _Opening = preload("res://scripts/story/opening_gate.gd")
## Cells between party members along the trail. Old ~3-tile sprites used 3.
## 64×64 walk art is about 2 tiles tall, so 2 keeps a small gap without overlap.
const FOLLOW_GAP := 2
const FOLLOW_MAX := 16
const TALL_GRASS_TAG := "高草"
const ATMOSPHERE_REFRESH_SEC := 30.0
const BGM_BY_MAP := {
	"town": "res://assets/audio/bgm/main_town.mp3",
	"east": "res://assets/audio/bgm/east.mp3",
}
const TITLE_BGM := "res://assets/audio/bgm/index.mp3"
## Town track from the hut-exit gate scene until that snake is defeated.
const OPENING_TOWN_BGM := "res://assets/audio/bgm/open.mp3"
## Multiply on map art only. Lights and the day/night canvas stay outside it.
const OPENING_GLOOM := Color(0.55, 0.42, 0.72)

@onready var ground_layer: TileMapLayer = $Ground
@onready var ground_royal: TileMapLayer = $GroundRoyal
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
## Cells this visit turned solid for the gate snake, and whether they were solid before.
var _sealed_prev: Dictionary = {}
var _zone_at: Dictionary = {} # Vector2i -> Array[String] tags
var _tall: Dictionary = {} # Vector2i -> true (visual: cells tagged 高草)
var _title: String = ""
var _sparse: bool = false
var _default_ground: int = TileIds.WILD
var _follow_trail: Array = [] # {x, y, dir}
var _followers: Dictionary = {} # member_id -> follower node
var _tiled_root: Node2D = null
var _atmosphere: CanvasModulate = null
var _atmosphere_tick: float = 0.0
var _light_root: Node2D = null
var _point_lights: Array = []
var _light_tex: Texture2D = null
var _bgm_player: AudioStreamPlayer = null
var _bgm_path: String = ""
## Talk NPCs only. Each entry is {sprite, t}. The anchor stays on the foot.
var _npc_bobs: Array = []
## Anchors that have a real walk cycle. Static NPCs stay in _npc_bobs.
var _npc_walk: Dictionary = {}
## At most two red marks on cells the sore player just left.
var _sore_prints: Array = []
## Tile layers that must Y-sort with the player (walls/faces). Parent: Entities.
const TILED_OCCLUSION_LAYERS := {
	"wall": true,
	"faces": true,
	"facedetail": true,
	"ledge": true,
}
## Above all foot-sorted field sprites; must stay within CanvasItem z range (±4096).
const DRAW_TOP_Z := 2000


func _ready() -> void:
	add_to_group("field_world")
	var cutscene = load("res://scripts/story/cutscene_manager.gd").new()
	cutscene.name = "CutsceneManager"
	add_child(cutscene)
	Game.map_reload_requested.connect(_reload)
	Game.minotaur_cleared.connect(_on_minotaur_cleared)
	Game.party_changed.connect(_on_party_changed)
	_ensure_atmosphere()
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BgmPlayer"
	add_child(_bgm_player)
	Game.title_opened.connect(_play_current_bgm)
	Game.title_closed.connect(_play_current_bgm)
	_reload()


func _process(delta: float) -> void:
	_tick_npc_idle(delta)
	_tick_npc_walk(delta)
	_update_follower_poses()
	_atmosphere_tick += delta
	if _atmosphere_tick >= ATMOSPHERE_REFRESH_SEC:
		_atmosphere_tick = 0.0
		_apply_atmosphere()


func map_bgm_path() -> String:
	## Title plays index. Rooms have no entry, so they keep whatever is already playing.
	if Game.title_open:
		return TITLE_BGM
	var map := str(Game.map_id)
	if map == "town" and _town_opening_bgm():
		return OPENING_TOWN_BGM
	return str(BGM_BY_MAP.get(map, ""))


func _town_opening_bgm() -> bool:
	## Starts when leave_room arms the gate scene. Stays on through saves,
	## indoor visits, and a trip to the east map, until this fixed fight is won.
	if Game.is_fixed_cleared("town", _Opening.MONSTER_CELL):
		return false
	if Game.opening_gate_pending:
		return true
	if int(Game.get_flag(_Opening.FLAG_GATE)) == 1:
		return true
	## Pending is cleared when the walk starts; the flag is written when it ends.
	return Game.cutscene_open


func _opening_gloom_active() -> bool:
	return str(Game.map_id) == "town" and _town_opening_bgm()


func _apply_opening_gloom() -> void:
	## Darken ground, buildings and actors. PointLight2D lives on TiledLights,
	## so lamp color and the clock-driven energy table are left alone.
	var tint := OPENING_GLOOM if _opening_gloom_active() else Color.WHITE
	ground_layer.modulate = tint
	ground_royal.modulate = tint
	wild_fill.modulate = tint
	entities.modulate = tint
	if _tiled_root != null and is_instance_valid(_tiled_root):
		_tiled_root.modulate = tint


func _play_current_bgm() -> void:
	var path := map_bgm_path()
	if path == "" or path == _bgm_path:
		return
	var stream: AudioStream = load(path)
	if stream == null:
		push_warning("BGM missing: %s" % path)
		return
	if stream is AudioStreamMP3:
		stream.loop = true
	_bgm_path = path
	_bgm_player.stream = stream
	_bgm_player.play()


func _reload() -> void:
	# Entities wipe frees follower nodes; only drop the lookup table here.
	_followers.clear()
	clear_sore_prints()
	_sealed_prev.clear()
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
	_clear_tiled_root()
	_clear_tiled_lights()
	if bool(_data.get("use_tiled_town", false)):
		_setup_tileset()
		_paint_tiled_town()
		_spawn_tiled_things(_data.get("tiled_things", []))
		_spawn_tiled_lights(_data.get("tiled_lights", []))
		_spawn_npcs(_data.get("npcs", []))
	else:
		_setup_tileset()
		_paint_ground()
		_spawn_buildings(_data.get("buildings", []))
		_spawn_props(_data.get("props", []))
		_spawn_npcs(_data.get("npcs", []))
		_spawn_tall_grass()
		if _data.get("draw_town_walls", false):
			_spawn_wall_visuals()

	var spawn: Vector2i = Game.pending_spawn
	## Clamp spawn into map (new town is 70x50).
	spawn.x = clampi(spawn.x, 0, maxi(_cols - 1, 0))
	spawn.y = clampi(spawn.y, 0, maxi(_rows - 1, 0))
	player.setup(self, spawn, Game.pending_facing)
	_seed_follow()
	_sync_followers()
	_apply_atmosphere()
	_apply_opening_gloom()
	_play_current_bgm()
	_update_debug(spawn)
	if hint_label:
		if str(Game.map_id) == "east":
			hint_label.text = "WASD 移动 · Z 交谈/开战 · X 菜单 · 城门回城"
		else:
			hint_label.text = "WASD 移动 · Z 交谈/进门/开战 · X 菜单 · 南门出城"
	var cutscene := get_node_or_null("CutsceneManager")
	if cutscene != null and cutscene.has_method("restore_persisted"):
		cutscene.restore_persisted()


func _on_minotaur_cleared() -> void:
	## Victory of a fixed fight. The signal name is older than the town gate.
	## The town snake's win switches open.mp3 back to main_town immediately.
	_play_current_bgm()
	_apply_opening_gloom()
	var cell: Vector2i = Game.battle_fixed_cell
	var map := str(Game.battle_fixed_map)
	if map == "" or cell.x < 0:
		map = "east"
		cell = Vector2i(50, 59)
	if map != str(Game.map_id):
		return
	remove_actor_at(cell)
	var cutscene := get_node_or_null("CutsceneManager")
	if cutscene != null and cutscene.has_method("on_fixed_cleared"):
		cutscene.on_fixed_cleared(map, cell)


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
	if Game.cutscene_open:
		return
	if Game.get_flag("house_sore") == 1:
		_drop_sore_print(from_cell)
		Game.note_house_limp_step()
	elif not _sore_prints.is_empty():
		clear_sore_prints()


func clear_sore_prints() -> void:
	for node in _sore_prints:
		if is_instance_valid(node):
			node.queue_free()
	_sore_prints.clear()


func _drop_sore_print(cell: Vector2i) -> void:
	var mark := Polygon2D.new()
	mark.name = "SorePrint"
	var pts := PackedVector2Array()
	for i in 10:
		var a := TAU * float(i) / 10.0
		pts.append(Vector2(cos(a) * 6.0, sin(a) * 3.0))
	mark.polygon = pts
	mark.color = Color(0.72, 0.08, 0.1, 0.9)
	mark.position = npc_foot(cell) + Vector2(0, -8)
	mark.z_index = 0
	entities.add_child(mark)
	_sore_prints.append(mark)
	while _sore_prints.size() > 2:
		var old = _sore_prints.pop_front()
		if is_instance_valid(old):
			old.queue_free()


func on_player_cell(cell: Vector2i) -> void:
	_update_debug(cell)
	if Game.input_blocked():
		return
	if _doors.has(cell):
		Game.enter_room(_doors[cell], cell)
		return
	if _warps.has(cell):
		_consume_warp(_warps[cell])
		return
	_try_random_encounter(cell)


func _consume_warp(w: Dictionary) -> void:
	## Story can hold the tile: play a line first, or turn the player around.
	match Game.field_warp_hold(str(w.get("map", ""))):
		"castle_bye":
			Game.begin_story_dialog("journey_bye_01")
			if not Game.dialog_open:
				_trigger_warp(w)
		"east_lock":
			_refuse_east_exit()
		"journey_gate":
			Game.begin_story_dialog("journey_gate_01")
			if not Game.dialog_open:
				_trigger_warp(w)
		_:
			_trigger_warp(w)


func _refuse_east_exit() -> void:
	## Step back onto the cell just left, and say why the gate is shut.
	var back := Vector2i(-1, -1)
	if not _follow_trail.is_empty():
		var step: Dictionary = _follow_trail[0]
		back = Vector2i(int(step.get("x", -1)), int(step.get("y", -1)))
	if back.x < 0:
		back = player.cell + Vector2i(0, -1)
	if player.has_method("script_step"):
		player.script_step(back)
	if Game.dialog_open:
		return
	var line_id := Game.east_lock_dialog_id()
	var node: Dictionary = _GameData.dialog_by_id(line_id)
	var key := str(node.get("text_key", line_id))
	var text := str(_GameData.story_dialog_text(key))
	if text == "":
		push_warning("East gate line missing: %s" % line_id)
		return
	Game.show_dialog(text, str(node.get("speaker", "party")), int(node.get("expr", 0)))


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
	## Count the one-frame gap between grid steps as walking, or followers flash
	## their standing pose at every cell boundary.
	var walking: bool = player.moving
	if not walking and player.has_method("wants_walk"):
		walking = bool(player.wants_walk())
	var phase := 0.0
	if walking and player.has_method("walk_phase"):
		phase = float(player.walk_phase())
	for i in range(1, line.size()):
		var id := str(line[i])
		if not _followers.has(id):
			continue
		var node = _followers.get(id)
		if not is_instance_valid(node):
			continue
		var spot: Dictionary = _follower_spot(i)
		if walking:
			node.apply_pose_phase(spot.pos, str(spot.dir), phase)
		else:
			node.apply_idle_pose(spot.pos, str(spot.dir))


func try_interact(from: Vector2i, facing: String) -> void:
	if Game.transitioning or Game.in_battle or Game.menu_open or Game.quest_ui_open or Game.quest_offer_open:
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
		var clear_cell := target
		if b.has("clear_cell"):
			clear_cell = b.get("clear_cell") as Vector2i
		Game.start_battle(bool(b.get("wild", false)), str(b.get("id", "")), clear_cell)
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
		_consume_warp(_warps[from])
		return


func _handle_talk(talk) -> void:
	if typeof(talk) == TYPE_DICTIONARY:
		var open_kind := str(talk.get("open", ""))
		if open_kind != "":
			var menu_npc := str(talk.get("npc_id", talk.get("npc", "")))
			if menu_npc != "":
				Game.notify_interact(menu_npc)
			if not Game.dialog_open and not Game.quest_offer_open:
				Game.open_menu_screen(open_kind, {
					"visual": str(talk.get("visual", "")),
					"line": str(talk.get("text", talk.get("line", ""))),
				})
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
			Game.show_dialog(text, npc_id)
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
		var indoor := bool(_data.get("indoor", false))
		debug_label.text = "%s  %d, %d  ·  %s" % [_title, cell.x, cell.y, DayNight.debug_suffix(indoor)]


func _ensure_atmosphere() -> void:
	if _atmosphere != null and is_instance_valid(_atmosphere):
		return
	_atmosphere = CanvasModulate.new()
	_atmosphere.name = "DayNightModulate"
	add_child(_atmosphere)


func _apply_atmosphere() -> void:
	_ensure_atmosphere()
	var indoor := bool(_data.get("indoor", false)) if not _data.is_empty() else false
	if _data.is_empty():
		_atmosphere.color = DayNight.COLOR_DAY
	else:
		_atmosphere.color = DayNight.color_for_map(indoor)
	_apply_light_energy(indoor)


func _apply_light_energy(indoor: bool) -> void:
	var mult := DayNight.light_energy_for_map(indoor)
	for pl in _point_lights:
		if pl == null or not is_instance_valid(pl):
			continue
		var base := float(pl.get_meta("base_energy", 1.0))
		pl.energy = base * mult
		pl.enabled = mult > 0.01


func _clear_tiled_lights() -> void:
	_point_lights.clear()
	if _light_root != null and is_instance_valid(_light_root):
		_light_root.queue_free()
	_light_root = null


func _ensure_light_texture() -> Texture2D:
	if _light_tex != null:
		return _light_tex
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	grad.colors = PackedColorArray([
		Color(1, 1, 1, 1),
		Color(1, 1, 1, 0.55),
		Color(1, 1, 1, 0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 128
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	_light_tex = tex
	return _light_tex


func _light_preset(kind: String) -> Dictionary:
	match kind:
		"lantern_post_double":
			return {
				"base_energy": 1.2,
				"color": Color(1.0, 0.85, 0.55),
				"texture_scale": 1.85,
				"height_ratio": 0.78,
			}
		"candelabra":
			return {
				"base_energy": 1.0,
				"color": Color(1.0, 0.78, 0.48),
				"texture_scale": 1.35,
				"height_ratio": 0.72,
			}
		"brazier":
			## Fire bowl: warm, medium radius, light near the flame top.
			return {
				"base_energy": 1.15,
				"color": Color(1.0, 0.72, 0.42),
				"texture_scale": 1.55,
				"height_ratio": 0.82,
			}
		"window":
			## Wall window glow: smaller, warmer, light center near object mid-height.
			return {
				"base_energy": 0.85,
				"color": Color(1.0, 0.82, 0.52),
				"texture_scale": 1.15,
				"height_ratio": 0.55,
			}
		_:
			return {
				"base_energy": 1.05,
				"color": Color(1.0, 0.88, 0.6),
				"texture_scale": 1.65,
				"height_ratio": 0.78,
			}


func _spawn_tiled_lights(lights: Array) -> void:
	_clear_tiled_lights()
	if lights.is_empty():
		return
	_light_root = Node2D.new()
	_light_root.name = "TiledLights"
	add_child(_light_root)
	var tex := _ensure_light_texture()
	for entry in lights:
		var kind := str(entry.get("kind", "lantern_post"))
		var preset: Dictionary = _light_preset(kind)
		var px := float(entry.get("px", 0.0))
		var py := float(entry.get("py", 0.0))
		var w := float(entry.get("w", 16.0))
		var h := float(entry.get("h", 46.0))
		if h <= 0.0:
			h = 46.0
		var pl := PointLight2D.new()
		pl.texture = tex
		pl.texture_scale = float(preset.texture_scale)
		pl.color = preset.color
		pl.energy = float(preset.base_energy)
		pl.range_item_cull_mask = 1
		pl.shadow_enabled = false
		var anchor := str(entry.get("anchor", "foot"))
		if anchor == "rect":
			## Plain Tiled rect: top-left origin → light at rect center (windows).
			pl.position = Vector2(px + w * 0.5, py + h * 0.5)
		else:
			## Tile object: bottom origin → lift toward lamp/candle head.
			pl.position = Vector2(px + w * 0.5, py - h * float(preset.height_ratio))
		pl.set_meta("base_energy", float(preset.base_energy))
		pl.set_meta("light_kind", kind)
		_light_root.add_child(pl)
		_point_lights.append(pl)
	_apply_light_energy(bool(_data.get("indoor", false)))


func _clear_entities_except_player() -> void:
	_npc_bobs.clear()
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
	## Indoor Tiled rooms: paint Royal Keep atlas cells directly (see tiled_room_loader).
	if bool(_data.get("use_royal_keep_ground", false)) and _data.has("tiled_cells"):
		wild_fill.visible = false
		if ground_royal:
			ground_royal.clear()
			ground_royal.visible = false
		var ts: TileSet = _Art.load_royal_keep_tileset(false)
		if ts != null:
			ground_layer.tile_set = ts
			ground_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var sid0 := ts.get_source_id(0)
			for cell_info in _data.tiled_cells:
				var cx := int(cell_info.x)
				var cy := int(cell_info.y)
				var atlas: Vector2i = cell_info.atlas
				ground_layer.set_cell(Vector2i(cx, cy), sid0, atlas)
			return
		push_warning("Indoor RK tileset missing; falling back to legacy ground paint")
		_setup_tileset()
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
	_paint_royal_keep_pilot()


func _clear_tiled_root() -> void:
	if _tiled_root != null and is_instance_valid(_tiled_root):
		_tiled_root.queue_free()
	_tiled_root = null
	if ground_royal != null:
		ground_royal.clear()
		ground_royal.visible = false


## Full Tiled main_town: one TileMapLayer per TMX layer, shared Royal Keep TileSet.
## Ground stays behind the world; wall/faces/ledge live under Entities so they Y-sort with the player.
func _paint_tiled_town() -> void:
	wild_fill.visible = false
	ground_layer.clear()
	if ground_royal:
		ground_royal.clear()
		ground_royal.visible = false
	var ts: TileSet = _Art.load_royal_keep_tileset(false)
	if ts == null:
		push_warning("Tiled town: Royal Keep TileSet missing")
		return
	_tiled_root = Node2D.new()
	_tiled_root.name = "TiledTownLayers"
	_tiled_root.z_index = -10
	add_child(_tiled_root)
	move_child(_tiled_root, 0)
	var sid0 := ts.get_source_id(0)
	var z_bg := -20
	for layer_info in _data.get("tiled_layers", []):
		var lname := str(layer_info.get("name", "layer"))
		var layer := TileMapLayer.new()
		layer.name = lname
		layer.tile_set = ts
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var occlude := bool(TILED_OCCLUSION_LAYERS.get(lname, false))
		if occlude:
			## Same z band as player/props; per-tile Y-sort against characters.
			layer.z_index = 0
			layer.y_sort_enabled = true
			layer.y_sort_origin = Game.TILE
			entities.add_child(layer)
		else:
			layer.z_index = z_bg
			z_bg += 1
			_tiled_root.add_child(layer)
		for cell_info in layer_info.get("cells", []):
			layer.set_cell(
				Vector2i(int(cell_info.x), int(cell_info.y)),
				sid0,
				cell_info.atlas
			)


func _spawn_tiled_things(things: Array) -> void:
	var char_tex: Texture2D = _Art.load_texture(
		"res://map/royal_keep/royal_keep_tileset_v1.1/characters/royal_keep_characters.png"
	)
	var tile_tex: Texture2D = _Art.load_texture(_Art.royal_keep_atlas_path(false))
	for th in things:
		var kind := str(th.get("kind", ""))
		var px := float(th.get("px", 0.0))
		var py := float(th.get("py", 0.0))
		var z := _tiled_thing_z(th)
		if kind == "prop_anim":
			var node := _make_prop_anim_sprite(th)
			if node != null:
				entities.add_child(node)
			continue
		if kind == "char_anim" and char_tex != null:
			var node2 := _make_char_anim_sprite(th, char_tex)
			if node2 != null:
				entities.add_child(node2)
			continue
		var spr := Sprite2D.new()
		spr.centered = false
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		## Anchor at Tiled foot (py); offset draws the art upward so Y-sort uses the foot.
		## Scale to Tiled object width/height when set (stretch in Tiled = in-game size).
		if kind == "prop_tex":
			var tex: Texture2D = _Art.load_texture(str(th.get("path", "")))
			if tex == null:
				continue
			spr.texture = tex
			spr.position = Vector2(px, py)
			spr.offset = Vector2(0, -float(tex.get_height()))
			_apply_tiled_object_scale(spr, th, float(tex.get_width()), float(tex.get_height()))
			spr.z_index = z
		elif kind == "char_atlas" and char_tex != null:
			var atlas := AtlasTexture.new()
			atlas.atlas = char_tex
			var ac: Vector2i = th.atlas
			atlas.region = Rect2(ac.x * 48, ac.y * 64, 48, 64)
			spr.texture = atlas
			spr.position = Vector2(px, py)
			spr.offset = Vector2(0, -64.0)
			_apply_tiled_object_scale(spr, th, 48.0, 64.0)
			spr.z_index = z
		elif kind == "tile_atlas" and tile_tex != null:
			var atlas2 := AtlasTexture.new()
			atlas2.atlas = tile_tex
			var ac2: Vector2i = th.atlas
			atlas2.region = Rect2(ac2.x * 32, ac2.y * 32, 32, 32)
			spr.texture = atlas2
			spr.position = Vector2(px, py)
			spr.offset = Vector2(0, -32.0)
			_apply_tiled_object_scale(spr, th, 32.0, 32.0)
			spr.z_index = z
		else:
			continue
		entities.add_child(spr)


## draw_top (chimney smoke on doors layer) uses a high z band above Y-sorted props/walls.
func _tiled_thing_z(th: Dictionary) -> int:
	if bool(th.get("draw_top", false)):
		return DRAW_TOP_Z
	return 0


## Match Tiled object size; keep native size when w/h missing or invalid.
func _apply_tiled_object_scale(node: Node2D, th: Dictionary, native_w: float, native_h: float) -> void:
	if native_w <= 0.0 or native_h <= 0.0:
		return
	var ow := float(th.get("w", 0.0))
	var oh := float(th.get("h", 0.0))
	if ow <= 0.0 or oh <= 0.0:
		return
	node.scale = Vector2(ow / native_w, oh / native_h)


func _make_prop_anim_sprite(th: Dictionary) -> Node2D:
	var frames_data: Array = th.get("frames", [])
	if frames_data.is_empty():
		return null
	var frames := SpriteFrames.new()
	frames.add_animation("loop")
	frames.set_animation_loop("loop", true)
	## duration is relative; with speed=1 FPS, relative = seconds on screen.
	frames.set_animation_speed("loop", 1.0)
	var max_w := 0
	var max_h := 0
	for i in frames_data.size():
		var fd: Dictionary = frames_data[i]
		var tex: Texture2D = _Art.load_texture(str(fd.get("path", "")))
		if tex == null:
			continue
		max_w = maxi(max_w, tex.get_width())
		max_h = maxi(max_h, tex.get_height())
		var ms := maxi(1, int(fd.get("ms", 120)))
		frames.add_frame("loop", tex, float(ms) / 1000.0)
	if frames.get_frame_count("loop") < 1:
		return null
	var anim := AnimatedSprite2D.new()
	anim.sprite_frames = frames
	anim.animation = "loop"
	anim.centered = false
	anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var px := float(th.get("px", 0.0))
	var py := float(th.get("py", 0.0))
	anim.position = Vector2(px, py)
	anim.offset = Vector2(0, -float(max_h))
	_apply_tiled_object_scale(anim, th, float(maxi(max_w, 1)), float(maxi(max_h, 1)))
	anim.z_index = _tiled_thing_z(th)
	anim.play("loop")
	return anim


func _make_char_anim_sprite(th: Dictionary, char_tex: Texture2D) -> Node2D:
	var frames_data: Array = th.get("frames", [])
	if frames_data.is_empty() or char_tex == null:
		return null
	var frames := SpriteFrames.new()
	frames.add_animation("loop")
	frames.set_animation_loop("loop", true)
	## duration is relative; with speed=1 FPS, relative = seconds on screen.
	frames.set_animation_speed("loop", 1.0)
	for i in frames_data.size():
		var fd: Dictionary = frames_data[i]
		var ac: Vector2i = fd.atlas
		var atlas := AtlasTexture.new()
		atlas.atlas = char_tex
		atlas.region = Rect2(ac.x * 48, ac.y * 64, 48, 64)
		var ms := maxi(1, int(fd.get("ms", 220)))
		frames.add_frame("loop", atlas, float(ms) / 1000.0)
	if frames.get_frame_count("loop") < 1:
		return null
	var anim := AnimatedSprite2D.new()
	anim.sprite_frames = frames
	anim.animation = "loop"
	anim.centered = false
	anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var px := float(th.get("px", 0.0))
	var py := float(th.get("py", 0.0))
	anim.position = Vector2(px, py)
	anim.offset = Vector2(0, -64.0)
	_apply_tiled_object_scale(anim, th, 48.0, 64.0)
	anim.z_index = _tiled_thing_z(th)
	anim.play("loop")
	return anim


## B2: overlay Royal Keep terrains on a small town rect (south gate + plaza). Logic grids unchanged.
func _paint_royal_keep_pilot() -> void:
	if ground_royal == null:
		return
	ground_royal.clear()
	ground_royal.tile_set = null
	ground_royal.visible = false
	if _sparse or str(Game.map_id) != "town":
		return
	if bool(_data.get("use_tiled_town", false)):
		return
	var ts: TileSet = _Art.load_royal_keep_tileset(false)
	if ts == null:
		push_warning("Royal Keep TileSet missing; town pilot skipped")
		return
	ground_royal.tile_set = ts
	ground_royal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground_royal.z_index = -9
	ground_royal.visible = true
	var ground: Array = _data.get("ground", [])
	if ground.is_empty():
		return
	## B2 ground only. B3 building/wall visuals rolled back (doors align with legacy art).
	RoyalKeepPilot.paint_town_pilot(ground_layer, ground_royal, ground, _cols, _rows)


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
		spr.z_index = 0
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
		spr.z_index = 0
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
	_npc_bobs.clear()
	_npc_walk.clear()
	for n in npcs:
		var cell := Vector2i(int(n.x), int(n.y))
		var nid := str(n.get("npc_id", ""))
		## Already recruited heroes are party members, not room fixtures.
		if nid != "" and Game.party.has(nid):
			set_cell_solid(cell, false)
			_talks.erase(cell)
			continue
		## Anchor stays on the foot so Y-sort and map_cell do not bob.
		var anchor := Node2D.new()
		var foot := npc_foot(cell)
		anchor.position = foot
		anchor.set_meta("map_cell", cell)
		anchor.set_meta("facing", "down")
		if nid != "":
			anchor.set_meta("npc_id", nid)
			anchor.name = "Npc_" + nid
		var spr := Sprite2D.new()
		spr.name = "Sprite"
		var entry: Dictionary = n.duplicate()
		if str(entry.get("monster_id", "")) == "" and str(entry.get("visual_kind", "")) == "":
			entry["visual_kind"] = "npc"
		_place_npc_sprite(anchor, spr, entry, false)
		anchor.add_child(spr)
		entities.add_child(anchor)


func _tick_npc_idle(delta: float) -> void:
	var i := _npc_bobs.size() - 1
	while i >= 0:
		var item: Dictionary = _npc_bobs[i]
		var raw = item.get("sprite")
		## A freed sprite must be dropped before it is stored in a typed variable.
		if not is_instance_valid(raw):
			_npc_bobs.remove_at(i)
			i -= 1
			continue
		var spr: Sprite2D = raw
		var anchor := spr.get_parent()
		var gone := spr == null or not is_instance_valid(spr) or spr.is_queued_for_deletion()
		gone = gone or anchor == null or anchor.is_queued_for_deletion()
		if gone:
			_npc_bobs.remove_at(i)
			i -= 1
			continue
		if anchor.has_meta("npc_hold_still"):
			spr.position.y = 0.0
			i -= 1
			continue
		var t := float(item.get("t", 0.0)) + delta
		item["t"] = t
		spr.position.y = _WalkAnimator.idle_bob_dy(t)
		i -= 1


func _tick_npc_walk(delta: float) -> void:
	var gone: Array = []
	for key in _npc_walk.keys():
		var anchor: Node2D = key
		if not is_instance_valid(anchor) or anchor.is_queued_for_deletion():
			gone.append(anchor)
			continue
		var anim = _npc_walk[anchor]
		if anchor.has_meta("npc_walking"):
			anim.tick(delta, Game.WALK_FRAME_SEC)
		elif anchor.has_meta("npc_hold_still"):
			var held := anchor.get_node_or_null("Sprite") as Sprite2D
			if held != null:
				held.position.y = 0.0
		else:
			anim.tick_idle(delta)
	for anchor in gone:
		_npc_walk.erase(anchor)


func _place_npc_sprite(anchor: Node2D, spr: Sprite2D, entry: Dictionary, require_picture: bool) -> bool:
	## Walk frames use the party foot line. Everyone else keeps the static picture.
	spr.centered = true
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.z_index = 0
	if _try_bind_npc_walk(anchor, spr, entry):
		return true
	spr.texture = _Art.map_entry_texture(entry)
	if spr.texture == null:
		return not require_picture
	var target_h: float = float(entry.get("scale_h", 56.0))
	var s := minf(1.0, target_h / float(spr.texture.get_height()))
	spr.scale = Vector2(s, s)
	spr.offset = Vector2(0, -spr.texture.get_height() * 0.5)
	_npc_bobs.append({"sprite": spr, "t": 0.0})
	return true


func _try_bind_npc_walk(anchor: Node2D, spr: Sprite2D, entry: Dictionary) -> bool:
	var walk_id := str(entry.get("visual", ""))
	if walk_id == "":
		walk_id = str(entry.get("npc_id", ""))
	if walk_id == "":
		return false
	var paths: Dictionary = _Art.walk_frame_paths(walk_id)
	var down: Array = paths.get("down", [])
	if down.is_empty():
		return false
	var anim = _WalkAnimator.new()
	anim.bind(spr)
	anim.load_member(walk_id)
	_npc_walk[anchor] = anim
	return true


func spawn_field_actor(n: Dictionary) -> Node2D:
	## One map actor at a foot cell. Used for cutscene appearances such as the gate snake.
	var cell := Vector2i(int(n.x), int(n.y))
	var anchor := Node2D.new()
	anchor.position = npc_foot(cell)
	anchor.set_meta("map_cell", cell)
	anchor.set_meta("facing", "down")
	var nid := str(n.get("npc_id", n.get("monster_id", "")))
	if nid != "":
		anchor.set_meta("npc_id", nid)
		anchor.name = "Npc_" + nid
	var spr := Sprite2D.new()
	spr.name = "Sprite"
	var entry: Dictionary = n.duplicate()
	if str(entry.get("monster_id", "")) == "" and str(entry.get("visual_kind", "")) == "":
		entry["visual_kind"] = "npc"
	if not _place_npc_sprite(anchor, spr, entry, true):
		_npc_walk.erase(anchor)
		anchor.free()
		return null
	anchor.add_child(spr)
	entities.add_child(anchor)
	set_cell_solid(cell, true)
	return anchor


func npc_foot(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * Game.TILE + Game.TILE * 0.5, cell.y * Game.TILE + Game.TILE)


func dismiss_npc(npc_id: String) -> void:
	var anchor := npc_by_id(npc_id)
	if anchor == null or not anchor.has_meta("map_cell"):
		return
	remove_actor_at(anchor.get_meta("map_cell"))


func ensure_field_npc(npc_id: String, cell: Vector2i, visual: String) -> Node2D:
	## Put one standing NPC back on a foot cell. Used when the gate pair returns.
	var anchor := npc_by_id(npc_id)
	if anchor != null:
		var here: Vector2i = anchor.get_meta("map_cell")
		if here != cell:
			move_npc_cell(anchor, cell)
			anchor.position = npc_foot(cell)
		_talks[cell] = {"line": "", "npc_id": npc_id, "dialog_id": ""}
		return anchor
	var created := spawn_field_actor({
		"x": cell.x,
		"y": cell.y,
		"npc_id": npc_id,
		"visual": visual,
		"visual_kind": "npc",
		"scale_h": 56.0,
	})
	if created != null:
		_talks[cell] = {"line": "", "npc_id": npc_id, "dialog_id": ""}
	return created


func register_fixed_battle(cell: Vector2i, monster_id: String) -> void:
	_battles[cell] = {"id": monster_id, "wild": false}


func seal_cells(cells: Array, battle_id: String, clear_cell: Vector2i) -> void:
	## Remember the original solid flag once, then block every cell.
	## clear_cell is the one victory flag, even if the player talks to another blocked cell.
	for c in cells:
		var cell: Vector2i = c
		if not _sealed_prev.has(cell):
			_sealed_prev[cell] = is_solid(cell)
		set_cell_solid(cell, true)
		if battle_id != "":
			_battles[cell] = {"id": battle_id, "wild": false, "clear_cell": clear_cell}


func unseal_cells(cells: Array) -> void:
	for c in cells:
		var cell: Vector2i = c
		_battles.erase(cell)
		if not _sealed_prev.has(cell):
			continue
		set_cell_solid(cell, bool(_sealed_prev[cell]))
		_sealed_prev.erase(cell)


func fixed_battle_id(cell: Vector2i) -> String:
	if not _battles.has(cell):
		return ""
	return str(_battles[cell].get("id", ""))


func remove_actor_at(cell: Vector2i) -> void:
	_battles.erase(cell)
	_talks.erase(cell)
	set_cell_solid(cell, false)
	for child in entities.get_children():
		if child == player:
			continue
		if child.has_meta("map_cell") and child.get_meta("map_cell") == cell and not child.is_queued_for_deletion():
			child.queue_free()


func npc_by_id(npc_id: String) -> Node2D:
	for child in entities.get_children():
		if child.has_meta("npc_id") and not child.is_queued_for_deletion() and str(child.get_meta("npc_id")) == npc_id:
			return child as Node2D
	return null


func set_cell_solid(cell: Vector2i, solid: bool) -> void:
	if cell.y < 0 or cell.x < 0 or cell.y >= _rows or cell.x >= _cols:
		return
	if _sparse:
		if solid:
			_solid_sparse[cell] = true
		else:
			_solid_sparse.erase(cell)
		return
	_solid_grid[cell.y][cell.x] = solid


func move_npc_cell(anchor: Node2D, next: Vector2i) -> void:
	if anchor == null or not anchor.has_meta("map_cell"):
		return
	var prev: Vector2i = anchor.get_meta("map_cell")
	if prev != next:
		set_cell_solid(prev, false)
		set_cell_solid(next, true)
		if _talks.has(prev):
			var talk = _talks[prev]
			_talks.erase(prev)
			_talks[next] = talk
	anchor.set_meta("map_cell", next)


func set_npc_hold_still(anchor: Node2D, hold: bool) -> void:
	if anchor == null:
		return
	if hold:
		anchor.set_meta("npc_hold_still", true)
	elif anchor.has_meta("npc_hold_still"):
		anchor.remove_meta("npc_hold_still")
	var spr := anchor.get_node_or_null("Sprite") as Sprite2D
	if hold and spr != null:
		spr.position.y = 0.0


func set_npc_facing(anchor: Node2D, facing: String) -> void:
	if anchor == null:
		return
	var face := facing if facing in ["up", "down", "left", "right"] else "down"
	anchor.set_meta("facing", face)
	if not _npc_walk.has(anchor):
		return
	var anim = _npc_walk[anchor]
	var prev := str(anim.facing)
	anim.set_facing(face)
	if face != prev:
		anim.reset_cycle()
	if not anchor.has_meta("npc_walking"):
		anim.apply_idle()


func begin_npc_step(anchor: Node2D) -> void:
	## One grid step of the cutscene slide. Static pictures ignore this.
	if anchor == null or not is_instance_valid(anchor) or not _npc_walk.has(anchor):
		return
	anchor.set_meta("npc_walking", true)
	_npc_walk[anchor].resume_walk(Game.WALK_FRAME_SEC)


func end_npc_step(anchor: Node2D) -> void:
	if anchor == null or not is_instance_valid(anchor):
		return
	if anchor.has_meta("npc_walking"):
		anchor.remove_meta("npc_walking")
	if _npc_walk.has(anchor):
		_npc_walk[anchor].apply_idle()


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
		tuft.z_index = 0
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

extends SceneTree
## Headless check: ArtCatalog paths resolve; ActorVisual loads walk frames; missing path is null.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var art = load("res://scripts/presentation/art_catalog.gd")
	var vis = load("res://scripts/presentation/actor_visual.gd")
	var gd = load("res://scripts/data/game_data.gd")
	var save = load("res://scripts/ui/save_system.gd")
	var tiles = load("res://scripts/maps/tile_ids.gd")
	var ok := true

	for id in ["zoro", "ray", "shadow"]:
		var bust: String = art.bust_path(id)
		if art.load_texture(bust) == null:
			push_error("missing bust %s -> %s" % [id, bust])
			ok = false
		var figure: String = art.figure_path(id)
		if art.load_texture(figure) == null:
			push_error("missing figure %s -> %s" % [id, figure])
			ok = false
		var battle: String = art.battle_art_path(id)
		if art.load_texture(battle) == null:
			push_error("missing battle art %s -> %s" % [id, battle])
			ok = false
		if save.bust_path(id) != bust:
			push_error("SaveSystem.bust_path mismatch for %s" % id)
			ok = false
		if gd.battle_art_path(id) != battle:
			push_error("GameData.battle_art_path mismatch for %s" % id)
			ok = false
		var want_frames := 6
		var frames: Dictionary = vis.load_walk_frames(id)
		for dir in ["down", "up", "left", "right"]:
			var list: Array = frames.get(dir, [])
			if list.size() != want_frames:
				push_error("walk frames size for %s %s: %d" % [id, dir, list.size()])
				ok = false
			elif list[0] == null:
				push_error("walk frame 0 null for %s %s" % [id, dir])
				ok = false

	if art.portrait_should_flip("zoro", 1, true):
		push_error("zoro on the left should keep the drawn right-facing bust")
		ok = false
	if not art.portrait_should_flip("zoro", 1, false):
		push_error("zoro on the right should flip toward the text")
		ok = false
	if art.portrait_should_flip("town_tiger2", 0, false):
		push_error("front-facing town_tiger2 should not flip")
		ok = false
	if art.portrait_should_flip("town_nobody", 0, false):
		push_error("unknown portrait should not flip")
		ok = false

	var stranger: Dictionary = art.walk_frame_paths("town_nobody")
	if not stranger.is_empty():
		push_error("unknown id borrowed walk frames: %s" % str(stranger.keys()))
		ok = false

	var mon: String = art.monster_art_path("minotaur")
	if art.load_texture(mon) == null:
		push_error("minotaur art missing")
		ok = false
	if gd.monster_art_path("minotaur") != mon:
		push_error("GameData.monster_art_path mismatch")
		ok = false

	var icon: String = art.icon_path("potion")
	if art.load_texture(icon) == null:
		push_error("potion icon missing")
		ok = false
	if gd.icon_path("potion") != icon:
		push_error("GameData.icon_path potion mismatch")
		ok = false

	for b in gd.skill_books():
		if typeof(b) == TYPE_DICTIONARY:
			var bid := str(b.get("id", ""))
			var p: String = str(gd.icon_path(bid))
			if p == "" or art.load_texture(p) == null:
				push_error("skillbook icon missing for %s" % bid)
				ok = false
			break

	for tid in [tiles.GRASS, tiles.WILD, tiles.COBBLE, tiles.DIRT, tiles.WATER, tiles.WOOD]:
		if tiles.texture(tid) == null:
			push_error("tile texture missing %d" % tid)
			ok = false

	for fx in ["jaws-open", "clam", "heart", "spear", "bandaid"]:
		if art.load_texture(art.fx_path(fx)) == null:
			push_error("fx missing %s" % fx)
			ok = false

	if art.load_texture("res://assets/characters/__no_such__.png") != null:
		push_error("missing path should return null")
		ok = false

	## M-A UI paths (title / quest book).
	for uk in ["cover", "title-logo", "title-btn", "title-btn-on", "quest-book", "menu"]:
		if art.ui_texture(uk) == null:
			push_error("ui texture missing %s" % uk)
			ok = false
	if art.title_cloud_paths().size() != 4 or art.title_leaf_paths().size() != 3:
		push_error("title cloud/leaf path lists wrong size")
		ok = false

	## H-A map visual ids (no full paths in map data).
	for bid in ["castle", "church", "house", "house-b", "eastkeep", "well"]:
		if art.load_texture(art.building_path(bid)) == null:
			push_error("building visual missing %s" % bid)
			ok = false
	for pid in ["tree", "tree2", "bush", "lamp", "shelf", "rack", "townwall"]:
		var pp: String = art.prop_path(pid) if pid != "townwall" else art.wall_h_path()
		if art.load_texture(pp) == null:
			push_error("prop/wall visual missing %s" % pid)
			ok = false
	var zoro_default: String = str(art.dialog_portrait_file("zoro", 0))
	if not zoro_default.ends_with("zoro_1.png"):
		push_error("zoro default dialog should be zoro_1.png, got %s" % zoro_default)
		ok = false
	var zoro_face: String = str(art.dialog_portrait_file("zoro", 3))
	if not zoro_face.ends_with("zoro_3.png"):
		push_error("zoro expr 3 should be zoro_3.png, got %s" % zoro_face)
		ok = false
	var zoro_loss: String = str(art.dialog_portrait_file("zoro", 9))
	if not zoro_loss.ends_with("zoro_9.png"):
		push_error("zoro expr 9 should be zoro_9.png, got %s" % zoro_loss)
		ok = false
	var tiger_face: String = str(art.dialog_portrait_file("town_tiger", 0))
	if not tiger_face.ends_with("town_tiger.png"):
		push_error("town_tiger default should stay town_tiger.png, got %s" % tiger_face)
		ok = false
	var tiger_missing: String = str(art.dialog_portrait_file("town_tiger", 2))
	if not tiger_missing.ends_with("town_tiger.png"):
		push_error("town_tiger missing expr should stay town_tiger.png, got %s" % tiger_missing)
		ok = false
	if art.dialog_portrait_file("", 0) != "":
		push_error("blank dialog portrait id should be empty")
		ok = false
	for nid in ["demo_cat", "town_tiger", "town_bull", "town_baicai"]:
		if art.load_texture(art.npc_sprite_path(nid)) == null:
			push_error("npc visual missing %s" % nid)
			ok = false
	var mon_entry := {"monster_id": "minotaur", "scale_h": 96.0}
	if art.map_entry_texture(mon_entry) == null:
		push_error("monster_id map entry failed")
		ok = false
	var town = load("res://scripts/maps/town_data.gd")
	var built: Dictionary = town.build()
	for b in built.get("buildings", []):
		if str(b.get("tex", "")).begins_with("res://"):
			push_error("town building still has full tex path: %s" % str(b))
			ok = false
		if str(b.get("visual", "")) == "":
			push_error("town building missing visual: %s" % str(b))
			ok = false
	for p in built.get("props", []):
		if str(p.get("tex", "")).begins_with("res://"):
			push_error("town prop still has full tex path")
			ok = false
	for n in built.get("npcs", []):
		if str(n.get("tex", "")).begins_with("res://"):
			push_error("town npc still has full tex path")
			ok = false

	if ok:
		print("PROBE_ART_CATALOG: PASS")
		quit(0)
	else:
		print("PROBE_ART_CATALOG: FAIL")
		quit(1)

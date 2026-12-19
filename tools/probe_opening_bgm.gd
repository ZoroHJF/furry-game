extends SceneTree
## Headless: town plays open.mp3 after the hut-exit gate scene starts,
## and returns to main_town once that tuyanjumang fixed fight is cleared.


const OPENING := "res://assets/audio/bgm/open.mp3"
const TOWN := "res://assets/audio/bgm/main_town.mp3"
const EAST := "res://assets/audio/bgm/east.mp3"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var g = root.get_node_or_null("Game")
	if g == null:
		print("RESULT: FAIL")
		print("Game autoload missing")
		quit(1)
		return
	var err := change_scene_to_file("res://scenes/main.tscn")
	if err != OK:
		print("RESULT: FAIL")
		print("cannot load main.tscn err=%s" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	g = root.get_node("Game")
	g.reset_new_game()
	g.leave_title()
	await process_frame

	var ok := true
	var lines: PackedStringArray = []
	var world := get_first_node_in_group("field_world")
	if world == null or not world.has_method("map_bgm_path"):
		print("PROBE_OPENING_BGM: FAIL")
		print("field world missing")
		quit(1)
		return
	if not ResourceLoader.exists(OPENING):
		ok = false
		lines.append("FAIL open.mp3 not imported")

	## New game is still on town, before the player leaves the hut.
	if str(world.map_bgm_path()) != TOWN or str(world._bgm_path) != TOWN:
		ok = false
		lines.append("FAIL before gate path=%s playing=%s" % [world.map_bgm_path(), world._bgm_path])
	else:
		lines.append("before gate main_town")
	ok = _check_gloom(world, false, lines) and ok

	g.opening_gate_pending = true
	world._apply_opening_gloom()
	world._play_current_bgm()
	if str(world._bgm_path) != OPENING:
		ok = false
		lines.append("FAIL gate pending playing=%s" % world._bgm_path)
	else:
		lines.append("gate pending open")
	ok = _check_gloom(world, true, lines) and ok

	var day_night: CanvasModulate = world.get_node_or_null("DayNightModulate")
	var day_color := day_night.color if day_night != null else Color.BLACK
	world._apply_opening_gloom()
	if day_night != null and day_night.color != day_color:
		ok = false
		lines.append("FAIL day/night color changed")
	var lamps := world.get_node_or_null("TiledLights")
	if lamps == null or lamps.modulate != Color.WHITE:
		ok = false
		lines.append("FAIL lamps tinted")
	else:
		lines.append("lamps stay white")

	## Walk has started: pending cleared, flag not written yet.
	g.opening_gate_pending = false
	g.cutscene_open = true
	world._play_current_bgm()
	if str(world.map_bgm_path()) != OPENING:
		ok = false
		lines.append("FAIL mid-walk path=%s" % world.map_bgm_path())

	g.cutscene_open = false
	g.set_flag("opening_gate_scene", 1)
	g.map_id = "east"
	world._apply_opening_gloom()
	world._play_current_bgm()
	if str(world._bgm_path) != EAST:
		ok = false
		lines.append("FAIL east playing=%s" % world._bgm_path)
	else:
		lines.append("east track")
	ok = _check_gloom(world, false, lines) and ok

	g.map_id = "town"
	world._apply_opening_gloom()
	world._play_current_bgm()
	if str(world._bgm_path) != OPENING:
		ok = false
		lines.append("FAIL return town playing=%s" % world._bgm_path)
	else:
		lines.append("return town open")
	ok = _check_gloom(world, true, lines) and ok

	## Same moment as the battle victory record. King waits because the fight is still open.
	g.in_battle = true
	g.battle_monster_id = "tuyanjumang"
	g.battle_fixed_map = "town"
	g.battle_fixed_cell = Vector2i(35, 44)
	g.clear_minotaur()
	await process_frame
	if str(world._bgm_path) != TOWN or str(world.map_bgm_path()) != TOWN:
		ok = false
		lines.append("FAIL after clear path=%s playing=%s" % [world.map_bgm_path(), world._bgm_path])
	else:
		lines.append("after clear main_town")
	ok = _check_gloom(world, false, lines) and ok

	for line in lines:
		print(line)
	if ok:
		print("PROBE_OPENING_BGM: PASS")
		quit(0)
	else:
		print("PROBE_OPENING_BGM: FAIL")
		quit(1)


func _check_gloom(world: Node, want_on: bool, lines: PackedStringArray) -> bool:
	var gloom: Color = world.get_script().get_script_constant_map()["OPENING_GLOOM"]
	var want: Color = gloom if want_on else Color.WHITE
	var art: Node = world.get_node_or_null("Entities")
	var ground: Node = world.get_node_or_null("Ground")
	if art == null or ground == null or art.modulate != want or ground.modulate != want:
		lines.append("FAIL gloom on=%s art=%s ground=%s" % [str(want_on), str(art.modulate if art else null), str(ground.modulate if ground else null)])
		return false
	lines.append("gloom %s" % ("on" if want_on else "off"))
	return true

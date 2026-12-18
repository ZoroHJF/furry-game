extends SceneTree
## Headless: new-game house lines, then the gate walk that runs after leaving the house.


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

	var ok := true
	var lines: PackedStringArray = []
	g.cutscene_open = true
	if not g.input_blocked():
		ok = false
		lines.append("FAIL cutscene_open does not block input")
	g.cutscene_open = false
	if g.input_blocked():
		ok = false
		lines.append("FAIL input still blocked after cutscene_open cleared")

	var world := _find_world()
	var mgr := _find_manager()
	if world == null or mgr == null:
		ok = false
		lines.append("FAIL world=%s manager=%s" % [str(world != null), str(mgr != null)])
		_finish(ok, lines)
		return

	var dragon: Node2D = world.npc_by_id("town_dragon")
	var bear: Node2D = world.npc_by_id("town_bear")
	if dragon == null or bear == null:
		ok = false
		lines.append("FAIL dragon=%s bear=%s" % [str(dragon != null), str(bear != null)])
		_finish(ok, lines)
		return
	var dragon_from: Vector2i = dragon.get_meta("map_cell")
	var bear_cell: Vector2i = bear.get_meta("map_cell")
	lines.append("dragon %s bear %s" % [str(dragon_from), str(bear_cell)])
	var player_cell: Vector2i = world.player.cell

	var heard: Array = []
	var sides: Array = []
	var speakers: Array = []
	var exprs: Array = []
	g.dialog_requested.connect(func(text: String) -> void:
		heard.append(text)
		sides.append(bool(g.dialog_face_left))
		speakers.append(str(g.dialog_speaker))
		exprs.append(int(g.dialog_expr))
	)
	mgr.play_house_intro()
	if not await _wait_until(func() -> bool: return g.dialog_open, 30):
		ok = false
		lines.append("FAIL house line did not open")
	elif heard.is_empty() or str(heard[0]) != "那个梦是怎么回事。。。":
		ok = false
		lines.append("FAIL first line %s" % str(heard))
	else:
		g.close_dialog()
		if not await _wait_until(func() -> bool: return heard.size() >= 2, 30):
			ok = false
			lines.append("FAIL second line missing %s" % str(heard))
		elif str(heard[1]) != "不管了先去广场弄点吃的":
			ok = false
			lines.append("FAIL second line %s" % str(heard[1]))
		elif sides.size() < 2 or sides[0] != true or sides[1] != true:
			ok = false
			lines.append("FAIL house portraits %s" % str(sides))
		elif exprs.size() < 2 or int(exprs[0]) != 2 or int(exprs[1]) != 2:
			ok = false
			lines.append("FAIL house expr %s" % str(exprs))
		else:
			g.close_dialog()
	if not await _wait_until(func() -> bool:
		return not g.cutscene_open and int(g.get_flag("opening_house_talk")) == 1
	, 30):
		ok = false
		lines.append("FAIL house talk did not finish lock=%s flag=%s" % [str(g.cutscene_open), str(g.get_flag("opening_house_talk"))])
	if g.dialog_open:
		ok = false
		lines.append("FAIL dialog left open")

	## Player stands away from the gate, the way the house exit does.
	world.player.cell = Vector2i(14, 36)
	world.player.global_position = g.cell_to_world(Vector2i(14, 36))
	var wall_before := {}
	for wy in range(42, 45):
		for wx in range(34, 37):
			var wc := Vector2i(wx, wy)
			wall_before[wc] = world.is_solid(wc)
	if world.is_solid(Vector2i(34, 33)):
		ok = false
		lines.append("FAIL revive cell 34,33 is solid")
	var heard_before := heard.size()
	var t0 := Time.get_ticks_msec()
	var approach_ms := -1
	var dragon_to := dragon_from
	var bear_after := bear_cell
	mgr.play_gate_walk()
	var guard := 0
	while guard < 2400:
		guard += 1
		if g.dialog_open:
			g.close_dialog()
		if is_instance_valid(dragon) and not dragon.is_queued_for_deletion() and dragon.has_meta("map_cell"):
			var now_cell: Vector2i = dragon.get_meta("map_cell")
			dragon_to = now_cell
			if approach_ms < 0 and now_cell == Vector2i(32, 42):
				approach_ms = Time.get_ticks_msec() - t0
		if is_instance_valid(bear) and not bear.is_queued_for_deletion() and bear.has_meta("map_cell"):
			bear_after = bear.get_meta("map_cell")
		if not g.cutscene_open and int(g.get_flag("opening_gate_scene")) == 1:
			break
		await process_frame
	lines.append("dragon %s -> %s in %dms, bear %s" % [str(dragon_from), str(dragon_to), approach_ms, str(bear_after)])
	if approach_ms < 1800 or approach_ms > 5000:
		ok = false
		lines.append("FAIL dragon approach speed %dms" % approach_ms)
	var gate_heard: Array = []
	for i in range(heard_before, heard.size()):
		gate_heard.append(str(heard[i]))
	var want := [
		"不好了，魔物军团打过来了！",
		"居然是将军级别的怪物，这怎么可能！",
		"快回城堡报告国王！！",
	]
	if gate_heard != want:
		ok = false
		lines.append("FAIL gate lines %s" % str(gate_heard))
	var gate_sides: Array = []
	for i in range(heard_before, sides.size()):
		gate_sides.append(bool(sides[i]))
	if gate_sides != [true, false, true]:
		ok = false
		lines.append("FAIL gate portraits %s" % str(gate_sides))
	var gate_speakers: Array = []
	for j in range(heard_before, speakers.size()):
		gate_speakers.append(str(speakers[j]))
	if gate_speakers != ["town_bear", "town_dragon", "town_bear"]:
		ok = false
		lines.append("FAIL gate speakers %s" % str(gate_speakers))
	for wy2 in range(42, 45):
		for wx2 in range(34, 37):
			var blocked := Vector2i(wx2, wy2)
			if not world.is_solid(blocked) or str(world.fixed_battle_id(blocked)) != "tuyanjumang":
				ok = false
				lines.append("FAIL wall %s" % str(blocked))
				break
	var snake: Node2D = world.npc_by_id("tuyanjumang")
	if snake == null or snake.get_meta("map_cell") != Vector2i(35, 44) or not world.is_solid(Vector2i(35, 44)):
		ok = false
		lines.append("FAIL snake %s" % str(snake.get_meta("map_cell") if snake != null else "missing"))
	if dragon_to.y > 35 or bear_after.y > 35 or absi(dragon_to.x - 32) > 3 or absi(bear_after.x - 31) > 3:
		ok = false
		lines.append("FAIL leave path dragon=%s bear=%s" % [str(dragon_to), str(bear_after)])
	var emote_sec := float(mgr.get("last_emote_sec"))
	if emote_sec < 1.7 or emote_sec > 2.6:
		ok = false
		lines.append("FAIL surprise length %s" % str(emote_sec))
	if world.npc_by_id("town_dragon") != null or world.npc_by_id("town_bear") != null:
		ok = false
		lines.append("FAIL npcs still findable after leaving")
	if world.is_solid(dragon_to) or world.is_solid(bear_after):
		ok = false
		lines.append("FAIL flee cells still solid")
	if str(world.fixed_battle_id(Vector2i(35, 44))) != "tuyanjumang":
		ok = false
		lines.append("FAIL snake is not a fight")
	if world.is_solid(dragon_from):
		ok = false
		lines.append("FAIL dragon start cell stayed solid")
	if int(g.get_flag("opening_gate_scene")) != 1 or g.cutscene_open:
		ok = false
		lines.append("FAIL gate flag=%s lock=%s" % [str(g.get_flag("opening_gate_scene")), str(g.cutscene_open)])
	var follow := world.player.get_node_or_null("Camera2D") as Camera2D
	var show := world.get_node_or_null("CutsceneManager/CutsceneCamera") as Camera2D
	if follow == null or not follow.is_current() or (show != null and show.enabled):
		ok = false
		lines.append("FAIL camera was not returned to the player")
	if world.player.cell != Vector2i(14, 36):
		ok = false
		lines.append("FAIL player cell changed to %s" % str(world.player.cell))
	if player_cell != Vector2i(34, 44):
		lines.append("note spawn was %s" % str(player_cell))

	## A later town load spawns the pair from Tiled again. Restore must hide them.
	mgr.show_gate_npcs()
	mgr.restore_persisted()
	if world.npc_by_id("town_dragon") != null or world.npc_by_id("town_bear") != null:
		ok = false
		lines.append("FAIL reload brought the npcs back early")
	if snake != null and is_instance_valid(snake) and not snake.is_queued_for_deletion():
		snake.free()
	mgr.restore_persisted()
	var again: Node2D = world.npc_by_id("tuyanjumang")
	if again == null or again.get_meta("map_cell") != Vector2i(35, 44):
		ok = false
		lines.append("FAIL snake did not return after leaving town")
	if world.npc_by_id("town_dragon") != null:
		ok = false
		lines.append("FAIL dragon visible while the snake is still up")

	g.battle_fixed_map = "town"
	g.battle_fixed_cell = Vector2i(35, 44)
	g.clear_minotaur()
	await process_frame
	var back_dragon: Node2D = world.npc_by_id("town_dragon")
	var back_bear: Node2D = world.npc_by_id("town_bear")
	if back_dragon == null or back_dragon.get_meta("map_cell") != dragon_from:
		ok = false
		lines.append("FAIL dragon home %s" % str(back_dragon.get_meta("map_cell") if back_dragon != null else "missing"))
	if back_bear == null or back_bear.get_meta("map_cell") != bear_cell:
		ok = false
		lines.append("FAIL bear home %s" % str(back_bear.get_meta("map_cell") if back_bear != null else "missing"))
	if not world.is_solid(dragon_from) or not world.is_solid(bear_cell):
		ok = false
		lines.append("FAIL home cells are not solid")
	if world.npc_by_id("tuyanjumang") != null:
		ok = false
		lines.append("FAIL snake stayed after the win")
	for wy3 in range(42, 45):
		for wx3 in range(34, 37):
			var cleared_cell := Vector2i(wx3, wy3)
			if world.is_solid(cleared_cell) != bool(wall_before.get(cleared_cell, false)) or world.fixed_battle_id(cleared_cell) != "":
				ok = false
				lines.append("FAIL wall remain %s" % str(cleared_cell))
				break

	g.map_id = "church"
	if g.church_town_name() != "主城":
		ok = false
		lines.append("FAIL church town name %s" % g.church_town_name())
	var placed: String = g.imprint_respawn()
	if placed != "主城" or g.respawn_map != "town" or g.respawn_cell != Vector2i(34, 33):
		ok = false
		lines.append("FAIL imprint %s %s %s" % [placed, g.respawn_map, str(g.respawn_cell)])
	g.respawn_map = ""
	g.respawn_cell = Vector2i(-1, -1)

	## A later exit from the same house must not schedule the walk again.
	g.map_id = "house2"
	g.leave_room()
	if g.opening_gate_pending or g.cutscene_open:
		ok = false
		lines.append("FAIL gate walk scheduled again")
	_finish(ok, lines)


func _wait_until(pred: Callable, frames: int) -> bool:
	for _i in frames:
		if pred.call():
			return true
		await process_frame
	return pred.call()


func _find_world() -> Node:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.is_in_group("field_world"):
			return n
		for c in n.get_children():
			stack.append(c)
	return null


func _find_manager() -> Node:
	return get_first_node_in_group("cutscene_manager")


func _finish(ok: bool, lines: PackedStringArray) -> void:
	for line in lines:
		print(line)
	if ok:
		print("PROBE_OPENING: PASS")
		quit(0)
	else:
		print("PROBE_OPENING: FAIL")
		quit(1)

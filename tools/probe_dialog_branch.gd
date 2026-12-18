extends SceneTree
## Headless: castle main-quest dialog chain, and the cat no longer starts the demo quest.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var g = root.get_node_or_null("Game")
	if g == null:
		print("RESULT: FAIL")
		print("Game autoload missing")
		quit(1)
		return

	var _Dialog = load("res://scripts/story/dialog_runtime.gd")
	var _Quest = load("res://scripts/story/quest_runtime.gd")
	var _Town = load("res://scripts/maps/town_data.gd")
	var ok := true
	var lines: PackedStringArray = []

	g.reset_new_game()
	g.set_flag("opening_king_scene", 1)
	g.begin_story_dialog("king_castle_01")
	if g.active_dialog_id != "king_castle_01" or g.dialog_speaker != "town_lion" or g.dialog_expr != 0 or g.dialog_face_left:
		ok = false
		lines.append("FAIL castle start %s %s %d left=%s" % [g.active_dialog_id, g.dialog_speaker, g.dialog_expr, str(g.dialog_face_left)])
	if not _Dialog.visible_choices().is_empty():
		ok = false
		lines.append("FAIL castle line should have no choices")
	g.dialog_advance()
	if g.active_dialog_id != "king_castle_02" or g.dialog_speaker != "party" or g.dialog_expr != 1 or not g.dialog_face_left:
		ok = false
		lines.append("FAIL castle 02 %s %s %d left=%s" % [g.active_dialog_id, g.dialog_speaker, g.dialog_expr, str(g.dialog_face_left)])
	else:
		lines.append("castle chain step ok")

	## Bishop opens on the NPC, then the protagonist. NPC stays right.
	if g.dialog_open:
		g.close_dialog()
	g.begin_story_dialog("king_bishop_01")
	if g.dialog_speaker != "town_baicai" or g.dialog_face_left:
		ok = false
		lines.append("FAIL bishop npc side %s left=%s" % [g.dialog_speaker, str(g.dialog_face_left)])
	else:
		g.dialog_advance()
		if g.dialog_speaker != "party" or not g.dialog_face_left:
			ok = false
			lines.append("FAIL bishop party side %s left=%s" % [g.dialog_speaker, str(g.dialog_face_left)])
		else:
			lines.append("bishop sides ok")

	## NPC-only beat alternates. One speaker stays left. Protagonist-only stays left.
	if g.dialog_open:
		g.close_dialog()
	g.reset_new_game()
	g.cutscene_open = true
	g.prepare_dialog_cast(["town_bear", "town_dragon"])
	g.show_dialog("a", "town_bear")
	var gate_sides: Array = [g.dialog_face_left]
	g.close_dialog()
	g.show_dialog("b", "town_dragon")
	gate_sides.append(g.dialog_face_left)
	g.close_dialog()
	g.show_dialog("c", "town_bear")
	gate_sides.append(g.dialog_face_left)
	g.close_dialog()
	if gate_sides != [true, false, true]:
		ok = false
		lines.append("FAIL npc alternate %s" % str(gate_sides))
	else:
		lines.append("npc alternate ok")
	g.prepare_dialog_cast(["party"])
	g.show_dialog("h1", "party")
	var hero_left := bool(g.dialog_face_left)
	g.close_dialog()
	g.show_dialog("h2", "party")
	if not hero_left or not g.dialog_face_left:
		ok = false
		lines.append("FAIL solo hero %s %s" % [str(hero_left), str(g.dialog_face_left)])
	else:
		lines.append("solo hero ok")
	g.cutscene_open = false
	g.close_dialog()
	g.show_dialog("shop", "town_tiger")
	if not g.dialog_face_left:
		ok = false
		lines.append("FAIL single npc should be left")
	else:
		lines.append("single npc ok")

	if g.dialog_open:
		g.close_dialog()
	g.reset_new_game()
	g.notify_interact("demo_cat")
	if g.dialog_open or g.quest_offer_open or _Quest.quest_status("q_sudden_mission") != _Quest.STATUS_NONE:
		ok = false
		lines.append("FAIL cat still starts a quest")
	else:
		lines.append("cat has no quest")

	var talk = _talk_for(_Town.build(), "demo_cat")
	if typeof(talk) != TYPE_DICTIONARY or str(talk.get("npc_id", "")) != "demo_cat" or str(talk.get("dialog_id", "")) != "":
		ok = false
		lines.append("FAIL cat idle hook")
	elif str(talk.get("line", "")) == "":
		ok = false
		lines.append("FAIL cat idle line")
	else:
		lines.append("cat idle hook ok")

	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	for line in lines:
		print(line)
	quit(0 if ok else 1)


func _talk_for(town: Dictionary, npc_id: String):
	var talks: Dictionary = town.get("talks", {})
	for cell in talks:
		var row = talks[cell]
		if typeof(row) == TYPE_DICTIONARY and str(row.get("npc_id", "")) == npc_id:
			return row
	return null

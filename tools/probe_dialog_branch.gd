extends SceneTree
## Headless: story dialog tree, choices, town cat talk hook.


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
	g.begin_story_dialog("dlg_demo_cat_01")
	var ch: Array = _Dialog.visible_choices()
	lines.append("start id=%s choices=%d" % [g.active_dialog_id, ch.size()])
	if g.active_dialog_id != "dlg_demo_cat_01" or ch.size() != 2:
		ok = false
		lines.append("FAIL start choices")
	if g.dialog_speaker != "demo_cat" or g.dialog_expr != 0:
		ok = false
		lines.append("FAIL speaker/expr got %s / %d" % [g.dialog_speaker, g.dialog_expr])

	## First Z only reveals the choices. Second Z picks the highlighted one.
	g.dialog_advance()
	if g.active_dialog_id != "dlg_demo_cat_01" or not g.dialog_choices_shown:
		ok = false
		lines.append("FAIL choices should appear before the jump")
	g.dialog_advance()
	lines.append("after choice0 id=%s" % g.active_dialog_id)
	if g.active_dialog_id != "dlg_demo_cat_02a":
		ok = false
		lines.append("FAIL jump 02a")
	if not _Dialog.visible_choices().is_empty():
		ok = false
		lines.append("FAIL 02a should have no choices")

	## Linear next → 03
	g.dialog_advance()
	lines.append("after next id=%s" % g.active_dialog_id)
	if g.active_dialog_id != "dlg_demo_cat_03":
		ok = false
		lines.append("FAIL next 03")

	## Need quest active for talked event condition.
	g.start_quest("q_demo_welcome")
	g.dialog_advance()
	lines.append("after finish open=%s flag=%d obj1=%s" % [
		str(g.dialog_open),
		g.get_flag("met_demo_npc"),
		str(_Quest.is_objective_done("q_demo_welcome", "q_demo_welcome_obj1")),
	])
	if g.dialog_open:
		ok = false
		lines.append("FAIL should close")
	if g.get_flag("met_demo_npc") != 1:
		ok = false
		lines.append("FAIL dialog_end flag")
	if not _Quest.is_objective_done("q_demo_welcome", "q_demo_welcome_obj1"):
		ok = false
		lines.append("FAIL obj1")

	## Second branch path.
	g.reset_new_game()
	g.begin_story_dialog("dlg_demo_cat_01")
	g.dialog_advance()
	g.dialog_choice_cursor = 1
	g.dialog_advance()
	if g.active_dialog_id != "dlg_demo_cat_02b":
		ok = false
		lines.append("FAIL jump 02b")
	else:
		lines.append("branch2 ok")

	## Condition filter: inject a choice row check via story eval on known empty cond.
	g.reset_new_game()
	g.begin_story_dialog("dlg_demo_cat_01")
	var before: int = _Dialog.visible_choices().size()
	## No conditional rows in demo; ensure API stable.
	if before != 2:
		ok = false
		lines.append("FAIL choice filter baseline")

	## Live Tiled town: cat is found by npc_id. dialog_id stays empty so a
	## finished quest falls back to the idle line. The intro starts from the event table.
	var town: Dictionary = _Town.build()
	var talk = _talk_for(town, "demo_cat")
	lines.append("town cat talk=%s" % str(talk))
	if typeof(talk) != TYPE_DICTIONARY:
		ok = false
		lines.append("FAIL cat talk dict")
	elif str(talk.get("npc_id", "")) != "demo_cat" or str(talk.get("dialog_id", "")) != "":
		ok = false
		lines.append("FAIL cat hook ids")
	elif str(talk.get("line", "")) == "":
		ok = false
		lines.append("FAIL cat idle line")

	## Interact opens the intro. The quest stays unaccepted until the player confirms.
	g.reset_new_game()
	g.notify_interact("demo_cat")
	if _Quest.quest_status("q_demo_welcome") == _Quest.STATUS_ACTIVE:
		ok = false
		lines.append("FAIL interact quest")
	if g.active_dialog_id != "dlg_demo_cat_01":
		ok = false
		lines.append("FAIL interact dialog")
	else:
		lines.append("interact hook ok")

	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	for line in lines:
		print(line)
	quit(0 if ok else 1)


func _talk_for(town: Dictionary, npc_id: String):
	var talks: Dictionary = town.get("talks", {})
	for cell in talks:
		var talk = talks[cell]
		if typeof(talk) == TYPE_DICTIONARY and str(talk.get("npc_id", "")) == npc_id:
			return talk
	return null

extends SceneTree
## Headless: intro dialog → offer confirm → once ledger → turn-in.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var g = root.get_node_or_null("Game")
	if g == null:
		print("RESULT: FAIL")
		print("Game autoload missing")
		quit(1)
		return

	var _Quest = load("res://scripts/story/quest_runtime.gd")
	var _Story = load("res://scripts/story/story_state.gd")
	var _Save = load("res://scripts/ui/save_system.gd")
	var ok := true
	var lines: PackedStringArray = []

	g.reset_new_game()
	g.notify_interact("demo_cat")
	if g.quest_offer_open or g.active_dialog_id != "dlg_demo_cat_01":
		ok = false
		lines.append("FAIL expect intro dialog first")
	g.dialog_advance()
	g.dialog_choice_cursor = 0
	g.dialog_advance()
	g.dialog_advance()
	g.dialog_advance()
	if not g.quest_offer_open:
		ok = false
		lines.append("FAIL offer after dialog")
	g.confirm_quest_offer()
	if _Quest.quest_status("q_demo_welcome") != _Quest.STATUS_ACTIVE:
		ok = false
		lines.append("FAIL start after confirm")
	if not _Quest.is_objective_done("q_demo_welcome", "q_demo_welcome_obj1"):
		ok = false
		lines.append("FAIL obj1 on accept")
	else:
		lines.append("dialog→offer→confirm ok")

	## Second interact while active not ready: no turn-in
	g.notify_interact("demo_cat")
	if g.active_dialog_id == "dlg_demo_cat_turnin":
		ok = false
		lines.append("FAIL turn-in before ready")

	g.add_item("potion", 1)
	if not _Quest.is_objective_done("q_demo_welcome", "q_demo_welcome_obj2"):
		ok = false
		lines.append("FAIL obj2")
	if _Quest.quest_status("q_demo_welcome") != _Quest.STATUS_ACTIVE:
		ok = false
		lines.append("FAIL should stay active")

	g.notify_interact("demo_cat")
	if g.active_dialog_id != "dlg_demo_cat_turnin":
		ok = false
		lines.append("FAIL turn-in dialog")
	g.close_dialog()
	if _Quest.quest_status("q_demo_welcome") != _Quest.STATUS_COMPLETED:
		ok = false
		lines.append("FAIL complete after turn-in")
	else:
		lines.append("turn-in complete ok")

	var snap: Dictionary = _Save.capture(null)
	g.fired_events.clear()
	g.story_flags.clear()
	_Story.apply_snap(snap)
	_Quest.apply_snap(snap)
	if not g.has_fired_event("ev_demo_accepted") or not g.has_fired_event("ev_demo_potion_obj"):
		ok = false
		lines.append("FAIL restore fired_events")
	g.notify_interact("demo_cat")
	if g.quest_offer_open or g.active_dialog_id == "dlg_demo_cat_01":
		ok = false
		lines.append("FAIL re-intro after completed restore")
	else:
		lines.append("once-safe ok")

	g.reset_new_game()
	g.suppress_story_triggers = true
	g.notify_interact("demo_cat")
	g.suppress_story_triggers = false
	if g.dialog_open or g.quest_offer_open:
		ok = false
		lines.append("FAIL suppress")

	g.notify_battle_won("shilaimu")
	g.notify_battle_lost("minotaur")
	lines.append("battle hooks ok")

	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	for line in lines:
		print(line)
	quit(0 if ok else 1)

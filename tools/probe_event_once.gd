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
	g.set_flag("opening_king_scene", 1)
	g.notify_interact("town_lion")
	if g.quest_offer_open or g.active_dialog_id != "king_castle_01":
		ok = false
		lines.append("FAIL expect castle dialog first")
	for _i in 15:
		g.dialog_advance()
	if not g.quest_offer_open:
		ok = false
		lines.append("FAIL offer after dialog")
	g.confirm_quest_offer()
	if _Quest.quest_status("q_sudden_mission") != _Quest.STATUS_ACTIVE:
		ok = false
		lines.append("FAIL start after confirm")
	else:
		lines.append("dialog→offer→confirm ok")

	var gold_before: int = int(g.gold)
	g.begin_story_dialog("king_church_01")
	for _church_i in 3:
		g.dialog_advance()
	if not g.quest_claim_open or int(g.gold) != gold_before:
		ok = false
		lines.append("FAIL claim before reward")
	g.claim_quest_reward()
	if _Quest.quest_status("q_sudden_mission") != _Quest.STATUS_COMPLETED:
		ok = false
		lines.append("FAIL bishop complete")
	elif int(g.gold) != gold_before + 100:
		ok = false
		lines.append("FAIL reward gold")
	elif g.active_dialog_id != "king_bishop_01":
		ok = false
		lines.append("FAIL follow dialog")
	else:
		lines.append("bishop complete ok")
	g.close_dialog()

	var snap: Dictionary = _Save.capture(null)
	g.fired_events.clear()
	g.story_flags.clear()
	_Story.apply_snap(snap)
	_Quest.apply_snap(snap)
	if not g.has_fired_event("ev_king_baicai"):
		ok = false
		lines.append("FAIL restore fired_events")
	g.notify_interact("town_lion")
	if g.quest_offer_open or g.active_dialog_id == "king_castle_01":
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

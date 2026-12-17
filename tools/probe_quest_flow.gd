extends SceneTree
## End-to-end: intro dialog → offer confirm → potions → turn-in → rewards; abandon re-offer.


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
	var _Town = load("res://scripts/maps/town_data.gd")
	var ok := true
	var lines: PackedStringArray = []

	g.reset_new_game()
	g.leave_title()

	var talk = _talk_for(_Town.build(), "demo_cat")
	if typeof(talk) != TYPE_DICTIONARY or str(talk.get("npc_id", "")) != "demo_cat":
		ok = false
		lines.append("FAIL town cat hook")
	else:
		lines.append("cat hook ok")

	## 1) Interact → intro dialog first (no offer yet)
	g.notify_interact("demo_cat")
	if g.quest_offer_open:
		ok = false
		lines.append("FAIL offer before dialog finished")
	if g.active_dialog_id != "dlg_demo_cat_01":
		ok = false
		lines.append("FAIL intro dialog start id=%s" % g.active_dialog_id)
	if _Quest.quest_status("q_demo_welcome") == _Quest.STATUS_ACTIVE:
		ok = false
		lines.append("FAIL quest active before confirm")

	## 1b) Casual choice "只是随便走走" ends without offer
	g.dialog_advance() ## show choices
	g.dialog_choice_cursor = 1
	g.dialog_advance() ## → 02b
	g.dialog_advance() ## finish 02b (no next)
	if g.dialog_open:
		ok = false
		lines.append("FAIL casual dialog still open")
	if g.quest_offer_open:
		ok = false
		lines.append("FAIL casual choice should not offer quest")
	else:
		lines.append("casual choice no-offer ok")

	## 2) Quest path: 打听消息 → 03 → offer
	g.notify_interact("demo_cat")
	g.dialog_advance() ## show choices
	g.dialog_choice_cursor = 0
	g.dialog_advance() ## → 02a
	g.dialog_advance() ## → 03
	g.dialog_advance() ## finish 03 → dialog_end → offer
	if g.dialog_open:
		ok = false
		lines.append("FAIL dialog still open")
	if not g.quest_offer_open:
		ok = false
		lines.append("FAIL offer after quest-path dialog end")
	else:
		lines.append("quest-path dialog then offer ok")

	## 3) Confirm accept → active + obj1 done
	g.confirm_quest_offer()
	if _Quest.quest_status("q_demo_welcome") != _Quest.STATUS_ACTIVE:
		ok = false
		lines.append("FAIL quest start after confirm")
	if not _Quest.is_objective_done("q_demo_welcome", "q_demo_welcome_obj1"):
		ok = false
		lines.append("FAIL obj1 after accept")
	if g.get_flag("met_demo_npc") != 1:
		ok = false
		lines.append("FAIL met flag after accept")
	else:
		lines.append("confirm+obj1 ok")

	## 4) Tracker → guide2
	if not g.tracked_quests.has("q_demo_welcome"):
		g.track_quest("q_demo_welcome")
	var open_obj: Dictionary = _Quest.first_open_objective("q_demo_welcome")
	if str(open_obj.get("guide_key", "")) != "q_demo_welcome.guide2":
		ok = false
		lines.append("FAIL open guide=%s" % str(open_obj.get("guide_key", "")))
	else:
		lines.append("tracker → guide2")

	## 5) Potions → obj2 only
	g.add_item("potion", 1)
	if not _Quest.is_objective_done("q_demo_welcome", "q_demo_welcome_obj2"):
		ok = false
		lines.append("FAIL obj2")
	if _Quest.quest_status("q_demo_welcome") == _Quest.STATUS_COMPLETED:
		ok = false
		lines.append("FAIL completed too early")
	if str(_Quest.first_open_objective("q_demo_welcome").get("guide_key", "")) != "q_demo_welcome.guide3":
		ok = false
		lines.append("FAIL expect guide3")
	else:
		lines.append("obj2 done, need turn-in")

	## 6) Turn-in
	var gold_before: int = int(g.gold)
	g.notify_interact("demo_cat")
	if g.active_dialog_id != "dlg_demo_cat_turnin":
		ok = false
		lines.append("FAIL turn-in dialog")
	g.dialog_advance()
	if _Quest.quest_status("q_demo_welcome") != _Quest.STATUS_COMPLETED:
		ok = false
		lines.append("FAIL not completed after turn-in")
	if int(g.gold) < gold_before + 50:
		ok = false
		lines.append("FAIL reward gold")
	else:
		lines.append("turn-in+rewards ok")

	## 7) No re-offer after complete
	g.notify_interact("demo_cat")
	if g.quest_offer_open or g.active_dialog_id == "dlg_demo_cat_01":
		ok = false
		lines.append("FAIL re-offer after complete")
	else:
		lines.append("no re-offer ok")

	## 8) Abandon → dialog → offer again
	g.reset_new_game()
	g.leave_title()
	g.notify_interact("demo_cat")
	g.dialog_advance()
	g.dialog_choice_cursor = 0
	g.dialog_advance()
	g.dialog_advance()
	g.dialog_advance()
	g.confirm_quest_offer()
	g.abandon_quest("q_demo_welcome")
	g.notify_interact("demo_cat")
	if g.active_dialog_id != "dlg_demo_cat_01":
		ok = false
		lines.append("FAIL re-intro after abandon")
	g.dialog_advance()
	g.dialog_choice_cursor = 0
	g.dialog_advance()
	g.dialog_advance()
	g.dialog_advance()
	if not g.quest_offer_open:
		ok = false
		lines.append("FAIL re-offer after abandon dialog")
	else:
		g.confirm_quest_offer()
		if _Quest.quest_status("q_demo_welcome") != _Quest.STATUS_ACTIVE:
			ok = false
			lines.append("FAIL re-accept")
		else:
			lines.append("abandon→re-dialog→offer ok")

	## 9) Idle line on the live town cat, then a shop buy.
	g.reset_new_game()
	var cat = _talk_for(_Town.build(), "demo_cat")
	if typeof(cat) == TYPE_DICTIONARY and str(cat.get("line", "")) != "":
		g.show_dialog(str(cat.get("line")))
		g.close_dialog()
		lines.append("cat idle line ok")
	else:
		ok = false
		lines.append("FAIL cat idle line")
	lines.append("buy ok: %s" % g.buy_item("potion"))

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

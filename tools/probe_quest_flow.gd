extends SceneTree
## End-to-end: king castle dialog → offer → accept → bishop completes the main quest.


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
	g.notify_interact("town_lion")
	if g.dialog_open or g.quest_offer_open:
		ok = false
		lines.append("FAIL lion talks before the gate scene")
	else:
		lines.append("lion quiet before the scene")

	g.set_flag("opening_king_scene", 1)
	g.notify_interact("town_lion")
	if g.active_dialog_id != "king_castle_01" or g.quest_offer_open:
		ok = false
		lines.append("FAIL castle dialog id=%s" % g.active_dialog_id)
	for _i in 14:
		g.dialog_advance()
	if g.active_dialog_id != "king_castle_15":
		ok = false
		lines.append("FAIL castle end id=%s" % g.active_dialog_id)
	g.dialog_advance()
	if g.dialog_open or not g.quest_offer_open:
		ok = false
		lines.append("FAIL offer after castle dialog")
	else:
		lines.append("castle dialog then offer ok")

	g.cancel_quest_offer()
	g.notify_interact("town_lion")
	if g.active_dialog_id != "king_castle_01":
		ok = false
		lines.append("FAIL re-dialog after decline")
	for _j in 15:
		g.dialog_advance()
	if not g.quest_offer_open:
		ok = false
		lines.append("FAIL re-offer after decline")
	g.confirm_quest_offer()
	if _Quest.quest_status("q_sudden_mission") != _Quest.STATUS_ACTIVE:
		ok = false
		lines.append("FAIL quest not active")
	if str(_Quest.first_open_objective("q_sudden_mission").get("guide_key", "")) != "q_sudden_mission.guide1":
		ok = false
		lines.append("FAIL guide")
	else:
		lines.append("accepted, guide ok")

	if g.abandon_quest("q_sudden_mission"):
		ok = false
		lines.append("FAIL main quest should not be abandonable")

	if g.church_story_dialog() != "king_church_01":
		ok = false
		lines.append("FAIL church dialog hook")
	var gold_before: int = int(g.gold)
	g.begin_story_dialog("king_church_01")
	for _i in 3:
		g.dialog_advance()
	if not g.quest_claim_open or _Quest.quest_status("q_sudden_mission") != _Quest.STATUS_CLAIMABLE:
		ok = false
		lines.append("FAIL claim popup status=%s open=%s" % [_Quest.quest_status("q_sudden_mission"), str(g.quest_claim_open)])
	if int(g.gold) != gold_before:
		ok = false
		lines.append("FAIL gold granted before claim")
	g.claim_quest_reward()
	if _Quest.quest_status("q_sudden_mission") != _Quest.STATUS_COMPLETED:
		ok = false
		lines.append("FAIL bishop did not complete the quest")
	if int(g.gold) != gold_before + 100:
		ok = false
		lines.append("FAIL reward gold %d" % int(g.gold))
	elif g.active_dialog_id != "king_bishop_01":
		ok = false
		lines.append("FAIL follow dialog %s" % g.active_dialog_id)
	else:
		lines.append("bishop complete +100 gold")
	for _j in 10:
		g.dialog_advance()
	if not g.quest_offer_open:
		ok = false
		lines.append("FAIL border offer")
	g.confirm_quest_offer()
	if _Quest.quest_status("q_border_survey") != _Quest.STATUS_ACTIVE:
		ok = false
		lines.append("FAIL border quest")
	if g.abandon_quest("q_border_survey"):
		ok = false
		lines.append("FAIL border should not abandon")
	if not g.item_gain_open or g.item_count("shenmidesuigu") != 1:
		ok = false
		lines.append("FAIL bone item open=%s count=%d" % [str(g.item_gain_open), g.item_count("shenmidesuigu")])
	else:
		lines.append("border quest and bone ok")
	g.close_item_gain()

	g.notify_interact("town_lion")
	if g.dialog_open or g.quest_offer_open:
		ok = false
		lines.append("FAIL lion offered again after complete")
	else:
		lines.append("no re-offer ok")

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
		var row = talks[cell]
		if typeof(row) == TYPE_DICTIONARY and str(row.get("npc_id", "")) == npc_id:
			return row
	return null

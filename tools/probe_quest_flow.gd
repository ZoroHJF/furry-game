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
	if not g.town_east_locked():
		ok = false
		lines.append("FAIL east gate should stay shut")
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

	if g.church_story_dialog() != "":
		ok = false
		lines.append("FAIL church talks before the memory")
	g.add_item("canpodejiyi", 1)
	if not _Quest.is_objective_done("q_border_survey", "q_border_survey_item"):
		ok = false
		lines.append("FAIL memory objective")
	if g.church_story_dialog() != "border_return_01":
		ok = false
		lines.append("FAIL return dialog %s" % g.church_story_dialog())
	var pot_before: int = g.item_count("potion")
	var choc_before: int = g.item_count("qiaokeli")
	g.begin_story_dialog("border_return_01")
	g.dialog_advance()
	if g.dialog_speaker != "party" or g.dialog_expr != 3:
		ok = false
		lines.append("FAIL return face who=%s expr=%s" % [g.dialog_speaker, str(g.dialog_expr)])
	for _r in 4:
		g.dialog_advance()
	if not g.quest_claim_open or _Quest.quest_status("q_border_survey") != _Quest.STATUS_CLAIMABLE:
		ok = false
		lines.append("FAIL border claim status=%s open=%s" % [_Quest.quest_status("q_border_survey"), str(g.quest_claim_open)])
	if g.item_count("potion") != pot_before:
		ok = false
		lines.append("FAIL potion before claim")
	g.claim_quest_reward()
	if _Quest.quest_status("q_border_survey") != _Quest.STATUS_COMPLETED:
		ok = false
		lines.append("FAIL border not completed")
	if g.item_count("potion") != pot_before + 2 or g.item_count("qiaokeli") != choc_before + 1:
		ok = false
		lines.append("FAIL border reward pot=%d choc=%d" % [g.item_count("potion"), g.item_count("qiaokeli")])
	if g.item_count("canpodejiyi") != 1:
		ok = false
		lines.append("FAIL memory was taken")
	if g.active_dialog_id != "border_seer_01":
		ok = false
		lines.append("FAIL seer dialog %s" % g.active_dialog_id)
	else:
		lines.append("border claim then seer ok")
	for _s in 16:
		g.dialog_advance()
	if not g.quest_offer_open:
		ok = false
		lines.append("FAIL depart offer")
	g.confirm_quest_offer()
	if _Quest.quest_status("q_depart_prep") != _Quest.STATUS_ACTIVE:
		ok = false
		lines.append("FAIL depart quest")
	if str(_Quest.first_open_objective("q_depart_prep").get("params", "")) != "npc:town_lion":
		ok = false
		lines.append("FAIL depart target")
	if g.abandon_quest("q_depart_prep"):
		ok = false
		lines.append("FAIL depart should not abandon")
	else:
		lines.append("depart quest ok")

	var _Data = load("res://scripts/data/game_data.gd")
	g.notify_interact("town_lion")
	if g.active_dialog_id != "depart_king_01" or g.dialog_speaker != "town_lion":
		ok = false
		lines.append("FAIL depart open %s" % g.active_dialog_id)
	g.dialog_advance()
	if g.active_dialog_id != "depart_king_02" or g.dialog_expr != 9:
		ok = false
		lines.append("FAIL depart complaint expr=%d id=%s" % [g.dialog_expr, g.active_dialog_id])
	var gold_depart := int(g.gold)
	g.dialog_advance()
	if not g.quest_claim_open or _Quest.quest_status("q_depart_prep") != _Quest.STATUS_CLAIMABLE:
		ok = false
		lines.append("FAIL depart claim popup")
	g.claim_quest_reward()
	if int(g.gold) != gold_depart + 100:
		ok = false
		lines.append("FAIL depart gold %d" % int(g.gold))
	if g.active_dialog_id != "depart_king_03":
		ok = false
		lines.append("FAIL depart resume %s" % g.active_dialog_id)
	else:
		lines.append("depart claim then king ok")
	var steps := 0
	while g.dialog_open and g.active_dialog_id != "depart_king_19" and steps < 24:
		g.dialog_advance()
		steps += 1
	if g.active_dialog_id != "depart_king_19" or g.dialog_expr != 7:
		ok = false
		lines.append("FAIL depart end id=%s expr=%d" % [g.active_dialog_id, g.dialog_expr])
	g.dialog_advance()
	if not g.quest_offer_open:
		ok = false
		lines.append("FAIL journey offer")
	g.cancel_quest_offer()
	g.notify_interact("town_lion")
	if g.dialog_open or not g.quest_offer_open:
		ok = false
		lines.append("FAIL journey reoffer dialog=%s" % g.active_dialog_id)
	g.confirm_quest_offer()
	if _Quest.quest_status("q_journey_1") != _Quest.STATUS_ACTIVE:
		ok = false
		lines.append("FAIL journey quest")
	if g.abandon_quest("q_journey_1"):
		ok = false
		lines.append("FAIL journey should not abandon")
	if _Data.quest_text("q_journey_1.guide1") != "前往南门出口":
		ok = false
		lines.append("FAIL journey guide")
	if g.field_warp_hold("east") != "journey_gate":
		ok = false
		lines.append("FAIL south gate should talk first")
	g.map_id = "castle"
	if g.field_warp_hold("__leave__") != "castle_bye":
		ok = false
		lines.append("FAIL castle bye")
	g.map_id = "town"
	g.begin_story_dialog("journey_bye_01")
	g.dialog_advance()
	if g.get_flag("journey_castle_bye") != 1 or g.map_id != "town":
		ok = false
		lines.append("FAIL bye flag map=%s" % g.map_id)
	g.map_id = "castle"
	if g.field_warp_hold("__leave__") != "":
		ok = false
		lines.append("FAIL castle bye repeated")
	g.map_id = "town"
	g.begin_story_dialog("journey_gate_01")
	if g.dialog_expr != 9 or g.dialog_speaker != "party":
		ok = false
		lines.append("FAIL gate expr")
	g.dialog_advance()
	if g.dialog_expr != 6:
		ok = false
		lines.append("FAIL gate second expr")
	g.dialog_advance()
	var gold_gate := int(g.gold)
	g.dialog_advance()
	if not g.quest_claim_open or _Quest.quest_status("q_journey_1") != _Quest.STATUS_CLAIMABLE:
		ok = false
		lines.append("FAIL journey claim")
	if g.field_warp_hold("east") != "east_lock":
		ok = false
		lines.append("FAIL south lock before claim")
	g.claim_quest_reward()
	if int(g.gold) != gold_gate + 50:
		ok = false
		lines.append("FAIL journey gold")
	if g.active_dialog_id != "journey_gate_04":
		ok = false
		lines.append("FAIL pleasure line %s" % g.active_dialog_id)
	g.dialog_advance()
	if g.dialog_open or not g.town_east_locked():
		ok = false
		lines.append("FAIL south still open")
	if g.east_lock_dialog_id() != "journey_hold_01":
		ok = false
		lines.append("FAIL hold id")
	if _Data.story_dialog_text("journey_hold_01") != "先放松一下吧，下次回来不知道什么时候了":
		ok = false
		lines.append("FAIL hold text")
	else:
		lines.append("journey gate ok")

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

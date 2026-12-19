extends SceneTree
## Headless check: quest/event/dialog export JSON loads into GameData.


const GameData = preload("res://scripts/data/game_data.gd")


func _init() -> void:
	var failed := 0
	failed += _expect(GameData.quest_by_id("q_demo_welcome").is_empty(), "demo quest removed")
	failed += _expect(not GameData.quest_by_id("q_sudden_mission").is_empty(), "quest q_sudden_mission")
	failed += _expect(str(GameData.quest_by_id("q_sudden_mission").get("type", "")) == "main", "quest type main")
	failed += _expect(int(GameData.quest_rewards("q_sudden_mission").get("gold", 0)) == 100, "reward gold 100")
	failed += _expect(int(GameData.quest_rewards("q_sudden_mission").get("exp", 0)) == 20, "reward exp 20")
	failed += _expect(not bool(GameData.quest_by_id("q_sudden_mission").get("abandonable", true)), "main quest not abandonable")
	var objs: Array = GameData.objectives_of_quest("q_sudden_mission")
	failed += _expect(objs.size() == 1, "one objective")
	if objs.size() >= 1:
		failed += _expect(str(objs[0].get("type", "")) == "talk", "obj talk")
		failed += _expect(str(objs[0].get("params", "")) == "npc:town_baicai", "obj bishop")
	failed += _expect(GameData.dialog_by_id("dlg_demo_cat_01").is_empty(), "demo dialog removed")
	failed += _expect(not GameData.dialog_by_id("king_castle_01").is_empty(), "castle dialog")
	failed += _expect(str(GameData.dialog_by_id("king_castle_01").get("next", "")) == "king_castle_02", "castle next")
	failed += _expect(int(GameData.dialog_by_id("king_castle_02").get("expr", -1)) == 1, "castle expr 1")
	failed += _expect(int(GameData.dialog_by_id("king_gate_01").get("expr", -1)) == 4, "gate expr 4")
	failed += _expect(not GameData.event_by_id("ev_king_offer").is_empty(), "offer event")
	failed += _expect(not GameData.event_by_id("ev_king_baicai").is_empty(), "bishop event")
	failed += _expect(str(GameData.event_by_id("ev_king_baicai").get("trigger", "")) == "dialog_end", "bishop trigger")
	failed += _expect(int(GameData.dialog_by_id("king_church_01").get("expr", -1)) == 1, "church expr 1")
	failed += _expect(str(GameData.dialog_by_id("king_church_03").get("next", "x")) == "", "church chain end")
	failed += _expect(int(GameData.dialog_by_id("king_bishop_07").get("expr", -1)) == 7, "bishop expr 7")
	failed += _expect(str(GameData.quest_by_id("q_border_survey").get("type", "")) == "main", "border quest")
	var border_objs: Array = GameData.objectives_of_quest("q_border_survey")
	failed += _expect(border_objs.size() == 2, "border objectives")
	failed += _expect(str(GameData.quest_by_id("q_border_survey").get("reward_items", "")) == "potion:2;qiaokeli:1", "border reward items")
	failed += _expect(GameData.quest_text("q_border_survey.desc").find("残破的记忆") >= 0, "border desc")
	failed += _expect(str(GameData.quest_by_id("q_depart_prep").get("name_key", "")) == "q_depart_prep.name", "depart quest")
	failed += _expect(int(GameData.quest_rewards("q_depart_prep").get("gold", 0)) == 100, "depart gold")
	failed += _expect(str(GameData.dialog_by_id("border_return_02").get("speaker", "")) == "party", "return speaker")
	failed += _expect(int(GameData.dialog_by_id("border_return_02").get("expr", -1)) == 3, "return expr 3")
	failed += _expect(str(GameData.dialog_by_id("border_return_05").get("next", "x")) == "", "return chain end")
	failed += _expect(int(GameData.dialog_by_id("border_seer_07").get("expr", -1)) == 6, "seer expr 6")
	failed += _expect(str(GameData.event_by_id("ev_depart_offer").get("actions", "")) == "offer_quest:q_depart_prep", "depart offer")
	failed += _expect(str(GameData.item_by_id("shenmidesuigu").get("name", "")) == "神秘的碎骨", "bone item")
	failed += _expect(GameData.story_dialog_text("king_church_01") == "主教大人", "church line")
	failed += _expect(GameData.event_by_id("ev_demo_offer_quest").is_empty(), "demo event removed")
	failed += _expect(not GameData.story_flag_def("opening_king_scene").is_empty(), "flag opening_king_scene")
	failed += _expect(GameData.story_flag_def("met_demo_npc").is_empty(), "demo flag removed")
	var qname := GameData.quest_text("q_sudden_mission.name")
	failed += _expect(qname == "突然的使命", "quest name text")
	var dline := GameData.story_dialog_text("king_east_01")
	failed += _expect(dline == "国王好像说找我有事，先去城堡吧", "east line")
	failed += _expect(GameData.npc_name("demo_cat") == "猫村民", "npc demo_cat name")
	failed += _expect(GameData.npc_name("town_baicai") == "白菜大主教", "npc church name")
	failed += _expect(str(GameData.quest_by_id("q_journey_1").get("name_key", "")) == "q_journey_1.name", "journey quest")
	failed += _expect(int(GameData.quest_rewards("q_journey_1").get("gold", 0)) == 50, "journey gold")
	failed += _expect(not bool(GameData.quest_by_id("q_journey_1").get("abandonable", true)), "journey not abandonable")
	failed += _expect(GameData.quest_text("q_journey_1.name") == "踏上旅途1/4", "journey name")
	failed += _expect(int(GameData.dialog_by_id("depart_king_02").get("expr", -1)) == 9, "depart expr 9")
	failed += _expect(int(GameData.dialog_by_id("depart_king_19").get("expr", -1)) == 7, "depart expr 7")
	failed += _expect(str(GameData.dialog_by_id("depart_king_08").get("text_key", "")) == "depart_king_reserve_1", "reserve repeat")
	failed += _expect(str(GameData.event_by_id("ev_journey_offer").get("actions", "")) == "offer_quest:q_journey_1", "journey offer")
	failed += _expect(GameData.story_dialog_text("journey_bye_01") == "。。。", "castle bye")
	failed += _expect(int(GameData.dialog_by_id("journey_hold_01").get("expr", -1)) == 7, "hold expr 7")
	if failed == 0:
		print("probe_quest_data PASS")
		quit(0)
	else:
		print("probe_quest_data FAIL count=%d" % failed)
		quit(1)


func _expect(ok: bool, label: String) -> int:
	if ok:
		print("  OK  ", label)
		return 0
	print("  FAIL ", label)
	return 1

extends SceneTree
## Headless check: quest/event/dialog export JSON loads into GameData.


const GameData = preload("res://scripts/data/game_data.gd")


func _init() -> void:
	var failed := 0
	failed += _expect(not GameData.quest_by_id("q_demo_welcome").is_empty(), "quest q_demo_welcome")
	failed += _expect(str(GameData.quest_by_id("q_demo_welcome").get("type", "")) == "main", "quest type main")
	var objs: Array = GameData.objectives_of_quest("q_demo_welcome")
	failed += _expect(objs.size() == 3, "three objectives")
	if objs.size() >= 3:
		failed += _expect(str(objs[0].get("type", "")) == "talk", "obj1 talk")
		failed += _expect(str(objs[1].get("type", "")) == "collect", "obj2 collect")
		var potion_params := str(objs[1].get("params", ""))
		failed += _expect(potion_params.contains("potion") and potion_params.contains("count:4"), "obj2 four potions")
		failed += _expect(str(objs[2].get("type", "")) == "talk", "obj3 talk")
	failed += _expect(not GameData.dialog_by_id("dlg_demo_cat_01").is_empty(), "dialog start")
	failed += _expect(GameData.choices_of_dialog("dlg_demo_cat_01").size() == 2, "two choices")
	## Offer is ev_demo_offer_confirm on dialog_end, not a node end_event.
	failed += _expect(str(GameData.dialog_by_id("dlg_demo_cat_03").get("end_event", "")) == "", "node 03 end event empty")
	failed += _expect(str(GameData.dialog_by_id("dlg_demo_cat_turnin").get("end_event", "")) == "ev_demo_turnin_done", "turnin end event")
	failed += _expect(not GameData.event_by_id("ev_demo_offer_quest").is_empty(), "offer event")
	failed += _expect(not GameData.event_by_id("ev_demo_offer_confirm").is_empty(), "offer confirm event")
	failed += _expect(GameData.events_for_trigger("item_gained").size() >= 1, "item_gained events")
	failed += _expect(not GameData.story_flag_def("met_demo_npc").is_empty(), "flag met_demo_npc")
	var qname := GameData.quest_text("q_demo_welcome.name")
	failed += _expect(qname != "", "quest name text")
	var dline := GameData.story_dialog_text("dlg_demo_cat_01")
	failed += _expect(dline != "", "story dialog text")
	failed += _expect(GameData.npc_name("demo_cat") == "猫村民", "npc demo_cat name")
	failed += _expect(GameData.npc_name("town_baicai") == "白菜主教", "npc church name")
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

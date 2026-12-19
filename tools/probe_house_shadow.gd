extends SceneTree
## House1 shadow scene: exported lines, limp counter, and the quest gate.


const GameData = preload("res://scripts/data/game_data.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failed := 0
	failed += _load_ok("res://scripts/story/house_shadow.gd")
	failed += _load_ok("res://scripts/story/cutscene_manager.gd")
	failed += _load_ok("res://scripts/story/event_runtime.gd")
	failed += _load_ok("res://scripts/maps/field_world.gd")
	failed += _load_ok("res://scripts/ui/dialog_box.gd")
	var g = root.get_node_or_null("Game")
	if g == null:
		print("probe_house_shadow FAIL Game missing")
		quit(1)
		return
	failed += _expect(GameData.npc_name("shadow") == "影子", "npc shadow")
	failed += _expect(int(GameData.story_flag_def("house_shadow_done").get("default", -1)) == 0, "flag done")
	failed += _expect(int(GameData.story_flag_def("house_sore").get("default", -1)) == 0, "flag sore")
	failed += _expect(int(GameData.story_flag_def("house_limp_said").get("default", -1)) == 0, "flag limp")
	failed += _expect(int(GameData.story_flag_def("house_town_steps").get("default", -1)) == 0, "flag steps")
	var ev: Dictionary = GameData.event_by_id("ev_house_shadow")
	failed += _expect(str(ev.get("trigger", "")) == "enter_map", "event trigger")
	failed += _expect(str(ev.get("trigger_arg", "")) == "map:house1", "event map")
	failed += _expect(str(ev.get("mode", "")) == "always", "event mode")
	failed += _expect(str(ev.get("actions", "")) == "play_cutscene:house_shadow", "event action")
	failed += _expect(str(ev.get("condition", "")) == "quest:q_journey_1=completed;flag:house_shadow_done=0", "event condition")
	failed += _chain("house_meet_01", 15, "house_meet_15")
	failed += _chain("house_dark_01", 8, "house_dark_08")
	failed += _chain("house_after_01", 6, "house_after_06")
	failed += _chain("house_limp_01", 2, "house_limp_02")
	failed += _expect(str(GameData.dialog_by_id("house_meet_01").get("speaker", "")) == "shadow", "meet speaker")
	failed += _expect(int(GameData.dialog_by_id("house_meet_01").get("expr", -1)) == 8, "meet expr")
	failed += _expect(int(GameData.dialog_by_id("house_dark_05").get("expr", -1)) == 7, "dark 05 expr")
	failed += _expect(str(GameData.dialog_by_id("house_dark_04").get("speaker", "")) == "shadow", "dark 04 speaker")
	failed += _expect(GameData.story_dialog_text("house_dark_04") == "你刚才你还怀疑老子来着？", "dark 04 text")
	failed += _expect(GameData.story_dialog_text("house_dark_05") == "我有点大，你忍一下", "dark 05 text")
	failed += _expect(GameData.story_dialog_text("house_limp_01") == "靠！这下惨了惨了，屁股真的裂开了", "limp 01")
	failed += _expect(GameData.story_dialog_text("house_limp_02") == "得赶快找白菜大主教治疗一下，不然小命不保", "limp 02")
	failed += _expect(GameData.story_dialog_text("house_meet_03") == "那是因为，我真的很需要你", "meet 03")
	g.reset_new_game()
	g.begin_story_dialog("house_meet_01")
	failed += _expect(g.dialog_speaker == "shadow" and not g.dialog_face_left, "shadow on the right")
	g.dialog_advance()
	failed += _expect(g.dialog_speaker == "party" and g.dialog_face_left, "party on the left")
	g.close_dialog()
	g.begin_story_dialog("house_limp_01")
	failed += _expect(g.dialog_speaker == "party" and g.dialog_face_left, "limp stays left")
	g.close_dialog()
	g.quest_log["q_journey_1"] = {"status": "claimable", "objs": {}}
	failed += _expect(not g.house_shadow_due(), "claimable does not start")
	g.quest_log["q_journey_1"]["status"] = "completed"
	failed += _expect(g.house_shadow_due(), "completed starts")
	g.party["shadow"] = {"name": "影子"}
	failed += _expect(not g.house_shadow_due(), "party member skips")
	g.party.erase("shadow")
	g.set_flag("house_shadow_done", 1)
	failed += _expect(not g.house_shadow_due(), "done flag skips")
	g.set_flag("house_shadow_done", 0)
	g.map_id = "house1"
	g.set_flag("house_sore", 1)
	g.set_flag("house_limp_said", 0)
	g.set_flag("house_town_steps", 0)
	g.note_house_limp_step()
	failed += _expect(g.get_flag("house_town_steps") == 0 and not g.dialog_open, "indoor step ignored")
	g.map_id = "town"
	for _i in 20:
		g.note_house_limp_step()
	failed += _expect(g.get_flag("house_town_steps") == 20 and not g.dialog_open, "20 steps stay quiet")
	g.note_house_limp_step()
	failed += _expect(g.get_flag("house_town_steps") == 21, "21st step counted")
	failed += _expect(g.get_flag("house_limp_said") == 1, "limp said")
	failed += _expect(g.active_dialog_id == "house_limp_01" and g.dialog_open, "limp dialog")
	g.close_dialog()
	g.note_house_limp_step()
	failed += _expect(g.get_flag("house_town_steps") == 21 and not g.dialog_open, "limp does not repeat")
	g.set_flag("house_sore", 1)
	g.gold = 500
	var rest: String = g.church_rest()
	failed += _expect(rest == "出战伙伴已恢复体力与魔力。", "church rest")
	failed += _expect(g.get_flag("house_sore") == 0, "rest clears sore")
	if failed == 0:
		print("probe_house_shadow PASS")
		quit(0)
	else:
		print("probe_house_shadow FAIL count=%d" % failed)
		quit(1)


func _load_ok(path: String) -> int:
	var res = load(path)
	if res == null:
		return _expect(false, "parse " + path)
	if res is GDScript and not (res as GDScript).can_instantiate():
		return _expect(false, "parse " + path)
	return _expect(true, "parse " + path)


func _chain(start_id: String, count: int, last_id: String) -> int:
	var id := start_id
	var seen := 0
	var bad := 0
	while id != "" and seen < count + 2:
		var node: Dictionary = GameData.dialog_by_id(id)
		if node.is_empty():
			return _expect(false, "missing " + id)
		if GameData.story_dialog_text(id) == "":
			bad += 1
		seen += 1
		id = str(node.get("next", ""))
		if seen == count:
			break
	bad += _expect(seen == count and id == "", "chain %s len %d" % [start_id, count])
	bad += _expect(str(GameData.dialog_by_id(last_id).get("next", "x")) == "", "end " + last_id)
	return bad


func _expect(ok: bool, label: String) -> int:
	if ok:
		print("  OK  ", label)
		return 0
	print("  FAIL ", label)
	return 1

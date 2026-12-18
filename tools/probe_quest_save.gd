extends SceneTree
## Headless: story flags / quest log / fired_events survive capture → clear → apply.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var g = root.get_node_or_null("Game")
	if g == null:
		print("RESULT: FAIL")
		print("Game autoload missing")
		quit(1)
		return

	var _Save = load("res://scripts/ui/save_system.gd")
	var _Story = load("res://scripts/story/story_state.gd")
	var _Quest = load("res://scripts/story/quest_runtime.gd")
	if _Save == null or _Story == null or _Quest == null:
		print("RESULT: FAIL")
		print("failed to load story/save scripts")
		quit(1)
		return

	var ok := true
	var lines: PackedStringArray = []

	g.reset_new_game()
	lines.append("fresh flag opening_king_scene=%d" % g.get_flag("opening_king_scene"))
	if g.get_flag("opening_king_scene") != 0:
		ok = false
		lines.append("FAIL default flag")

	g.set_flag("opening_king_scene", 1)
	if not g.start_quest("q_sudden_mission"):
		ok = false
		lines.append("FAIL start_quest")
	if not g.track_quest("q_sudden_mission"):
		ok = false
		lines.append("FAIL track_quest")
	g.mark_event_fired("ev_king_baicai")

	if _Quest.quest_status("q_sudden_mission") != _Quest.STATUS_ACTIVE:
		ok = false
		lines.append("FAIL status active")
	if _Quest.is_objective_done("q_sudden_mission", "q_sudden_mission_obj1"):
		ok = false
		lines.append("FAIL obj1 should still be open")
	if not g.has_fired_event("ev_king_baicai"):
		ok = false
		lines.append("FAIL fired event set")
	if g.tracked_quests.size() != 1:
		ok = false
		lines.append("FAIL tracked size")

	## Condition parser smoke.
	if not _Story.eval_condition("flag:opening_king_scene=1"):
		ok = false
		lines.append("FAIL cond flag")
	if not _Story.eval_condition("quest:q_sudden_mission=active"):
		ok = false
		lines.append("FAIL cond quest")
	g.inventory["potion"] = 4
	if not _Story.eval_condition("has_item:potion>=4"):
		ok = false
		lines.append("FAIL cond item")

	var snap: Dictionary = _Save.capture(null)
	if typeof(snap.get("story_flags", null)) != TYPE_DICTIONARY:
		ok = false
		lines.append("FAIL capture story_flags")
	if typeof(snap.get("quest_log", null)) != TYPE_DICTIONARY:
		ok = false
		lines.append("FAIL capture quest_log")
	if typeof(snap.get("fired_events", null)) != TYPE_DICTIONARY:
		ok = false
		lines.append("FAIL capture fired_events")
	if typeof(snap.get("tracked_quests", null)) != TYPE_ARRAY:
		ok = false
		lines.append("FAIL capture tracked")

	## Clear runtime then restore story/quest slices (avoid goto_map in headless).
	g.set_flag("opening_king_scene", 0)
	_Quest.clear_all()
	g.fired_events.clear()
	if g.get_flag("opening_king_scene") != 0 or g.has_fired_event("ev_king_baicai"):
		ok = false
		lines.append("FAIL clear before apply")
	if _Quest.quest_status("q_sudden_mission") != _Quest.STATUS_NONE:
		ok = false
		lines.append("FAIL quest cleared")

	_Story.apply_snap(snap)
	_Quest.apply_snap(snap)
	lines.append("restored flag=%d fired=%s status=%s tracked=%d obj1=%s" % [
		g.get_flag("opening_king_scene"),
		str(g.has_fired_event("ev_king_baicai")),
		_Quest.quest_status("q_sudden_mission"),
		g.tracked_quests.size(),
		str(_Quest.is_objective_done("q_sudden_mission", "q_sudden_mission_obj1")),
	])
	if g.get_flag("opening_king_scene") != 1:
		ok = false
		lines.append("FAIL restore flag")
	if not g.has_fired_event("ev_king_baicai"):
		ok = false
		lines.append("FAIL restore fired")
	if _Quest.quest_status("q_sudden_mission") != _Quest.STATUS_ACTIVE:
		ok = false
		lines.append("FAIL restore quest")
	if _Quest.is_objective_done("q_sudden_mission", "q_sudden_mission_obj1"):
		ok = false
		lines.append("FAIL restore obj1 should stay open")
	if g.tracked_quests.size() != 1 or str(g.tracked_quests[0]) != "q_sudden_mission":
		ok = false
		lines.append("FAIL restore tracked")

	## Old snap without story keys must not crash.
	_Story.apply_snap({"gold": 1})
	_Quest.apply_snap({"gold": 1})
	lines.append("legacy empty ok flag_default=%d quests=%d" % [
		g.get_flag("opening_king_scene"),
		g.quest_log.size(),
	])

	## The only objective completes the quest and untracks.
	g.reset_new_game()
	g.start_quest("q_sudden_mission")
	g.track_quest("q_sudden_mission")
	g.complete_quest_obj("q_sudden_mission_obj1")
	if _Quest.quest_status("q_sudden_mission") != _Quest.STATUS_CLAIMABLE:
		ok = false
		lines.append("FAIL quest should wait for the claim popup")
	if not g.quest_claim_open:
		ok = false
		lines.append("FAIL claim popup")
	var gold_before_claim: int = int(g.gold)
	g.claim_quest_reward()
	if int(g.gold) != gold_before_claim + 100:
		ok = false
		lines.append("FAIL claim gold")
	if _Quest.quest_status("q_sudden_mission") != _Quest.STATUS_COMPLETED:
		ok = false
		lines.append("FAIL auto complete quest")
	if g.tracked_quests.size() != 0:
		ok = false
		lines.append("FAIL auto untrack")
	if g.track_quest("q_sudden_mission"):
		ok = false
		lines.append("FAIL track completed")

	## Main quest cannot be abandoned.
	g.reset_new_game()
	g.start_quest("q_sudden_mission")
	g.track_quest("q_sudden_mission")
	if g.abandon_quest("q_sudden_mission"):
		ok = false
		lines.append("FAIL main quest should not abandon")
	if _Quest.quest_status("q_sudden_mission") != _Quest.STATUS_ACTIVE:
		ok = false
		lines.append("FAIL abandon should leave active")
	if g.tracked_quests.size() != 1:
		ok = false
		lines.append("FAIL abandon should keep tracking")

	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	for line in lines:
		print(line)
	quit(0 if ok else 1)

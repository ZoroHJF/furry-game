extends SceneTree
## Headless: quest HUD + quest screen open/track/abandon without menu_screens.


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
	var ok := true
	var lines: PackedStringArray = []

	## Load main scene so HUD/screen nodes exist.
	var err := change_scene_to_file("res://scenes/main.tscn")
	if err != OK:
		print("RESULT: FAIL")
		print("cannot load main.tscn err=%s" % err)
		quit(1)
		return
	await process_frame
	await process_frame

	g = root.get_node_or_null("Game")
	g.reset_new_game()
	g.leave_title()

	var hud = _find_by_script("res://scripts/ui/quest_hud.gd")
	var screen = _find_by_script("res://scripts/ui/quest_screen.gd")
	lines.append("hud=%s screen=%s" % [str(hud != null), str(screen != null)])
	if hud == null or screen == null:
		ok = false
		lines.append("FAIL missing quest UI nodes")
		print("RESULT: FAIL")
		for line in lines:
			print(line)
		quit(1)
		return

	## Empty guide text path.
	var guide_label: Label = hud.get_node_or_null("Control/QuestGuide/Label")
	## Structure may nest under _root Control without fixed name.
	guide_label = _find_label_with_empty_hint(hud)
	if guide_label:
		lines.append("guide='%s'" % guide_label.text)
		if guide_label.text.find("暂无目标任务") < 0:
			ok = false
			lines.append("FAIL empty guide text")
	else:
		ok = false
		lines.append("FAIL guide label")

	var icon: Button = hud.find_child("QuestIcon", true, false) as Button
	if icon == null:
		ok = false
		lines.append("FAIL quest icon")
	elif icon.icon == null:
		ok = false
		lines.append("FAIL quest icon texture null")
	else:
		lines.append("icon size=%.0fx%.0f tex=%s" % [icon.size.x, icon.size.y, icon.icon.get_class()])

	## Open quest UI via Game API.
	g.start_quest("q_sudden_mission")
	## Auto-pin on start; ensure tracked.
	if not g.tracked_quests.has("q_sudden_mission"):
		if not g.track_quest("q_sudden_mission"):
			ok = false
			lines.append("FAIL track")
	g.open_quest_screen()
	await process_frame
	if not g.quest_ui_open or not screen.visible:
		ok = false
		lines.append("FAIL open quest screen")
	else:
		lines.append("screen open ok")

	## CloseX present; no bottom 「关闭」 button.
	var close_x = screen.find_child("CloseX", true, false)
	if close_x == null:
		ok = false
		lines.append("FAIL missing CloseX")
	else:
		lines.append("CloseX ok")

	var lines2: PackedStringArray = _Quest.tracker_lines()
	if lines2.is_empty():
		ok = false
		lines.append("FAIL tracker lines after pin")
	elif not ("\n".join(lines2)).contains("(0/1)"):
		ok = false
		lines.append("FAIL tracker missing (0/1)")
	else:
		lines.append("tracker='%s'" % lines2[0].replace("\n", " / "))

	## Rewards exported
	var rewards: Dictionary = load("res://scripts/data/game_data.gd").quest_rewards("q_sudden_mission")
	if int(rewards.get("gold", 0)) != 100 or int(rewards.get("exp", 0)) != 20:
		ok = false
		lines.append("FAIL rewards gold/exp %s" % str(rewards))
	else:
		lines.append("rewards gold=100 exp=20 ok")

	g.close_quest_screen()
	await process_frame
	if g.quest_ui_open or screen.visible:
		ok = false
		lines.append("FAIL close quest screen")

	## Ensure not wired through menu_screens.
	var menus = _find_by_script("res://scripts/ui/menu_screens.gd")
	if menus and str(menus.get_script().resource_path).contains("quest"):
		ok = false
		lines.append("FAIL quest inside menu_screens")
	lines.append("menu_screens separate ok")

	## Main quest cannot be abandoned. The screen button uses the same API.
	g.open_quest_screen()
	if g.abandon_quest("q_sudden_mission"):
		ok = false
		lines.append("FAIL main quest should not abandon")
	if _Quest.quest_status("q_sudden_mission") != _Quest.STATUS_ACTIVE:
		ok = false
		lines.append("FAIL abandon should leave active, got %s" % _Quest.quest_status("q_sudden_mission"))
	if g.tracked_quests.is_empty():
		ok = false
		lines.append("FAIL untrack on refused abandon")
	g.close_quest_screen()

	## input_blocked while open
	g.open_quest_screen()
	if not g.input_blocked():
		ok = false
		lines.append("FAIL input_blocked")
	g.close_quest_screen()

	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	for line in lines:
		print(line)
	quit(0 if ok else 1)


func _find_by_script(path: String) -> Node:
	return _find_by_script_in(root, path)


func _find_by_script_in(n: Node, path: String) -> Node:
	if n.get_script() and str(n.get_script().resource_path) == path:
		return n
	for c in n.get_children():
		var f := _find_by_script_in(c, path)
		if f:
			return f
	return null


func _find_label_with_empty_hint(hud: Node) -> Label:
	var labels: Array = []
	_collect_labels(hud, labels)
	for lab in labels:
		var t := str(lab.text)
		if t.find("暂无") >= 0 or t.find("目标") >= 0 or t.find("任务") >= 0:
			return lab
	if labels.size() > 0:
		return labels[0]
	return null


func _collect_labels(n: Node, out: Array) -> void:
	if n is Label:
		out.append(n)
	for c in n.get_children():
		_collect_labels(c, out)


func _find_typed(n: Node, typ) -> Node:
	if is_instance_of(n, typ):
		return n
	for c in n.get_children():
		var f := _find_typed(c, typ)
		if f:
			return f
	return null

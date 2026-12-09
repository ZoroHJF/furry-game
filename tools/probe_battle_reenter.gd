extends SceneTree
## Repro: flee disables commands; second battle must re-enable and reset nav.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var g = root.get_node_or_null("Game")
	if g == null:
		print("RESULT: FAIL")
		print("Game autoload missing")
		quit(1)
		return
	## Load main so Battle overlay exists.
	var err := change_scene_to_file("res://scenes/main.tscn")
	if err != OK:
		print("RESULT: FAIL")
		print("change_scene err=%s" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await process_frame
	var battle := root.get_node_or_null("Battle")
	if battle == null:
		## Main may be under current scene.
		battle = root.get_children().back().get_node_or_null("Battle") if root.get_child_count() > 0 else null
	if battle == null:
		var scene := root.get_child(0) if root.get_child_count() > 0 else null
		if scene:
			battle = scene.get_node_or_null("Battle")
	if battle == null:
		print("RESULT: FAIL")
		print("Battle node missing")
		quit(1)
		return

	var ok := true
	var lines: PackedStringArray = []

	## Simulate first battle start.
	g.title_open = false
	g.start_battle(false)
	## Wait enter transition + setup.
	for _i in 90:
		await process_frame
		if battle.visible and not bool(battle.get("_busy")):
			break
	lines.append("enter1 visible=%s busy=%s" % [battle.visible, battle.get("_busy")])
	var atk1: Button = battle.get("_btn_attack")
	if atk1 == null or atk1.disabled:
		ok = false
		lines.append("FAIL commands disabled on first enter")
	else:
		lines.append("enter1 attack.disabled=%s" % atk1.disabled)

	## Simulate flee's disable-without-reenable bug path, then close.
	battle.call("_set_commands_enabled", false)
	battle.set("_busy", false)
	battle.call("_close_battle")
	for _j in 90:
		await process_frame
		if not battle.visible and not g.in_battle:
			break
	lines.append("after close in_battle=%s visible=%s disabled=%s" % [g.in_battle, battle.visible, atk1.disabled])

	## Second enter must re-enable.
	g.start_battle(false)
	for _k in 90:
		await process_frame
		if battle.visible and g.in_battle and not bool(battle.get("_busy")):
			break
	var atk2: Button = battle.get("_btn_attack")
	lines.append("enter2 visible=%s disabled=%s nav=%s" % [battle.visible, atk2.disabled if atk2 else "null", battle.get("_nav").size() if battle.get("_nav") else -1])
	if atk2 == null or atk2.disabled:
		ok = false
		lines.append("FAIL commands still disabled on re-enter")
	var nav = battle.get("_nav")
	if nav == null or int(nav.size()) != 4:
		ok = false
		lines.append("FAIL nav size")
	if int(nav.cursor) != 0:
		ok = false
		lines.append("FAIL cursor not reset (cursor=%s)" % nav.cursor)

	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	for line in lines:
		print(line)
	quit(0 if ok else 1)

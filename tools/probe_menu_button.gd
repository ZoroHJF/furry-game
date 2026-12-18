extends SceneTree
## Menu icon sits above the quest icon, same size, and opens the field menu.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var g = root.get_node_or_null("Game")
	if g == null:
		print("RESULT: FAIL")
		print("Game autoload missing")
		quit(1)
		return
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
	await process_frame
	await process_frame

	var ok := true
	var notes: PackedStringArray = []
	var hud = _find_by_script("res://scripts/ui/quest_hud.gd")
	if hud == null:
		ok = false
		notes.append("FAIL QuestHud missing")
	var menu_btn: Button = null
	var quest_btn: Button = null
	if hud != null:
		menu_btn = hud.find_child("MenuIcon", true, false) as Button
		quest_btn = hud.find_child("QuestIcon", true, false) as Button
	if menu_btn == null or quest_btn == null:
		ok = false
		notes.append("FAIL MenuIcon or QuestIcon missing")
	else:
		if menu_btn.size != quest_btn.size or menu_btn.size != Vector2(56, 56):
			ok = false
			notes.append("FAIL size menu=%s quest=%s" % [menu_btn.size, quest_btn.size])
		else:
			notes.append("size 56x56 matches quest button")
		if not is_equal_approx(menu_btn.position.x, quest_btn.position.x):
			ok = false
			notes.append("FAIL x mismatch menu=%s quest=%s" % [menu_btn.position, quest_btn.position])
		if menu_btn.position.y >= quest_btn.position.y:
			ok = false
			notes.append("FAIL menu is not above quest %s vs %s" % [menu_btn.position, quest_btn.position])
		else:
			notes.append("menu above quest y=%s quest_y=%s" % [menu_btn.position.y, quest_btn.position.y])
		if menu_btn.icon == null:
			ok = false
			notes.append("FAIL MenuIcon.icon null")
		else:
			notes.append("MenuIcon.icon %dx%d" % [menu_btn.icon.get_width(), menu_btn.icon.get_height()])
		if not menu_btn.visible:
			ok = false
			notes.append("FAIL MenuIcon hidden on the field")
	if ok and menu_btn != null:
		menu_btn.pressed.emit()
		await process_frame
		if not g.menu_open:
			ok = false
			notes.append("FAIL click did not open menu")
		else:
			notes.append("click opens field menu")
		var fm = _find_by_script("res://scripts/ui/field_menu.gd")
		if fm == null or not fm.visible:
			ok = false
			notes.append("FAIL field menu not visible")
		else:
			notes.append("field menu visible")

	print("----")
	for n in notes:
		print(n)
	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)


func _find_by_script(path: String) -> Node:
	var want = load(path)
	if current_scene:
		var f = _find_recursive(current_scene, want)
		if f:
			return f
	for n in root.get_children():
		var f2 = _find_recursive(n, want)
		if f2:
			return f2
	return null


func _find_recursive(n: Node, script_res) -> Node:
	if n.get_script() == script_res:
		return n
	for c in n.get_children():
		var f = _find_recursive(c, script_res)
		if f:
			return f
	return null

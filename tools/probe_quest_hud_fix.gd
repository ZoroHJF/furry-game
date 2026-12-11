extends SceneTree
## Verify book icon texture loads and guide shows potion progress (3/4).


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
	var notes: PackedStringArray = []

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

	## --- Icon asset ---
	var art = load("res://scripts/presentation/art_catalog.gd")
	var book_path: String = art.ui_path("quest-book")
	var abs_path := ProjectSettings.globalize_path(book_path)
	var img := Image.load_from_file(abs_path)
	if img == null or img.is_empty():
		ok = false
		notes.append("FAIL book png unreadable: %s" % abs_path)
	else:
		notes.append("book png %dx%d ok" % [img.get_width(), img.get_height()])

	## --- HUD node + Button.icon ---
	var hud = _find_by_script("res://scripts/ui/quest_hud.gd")
	if hud == null:
		ok = false
		notes.append("FAIL QuestHud missing")
	else:
		var icon_btn: Button = hud.find_child("QuestIcon", true, false) as Button
		if icon_btn == null:
			ok = false
			notes.append("FAIL QuestIcon button missing")
		elif icon_btn.icon == null:
			ok = false
			notes.append("FAIL QuestIcon.icon null (text=%s)" % icon_btn.text)
		else:
			notes.append("QuestIcon.icon set (%s)" % icon_btn.icon.get_class())
		if icon_btn != null:
			for c in icon_btn.get_children():
				if c is TextureRect:
					ok = false
					notes.append("FAIL unexpected TextureRect under QuestIcon")

	## --- Progress (3/4) right after accept ---
	var potions: int = g.item_count("potion")
	notes.append("start potions=%d" % potions)
	if potions < 3:
		ok = false
		notes.append("FAIL expected start with >=3 potions")

	if not _Quest.start_quest("q_demo_welcome"):
		ok = false
		notes.append("FAIL start_quest")
	if not g.tracked_quests.has("q_demo_welcome"):
		ok = false
		notes.append("FAIL auto-pin on start")
	else:
		notes.append("auto-pin ok")

	var track: PackedStringArray = _Quest.tracker_lines()
	var joined := "\n".join(track)
	notes.append("tracker:\n%s" % joined)
	if not joined.contains("(3/4)"):
		ok = false
		notes.append("FAIL tracker missing (3/4) after accept with 3 potions")
	else:
		notes.append("progress (3/4) ok")

	## Guide label refresh
	if hud != null:
		g.quest_changed.emit()
		await process_frame
		await process_frame
		var guide := hud.find_child("QuestGuide", true, false)
		var guide_lab: Label = null
		if guide != null and guide.get_child_count() > 0:
			guide_lab = guide.get_child(0) as Label
		if guide_lab == null:
			ok = false
			notes.append("FAIL QuestGuide label missing")
		elif not guide_lab.text.contains("(3/4)"):
			ok = false
			notes.append("FAIL guide label text missing (3/4): %s" % guide_lab.text)
		else:
			notes.append("guide label shows (3/4)")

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

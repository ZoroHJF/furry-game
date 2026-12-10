extends SceneTree
## Verify menu panels use top-right × and no leftover 关闭/返回 dismiss buttons.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var ok := true
	var lines: PackedStringArray = []
	var g = root.get_node_or_null("Game")
	if g == null:
		print("RESULT: FAIL")
		print("Game autoload missing")
		quit(1)
		return

	var ms_script = load("res://scripts/ui/menu_screens.gd")
	var ms = ms_script.new()
	root.add_child(ms)
	await process_frame

	var kinds := ["bag", "party", "gear", "skills", "shop", "equip_shop", "church"]
	for kind in kinds:
		g.menu_open = true
		ms._on_open(kind)
		await process_frame
		var host: Control = ms._host
		if host == null:
			ok = false
			lines.append("FAIL %s no host" % kind)
			continue
		var xbtn: Node = host.find_child("CloseX", true, false)
		if xbtn == null or not (xbtn is Button):
			ok = false
			lines.append("FAIL %s missing CloseX" % kind)
		else:
			var b: Button = xbtn as Button
			if b.text != "×":
				ok = false
				lines.append("FAIL %s CloseX text=%s" % [kind, b.text])
			var expect := Vector2(host.size.x - 12.0 - 48.0, 12.0)
			if b.position.distance_to(expect) > 1.0:
				ok = false
				lines.append("FAIL %s CloseX pos=%s expect=%s" % [kind, b.position, expect])
			else:
				lines.append("ok %s CloseX" % kind)
		var bad := _find_dismiss_labels(host)
		if not bad.is_empty():
			ok = false
			lines.append("FAIL %s leftover dismiss: %s" % [kind, ", ".join(bad)])

	# Gear popup ×
	g.menu_open = true
	ms._on_open("gear")
	await process_frame
	ms._show_gear_popup("sword")
	await process_frame
	var pop = ms._gear_pop
	if pop == null:
		ok = false
		lines.append("FAIL gear popup missing")
	else:
		var px: Node = pop.find_child("CloseX", true, false)
		if px == null:
			ok = false
			lines.append("FAIL gear popup CloseX")
		else:
			lines.append("ok gear popup CloseX")
		var bad_pop := _find_dismiss_labels(pop)
		if not bad_pop.is_empty():
			ok = false
			lines.append("FAIL gear popup leftover: %s" % ", ".join(bad_pop))

	# Shop buy page: no list row labeled 返回
	ms._on_open("shop")
	await process_frame
	ms._shop_page = "buy"
	ms._refresh_shop()
	await process_frame
	var shop_bad := _find_dismiss_labels(ms._host)
	if not shop_bad.is_empty():
		ok = false
		lines.append("FAIL shop buy leftover: %s" % ", ".join(shop_bad))
	else:
		lines.append("ok shop buy no 返回 row")

	# Archive page on field menu
	var fm_script = load("res://scripts/ui/field_menu.gd")
	var fm = fm_script.new()
	root.add_child(fm)
	await process_frame
	fm.open_menu()
	await process_frame
	fm._open_archive(true)
	await process_frame
	var ax: Node = null
	if fm._archive_panel != null:
		ax = fm._archive_panel.find_child("CloseX", true, false)
	if ax == null:
		ok = false
		lines.append("FAIL archive CloseX")
	else:
		lines.append("ok archive CloseX")
	if fm._archive_close == null or str(fm._archive_close.text) != "×":
		ok = false
		lines.append("FAIL archive_close ref")

	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	for line in lines:
		print(line)
	quit(0 if ok else 1)


func _find_dismiss_labels(node: Node) -> PackedStringArray:
	var found := PackedStringArray()
	_walk_dismiss(node, found)
	return found


func _walk_dismiss(node: Node, found: PackedStringArray) -> void:
	if node is Button:
		var t := str((node as Button).text).strip_edges()
		if t == "关闭" or t == "返回":
			found.append("%s@%s" % [t, node.get_path()])
	for c in node.get_children():
		_walk_dismiss(c, found)

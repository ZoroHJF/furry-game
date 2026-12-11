extends SceneTree
## Headless: shop qty/confirm popups + church rest entry in menu_screens.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var g = root.get_node_or_null("Game")
	if g == null:
		print("RESULT: FAIL")
		print("Game autoload missing")
		quit(1)
		return

	var ok := true
	var lines: PackedStringArray = []
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main: Node = packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var ms: Node = main.get_node_or_null("MenuScreens")
	if ms == null:
		ok = false
		lines.append("FAIL MenuScreens missing")
		_finish(ok, lines)
		return

	g.gold = 500
	g.menu_open = true
	g.open_menu_screen("shop")
	await process_frame
	await process_frame
	if not ms.visible:
		ok = false
		lines.append("FAIL shop screen not visible")

	# Enter buy page then start qty flow for potion (cat=use)
	ms._shop_page = "buy"
	ms._shop_cursor = 0
	ms._refresh_shop()
	await process_frame
	ms._begin_buy("potion")
	await process_frame
	lines.append("qty pop mode=%s valid=%s" % [ms._shop_pop_mode, str(ms._shop_pop != null and is_instance_valid(ms._shop_pop))])
	if ms._shop_pop_mode != "qty" or ms._shop_pop == null:
		ok = false
		lines.append("FAIL expected qty popup for potion")
	else:
		ms._adjust_buy_qty(2)
		lines.append("qty after +2=%d max=%d" % [ms._buy_qty, ms._buy_max])
		if ms._buy_qty != 3:
			ok = false
			lines.append("FAIL qty adjust")
		ms._show_buy_confirm_popup()
		await process_frame
		lines.append("confirm mode=%s" % ms._shop_pop_mode)
		if ms._shop_pop_mode != "confirm":
			ok = false
			lines.append("FAIL expected confirm popup")
		var gold_before: int = int(g.gold)
		var count_before: int = int(g.item_count("potion"))
		# Activate confirm (cursor 0 = 确认)
		ms._nav.set_cursor(0)
		ms._nav.activate()
		await process_frame
		await process_frame
		lines.append(
			"after buy gold=%d->%d potions=%d->%d note=%s"
			% [gold_before, g.gold, count_before, g.item_count("potion"), ms._shop_note]
		)
		if g.item_count("potion") != count_before + 3 or g.gold != gold_before - 150:
			ok = false
			lines.append("FAIL confirm buy qty=3")
		if ms._shop_pop != null and is_instance_valid(ms._shop_pop):
			ok = false
			lines.append("FAIL popup still open after buy")

	# Gear skips qty → confirm ×1
	ms._begin_buy("sword")
	await process_frame
	lines.append("sword pop mode=%s qty=%d" % [ms._shop_pop_mode, ms._buy_qty])
	if ms._shop_pop_mode != "confirm" or ms._buy_qty != 1:
		ok = false
		lines.append("FAIL gear should skip qty and confirm ×1")
	ms._close_shop_pop()
	await process_frame

	# Church rest entry present
	g.open_menu_screen("church")
	await process_frame
	ms._shop_page = "root"
	ms._refresh_shop()
	await process_frame
	var entries: Array = ms._church_entries()
	var labels: PackedStringArray = []
	for e in entries:
		labels.append(str(e.get("label", "")))
	lines.append("church root=%s" % ", ".join(labels))
	var has_rest := false
	for lb in labels:
		if str(lb).begins_with("休息"):
			has_rest = true
			break
	if not has_rest:
		ok = false
		lines.append("FAIL church missing 休息")

	_finish(ok, lines)


func _finish(ok: bool, lines: PackedStringArray) -> void:
	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	for line in lines:
		print(line)
	quit(0 if ok else 1)

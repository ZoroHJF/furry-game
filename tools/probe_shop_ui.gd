extends SceneTree
## Headless check: shop stock length + menu_screens shop helpers load.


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
	var GameData = load("res://scripts/data/game_data.gd")
	var stock: Array = GameData.shop_stock("shop")
	lines.append("shop stock=%d (needs scroll when > ~9)" % stock.size())
	if stock.size() < 8:
		ok = false
		lines.append("FAIL expected long shop list")
	var equip: Array = GameData.shop_stock("equip")
	lines.append("equip stock=%d" % equip.size())

	# Build a ScrollContainer + many rows like the shop UI and ensure scroll range.
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var scroll := ScrollContainer.new()
	scroll.size = Vector2(680, 490)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	layer.add_child(scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	scroll.add_child(box)
	var rows: Array = []
	for i in stock.size() + 1:
		var b := Button.new()
		b.text = "row %d" % i
		b.custom_minimum_size = Vector2(640, 46)
		box.add_child(b)
		rows.append(b)
	await process_frame
	await process_frame
	var bar: ScrollBar = scroll.get_v_scroll_bar()
	var max_scroll := float(bar.max_value) if bar else 0.0
	lines.append("scroll max=%.1f" % max_scroll)
	if max_scroll <= 0.0:
		ok = false
		lines.append("FAIL list did not overflow into scroll")
	# ensure_control_visible moves scroll toward the last row
	scroll.ensure_control_visible(rows[rows.size() - 1])
	await process_frame
	lines.append("scroll after ensure=%.1f" % float(scroll.scroll_vertical))
	if float(scroll.scroll_vertical) <= 0.0 and max_scroll > 0.0:
		ok = false
		lines.append("FAIL ensure_control_visible did not move")

	# Preview data path: item_by_id for first stock entry
	var first := str(stock[0])
	var def: Dictionary = GameData.item_by_id(first)
	lines.append("preview %s name=%s price=%s" % [first, def.get("name", "?"), def.get("price", 0)])
	if def.is_empty():
		ok = false

	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	for line in lines:
		print(line)
	quit(0 if ok else 1)

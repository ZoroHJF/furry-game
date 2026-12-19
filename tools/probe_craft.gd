extends SceneTree
## Headless: craft matching rules, the test recipe, and the produce screen confirm.


const _Craft = preload("res://scripts/craft/craft_rules.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ok := true
	var lines: PackedStringArray = []
	if not _check_rules(lines):
		_finish(false, lines)
		return

	var g = root.get_node_or_null("Game")
	if g == null:
		lines.append("FAIL Game autoload missing")
		_finish(false, lines)
		return
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main: Node = packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var screen = main.get_node_or_null("ProduceScreen")
	if screen == null:
		lines.append("FAIL ProduceScreen missing")
		_finish(false, lines)
		return

	g.menu_open = true
	g.open_menu_screen("produce")
	await process_frame
	await process_frame
	if not screen.visible:
		ok = false
		lines.append("FAIL produce screen not visible")
	var heels := _find_button(screen._list_box, "高跟鞋")
	if heels == null:
		ok = false
		lines.append("FAIL recipe list missing 高跟鞋")
	else:
		lines.append("list has 高跟鞋")

	if int(g.item_count("gaogenxie")) != 0:
		ok = false
		lines.append("FAIL unexpected starting heels")
	var blocked: Dictionary = g.perform_craft("test_heels", 1)
	if bool(blocked.get("ok", false)):
		ok = false
		lines.append("FAIL crafted without materials")
	else:
		lines.append("blocked: " + str(blocked.get("reason", "")))

	g.add_item("xizhuang", 2)
	g.add_item("xiangshui", 2)
	screen._refresh_detail()
	await process_frame
	if int(screen._plan.get("max_batch", 0)) != 2:
		ok = false
		lines.append("FAIL max batch %s" % str(screen._plan.get("max_batch", -1)))
	else:
		lines.append("max batch 2")
	screen._adjust_qty(1)
	if int(screen._qty) != 2:
		ok = false
		lines.append("FAIL qty %d" % int(screen._qty))
	screen._ask_craft()
	await process_frame
	if screen._confirm == null or not screen._confirm.visible:
		ok = false
		lines.append("FAIL confirm not shown")
	else:
		lines.append("confirm: " + screen._confirm_body.text.replace("\n", " | "))
	var suits_before: int = int(g.item_count("xizhuang"))
	var perfume_before: int = int(g.item_count("xiangshui"))
	screen._hide_confirm()
	if int(g.item_count("xizhuang")) != suits_before or int(g.item_count("xiangshui")) != perfume_before:
		ok = false
		lines.append("FAIL cancel consumed materials")
	else:
		lines.append("cancel kept materials")

	var copy := _collect_text(screen)
	for banned in ["最少 1", "公开配方", "材料足够", "材料不足", "点左侧", "材料还没齐", "背包不够", "选择一条配方"]:
		if copy.find(banned) >= 0:
			ok = false
			lines.append("FAIL leftover copy: " + banned)
	if screen._note.text != "":
		ok = false
		lines.append("FAIL opening note: " + screen._note.text)

	screen._ask_craft()
	screen._accept_craft()
	await process_frame
	lines.append(
		"after suits=%d perfume=%d heels=%d note=%s gain=%s"
		% [g.item_count("xizhuang"), g.item_count("xiangshui"), g.item_count("gaogenxie"), screen._note.text, g.item_gain_open]
	)
	if int(g.item_count("xizhuang")) != 0 or int(g.item_count("xiangshui")) != 0:
		ok = false
		lines.append("FAIL materials not consumed for qty 2")
	if int(g.item_count("gaogenxie")) != 2:
		ok = false
		lines.append("FAIL expected 2 heels")
	if screen._confirm.visible:
		ok = false
		lines.append("FAIL confirm still open")
	var hud = main.get_node_or_null("QuestHud")
	if hud == null or not g.item_gain_open:
		ok = false
		lines.append("FAIL item gain popup did not open")
	else:
		var body: String = str(hud._gain_body.text)
		lines.append("gain body: " + body)
		if body.find("高跟鞋") < 0:
			ok = false
			lines.append("FAIL gain body missing item name")
		var counts := _labels_named(hud, "GainCount")
		if counts.size() != 1 or counts[0] != "×2":
			ok = false
			lines.append("FAIL gain count %s" % str(counts))
		else:
			lines.append("gain count ×2")
		var icon_btn := _find_button(hud._gain_icons, "")
		if icon_btn == null or icon_btn.icon == null:
			ok = false
			lines.append("FAIL gain icon button missing")
		else:
			icon_btn.pressed.emit()
			await process_frame
			var detail_body := _label_named(hud._gain_detail, "ItemBody")
			lines.append("detail: " + detail_body.replace("\n", " | "))
			if detail_body.find("优雅") < 0:
				ok = false
				lines.append("FAIL item detail missing description")
			if not hud._gain_detail.visible:
				ok = false
				lines.append("FAIL item detail stayed hidden")
		g.close_item_gain()
		await process_frame
		if g.item_gain_open or hud._gain_layer.visible:
			ok = false
			lines.append("FAIL gain popup stayed open")

	screen._set_page(1)
	await process_frame
	if screen._locked_label.text != "锻造稍后开放。" or not screen._locked_label.visible:
		ok = false
		lines.append("FAIL forge tab: " + screen._locked_label.text)
	else:
		lines.append("forge tab locked")
	screen._set_page(2)
	if screen._locked_label.text != "炼金稍后开放。":
		ok = false
		lines.append("FAIL alchemy tab: " + screen._locked_label.text)
	else:
		lines.append("alchemy tab locked")

	var menu = main.get_node_or_null("FieldMenu")
	if menu == null:
		ok = false
		lines.append("FAIL FieldMenu missing")
	else:
		var labels := _walk_text(menu)
		var found_produce: bool = bool(labels.x)
		var found_forge: bool = bool(labels.y)
		if not found_produce or found_forge:
			ok = false
			lines.append("FAIL menu label produce=%s forge=%s" % [found_produce, found_forge])
		else:
			lines.append("menu says 生产")

	_finish(ok, lines)


func _check_rules(lines: PackedStringArray) -> bool:
	var ok := true
	var pub3 := {
		"id": "pub3",
		"hidden": false,
		"chance": 100,
		"output": "D",
		"slots": [
			{"id": "C", "count": 1},
			{"id": "A", "count": 1},
			{"id": "B", "count": 1},
		],
	}
	var pub2 := {
		"id": "pub2",
		"hidden": false,
		"chance": 100,
		"output": "D2",
		"slots": [
			{"id": "C", "count": 1},
			{"id": "A", "count": 1},
		],
	}
	var h2 := {
		"id": "h2",
		"hidden": true,
		"chance": 20,
		"output": "E2",
		"slots": [
			{"id": "C", "count": 1},
			{"id": "any", "count": 1},
		],
	}
	var h3 := {
		"id": "h3",
		"hidden": true,
		"chance": 15,
		"output": "E3",
		"slots": [
			{"id": "C", "count": 1},
			{"id": "any", "count": 1},
			{"id": "any", "count": 1},
		],
	}
	var owned := {"A": 4, "B": 4, "C": 4}
	var both: Dictionary = _Craft.plan([pub3, h2, h3], "pub3", owned)
	if int(both.get("hidden_chance", -1)) != 35:
		ok = false
		lines.append("FAIL hidden sum %s" % str(both.get("hidden_chance", -1)))
	else:
		lines.append("hidden sum 35")
	var short: Dictionary = _Craft.plan([pub2, h2, h3], "pub2", owned)
	if int(short.get("hidden_chance", -1)) != 20:
		ok = false
		lines.append("FAIL two-item hidden %s" % str(short.get("hidden_chance", -1)))
	else:
		lines.append("two materials hide the 3-slot recipe")
	if not _Craft.roll_success(100, 1) or _Craft.roll_success(0, 50):
		ok = false
		lines.append("FAIL roll bounds")
	if not _Craft.roll_success(20, 20) or _Craft.roll_success(20, 21):
		ok = false
		lines.append("FAIL roll 20")
	var heavy := {
		"id": "heavy",
		"hidden": true,
		"chance": 50,
		"output": "X",
		"slots": [{"id": "any", "count": 5}],
	}
	var one := {
		"id": "one",
		"hidden": false,
		"chance": 100,
		"output": "Y",
		"slots": [{"id": "A", "count": 1}],
	}
	var over: Dictionary = _Craft.plan([one, heavy], "one", {"A": 9})
	if int(over.get("hidden_chance", -1)) != 0:
		ok = false
		lines.append("FAIL hidden raised the cost")
	else:
		lines.append("hidden does not demand extra materials")
	return ok


func _collect_text(node: Node) -> String:
	var parts: PackedStringArray = []
	if node is Label:
		parts.append((node as Label).text)
	elif node is Button:
		parts.append((node as Button).text)
	for c in node.get_children():
		parts.append(_collect_text(c))
	return "\n".join(parts)


func _labels_named(node: Node, node_name: String) -> PackedStringArray:
	var found: PackedStringArray = []
	if node is Label and node.name == node_name:
		found.append((node as Label).text)
	for c in node.get_children():
		found.append_array(_labels_named(c, node_name))
	return found


func _label_named(node: Node, node_name: String) -> String:
	if node is Label and node.name == node_name:
		return (node as Label).text
	for c in node.get_children():
		var hit := _label_named(c, node_name)
		if hit != "":
			return hit
	return ""


func _find_button(node: Node, text: String) -> Button:
	if node is Button and (node as Button).text == text:
		return node
	for c in node.get_children():
		var found := _find_button(c, text)
		if found != null:
			return found
	return null


func _walk_text(node: Node) -> Vector2i:
	var produce := 0
	var forge := 0
	if node is Button:
		var t := (node as Button).text
		if t == "生产":
			produce = 1
		if t == "锻造":
			forge = 1
	for c in node.get_children():
		var sub := _walk_text(c)
		produce = maxi(produce, sub.x)
		forge = maxi(forge, sub.y)
	return Vector2i(produce, forge)


func _finish(ok: bool, lines: PackedStringArray) -> void:
	for line in lines:
		print(line)
	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)

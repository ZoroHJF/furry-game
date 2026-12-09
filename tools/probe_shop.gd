extends SceneTree
## Headless check: shop buy/sell, church revive, room open tags, UiNav helpers.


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
	var RoomData = load("res://scripts/maps/room_data.gd")
	var UiNav = load("res://scripts/ui/ui_nav.gd")

	# Room NPC open tags
	for room_id in ["shop", "equip", "church"]:
		var room: Dictionary = RoomData.build(room_id)
		var talks: Dictionary = room.talks
		var found_open := false
		for k in talks.keys():
			var talk = talks[k]
			if typeof(talk) == TYPE_DICTIONARY and str(talk.get("open", "")) != "":
				found_open = true
				lines.append("%s open=%s" % [room_id, talk.open])
		if not found_open:
			ok = false
			lines.append("FAIL %s missing open tag" % room_id)

	var stock_shop: Array = GameData.shop_stock("shop")
	var stock_equip: Array = GameData.shop_stock("equip")
	lines.append("stock shop=%d equip=%d" % [stock_shop.size(), stock_equip.size()])
	if stock_shop.is_empty() or stock_equip.is_empty():
		ok = false

	var gold0: int = int(g.gold)
	var potions0: int = int(g.item_count("potion"))
	var buy_msg: String = g.buy_item("potion")
	lines.append("buy=%s gold=%d->%d count=%d->%d" % [buy_msg, gold0, g.gold, potions0, g.item_count("potion")])
	if g.item_count("potion") != potions0 + 1 or g.gold >= gold0:
		ok = false
		lines.append("FAIL buy")

	var gold1: int = int(g.gold)
	var sell_msg: String = g.sell_item("potion")
	lines.append("sell=%s gold=%d->%d" % [sell_msg, gold1, g.gold])
	if g.gold <= gold1 or g.item_count("potion") != potions0:
		ok = false
		lines.append("FAIL sell")

	var sword_msg: String = g.buy_item("sword")
	lines.append("buy sword=%s count=%d" % [sword_msg, g.item_count("sword")])
	if g.item_count("sword") < 1:
		ok = false
		lines.append("FAIL equip stock buy")

	# Church revive
	var pool: Dictionary = g.member("ray")
	pool.hp = 0
	g.party.ray = pool
	var gold2: int = int(g.gold)
	var rev: String = g.revive_member("ray")
	lines.append("revive=%s gold=%d->%d hp=%d" % [rev, gold2, g.gold, g.member("ray").hp])
	if int(g.member("ray").hp) <= 0:
		ok = false
		lines.append("FAIL revive")

	# UiNav grid math
	var nav = UiNav.new()
	var dummy := Control.new()
	root.add_child(dummy)
	for i in 4:
		var b := Button.new()
		dummy.add_child(b)
		nav.add(b, func(): pass)
	nav.set_cursor(0)
	# simulate down in 2-col grid: 0 -> 2
	var ev_down := InputEventAction.new()
	ev_down.action = "move_down"
	ev_down.pressed = true
	nav.handle_grid(ev_down, 2)
	lines.append("grid cursor after down=%d" % nav.cursor)
	if nav.cursor != 2:
		ok = false
		lines.append("FAIL grid nav")

	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	for line in lines:
		print(line)
	quit(0 if ok else 1)

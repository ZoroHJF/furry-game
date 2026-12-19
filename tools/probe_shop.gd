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

	var gold_multi: int = int(g.gold)
	var potions_multi: int = int(g.item_count("potion"))
	var buy3: String = g.buy_item("potion", 3)
	lines.append("buy3=%s gold=%d->%d count=%d->%d" % [buy3, gold_multi, g.gold, potions_multi, g.item_count("potion")])
	if g.item_count("potion") != potions_multi + 3 or g.gold != gold_multi - 150:
		ok = false
		lines.append("FAIL buy count=3")

	var gold1: int = int(g.gold)
	var sell_msg: String = g.sell_item("potion")
	lines.append("sell=%s gold=%d->%d" % [sell_msg, gold1, g.gold])
	if g.gold <= gold1 or g.item_count("potion") != potions_multi + 2:
		ok = false
		lines.append("FAIL sell")

	var sword_msg: String = g.buy_item("sword")
	lines.append("buy sword=%s count=%d" % [sword_msg, g.item_count("sword")])
	if g.item_count("sword") < 1:
		ok = false
		lines.append("FAIL equip stock buy")

	# Church revive
	g.join_party("ray")
	g.join_party("shadow")
	var pool: Dictionary = g.member("ray")
	pool.hp = 0
	g.party.ray = pool
	var gold2: int = int(g.gold)
	var rev: String = g.revive_member("ray")
	lines.append("revive=%s gold=%d->%d hp=%d" % [rev, gold2, g.gold, g.member("ray").hp])
	if int(g.member("ray").hp) <= 0:
		ok = false
		lines.append("FAIL revive")

	# Church rest: living deployed full HP/MP for rest_gold
	var rest_cost: int = int(GameData.pastor().get("rest_gold", 100))
	g.deployed = {"zoro": true, "ray": true, "shadow": true}
	var z: Dictionary = g.member("zoro")
	z.hp = 1
	z.mp = 0
	g.party.zoro = z
	var r: Dictionary = g.member("ray")
	r.hp = 1
	r.mp = 0
	g.party.ray = r
	var gold3: int = int(g.gold)
	var rest_msg: String = g.church_rest()
	var z_sheet: Dictionary = g.combat_sheet("zoro")
	var r_sheet: Dictionary = g.combat_sheet("ray")
	lines.append(
		"rest=%s gold=%d->%d zoro=%d/%d ray=%d/%d"
		% [
			rest_msg,
			gold3,
			g.gold,
			int(g.member("zoro").hp),
			int(z_sheet.max_hp),
			int(g.member("ray").hp),
			int(r_sheet.max_mp),
		]
	)
	if (
		g.gold != gold3 - rest_cost
		or int(g.member("zoro").hp) != int(z_sheet.max_hp)
		or int(g.member("zoro").mp) != int(z_sheet.max_mp)
		or int(g.member("ray").hp) != int(r_sheet.max_hp)
		or int(g.member("ray").mp) != int(r_sheet.max_mp)
	):
		ok = false
		lines.append("FAIL church rest")

	# Rest refuses when cannot afford
	g.gold = rest_cost - 1
	var poor: String = g.church_rest()
	lines.append("rest poor=%s gold=%d" % [poor, g.gold])
	if g.gold != rest_cost - 1 or poor.find("金币") < 0:
		ok = false
		lines.append("FAIL rest afford gate")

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

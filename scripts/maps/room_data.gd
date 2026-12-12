class_name RoomData
extends RefCounted
## Indoor rooms. Prefer Tiled maps under map/furry_tiled/rooms/; legacy _make is fallback.


const TileIds = preload("res://scripts/maps/tile_ids.gd")
const _TownData = preload("res://scripts/maps/town_data.gd")
const TiledRoomLoader = preload("res://scripts/maps/tiled_room_loader.gd")


static func build(room_id: String) -> Dictionary:
	if TiledRoomLoader.has_room(room_id):
		var tiled: Dictionary = TiledRoomLoader.load_room(room_id)
		if not tiled.is_empty():
			return tiled
		push_warning("RoomData: Tiled load failed for %s, using legacy template" % room_id)
	match room_id:
		"shop":
			return _make("shop", "药店", 15, 11, TileIds.WOOD, 7, 8, 7, 10, [
				{"x": 7, "y": 3, "visual": "clerk", "line": "欢迎光临。买药和技能书找我。", "open": "shop"},
			], [
				{"x": 2, "y": 2, "visual": "shelf"},
				{"x": 12, "y": 2, "visual": "shelf"},
			])
		"equip":
			return _make("equip", "装备店", 15, 11, TileIds.WOOD, 7, 8, 7, 10, [
				{"x": 7, "y": 3, "visual": "smith", "line": "要看兵器就跟我说。", "open": "equip_shop"},
			], [
				{"x": 2, "y": 2, "visual": "rack"},
				{"x": 12, "y": 2, "visual": "rack"},
			])
		"church":
			return _make("church", "教堂", 15, 11, TileIds.COBBLE, 7, 8, 7, 10, [
				{"x": 7, "y": 3, "visual": "pastor", "line": "需要休息或复活同伴的时候来找我。", "open": "church"},
			], [])
		"castle":
			return _make("castle", "城堡", 17, 12, TileIds.COBBLE, 8, 9, 8, 11, [], [
				{"x": 2, "y": 2, "visual": "rack"},
				{"x": 14, "y": 2, "visual": "rack"},
			])
		"house1", "house2", "house3":
			return _make(room_id, "民居", 13, 10, TileIds.WOOD, 6, 7, 6, 9, [], [
				{"x": 2, "y": 2, "visual": "shelf"},
			])
		_:
			push_warning("Unknown room: %s" % room_id)
			return _TownData.build()


static func _make(
	id: String,
	title: String,
	cols: int,
	rows: int,
	floor_id: int,
	entry_x: int,
	entry_y: int,
	exit_x: int,
	exit_y: int,
	npcs: Array,
	props: Array
) -> Dictionary:
	var ground: Array = []
	var solid: Array = []
	var warps: Dictionary = {}
	var doors: Dictionary = {}
	var talks: Dictionary = {}

	for y in rows:
		var grow: Array[int] = []
		var srow: Array[bool] = []
		for x in cols:
			var edge := x == 0 or y == 0 or x == cols - 1 or y == rows - 1
			grow.append(floor_id)
			srow.append(edge)
		ground.append(grow)
		solid.append(srow)

	solid[exit_y][exit_x] = false
	warps[Vector2i(exit_x, exit_y)] = {"map": "__leave__", "x": 0, "y": 0, "dir": "down"}

	for n in npcs:
		solid[n.y][n.x] = true
		var talk: Dictionary = {"text": str(n.get("line", ""))}
		var open_kind := str(n.get("open", ""))
		if open_kind != "":
			talk["open"] = open_kind
		talks[Vector2i(n.x, n.y)] = talk

	for p in props:
		solid[p.y][p.x] = true

	return {
		"id": id,
		"title": title,
		"ground": ground,
		"solid": solid,
		"buildings": [],
		"props": props,
		"npcs": npcs,
		"warps": warps,
		"doors": doors,
		"talks": talks,
		"spawn": Vector2i(entry_x, entry_y),
		"cols": cols,
		"rows": rows,
		"indoor": true,
		"draw_town_walls": false,
		"paint_all_ground": true,
	}

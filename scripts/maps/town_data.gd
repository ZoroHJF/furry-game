class_name TownData
extends RefCounted
## Main town 74x54. Warps, doors, NPC lines included.

const TileIds = preload("res://scripts/maps/tile_ids.gd")

const COLS := 74
const ROWS := 54
const TITLE := "主城"

const BUILDINGS := [
	{"id": "castle", "type": "castle", "x": 29, "y": 5, "w": 14, "h": 9, "door_x": 35, "door_y": 13, "tex": "res://assets/buildings/castle.png", "overhang": 120},
	{"id": "church", "type": "church", "x": 14, "y": 6, "w": 10, "h": 8, "door_x": 18, "door_y": 13, "tex": "res://assets/buildings/church.png", "overhang": 88},
	{"id": "house1", "type": "house", "x": 14, "y": 20, "w": 8, "h": 5, "door_x": 17, "door_y": 24, "tex": "res://assets/buildings/house.png", "overhang": 32},
	{"id": "house2", "type": "house", "x": 48, "y": 6, "w": 8, "h": 6, "door_x": 51, "door_y": 11, "tex": "res://assets/buildings/house-b.png", "overhang": 40},
	{"id": "house3", "type": "house", "x": 48, "y": 18, "w": 8, "h": 6, "door_x": 51, "door_y": 23, "tex": "res://assets/buildings/house-c.png", "overhang": 40},
	{"id": "shop", "type": "shop", "x": 12, "y": 33, "w": 10, "h": 5, "door_x": 16, "door_y": 37, "tex": "res://assets/buildings/shop.png", "overhang": 56},
	{"id": "equip", "type": "equip", "x": 47, "y": 32, "w": 9, "h": 5, "door_x": 51, "door_y": 36, "tex": "res://assets/buildings/equip.png", "overhang": 56},
	{"id": "well", "type": "well", "x": 30, "y": 20, "w": 2, "h": 2, "door_x": 30, "door_y": 21, "tex": "res://assets/props/well.png", "overhang": 52},
]

const SPAWN := Vector2i(35, 18)


static func build() -> Dictionary:
	var ground: Array = []
	var solid: Array = []
	var warps: Dictionary = {} # Vector2i -> {map, x, y, dir}
	var doors: Dictionary = {} # Vector2i -> room_id
	var talks: Dictionary = {} # Vector2i -> String
	var npcs: Array = []

	for y in ROWS:
		var grow: Array[int] = []
		var srow: Array[bool] = []
		for x in COLS:
			grow.append(TileIds.GRASS)
			srow.append(false)
		ground.append(grow)
		solid.append(srow)

	_cobble_rect(ground, 16, 16, 62, 17)
	_cobble_rect(ground, 34, 16, 37, 50)
	_cobble_rect(ground, 24, 14, 26, 40)
	_cobble_rect(ground, 58, 12, 60, 40)
	_cobble_rect(ground, 14, 40, 62, 41)
	_cobble_rect(ground, 24, 22, 37, 22)
	_cobble_rect(ground, 18, 14, 26, 14)
	_cobble_rect(ground, 35, 14, 35, 16)
	_cobble_rect(ground, 17, 25, 26, 26)
	_cobble_rect(ground, 51, 12, 60, 12)
	_cobble_rect(ground, 51, 24, 60, 24)
	_cobble_rect(ground, 16, 38, 16, 40)
	_cobble_rect(ground, 51, 37, 51, 40)

	for x in range(2, 72):
		solid[2][x] = true
		if x < 34 or x > 37:
			solid[44][x] = true
	for y in range(2, 45):
		solid[y][2] = true
		solid[y][71] = true

	for x in range(34, 38):
		ground[44][x] = TileIds.COBBLE
		solid[44][x] = false
		warps[Vector2i(x, 44)] = {"map": "east", "x": 49, "y": 55, "dir": "down"}

	for b in BUILDINGS:
		for y in range(b.y, b.y + b.h):
			for x in range(b.x, b.x + b.w):
				if x == b.door_x and y == b.door_y and b.type != "well":
					solid[y][x] = false
					ground[y][x] = TileIds.COBBLE
					doors[Vector2i(x, y)] = b.id
				else:
					solid[y][x] = true

	for y in ROWS:
		for x in COLS:
			var outside := x < 2 or x > 71 or y < 2 or y > 44
			if ground[y][x] == TileIds.GRASS and outside:
				ground[y][x] = TileIds.WILD

	for y in range(26, 31):
		for x in range(28, 33):
			if not solid[y][x]:
				ground[y][x] = TileIds.WATER
				solid[y][x] = true

	for y in range(20, 26):
		for x in range(42, 47):
			if not solid[y][x]:
				ground[y][x] = TileIds.DIRT

	for y in range(46, 51):
		if not solid[y][30]:
			ground[y][30] = TileIds.DIRT
		if not solid[y][40]:
			ground[y][40] = TileIds.DIRT

	var props: Array = [
		{"x": 6, "y": 6, "tex": "res://assets/props/tree.png"},
		{"x": 8, "y": 28, "tex": "res://assets/props/tree.png"},
		{"x": 40, "y": 16, "tex": "res://assets/props/tree.png"},
		{"x": 58, "y": 10, "tex": "res://assets/props/tree.png"},
		{"x": 8, "y": 40, "tex": "res://assets/props/tree2.png"},
		{"x": 62, "y": 38, "tex": "res://assets/props/tree2.png"},
		{"x": 22, "y": 34, "tex": "res://assets/props/bush.png"},
		{"x": 40, "y": 30, "tex": "res://assets/props/bush.png"},
		{"x": 38, "y": 20, "tex": "res://assets/props/lamp.png"},
		{"x": 52, "y": 28, "tex": "res://assets/props/lamp.png"},
		{"x": 11, "y": 36, "tex": "res://assets/props/lamp.png"},
		{"x": 32, "y": 18, "tex": "res://assets/props/barrel.png"},
		{"x": 22, "y": 18, "tex": "res://assets/props/bench.png"},
		{"x": 55, "y": 38, "tex": "res://assets/props/bench.png"},
	]
	for p in props:
		solid[p.y][p.x] = true

	## Demo quest NPC: interact → event table (offer / turn-in). No dialog_id fallback
	## so completed/abandoned idle chat uses the plain line below.
	_add_npc(npcs, solid, talks, 27, 18, "res://assets/characters/villager-cat.png", "今天城里挺安静，井边的水也清。", "demo_cat", "")
	_add_npc(npcs, solid, talks, 40, 18, "res://assets/characters/villager-rabbit.png", "花园的篱笆刚修过，别踩进去。")
	_add_npc(npcs, solid, talks, 20, 31, "res://assets/characters/villager-wolf.png", "南门外面有牛头人，带上药水再出去。")

	return {
		"id": "town",
		"title": TITLE,
		"ground": ground,
		"solid": solid,
		"buildings": BUILDINGS,
		"props": props,
		"npcs": npcs,
		"warps": warps,
		"doors": doors,
		"talks": talks,
		"spawn": SPAWN,
		"cols": COLS,
		"rows": ROWS,
		"indoor": false,
		"draw_town_walls": true,
		"paint_all_ground": true,
	}


static func _add_npc(
	npcs: Array,
	solid: Array,
	talks: Dictionary,
	x: int,
	y: int,
	tex: String,
	line: String,
	npc_id: String = "",
	dialog_id: String = ""
) -> void:
	solid[y][x] = true
	var cell := Vector2i(x, y)
	if npc_id != "" or dialog_id != "":
		talks[cell] = {"npc_id": npc_id, "dialog_id": dialog_id, "line": line}
	else:
		talks[cell] = line
	var npc := {"x": x, "y": y, "tex": tex, "line": line}
	if npc_id != "":
		npc["npc_id"] = npc_id
	if dialog_id != "":
		npc["dialog_id"] = dialog_id
	npcs.append(npc)


static func _cobble_rect(ground: Array, x0: int, y0: int, x1: int, y1: int) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if y < 0 or x < 0 or y >= ROWS or x >= COLS:
				continue
			ground[y][x] = TileIds.COBBLE

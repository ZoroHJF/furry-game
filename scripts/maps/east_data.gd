class_name EastData
extends RefCounted
## Overworld "加鲁瓦大陆东方". Prefers Tiled map/furry_tiled/east.tmx; legacy sparse kept as fallback.

const TileIds = preload("res://scripts/maps/tile_ids.gd")
const TiledEastLoader = preload("res://scripts/maps/tiled_east_loader.gd")
const _GameData = preload("res://scripts/data/game_data.gd")

const COLS := 241
const ROWS := 241
const TITLE := "加鲁瓦大陆东方"
const SPAWN := Vector2i(49, 57)

## Legacy fallback zones only. Tiled east builds 高草 cells from tall_grass things.
const ZONES := [
	{"id": "高草", "rects": [], "cells": []},
	{"id": "水面", "rects": [], "cells": []},
	{"id": "山洞", "rects": [], "cells": []},
]


static func build() -> Dictionary:
	if TiledEastLoader.has_east():
		var tiled: Dictionary = TiledEastLoader.load_east()
		if not tiled.is_empty():
			return tiled
		push_warning("EastData: Tiled east load failed; using legacy script east")
	return _build_legacy()


static func _build_legacy() -> Dictionary:
	var ground: Dictionary = {} # Vector2i -> tile id (sparse; missing = WILD)
	var solid: Dictionary = {} # Vector2i -> true
	var warps: Dictionary = {}
	var doors: Dictionary = {}
	var talks: Dictionary = {}
	var props: Array = []
	var npcs: Array = []
	var buildings: Array = []

	var x0 := 45
	var x1 := 54
	var y0 := 45
	var y1 := 54
	var gate0 := 48
	var gate1 := 51

	for x in range(x0, x1 + 1):
		solid[Vector2i(x, y0)] = true
		if x < gate0 or x > gate1:
			solid[Vector2i(x, y1)] = true
	for y in range(y0, y1 + 1):
		solid[Vector2i(x0, y)] = true
		solid[Vector2i(x1, y)] = true

	for y in range(y0 + 1, y1):
		for x in range(x0 + 1, x1):
			ground[Vector2i(x, y)] = TileIds.COBBLE

	for y in range(y1 + 1, y1 + 9):
		for x in range(gate0, gate1 + 1):
			ground[Vector2i(x, y)] = TileIds.COBBLE

	for x in range(gate0, gate1 + 1):
		var g := Vector2i(x, y1)
		ground[g] = TileIds.COBBLE
		solid.erase(g)
		## New main_town: east gate warp at (34,45); land one cell above.
		warps[g] = {"map": "town", "x": 34, "y": 44, "dir": "up"}

	var keep := {
		"id": "eastkeep",
		"type": "eastkeep",
		"x": 47,
		"y": 47,
		"w": 6,
		"h": 6,
		"door_x": 49,
		"door_y": 49,
		"visual": "eastkeep",
		"overhang": 100,
	}
	buildings.append(keep)
	for y in range(keep.y, keep.y + keep.h):
		for x in range(keep.x, keep.x + keep.w):
			solid[Vector2i(x, y)] = true
			ground[Vector2i(x, y)] = TileIds.COBBLE

	var decor := [
		[39, 47, "tree"],
		[39, 52, "tree2"],
		[60, 47, "tree2"],
		[60, 52, "tree"],
		[49, 39, "tree"],
		[50, 39, "tree2"],
		[41, 60, "bush"],
		[56, 62, "tree"],
		[47, 64, "bush"],
		[52, 64, "tree2"],
	]
	for d in decor:
		var c := Vector2i(d[0], d[1])
		if solid.has(c) or warps.has(c):
			continue
		solid[c] = true
		props.append({"x": d[0], "y": d[1], "visual": d[2]})

	var battles: Dictionary = {}
	for spawn in _GameData.fixed_spawns_on_map("east"):
		var cell := Vector2i(int(spawn.get("x", 0)), int(spawn.get("y", 0)))
		if Game.is_fixed_cleared("east", cell):
			continue
		var mid := str(spawn.get("monster_id", ""))
		if mid.is_empty():
			continue
		solid[cell] = true
		ground[cell] = TileIds.COBBLE
		battles[cell] = {"id": mid, "wild": false}
		## Field sprite resolved later via ArtCatalog.monster_art_path(monster_id).
		npcs.append({
			"x": cell.x,
			"y": cell.y,
			"monster_id": mid,
			"line": "",
			"scale_h": 96.0,
		})

	return {
		"id": "east",
		"title": TITLE,
		"ground_sparse": ground,
		"solid_sparse": solid,
		"buildings": buildings,
		"props": props,
		"npcs": npcs,
		"warps": warps,
		"doors": doors,
		"talks": talks,
		"battles": battles,
		"zones": ZONES.duplicate(true),
		"spawn": SPAWN,
		"cols": COLS,
		"rows": ROWS,
		"indoor": false,
		"draw_town_walls": false,
		"paint_all_ground": false,
		"default_ground": TileIds.WILD,
	}

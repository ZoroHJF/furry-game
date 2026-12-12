class_name RoyalKeepPilot
extends RefCounted
## B2: paint a small town ground pilot with Royal Keep TileSet terrains.
## Does not touch solid / warps / doors — visuals only.


const TileIds = preload("res://scripts/maps/tile_ids.gd")

const TERRAIN_SET := 0
const T_DARK_GRASS := 0
const T_MEADOW := 1
const T_DIRT := 2
const T_COBBLE := 3
const T_WATER := 4

## Inclusive AABB: south-gate inner corridor + small plaza strip (town 74×54).
const TOWN_X0 := 28
const TOWN_Y0 := 36
const TOWN_X1 := 43
const TOWN_Y1 := 44


static func tile_id_to_terrain(tile_id: int) -> int:
	match tile_id:
		TileIds.GRASS:
			return T_MEADOW
		TileIds.WILD:
			return T_DARK_GRASS
		TileIds.DIRT:
			return T_DIRT
		TileIds.COBBLE:
			return T_COBBLE
		TileIds.WATER:
			return T_WATER
		_:
			return -1


static func pilot_rect() -> Rect2i:
	return Rect2i(TOWN_X0, TOWN_Y0, TOWN_X1 - TOWN_X0 + 1, TOWN_Y1 - TOWN_Y0 + 1)


## Paint RK terrains into rk_layer; erase the same cells from legacy_ground so edges do not double.
## ground: dense Array[Array[int]] from TownData. Returns stats for probes.
## (B3 wall-terrain overlay rolled back — south wall uses legacy townwall sprites again.)
static func paint_town_pilot(
	legacy_ground: TileMapLayer,
	rk_layer: TileMapLayer,
	ground: Array,
	cols: int,
	rows: int,
	_solid: Array = []
) -> Dictionary:
	var stats := {
		"ok": false,
		"cells": 0,
		"cobble": 0,
		"meadow": 0,
		"dirt": 0,
		"other": 0,
		"skipped": 0,
	}
	if legacy_ground == null or rk_layer == null:
		return stats
	if rk_layer.tile_set == null:
		return stats

	var by_terrain: Dictionary = {} # int -> Array[Vector2i]
	for y in range(TOWN_Y0, TOWN_Y1 + 1):
		if y < 0 or y >= rows:
			continue
		for x in range(TOWN_X0, TOWN_X1 + 1):
			if x < 0 or x >= cols:
				continue
			var cell := Vector2i(x, y)
			var sid: int = int(ground[y][x])
			var terrain := tile_id_to_terrain(sid)
			if terrain < 0:
				stats["skipped"] = int(stats["skipped"]) + 1
				continue
			if legacy_ground:
				legacy_ground.erase_cell(cell)
			if not by_terrain.has(terrain):
				by_terrain[terrain] = [] as Array[Vector2i]
			(by_terrain[terrain] as Array).append(cell)
			stats["cells"] = int(stats["cells"]) + 1
			match terrain:
				T_COBBLE:
					stats["cobble"] = int(stats["cobble"]) + 1
				T_MEADOW:
					stats["meadow"] = int(stats["meadow"]) + 1
				T_DIRT:
					stats["dirt"] = int(stats["dirt"]) + 1
				_:
					stats["other"] = int(stats["other"]) + 1

	for terrain in by_terrain.keys():
		var raw: Array = by_terrain[terrain]
		var cells: Array[Vector2i] = []
		for c in raw:
			cells.append(c as Vector2i)
		if cells.is_empty():
			continue
		rk_layer.set_cells_terrain_connect(cells, TERRAIN_SET, int(terrain), true)

	stats["ok"] = int(stats["cells"]) > 0
	return stats

class_name TiledEastLoader
extends RefCounted
## Load overworld east from map/furry_tiled/east.tmx (Royal Keep tiles + props).
## Tall grass: authored in Tiled things; 高草 encounter cells = those foot cells.


const TileIds = preload("res://scripts/maps/tile_ids.gd")
const TL = preload("res://scripts/maps/tiled_town_loader.gd")
const _GameData = preload("res://scripts/data/game_data.gd")

const EAST_TMX := "res://map/furry_tiled/east.tmx"
const TITLE := "加鲁瓦大陆东方"
const DEFAULT_SPAWN := Vector2i(49, 57)
const TILE := 32
const ATLAS_COLS := 16

const SOLID_LAYERS := {
	"wall": true,
	"water": true,
	"faces": true,
	"ledge": true,
}

const PAINT_LAYERS := [
	"ground", "dgrass", "lgrass", "dirt", "cobble", "water",
	"shade", "faces", "facedetail", "wall", "ledge", "detail0", "detail1",
]



static func has_east() -> bool:
	return ResourceLoader.exists(EAST_TMX) or FileAccess.file_exists(EAST_TMX)


static func load_east() -> Dictionary:
	if not has_east():
		return {}
	var abs_path := ProjectSettings.globalize_path(EAST_TMX)
	var txt := FileAccess.get_file_as_string(abs_path)
	if txt.is_empty():
		var f := FileAccess.open(EAST_TMX, FileAccess.READ)
		if f:
			txt = f.get_as_text()
	if txt.is_empty():
		push_warning("TiledEastLoader: empty east.tmx")
		return {}
	return _parse(txt)


static func _parse(xml: String) -> Dictionary:
	var cols := TL._map_dim(xml, "width")
	var rows := TL._map_dim(xml, "height")
	if cols <= 0 or rows <= 0:
		push_warning("TiledEastLoader: bad map size")
		return {}

	var tile_first := _tileset_firstgid(xml, "royal_keep_tiles.tsx")
	var prop_first := _tileset_firstgid(xml, "royal_keep_props.tsx")
	if tile_first <= 0:
		tile_first = 1
	if prop_first <= 0:
		prop_first = 849

	TL._ensure_prop_meta()

	var ground: Array = []
	var solid: Array = []
	for y in rows:
		var grow: Array[int] = []
		var srow: Array[bool] = []
		for x in cols:
			grow.append(TileIds.WILD)
			srow.append(false)
		ground.append(grow)
		solid.append(srow)

	var tiled_layers: Array = []
	for layer_name in PAINT_LAYERS:
		var csv := TL._extract_layer_csv(xml, layer_name)
		if csv.is_empty():
			continue
		var gids: Array = TL._parse_csv_gids(csv, cols, rows)
		var cells: Array = []
		var block := bool(SOLID_LAYERS.get(layer_name, false))
		for y2 in rows:
			for x2 in cols:
				var gid: int = int(gids[y2][x2])
				if gid <= 0:
					continue
				## Strip flip flags.
				if gid > 0x0FFFFFFF:
					gid = gid & 0x1FFFFFFF
				if gid >= prop_first:
					## Props should not appear on tile layers; skip atlas paint.
					if block:
						solid[y2][x2] = true
					continue
				var local_id := gid - tile_first
				if local_id < 0:
					continue
				var atlas := Vector2i(local_id % ATLAS_COLS, int(local_id / ATLAS_COLS))
				cells.append({"x": x2, "y": y2, "atlas": atlas})
				if block:
					solid[y2][x2] = true
				if layer_name == "cobble" or layer_name == "ground" or layer_name == "dirt":
					ground[y2][x2] = TileIds.COBBLE if layer_name == "cobble" else TileIds.GRASS
		if not cells.is_empty():
			tiled_layers.append({"name": layer_name, "cells": cells})

	var doors: Dictionary = {}
	var warps: Dictionary = {}
	var talks: Dictionary = {}
	var npcs: Array = []
	var things_visual: Array = []
	var lights: Array = []
	var tall_grass_cells: Array = [] ## [[x, y], ...] for MapZones
	var tall_seen: Dictionary = {}
	var spawn := DEFAULT_SPAWN

	for obj in TL._extract_objectgroup(xml, "doors"):
		var otype := str(obj.get("type", "")).to_lower()
		var cover: Array[Vector2i] = TL._rect_cells(obj, cols, rows)
		## Tiled may use type=map for overworld exits; treat as warp.
		if otype == "warp" or otype == "map":
			var dest := _normalize_map_id(str(obj.get("map", "")))
			if dest.is_empty():
				continue
			var wdata := {
				"map": dest,
				"x": int(str(obj.get("spawn_x", "34"))),
				"y": int(str(obj.get("spawn_y", "44"))),
				"dir": str(obj.get("dir", "up")),
			}
			for cell in cover:
				warps[cell] = wdata
		elif otype == "door":
			var rid := str(obj.get("room_id", ""))
			if rid.is_empty():
				continue
			for cell in cover:
				var shifted := Vector2i(cell.x, cell.y + 1)
				if shifted.x < 0 or shifted.y < 0 or shifted.x >= cols or shifted.y >= rows:
					continue
				doors[shifted] = rid
		else:
			var deco_gid := int(obj.get("gid", 0))
			if deco_gid <= 0:
				continue
			if deco_gid > 0x0FFFFFFF:
				deco_gid = deco_gid & 0x1FFFFFFF
			var deco_vis := _resolve_visual(deco_gid, obj, tile_first, prop_first)
			if deco_vis.is_empty():
				continue
			deco_vis["draw_top"] = true
			things_visual.append(deco_vis)

	for obj2 in TL._extract_objectgroup(xml, "things"):
		var cell2: Vector2i = obj2.cell
		var otype2 := str(obj2.get("type", "")).to_lower()
		if otype2 == "npc" or str(obj2.get("npc_id", "")) != "":
			if cell2.x < 0 or cell2.y < 0 or cell2.x >= cols or cell2.y >= rows:
				continue
			var npc := {
				"x": cell2.x,
				"y": cell2.y,
				"visual": str(obj2.get("visual", "villager-cat")),
				"line": str(obj2.get("line", "")),
			}
			var npc_id := str(obj2.get("npc_id", ""))
			if npc_id != "":
				npc["npc_id"] = npc_id
			npcs.append(npc)
			solid[cell2.y][cell2.x] = true
			talks[cell2] = {"line": str(npc.get("line", "")), "npc_id": npc_id}
			continue

		var gid2 := int(obj2.get("gid", 0))
		if gid2 > 0x0FFFFFFF:
			gid2 = gid2 & 0x1FFFFFFF
		if otype2 == "light":
			var light_kind := str(obj2.get("light_kind", "")).to_lower()
			if light_kind.is_empty() and gid2 >= prop_first:
				light_kind = TL._light_kind_from_gid(gid2 - prop_first + 1)
			if light_kind.is_empty():
				light_kind = "window" if gid2 <= 0 else "lamp"
			var lw := float(obj2.get("w", 16.0))
			var lh := float(obj2.get("h", 16.0))
			lights.append({
				"px": float(obj2.get("px", 0.0)),
				"py": float(obj2.get("py", 0.0)),
				"w": lw,
				"h": lh,
				"kind": light_kind,
				"anchor": "foot" if gid2 > 0 else "rect",
			})
		if gid2 > 0:
			## Tall grass is walkable encounter decor; foot cell joins 高草 zone.
			if _is_tall_grass_prop(gid2, prop_first):
				if cell2.x >= 0 and cell2.y >= 0 and cell2.x < cols and cell2.y < rows:
					var key := cell2
					if not tall_seen.has(key):
						tall_seen[key] = true
						tall_grass_cells.append([cell2.x, cell2.y])
			else:
				_mark_thing_solid(solid, cols, rows, obj2, gid2, prop_first)
			var vis := _resolve_visual(gid2, obj2, tile_first, prop_first)
			if not vis.is_empty():
				things_visual.append(vis)

	for cell3 in doors.keys():
		TL._clear_solid_cell(solid, cols, rows, cell3)
		TL._clear_solid_cell(solid, cols, rows, Vector2i(cell3.x, cell3.y + 1))
		TL._clear_solid_cell(solid, cols, rows, Vector2i(cell3.x, cell3.y - 1))
		TL._clear_solid_cell(solid, cols, rows, Vector2i(cell3.x - 1, cell3.y))
		TL._clear_solid_cell(solid, cols, rows, Vector2i(cell3.x + 1, cell3.y))
	for cell4 in warps.keys():
		TL._clear_solid_cell(solid, cols, rows, cell4)
	for n in npcs:
		var nc := Vector2i(int(n.x), int(n.y))
		if nc.x >= 0 and nc.y >= 0 and nc.x < cols and nc.y < rows:
			solid[nc.y][nc.x] = true

	## Fixed encounters from Excel (minotaur etc.).
	var battles: Dictionary = {}
	for spawn_row in _GameData.fixed_spawns_on_map("east"):
		var bcell := Vector2i(int(spawn_row.get("x", 0)), int(spawn_row.get("y", 0)))
		if Game.is_fixed_cleared("east", bcell):
			continue
		var mid := str(spawn_row.get("monster_id", ""))
		if mid.is_empty():
			continue
		if bcell.x < 0 or bcell.y < 0 or bcell.x >= cols or bcell.y >= rows:
			continue
		solid[bcell.y][bcell.x] = true
		battles[bcell] = {"id": mid, "wild": false}
		npcs.append({
			"x": bcell.x,
			"y": bcell.y,
			"monster_id": mid,
			"line": "",
			"scale_h": 96.0,
		})

	TL._clear_solid_cell(solid, cols, rows, spawn)

	var zones: Array = [
		{"id": "高草", "rects": [], "cells": tall_grass_cells},
		{"id": "水面", "rects": [], "cells": []},
		{"id": "山洞", "rects": [], "cells": []},
	]

	return {
		"id": "east",
		"title": TITLE,
		"ground": ground,
		"solid": solid,
		"buildings": [],
		"props": [],
		"npcs": npcs,
		"warps": warps,
		"doors": doors,
		"talks": talks,
		"battles": battles,
		"zones": zones,
		"spawn": spawn,
		"cols": cols,
		"rows": rows,
		"indoor": false,
		"draw_town_walls": false,
		"paint_all_ground": true,
		"use_tiled_town": true,
		"tiled_layers": tiled_layers,
		"tiled_things": things_visual,
		"tiled_lights": lights,
	}


static func _tileset_firstgid(xml: String, source_file: String) -> int:
	var re := RegEx.create_from_string(
		"<tileset firstgid=\"(\\d+)\" source=\"[^\"]*" + source_file.replace(".", "\\.") + "\""
	)
	var m := re.search(xml)
	if m:
		return int(m.get_string(1))
	return 0


static func _normalize_map_id(raw: String) -> String:
	var id := raw.strip_edges().to_lower()
	if id == "main_town" or id == "main-town":
		return "town"
	return id


static func _mark_thing_solid(
	solid: Array, cols: int, rows: int, obj: Dictionary, gid: int, prop_first: int
) -> void:
	var px := float(obj.get("px", 0.0))
	var py := float(obj.get("py", 0.0))
	if gid < prop_first:
		TL._mark_foot_solid(solid, cols, rows, obj.cell)
		return
	var local_id := gid - prop_first
	var meta: Dictionary = TL._prop_meta.get(local_id, {})
	var fw := float(meta.get("fw", 0.0))
	var fh := float(meta.get("fh", 0.0))
	if fw >= 8.0 and fh >= 8.0:
		var x0 := int(floor(px / float(TILE)))
		var x1 := int(floor((px + fw - 1.0) / float(TILE)))
		var y1 := int(floor((py - 1.0) / float(TILE)))
		var y0 := int(floor((py - fh) / float(TILE)))
		for y in range(y0, y1 + 1):
			if y < 0 or y >= rows:
				continue
			for x in range(x0, x1 + 1):
				if x < 0 or x >= cols:
					continue
				solid[y][x] = true
		return
	TL._mark_foot_solid(solid, cols, rows, obj.cell)


static func _is_tall_grass_prop(gid: int, prop_first: int) -> bool:
	if gid < prop_first:
		return false
	TL._ensure_prop_meta()
	var n := str(TL._prop_meta.get(gid - prop_first, {}).get("name", "")).to_lower()
	return n.begins_with("tall_grass")


static func _resolve_visual(gid: int, obj: Dictionary, tile_first: int, prop_first: int) -> Dictionary:
	var px := float(obj.get("px", 0.0))
	var py := float(obj.get("py", 0.0))
	if gid >= prop_first:
		var local_prop := gid - prop_first
		var meta: Dictionary = TL._prop_meta.get(local_prop, {})
		var anim_frames: Array = meta.get("frames", [])
		if anim_frames is Array and anim_frames.size() > 1:
			return {
				"kind": "prop_anim",
				"px": px,
				"py": py,
				"frames": anim_frames,
				"w": float(obj.get("w", 0.0)),
				"h": float(obj.get("h", 0.0)),
			}
		var path := str(meta.get("path", ""))
		if path.is_empty():
			return {}
		return {
			"kind": "prop_tex",
			"px": px,
			"py": py,
			"path": path,
			"w": float(obj.get("w", 0.0)),
			"h": float(obj.get("h", 0.0)),
		}
	var local_tile := gid - tile_first
	if local_tile < 0:
		return {}
	return {
		"kind": "tile_atlas",
		"px": px,
		"py": py,
		"atlas": Vector2i(local_tile % ATLAS_COLS, int(local_tile / ATLAS_COLS)),
		"w": float(obj.get("w", 32.0)),
		"h": float(obj.get("h", 32.0)),
	}



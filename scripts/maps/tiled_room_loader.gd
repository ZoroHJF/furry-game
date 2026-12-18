class_name TiledRoomLoader
extends RefCounted
## Load indoor rooms from map/furry_tiled/rooms/<room_id>.tmx (CSV + objects).


const TileIds = preload("res://scripts/maps/tile_ids.gd")

const ROOMS_DIR := "res://map/furry_tiled/rooms/"
## Royal Keep atlas is 16 columns; local tile id → atlas coords.
const ATLAS_COLS := 16
## Known fill tiles (local id in royal_keep_tiles.tsx / tiles.txt).
const LOCAL_DIRT_FILL := 158
const LOCAL_COBBLE_FILL := 206
const LOCAL_WALL_FILL := 718


static func room_tmx_path(room_id: String) -> String:
	return ROOMS_DIR + room_id + ".tmx"


static func has_room(room_id: String) -> bool:
	var path := room_tmx_path(room_id)
	return ResourceLoader.exists(path) or FileAccess.file_exists(path)


static func load_room(room_id: String) -> Dictionary:
	var path := room_tmx_path(room_id)
	if not has_room(room_id):
		return {}
	var abs_path := ProjectSettings.globalize_path(path)
	var txt := FileAccess.get_file_as_string(abs_path)
	if txt.is_empty():
		var f := FileAccess.open(path, FileAccess.READ)
		if f:
			txt = f.get_as_text()
	if txt.is_empty():
		push_warning("TiledRoomLoader: empty %s" % path)
		return {}
	return _parse_tmx(room_id, txt)


static func _parse_tmx(room_id: String, xml: String) -> Dictionary:
	var cols := _attr_int(xml, "<map", "width", 0)
	var rows := _attr_int(xml, "<map", "height", 0)
	if cols <= 0 or rows <= 0:
		push_warning("TiledRoomLoader: bad size in %s" % room_id)
		return {}

	var title := _map_prop(xml, "title")
	if title.is_empty():
		title = room_id

	var firstgid := 1
	var fg_m := RegEx.create_from_string('tileset\\s+firstgid="(\\d+)"')
	var fg_r := fg_m.search(xml)
	if fg_r:
		firstgid = int(fg_r.get_string(1))

	var csv := _extract_layer_csv(xml, "ground")
	if csv.is_empty():
		push_warning("TiledRoomLoader: no ground layer in %s" % room_id)
		return {}

	var gids: Array = _parse_csv_gids(csv, cols, rows)
	var ground: Array = []
	var solid: Array = []
	var tiled_cells: Array = [] # {x,y,atlas:Vector2i}

	for y in rows:
		var grow: Array[int] = []
		var srow: Array[bool] = []
		for x in cols:
			var gid: int = int(gids[y][x])
			var local_id := gid - firstgid if gid > 0 else -1
			var is_wall := local_id == LOCAL_WALL_FILL
			var floor_id := TileIds.WOOD
			if local_id == LOCAL_COBBLE_FILL:
				floor_id = TileIds.COBBLE
			elif local_id == LOCAL_DIRT_FILL:
				floor_id = TileIds.DIRT
			elif is_wall:
				floor_id = TileIds.COBBLE
			grow.append(floor_id)
			## Exit cell may be floor on the edge; solid from wall tile only.
			srow.append(is_wall)
			if gid > 0 and local_id >= 0:
				var atlas := Vector2i(local_id % ATLAS_COLS, int(local_id / ATLAS_COLS))
				tiled_cells.append({"x": x, "y": y, "atlas": atlas})
		ground.append(grow)
		solid.append(srow)

	var spawn := Vector2i(cols / 2, rows / 2)
	var warps: Dictionary = {}
	var talks: Dictionary = {}
	var npcs: Array = []
	var props: Array = []

	for obj in _extract_objects(xml):
		var cell := Vector2i(int(obj.x / 32.0), int(obj.y / 32.0))
		cell.x = clampi(cell.x, 0, cols - 1)
		cell.y = clampi(cell.y, 0, rows - 1)
		var otype := str(obj.get("type", "")).to_lower()
		var name_l := str(obj.get("name", "")).to_lower()
		if otype == "spawn" or name_l == "spawn":
			spawn = cell
		elif otype == "exit" or name_l == "exit":
			solid[cell.y][cell.x] = false
			warps[cell] = {"map": "__leave__", "x": 0, "y": 0, "dir": "down"}
		elif otype == "npc":
			solid[cell.y][cell.x] = true
			var npc := {
				"x": cell.x,
				"y": cell.y,
				"visual": str(obj.get("visual", "clerk")),
				"line": str(obj.get("line", "")),
			}
			var open_kind := str(obj.get("open", ""))
			if open_kind != "":
				npc["open"] = open_kind
			var npc_id := str(obj.get("npc_id", ""))
			if npc_id != "":
				npc["npc_id"] = npc_id
			npcs.append(npc)
			var talk: Dictionary = {"text": str(npc.line), "visual": str(npc.visual)}
			if open_kind != "":
				talk["open"] = open_kind
			if npc_id != "":
				talk["npc_id"] = npc_id
			talks[cell] = talk
		elif otype == "prop":
			solid[cell.y][cell.x] = true
			props.append({
				"x": cell.x,
				"y": cell.y,
				"visual": str(obj.get("visual", "barrel")),
			})

	## Ensure at least one leave warp if missing.
	if warps.is_empty():
		var ex := Vector2i(spawn.x, rows - 1)
		solid[ex.y][ex.x] = false
		warps[ex] = {"map": "__leave__", "x": 0, "y": 0, "dir": "down"}

	return {
		"id": room_id,
		"title": title,
		"ground": ground,
		"solid": solid,
		"buildings": [],
		"props": props,
		"npcs": npcs,
		"warps": warps,
		"doors": {},
		"talks": talks,
		"spawn": spawn,
		"cols": cols,
		"rows": rows,
		"indoor": true,
		"draw_town_walls": false,
		"paint_all_ground": true,
		"use_royal_keep_ground": true,
		"tiled_cells": tiled_cells,
	}


static func _attr_int(xml: String, tag_start: String, attr: String, default_v: int) -> int:
	## Use (?<![a-z]) so "width" does not match inside "tilewidth".
	var re := RegEx.create_from_string(
		tag_start + "[^>]*(?<![a-zA-Z])" + attr + "=\"(\\d+)\""
	)
	var m := re.search(xml)
	if m:
		return int(m.get_string(1))
	return default_v


static func _map_prop(xml: String, key: String) -> String:
	var re := RegEx.create_from_string(
		"<property\\s+name=\"" + key + "\"\\s+value=\"([^\"]*)\""
	)
	var m := re.search(xml)
	if m:
		return String(m.get_string(1))
	return ""


static func _extract_layer_csv(xml: String, layer_name: String) -> String:
	var re := RegEx.create_from_string(
		"(?s)<layer[^>]*name=\"" + layer_name + "\"[^>]*>\\s*<data[^>]*encoding=\"csv\"[^>]*>(.*?)</data>"
	)
	var m := re.search(xml)
	if m:
		return String(m.get_string(1)).strip_edges()
	return ""


static func _parse_csv_gids(csv: String, cols: int, rows: int) -> Array:
	var cleaned := csv.replace("\r", "").strip_edges()
	var parts: PackedStringArray = cleaned.split(",", false)
	## Also split newlines that may stick to numbers.
	var nums: Array[int] = []
	for p in parts:
		var t := p.strip_edges()
		if t.is_empty():
			continue
		## Handle "123\n456" fragments if split only on comma left newlines in token.
		for line in t.split("\n", false):
			var s := line.strip_edges()
			if s.is_empty():
				continue
			nums.append(int(s))
	var gids: Array = []
	var i := 0
	for y in rows:
		var row: Array[int] = []
		for x in cols:
			var v := 0
			if i < nums.size():
				v = nums[i]
			i += 1
			row.append(v)
		gids.append(row)
	return gids


static func _extract_objects(xml: String) -> Array:
	var out: Array = []
	var re := RegEx.create_from_string("(?s)<object\\s+([^>]*?)(?:/>|>(.*?)</object>)")
	var ms := re.search_all(xml)
	for m in ms:
		var attrs := String(m.get_string(1))
		var body := ""
		if m.get_group_count() >= 2:
			body = String(m.get_string(2))
		var obj := {
			"name": _attr_str(attrs, "name"),
			"x": _attr_float(attrs, "x"),
			"y": _attr_float(attrs, "y"),
		}
		## Properties: prefer nested, also allow type on object attributes via name.
		obj["type"] = _prop_in(body, "type")
		obj["visual"] = _prop_in(body, "visual")
		obj["line"] = _prop_in(body, "line")
		obj["open"] = _prop_in(body, "open")
		obj["npc_id"] = _prop_in(body, "npc_id")
		if str(obj["type"]).is_empty() and str(obj["name"]).to_lower() in ["spawn", "exit"]:
			obj["type"] = str(obj["name"]).to_lower()
		out.append(obj)
	return out


static func _attr_str(attrs: String, key: String) -> String:
	var re := RegEx.create_from_string(key + "=\"([^\"]*)\"")
	var m := re.search(attrs)
	if m:
		return String(m.get_string(1))
	return ""


static func _attr_float(attrs: String, key: String) -> float:
	var s := _attr_str(attrs, key)
	if s.is_empty():
		return 0.0
	return float(s)


static func _prop_in(body: String, key: String) -> String:
	if body.is_empty():
		return ""
	var re := RegEx.create_from_string(
		"<property\\s+name=\"" + key + "\"\\s+value=\"([^\"]*)\""
	)
	var m := re.search(body)
	if m:
		return String(m.get_string(1))
	return ""

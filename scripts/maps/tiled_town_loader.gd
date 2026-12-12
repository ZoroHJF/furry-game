class_name TiledTownLoader
extends RefCounted
## Load outdoor town from map/furry_tiled/main_town.tmx.


const TileIds = preload("res://scripts/maps/tile_ids.gd")

const TOWN_TMX := "res://map/furry_tiled/main_town.tmx"
const TILE_TSX_FIRSTGID := 348
const CHAR_TSX_FIRSTGID := 1196
const PROP_TSX_FIRSTGID := 1
const ATLAS_COLS := 16
const CHAR_ATLAS_COLS := 56
const TILE := 32

const PROPS_TSX := "res://map/royal_keep/royal_keep_tileset_v1.1/tiled/royal_keep_props.tsx"
const PROPS_JSON := "res://map/royal_keep/royal_keep_tileset_v1.1/props/props.json"
const CHARS_TSX := "res://map/royal_keep/royal_keep_tileset_v1.1/tiled/royal_keep_characters.tsx"

## Layers that block walking when a tile is present.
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

const DEFAULT_SPAWN := Vector2i(34, 44)
const CAT_LINE := "今天城里挺安静，井边的水也清。"

## local_id -> {name, path, fw, fh, frames:[{path, ms}]}
static var _prop_meta: Dictionary = {}
static var _prop_loaded := false
## local_id -> [{atlas: Vector2i, ms: int}, ...]
static var _char_anims: Dictionary = {}
static var _char_loaded := false


static func has_town() -> bool:
	return ResourceLoader.exists(TOWN_TMX) or FileAccess.file_exists(TOWN_TMX)


static func load_town() -> Dictionary:
	if not has_town():
		return {}
	var abs_path := ProjectSettings.globalize_path(TOWN_TMX)
	var txt := FileAccess.get_file_as_string(abs_path)
	if txt.is_empty():
		var f := FileAccess.open(TOWN_TMX, FileAccess.READ)
		if f:
			txt = f.get_as_text()
	if txt.is_empty():
		push_warning("TiledTownLoader: empty main_town.tmx")
		return {}
	return _parse(txt)


static func _parse(xml: String) -> Dictionary:
	var cols := _map_dim(xml, "width")
	var rows := _map_dim(xml, "height")
	if cols <= 0 or rows <= 0:
		push_warning("TiledTownLoader: bad map size")
		return {}

	var ground: Array = []
	var solid: Array = []
	for y in rows:
		var grow: Array[int] = []
		var srow: Array[bool] = []
		for x in cols:
			grow.append(TileIds.GRASS)
			srow.append(false)
		ground.append(grow)
		solid.append(srow)

	var tiled_layers: Array = []
	for layer_name in PAINT_LAYERS:
		var csv := _extract_layer_csv(xml, layer_name)
		if csv.is_empty():
			continue
		var gids: Array = _parse_csv_gids(csv, cols, rows)
		var cells: Array = []
		var block := bool(SOLID_LAYERS.get(layer_name, false))
		for y in rows:
			for x in cols:
				var gid: int = int(gids[y][x])
				if gid <= 0:
					continue
				if gid >= TILE_TSX_FIRSTGID and gid < CHAR_TSX_FIRSTGID:
					var local_id := gid - TILE_TSX_FIRSTGID
					var atlas := Vector2i(local_id % ATLAS_COLS, int(local_id / ATLAS_COLS))
					cells.append({"x": x, "y": y, "atlas": atlas})
					if block:
						solid[y][x] = true
					if layer_name == "cobble":
						ground[y][x] = TileIds.COBBLE
					elif layer_name == "dirt":
						ground[y][x] = TileIds.DIRT
					elif layer_name == "water":
						ground[y][x] = TileIds.WATER
				elif block:
					solid[y][x] = true
		if not cells.is_empty():
			tiled_layers.append({"name": layer_name, "cells": cells})

	_ensure_prop_meta()
	_ensure_char_anims()

	var doors: Dictionary = {}
	var warps: Dictionary = {}
	var npcs: Array = []
	var talks: Dictionary = {}
	var things_visual: Array = []
	var lights: Array = []
	var spawn := DEFAULT_SPAWN

	## doors / warps: cover every cell under the rectangle (e.g. 64x32 → two cells).
	## Tile objects on doors without type=door/warp are visuals only (e.g. chimney smoke):
	## no solid, not registered as doors, drawn above things.
	for obj in _extract_objectgroup(xml, "doors"):
		var otype := str(obj.get("type", "")).to_lower()
		var cover: Array[Vector2i] = _rect_cells(obj, cols, rows)
		if otype == "door":
			var rid := str(obj.get("room_id", ""))
			if rid.is_empty():
				continue
			## Door feel: teleport one cell south of the Tiled rect.
			for cell in cover:
				var shifted := Vector2i(cell.x, cell.y + 1)
				if shifted.x < 0 or shifted.y < 0 or shifted.x >= cols or shifted.y >= rows:
					continue
				doors[shifted] = rid
		elif otype == "warp":
			var dest := str(obj.get("map", ""))
			if dest.is_empty():
				continue
			var wdata := {
				"map": dest,
				"x": int(str(obj.get("spawn_x", "0"))),
				"y": int(str(obj.get("spawn_y", "0"))),
				"dir": str(obj.get("dir", "down")),
			}
			for cell in cover:
				warps[cell] = wdata
		else:
			var deco_gid := int(obj.get("gid", 0))
			if deco_gid <= 0:
				continue
			var deco_vis := _resolve_thing_visual(deco_gid, obj)
			if deco_vis.is_empty():
				continue
			deco_vis["draw_top"] = true
			things_visual.append(deco_vis)

	## things: visuals + collision (footprint if any, else foot cell)
	for obj in _extract_objectgroup(xml, "things"):
		var cell: Vector2i = obj.cell
		var otype := str(obj.get("type", "")).to_lower()
		if otype == "npc" or str(obj.get("npc_id", "")) != "":
			if cell.x < 0 or cell.y < 0 or cell.x >= cols or cell.y >= rows:
				continue
			var npc_id := str(obj.get("npc_id", ""))
			var visual := str(obj.get("visual", "villager-cat"))
			var line := str(obj.get("line", ""))
			if line.is_empty() and npc_id == "demo_cat":
				line = CAT_LINE
			var npc := {"x": cell.x, "y": cell.y, "visual": visual, "line": line}
			if npc_id != "":
				npc["npc_id"] = npc_id
			npcs.append(npc)
			solid[cell.y][cell.x] = true
			var talk: Dictionary = {"line": line}
			if npc_id != "":
				talk["npc_id"] = npc_id
				talk["dialog_id"] = str(obj.get("dialog_id", ""))
			talks[cell] = talk
			continue

		var gid := int(obj.get("gid", 0))
		if otype == "light":
			## Marker rects (no gid) are OK — e.g. window glow on building art.
			var light_kind := str(obj.get("light_kind", "")).to_lower()
			if light_kind.is_empty() and gid > 0:
				light_kind = _light_kind_from_gid(gid)
			if light_kind.is_empty():
				light_kind = "window" if gid <= 0 else "lamp"
			var lw := float(obj.get("w", 0.0))
			var lh := float(obj.get("h", 0.0))
			if lw <= 0.0:
				lw = 16.0
			if lh <= 0.0:
				lh = 16.0
			lights.append({
				"px": float(obj.get("px", 0.0)),
				"py": float(obj.get("py", 0.0)),
				"w": lw,
				"h": lh,
				"kind": light_kind,
				## Tile objects use Tiled foot (bottom); plain rect markers use top-left.
				"anchor": "foot" if gid > 0 else "rect",
			})
		if gid > 0:
			_mark_thing_solid(solid, cols, rows, obj, gid)
			var vis := _resolve_thing_visual(gid, obj)
			if not vis.is_empty():
				things_visual.append(vis)

	## Keep doors/warps reachable (punch door + neighbors; warp cells).
	for cell in doors.keys():
		_clear_solid_cell(solid, cols, rows, cell)
		_clear_solid_cell(solid, cols, rows, Vector2i(cell.x, cell.y + 1))
		_clear_solid_cell(solid, cols, rows, Vector2i(cell.x, cell.y - 1))
		_clear_solid_cell(solid, cols, rows, Vector2i(cell.x - 1, cell.y))
		_clear_solid_cell(solid, cols, rows, Vector2i(cell.x + 1, cell.y))
	for cell in warps.keys():
		_clear_solid_cell(solid, cols, rows, cell)
	for n in npcs:
		var nc := Vector2i(int(n.x), int(n.y))
		if nc.x >= 0 and nc.y >= 0 and nc.x < cols and nc.y < rows:
			solid[nc.y][nc.x] = true
	_clear_solid_cell(solid, cols, rows, spawn)

	return {
		"id": "town",
		"title": "主城",
		"ground": ground,
		"solid": solid,
		"buildings": [],
		"props": [],
		"npcs": npcs,
		"warps": warps,
		"doors": doors,
		"talks": talks,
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


## Rectangle object → all covered cells (Tiled rect uses top-left).
static func _rect_cells(obj: Dictionary, cols: int, rows: int) -> Array[Vector2i]:
	var px := float(obj.get("px", 0.0))
	var py := float(obj.get("py", 0.0))
	var w := maxf(float(obj.get("w", float(TILE))), 1.0)
	var h := maxf(float(obj.get("h", float(TILE))), 1.0)
	var x0 := int(floor(px / float(TILE)))
	var x1 := int(floor((px + w - 1.0) / float(TILE)))
	var y0 := int(floor(py / float(TILE)))
	var y1 := int(floor((py + h - 1.0) / float(TILE)))
	var out: Array[Vector2i] = []
	for y in range(y0, y1 + 1):
		if y < 0 or y >= rows:
			continue
		for x in range(x0, x1 + 1):
			if x < 0 or x >= cols:
				continue
			out.append(Vector2i(x, y))
	if out.is_empty():
		var c: Vector2i = obj.cell
		if c.x >= 0 and c.y >= 0 and c.x < cols and c.y < rows:
			out.append(c)
	return out


static func _mark_thing_solid(solid: Array, cols: int, rows: int, obj: Dictionary, gid: int) -> void:
	var px := float(obj.get("px", 0.0))
	var py := float(obj.get("py", 0.0))
	## Characters / tiles without prop footprint → foot cell only.
	if gid >= CHAR_TSX_FIRSTGID or gid >= TILE_TSX_FIRSTGID:
		var cell: Vector2i = obj.cell
		_mark_foot_solid(solid, cols, rows, cell)
		return
	var local_id := gid - PROP_TSX_FIRSTGID
	var meta: Dictionary = _prop_meta.get(local_id, {})
	var fw := float(meta.get("fw", 0.0))
	var fh := float(meta.get("fh", 0.0))
	if fw >= 8.0 and fh >= 8.0:
		## Footprint box sits on the bottom of the tile object (bottom-left anchor).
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
	_mark_foot_solid(solid, cols, rows, obj.cell)


static func _mark_foot_solid(solid: Array, cols: int, rows: int, cell: Vector2i) -> void:
	if cell.x < 0 or cell.y < 0 or cell.x >= cols or cell.y >= rows:
		return
	solid[cell.y][cell.x] = true


static func _clear_solid_cell(solid: Array, cols: int, rows: int, cell: Vector2i) -> void:
	if cell.x < 0 or cell.y < 0 or cell.x >= cols or cell.y >= rows:
		return
	solid[cell.y][cell.x] = false


static func _resolve_thing_visual(gid: int, obj: Dictionary) -> Dictionary:
	var px := float(obj.get("px", 0.0))
	var py := float(obj.get("py", 0.0))
	if gid >= CHAR_TSX_FIRSTGID:
		var local_id := gid - CHAR_TSX_FIRSTGID
		## Only the animation-root tile id animates; mid-frames stay static.
		var frames: Array = _char_anims.get(local_id, [])
		var cw := float(obj.get("w", 48.0))
		var ch := float(obj.get("h", 64.0))
		if not frames.is_empty():
			return {
				"kind": "char_anim",
				"px": px,
				"py": py,
				"frames": frames,
				"w": cw,
				"h": ch,
			}
		return {
			"kind": "char_atlas",
			"px": px,
			"py": py,
			"atlas": Vector2i(local_id % CHAR_ATLAS_COLS, int(local_id / CHAR_ATLAS_COLS)),
			"w": cw,
			"h": ch,
		}
	if gid >= TILE_TSX_FIRSTGID:
		var local_id2 := gid - TILE_TSX_FIRSTGID
		return {
			"kind": "tile_atlas",
			"px": px,
			"py": py,
			"atlas": Vector2i(local_id2 % ATLAS_COLS, int(local_id2 / ATLAS_COLS)),
			"w": float(obj.get("w", 32.0)),
			"h": float(obj.get("h", 32.0)),
		}
	var local_prop := gid - PROP_TSX_FIRSTGID
	var meta: Dictionary = _prop_meta.get(local_prop, {})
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


static func _ensure_prop_meta() -> void:
	if _prop_loaded:
		return
	_prop_loaded = true
	_prop_meta.clear()
	var tsx_txt := _read_res_text(PROPS_TSX)
	if tsx_txt.is_empty():
		return
	var json_txt := _read_res_text(PROPS_JSON)
	var json_data: Dictionary = {}
	if not json_txt.is_empty():
		var parsed = JSON.parse_string(json_txt)
		if typeof(parsed) == TYPE_DICTIONARY:
			json_data = parsed

	var base_dir := "res://map/royal_keep/royal_keep_tileset_v1.1/tiled/"
	## Images + names
	var re_img := RegEx.create_from_string(
		"(?s)<tile id=\"(\\d+)\"[^>]*>\\s*(?:<properties>\\s*<property name=\"name\" value=\"([^\"]*)\"/>\\s*</properties>\\s*)?<image source=\"([^\"]+)\""
	)
	for m in re_img.search_all(tsx_txt):
		var id := int(m.get_string(1))
		var pname := String(m.get_string(2))
		var src := String(m.get_string(3)).replace("\\", "/")
		var path := (base_dir + src).replace("/tiled/../", "/")
		var fw := 0.0
		var fh := 0.0
		if pname != "" and json_data.has(pname):
			var jm: Dictionary = json_data[pname]
			var fp = jm.get("footprint", null)
			if typeof(fp) == TYPE_ARRAY and fp.size() >= 2:
				fw = float(fp[0])
				fh = float(fp[1])
		_prop_meta[id] = {"name": pname, "path": path, "fw": fw, "fh": fh, "frames": []}

	## Animations on prop tiles (must stay inside one <tile>...</tile>; no cross-tile match).
	var re_anim := RegEx.create_from_string(
		"(?s)<tile id=\"(\\d+)\"[^>]*>(?:(?!</tile>).)*?<animation>(.*?)</animation>"
	)
	var re_frame := RegEx.create_from_string('<frame tileid="(\\d+)" duration="(\\d+)"')
	for m in re_anim.search_all(tsx_txt):
		var id := int(m.get_string(1))
		var body := String(m.get_string(2))
		var frames: Array = []
		for fm in re_frame.search_all(body):
			var fid := int(fm.get_string(1))
			var ms := int(fm.get_string(2))
			var fmeta: Dictionary = _prop_meta.get(fid, {})
			var fpath := str(fmeta.get("path", ""))
			if fpath.is_empty():
				continue
			frames.append({"path": fpath, "ms": ms})
		if frames.size() > 0:
			if not _prop_meta.has(id):
				_prop_meta[id] = {"name": "", "path": str(frames[0].path), "fw": 0.0, "fh": 0.0, "frames": frames}
			else:
				_prop_meta[id]["frames"] = frames
				if str(_prop_meta[id].get("path", "")).is_empty():
					_prop_meta[id]["path"] = str(frames[0].path)


static func _ensure_char_anims() -> void:
	if _char_loaded:
		return
	_char_loaded = true
	_char_anims.clear()
	var tsx_txt := _read_res_text(CHARS_TSX)
	if tsx_txt.is_empty():
		return
	## Character tiles are usually one-line; still forbid crossing </tile>.
	var re_anim := RegEx.create_from_string(
		"(?s)<tile id=\"(\\d+)\"[^>]*>(?:(?!</tile>).)*?<animation>(.*?)</animation>"
	)
	var re_frame := RegEx.create_from_string('<frame tileid="(\\d+)" duration="(\\d+)"')
	for m in re_anim.search_all(tsx_txt):
		var id := int(m.get_string(1))
		var body := String(m.get_string(2))
		var frames: Array = []
		for fm in re_frame.search_all(body):
			var fid := int(fm.get_string(1))
			var ms := int(fm.get_string(2))
			frames.append({
				"atlas": Vector2i(fid % CHAR_ATLAS_COLS, int(fid / CHAR_ATLAS_COLS)),
				"ms": ms,
			})
		if frames.size() > 0:
			_char_anims[id] = frames


static func _read_res_text(path: String) -> String:
	var abs_path := ProjectSettings.globalize_path(path)
	var txt := FileAccess.get_file_as_string(abs_path)
	if txt.is_empty():
		var f := FileAccess.open(path, FileAccess.READ)
		if f:
			txt = f.get_as_text()
	return txt


static func _map_dim(xml: String, attr: String) -> int:
	var re := RegEx.create_from_string("<map[^>]*(?<![a-zA-Z])" + attr + "=\"(\\d+)\"")
	var m := re.search(xml)
	if m:
		return int(m.get_string(1))
	return 0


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
	var nums: Array[int] = []
	for token in cleaned.split(",", false):
		for line in String(token).split("\n", false):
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


static func _extract_objectgroup(xml: String, group_name: String) -> Array:
	var re_group := RegEx.create_from_string(
		"(?s)<objectgroup[^>]*name=\"" + group_name + "\"[^>]*>(.*?)</objectgroup>"
	)
	var gm := re_group.search(xml)
	if gm == null:
		return []
	var body := String(gm.get_string(1))
	var out: Array = []
	var re_obj := RegEx.create_from_string("(?s)<object\\s+([^>]*?)(?:/>|>(.*?)</object>)")
	for m in re_obj.search_all(body):
		var attrs := String(m.get_string(1))
		var inner := ""
		if m.get_group_count() >= 2:
			inner = String(m.get_string(2))
		var px := _attr_float(attrs, "x")
		var py := _attr_float(attrs, "y")
		var w := _attr_float(attrs, "width")
		var h := _attr_float(attrs, "height")
		var gid := int(_attr_str(attrs, "gid"))
		if gid > 0x0FFFFFFF:
			gid = gid & 0x1FFFFFFF
		var cell := Vector2i(int(floor(px / float(TILE))), int(floor(py / float(TILE))))
		if h > float(TILE):
			cell = Vector2i(int(floor(px / float(TILE))), int(floor((py - 1.0) / float(TILE))))
		out.append({
			"name": _attr_str(attrs, "name"),
			"px": px,
			"py": py,
			"w": w,
			"h": h,
			"gid": gid,
			"cell": cell,
			"type": _prop(inner, "type"),
			"room_id": _prop(inner, "room_id"),
			"map": _prop(inner, "map"),
			"spawn_x": _prop(inner, "spawn_x"),
			"spawn_y": _prop(inner, "spawn_y"),
			"dir": _prop(inner, "dir"),
			"npc_id": _prop(inner, "npc_id"),
			"visual": _prop(inner, "visual"),
			"line": _prop(inner, "line"),
			"dialog_id": _prop(inner, "dialog_id"),
			"light_kind": _prop(inner, "light_kind"),
		})
	return out


static func _light_kind_from_gid(gid: int) -> String:
	_ensure_prop_meta()
	var local_id := gid - PROP_TSX_FIRSTGID
	if local_id < 0:
		return "lamp"
	var n := str(_prop_meta.get(local_id, {}).get("name", "")).to_lower()
	if n.ends_with("_1") or n.ends_with("_2") or n.ends_with("_3"):
		n = n.substr(0, n.rfind("_"))
	if n.is_empty():
		return "lamp"
	return n


static func _attr_str(attrs: String, key: String) -> String:
	var re := RegEx.create_from_string("(?<![a-zA-Z])" + key + "=\"([^\"]*)\"")
	var m := re.search(attrs)
	if m:
		return String(m.get_string(1))
	return ""


static func _attr_float(attrs: String, key: String) -> float:
	var s := _attr_str(attrs, key)
	if s.is_empty():
		return 0.0
	return float(s)


static func _prop(inner: String, key: String) -> String:
	if inner.is_empty():
		return ""
	var re := RegEx.create_from_string(
		"<property\\s+name=\"" + key + "\"[^>]*value=\"([^\"]*)\""
	)
	var m := re.search(inner)
	if m:
		return String(m.get_string(1))
	return ""

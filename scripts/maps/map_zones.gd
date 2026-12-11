class_name MapZones
extends RefCounted
## Expand map zone declarations into per-cell tags.
## Zone id strings must match monster spawn_text (e.g. "east 高草" → id "高草").
##
## Declaration shape (in *_data.gd "zones"):
##   { "id": "高草", "rects": [[x0, y0, x1, y1], ...], "cells": [[x, y], ...] }
## rects are inclusive on all edges. Empty rects/cells = placeholder (no tiles yet).


static func cells_of_zone(zone: Dictionary) -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for rect in zone.get("rects", []):
		if typeof(rect) != TYPE_ARRAY and typeof(rect) != TYPE_PACKED_INT32_ARRAY:
			continue
		if rect.size() < 4:
			continue
		var x0 := mini(int(rect[0]), int(rect[2]))
		var x1 := maxi(int(rect[0]), int(rect[2]))
		var y0 := mini(int(rect[1]), int(rect[3]))
		var y1 := maxi(int(rect[1]), int(rect[3]))
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var c := Vector2i(x, y)
				if seen.has(c):
					continue
				seen[c] = true
				out.append(c)
	for cell in zone.get("cells", []):
		var c := _as_cell(cell)
		if c.x < -999999:
			continue
		if seen.has(c):
			continue
		seen[c] = true
		out.append(c)
	return out


static func index_from_zones(zones: Array) -> Dictionary:
	## Vector2i -> Array[String] tags (a cell may belong to several zones).
	var index: Dictionary = {}
	for z in zones:
		if typeof(z) != TYPE_DICTIONARY:
			continue
		var id := str(z.get("id", "")).strip_edges()
		if id.is_empty():
			continue
		for cell in cells_of_zone(z):
			if not index.has(cell):
				index[cell] = []
			var tags: Array = index[cell]
			if not tags.has(id):
				tags.append(id)
	return index


static func cells_with_tag(index: Dictionary, tag: String) -> Dictionary:
	## Vector2i -> true for quick membership (e.g. tall-grass visuals).
	var out: Dictionary = {}
	for cell in index.keys():
		var tags: Array = index[cell]
		if tags.has(tag):
			out[cell] = true
	return out


static func _as_cell(value) -> Vector2i:
	if value is Vector2i:
		return value
	if typeof(value) == TYPE_ARRAY or typeof(value) == TYPE_PACKED_INT32_ARRAY:
		if value.size() >= 2:
			return Vector2i(int(value[0]), int(value[1]))
	return Vector2i(-1000000, -1000000)

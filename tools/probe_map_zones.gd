extends SceneTree
## Headless: MapZones expands rects/cells; east 高草 comes from Tiled tall_grass things.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var MZ = load("res://scripts/maps/map_zones.gd")
	var East = load("res://scripts/maps/east_data.gd")
	var GD = load("res://scripts/data/game_data.gd")
	var ok := true

	var cells: Array = MZ.cells_of_zone({"id": "t", "rects": [[0, 0, 1, 1]]})
	if cells.size() != 4:
		push_error("2x2 rect should be 4 cells, got %d" % cells.size())
		ok = false

	var east: Dictionary = East.build()
	var zones: Array = east.get("zones", [])
	var index: Dictionary = MZ.index_from_zones(zones)
	var tall: Dictionary = MZ.cells_with_tag(index, "高草")
	print("east 高草 cells=%d (from Tiled tall_grass)" % tall.size())
	## No hardcoded rect; empty is OK until the user places grass in the TMX.
	if MZ.cells_with_tag(index, "水面").size() != 0:
		push_error("水面 placeholder should be empty")
		ok = false
	if MZ.cells_with_tag(index, "山洞").size() != 0:
		push_error("山洞 placeholder should be empty")
		ok = false

	var pool: Array = GD.monsters_for_zone("east", "高草")
	if pool.is_empty():
		push_error("monsters_for_zone east 高草 empty")
		ok = false
	else:
		print("高草 pool[0]=%s" % str(pool[0].get("id", "")))

	if east.has("tall"):
		push_error("east_data should export zones, not tall")
		ok = false

	## Zones entry should use cells, not the old fixed rect.
	for z in zones:
		if str(z.get("id")) != "高草":
			continue
		var rects: Array = z.get("rects", [])
		if rects.size() > 0:
			push_error("高草 should not use hardcoded rects anymore")
			ok = false

	if ok:
		print("PROBE_MAP_ZONES: PASS")
		quit(0)
	else:
		print("PROBE_MAP_ZONES: FAIL")
		quit(1)

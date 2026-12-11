extends SceneTree
## Headless: MapZones expands rects; east 高草 = 128 cells; empty 水面/山洞 ok.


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
	if tall.size() != 128:
		push_error("east 高草 expected 128, got %d" % tall.size())
		ok = false
	if not tall.has(Vector2i(24, 32)) or not tall.has(Vector2i(39, 39)):
		push_error("east 高草 corners missing")
		ok = false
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

	if ok:
		print("PROBE_MAP_ZONES: PASS")
		quit(0)
	else:
		print("PROBE_MAP_ZONES: FAIL")
		quit(1)

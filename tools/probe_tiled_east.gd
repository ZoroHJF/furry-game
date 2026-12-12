extends SceneTree
## Headless: Tiled east loads, warp to town, tall grass zone + visuals.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ok := true
	var lines: PackedStringArray = []
	var east: Dictionary = load("res://scripts/maps/east_data.gd").build()
	lines.append("id=%s cols=%s rows=%s tiled=%s" % [
		str(east.get("id")), str(east.get("cols")), str(east.get("rows")),
		str(east.get("use_tiled_town")),
	])
	if not bool(east.get("use_tiled_town", false)):
		ok = false
		lines.append("FAIL expected use_tiled_town")
	if int(east.get("cols", 0)) < 200 or int(east.get("rows", 0)) < 200:
		ok = false
		lines.append("FAIL unexpected size")

	var warps: Dictionary = east.get("warps", {})
	var warp_ok := false
	for cell in warps.keys():
		var w: Dictionary = warps[cell]
		lines.append("warp %s -> %s (%s,%s)" % [str(cell), str(w.get("map")), str(w.get("x")), str(w.get("y"))])
		if str(w.get("map")) == "town" and int(w.get("x")) == 34 and int(w.get("y")) == 44:
			warp_ok = true
	if not warp_ok:
		ok = false
		lines.append("FAIL missing warp to town(34,44)")

	var zones: Array = east.get("zones", [])
	var tall_cells_n := 0
	var has_tall_zone := false
	for z in zones:
		if str(z.get("id")) != "高草":
			continue
		has_tall_zone = true
		if (z.get("rects", []) as Array).size() > 0:
			ok = false
			lines.append("FAIL 高草 must not use hardcoded rects")
		tall_cells_n = (z.get("cells", []) as Array).size()
	if not has_tall_zone:
		ok = false
		lines.append("FAIL missing 高草 zone")
	lines.append("高草 cells from Tiled=%d" % tall_cells_n)

	lines.append("things=%d layers=%d (tall grass authored in Tiled)" % [
		(east.get("tiled_things", []) as Array).size(),
		(east.get("tiled_layers", []) as Array).size(),
	])

	var spawn: Vector2i = east.get("spawn", Vector2i.ZERO)
	lines.append("spawn=%s" % str(spawn))
	if spawn != Vector2i(49, 57):
		ok = false
		lines.append("FAIL spawn should be (49,57)")

	var lights: Array = east.get("tiled_lights", [])
	var brazier_n := 0
	for L in lights:
		if str(L.get("kind")) == "brazier":
			brazier_n += 1
	lines.append("tiled_lights=%d brazier=%d" % [lights.size(), brazier_n])
	if brazier_n < 4:
		ok = false
		lines.append("FAIL expected 4 brazier lights")

	for L in lines:
		print(L)
	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)

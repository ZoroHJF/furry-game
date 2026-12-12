extends SceneTree
## Headless: main_town.tmx drives town doors, east warp, demo_cat, spawn.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var TownData = load("res://scripts/maps/town_data.gd")
	var ok := true
	var lines: PackedStringArray = []

	var town: Dictionary = TownData.build()
	lines.append(
		"town use_tiled=%s size=%dx%d spawn=%s"
		% [str(town.get("use_tiled_town")), int(town.cols), int(town.rows), str(town.spawn)]
	)
	if not bool(town.get("use_tiled_town", false)):
		ok = false
		lines.append("FAIL not using tiled town")
	if int(town.cols) != 70 or int(town.rows) != 50:
		ok = false
		lines.append("FAIL expected 70x50")
	if town.spawn != Vector2i(34, 44):
		ok = false
		lines.append("FAIL spawn want (34,44)")

	var doors: Dictionary = town.doors
	var need_rooms := ["shop", "equip", "church", "castle", "house1", "house2", "house3"]
	var found := {}
	for cell in doors.keys():
		found[str(doors[cell])] = cell
		lines.append("door %s -> %s" % [str(cell), str(doors[cell])])
	for rid in need_rooms:
		if not found.has(rid):
			ok = false
			lines.append("FAIL missing door %s" % rid)

	var warps: Dictionary = town.warps
	var east_cells: Array = []
	for cell in warps.keys():
		var w: Dictionary = warps[cell]
		lines.append("warp %s -> %s" % [str(cell), str(w)])
		if str(w.get("map")) == "east" and int(w.get("x")) == 49 and int(w.get("y")) == 55:
			east_cells.append(cell)
			if bool(town.solid[cell.y][cell.x]):
				ok = false
				lines.append("FAIL east warp solid %s" % str(cell))
	## 64x32 rect should cover two cells (34,45) and (35,45).
	if east_cells.size() < 2:
		ok = false
		lines.append("FAIL east warp should cover >=2 cells, got %d" % east_cells.size())
	else:
		lines.append("east warp cells=%s" % str(east_cells))

	var anim_n := 0
	var prop_anim_n := 0
	var char_anim_n := 0
	var draw_top_n := 0
	var smoke_top_n := 0
	for th in town.get("tiled_things", []):
		var k := str(th.get("kind", ""))
		if k == "prop_anim":
			anim_n += 1
			prop_anim_n += 1
		elif k == "char_anim":
			anim_n += 1
			char_anim_n += 1
		if bool(th.get("draw_top", false)):
			draw_top_n += 1
			var frames: Array = th.get("frames", [])
			if frames.size() > 0 and str(frames[0].get("path", "")).contains("smoke"):
				smoke_top_n += 1
	lines.append("animated_things=%d (prop=%d char=%d)" % [anim_n, prop_anim_n, char_anim_n])
	lines.append("draw_top=%d smoke_top=%d" % [draw_top_n, smoke_top_n])
	if anim_n < 1:
		ok = false
		lines.append("FAIL expected some prop/char animations")
	## Cross-tile regex used to mark hundreds of static props as animated.
	if prop_anim_n > 40:
		ok = false
		lines.append("FAIL too many prop_anim (%d); likely false matches" % prop_anim_n)
	if smoke_top_n < 1:
		ok = false
		lines.append("FAIL expected chimney smoke on doors layer (draw_top)")

	var cat_ok := false
	for n in town.npcs:
		lines.append("npc %s" % str(n))
		if str(n.get("npc_id")) == "demo_cat" and str(n.get("visual")) == "villager-cat":
			cat_ok = true
			var c := Vector2i(int(n.x), int(n.y))
			var talk = town.talks.get(c, {})
			if typeof(talk) != TYPE_DICTIONARY or str(talk.get("npc_id")) != "demo_cat":
				ok = false
				lines.append("FAIL demo_cat talks")
	if not cat_ok:
		ok = false
		lines.append("FAIL demo_cat npc")

	if (town.get("tiled_layers", []) as Array).is_empty():
		ok = false
		lines.append("FAIL no tiled_layers")
	else:
		lines.append("tiled_layers=%d things=%d" % [
			(town.tiled_layers as Array).size(),
			(town.get("tiled_things", []) as Array).size(),
		])

	## Spawn cell walkable.
	if bool(town.solid[44][34]):
		ok = false
		lines.append("FAIL spawn cell solid")

	for L in lines:
		print(L)
	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)

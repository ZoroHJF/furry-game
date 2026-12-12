extends SceneTree
## Headless: town doors map to RoomData (supports Tiled main_town positions).


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var TownData = load("res://scripts/maps/town_data.gd")
	var RoomData = load("res://scripts/maps/room_data.gd")
	var ArtCatalog = load("res://scripts/presentation/art_catalog.gd")
	var ok := true
	var lines: PackedStringArray = []

	var town: Dictionary = TownData.build()
	var doors: Dictionary = town.doors
	var solid: Array = town.solid
	var expected := ["shop", "equip", "church", "castle", "house1", "house2", "house3"]
	var found: Dictionary = {}
	for cell in doors.keys():
		var rid := str(doors[cell])
		found[rid] = cell
		lines.append("door %s -> %s" % [str(cell), rid])
		if bool(solid[cell.y][cell.x]):
			ok = false
			lines.append("FAIL door cell solid %s" % str(cell))
		var room: Dictionary = RoomData.build(rid)
		if room.is_empty() or int(room.get("cols", 0)) <= 0:
			ok = false
			lines.append("FAIL RoomData.build(%s) empty" % rid)
		else:
			lines.append("room %s spawn=%s" % [rid, str(room.get("spawn", ""))])

	for rid in expected:
		if not found.has(rid):
			ok = false
			lines.append("FAIL missing door %s" % rid)

	## Legacy building art still on disk (used by old fallback / indoor props).
	for visual in ["shop", "equip", "church", "castle", "house", "house-b", "house-c"]:
		var path: String = ArtCatalog.building_path(visual)
		if path.is_empty() or ArtCatalog.load_texture(path) == null:
			ok = false
			lines.append("FAIL legacy building art %s" % visual)
		else:
			lines.append("legacy art ok %s -> %s" % [visual, path.get_file()])

	for L in lines:
		print(L)
	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)

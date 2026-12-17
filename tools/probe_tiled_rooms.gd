extends SceneTree
## Headless: seven indoor TMX rooms load with exit/spawn/npc and RK cells.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var RoomData = load("res://scripts/maps/room_data.gd")
	var TiledRoomLoader = load("res://scripts/maps/tiled_room_loader.gd")
	var ok := true
	var lines: PackedStringArray = []

	var ids := ["shop", "equip", "church", "castle", "house1", "house2", "house3"]
	for id in ids:
		if not TiledRoomLoader.has_room(id):
			ok = false
			lines.append("FAIL missing tmx %s" % id)
			continue
		var data: Dictionary = RoomData.build(id)
		lines.append(
			"%s cols=%s rows=%s spawn=%s indoor=%s rk=%s cells=%s npcs=%s props=%s warps=%s"
			% [
				id,
				str(data.get("cols")),
				str(data.get("rows")),
				str(data.get("spawn")),
				str(data.get("indoor")),
				str(data.get("use_royal_keep_ground")),
				str((data.get("tiled_cells", []) as Array).size()),
				str((data.get("npcs", []) as Array).size()),
				str((data.get("props", []) as Array).size()),
				str((data.get("warps", {}) as Dictionary).size()),
			]
		)
		if not bool(data.get("use_royal_keep_ground", false)):
			ok = false
			lines.append("FAIL %s not from Tiled RK path" % id)
		if int(data.get("cols", 0)) <= 0:
			ok = false
			lines.append("FAIL %s bad size" % id)
		var warps: Dictionary = data.get("warps", {})
		if warps.is_empty():
			ok = false
			lines.append("FAIL %s no exit warp" % id)
		else:
			var leave_ok := false
			for k in warps.keys():
				if str(warps[k].get("map", "")) == "__leave__":
					leave_ok = true
					var cell: Vector2i = k
					if bool(data.solid[cell.y][cell.x]):
						ok = false
						lines.append("FAIL %s exit solid" % id)
			if not leave_ok:
				ok = false
				lines.append("FAIL %s exit not __leave__" % id)
		if (data.get("tiled_cells", []) as Array).size() < 20:
			ok = false
			lines.append("FAIL %s too few tiled_cells" % id)

	## Shop should have clerk + shelves.
	var shop: Dictionary = RoomData.build("shop")
	if (shop.get("npcs", []) as Array).size() < 1:
		ok = false
		lines.append("FAIL shop npc")
	else:
		var n: Dictionary = shop.npcs[0]
		lines.append("shop npc visual=%s open=%s" % [str(n.get("visual")), str(n.get("open"))])
		if str(n.get("visual")) != "town_tiger" or str(n.get("open")) != "shop":
			ok = false
			lines.append("FAIL shop clerk open")

	for L in lines:
		print(L)
	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)

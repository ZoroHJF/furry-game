extends SceneTree
## Diagnose whether door cells / approach tiles are blocked by footprint solid.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var TownData = load("res://scripts/maps/town_data.gd")
	var town: Dictionary = TownData.build()
	var solid: Array = town.solid
	var doors: Dictionary = town.doors
	var cols: int = int(town.cols)
	var rows: int = int(town.rows)

	print("town %dx%d tiled=%s" % [cols, rows, str(town.get("use_tiled_town"))])
	var all_ok := true
	for cell in doors.keys():
		var rid := str(doors[cell])
		var door_solid := bool(solid[cell.y][cell.x])
		var neigh := {
			"up": Vector2i(cell.x, cell.y - 1),
			"down": Vector2i(cell.x, cell.y + 1),
			"left": Vector2i(cell.x - 1, cell.y),
			"right": Vector2i(cell.x + 1, cell.y),
		}
		var parts: PackedStringArray = []
		parts.append("DOOR %s @%s solid=%s" % [rid, str(cell), str(door_solid)])
		var walk_n := 0
		for dir in neigh.keys():
			var n: Vector2i = neigh[dir]
			var blocked := true
			if n.x >= 0 and n.y >= 0 and n.x < cols and n.y < rows:
				blocked = bool(solid[n.y][n.x])
			var mark := "BLOCK" if blocked else "ok"
			if not blocked:
				walk_n += 1
			parts.append("  %s %s %s" % [dir, str(n), mark])
		## Can stand on door? Can stand south and face north into door?
		var can_step_on := not door_solid
		var south: Vector2i = Vector2i(cell.x, cell.y + 1)
		var can_approach_south := false
		if south.y < rows and south.x >= 0 and south.x < cols:
			can_approach_south = not bool(solid[south.y][south.x])
		var ok_door := can_step_on and can_approach_south
		parts.append(
			"  verdict step_on=%s approach_south=%s any_walk_neighbor=%d => %s"
			% [str(can_step_on), str(can_approach_south), walk_n, ("OK" if ok_door else "LIKELY_BLOCKED")]
		)
		for p in parts:
			print(p)
		print("")
		if not ok_door:
			all_ok = false
	print("RESULT: %s" % ("PASS" if all_ok else "FAIL"))
	quit(0 if all_ok else 1)

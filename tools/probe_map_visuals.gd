extends SceneTree
## Headless: map data uses visual/monster_id; ArtCatalog resolves textures.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var art = load("res://scripts/presentation/art_catalog.gd")
	var town = load("res://scripts/maps/town_data.gd")
	var east = load("res://scripts/maps/east_data.gd")
	var room = load("res://scripts/maps/room_data.gd")
	var ok := true
	var notes: PackedStringArray = []

	var t: Dictionary = town.build()
	ok = _check_list("town.buildings", t.get("buildings", []), "building", art, notes) and ok
	ok = _check_list("town.props", t.get("props", []), "prop", art, notes) and ok
	ok = _check_list("town.npcs", t.get("npcs", []), "npc", art, notes) and ok

	var e: Dictionary = east.build()
	ok = _check_list("east.buildings", e.get("buildings", []), "building", art, notes) and ok
	ok = _check_list("east.props", e.get("props", []), "prop", art, notes) and ok
	ok = _check_list("east.npcs", e.get("npcs", []), "npc", art, notes) and ok

	for rid in ["shop", "equip", "church", "castle", "house1"]:
		var r: Dictionary = room.build(rid)
		ok = _check_list("room.%s.npcs" % rid, r.get("npcs", []), "npc", art, notes) and ok
		ok = _check_list("room.%s.props" % rid, r.get("props", []), "prop", art, notes) and ok

	if art.load_texture(art.wall_h_path()) == null or art.load_texture(art.wall_v_path()) == null:
		ok = false
		notes.append("FAIL town walls")

	if ok:
		print("PROBE_MAP_VISUALS: PASS")
		for line in notes:
			print(line)
		quit(0)
	else:
		print("PROBE_MAP_VISUALS: FAIL")
		for line in notes:
			print(line)
		quit(1)


func _check_list(label: String, rows: Array, kind: String, art, notes: PackedStringArray) -> bool:
	var ok := true
	for row in rows:
		if typeof(row) != TYPE_DICTIONARY:
			continue
		if str(row.get("tex", "")).begins_with("res://"):
			ok = false
			notes.append("FAIL %s full tex path %s" % [label, str(row.get("tex"))])
		var entry: Dictionary = row.duplicate()
		entry["visual_kind"] = kind
		var path: String = art.map_entry_path(entry)
		if path.is_empty() or art.load_texture(path) == null:
			ok = false
			notes.append("FAIL %s resolve %s" % [label, str(row)])
		else:
			notes.append("ok %s -> %s" % [label, path.get_file()])
	return ok

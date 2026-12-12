extends SceneTree
## Headless B2: town pilot rect paints Royal Keep terrains; warps/solid untouched.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ArtCatalog = load("res://scripts/presentation/art_catalog.gd")
	var TownData = load("res://scripts/maps/town_data.gd")
	var RoyalKeepPilot = load("res://scripts/maps/royal_keep_pilot.gd")
	var TileIds = load("res://scripts/maps/tile_ids.gd")
	var ok := true
	var lines: PackedStringArray = []

	var ts: TileSet = ArtCatalog.load_royal_keep_tileset(false)
	if ts == null:
		print("RESULT: FAIL")
		print("TileSet missing")
		quit(1)
		return

	var town: Dictionary = TownData.build()
	var ground: Array = town.ground
	var solid: Array = town.solid
	var warps: Dictionary = town.warps
	var cols: int = int(town.cols)
	var rows: int = int(town.rows)

	## Snapshot solid + warps for a few pilot cells before paint.
	var gate := Vector2i(35, 44)
	var corridor := Vector2i(35, 40)
	var grass_side := Vector2i(30, 38)
	var solid_gate_before: bool = solid[gate.y][gate.x]
	var solid_corridor_before: bool = solid[corridor.y][corridor.x]
	var had_warp: bool = warps.has(gate)
	lines.append("gate warp=%s solid=%s" % [str(had_warp), str(solid_gate_before)])
	if not had_warp:
		ok = false
		lines.append("FAIL expected south-gate warp at 35,44")
	if solid_gate_before:
		ok = false
		lines.append("FAIL gate cell should be walkable")

	var legacy := TileMapLayer.new()
	legacy.tile_set = TileSet.new()
	legacy.tile_set.tile_size = Vector2i(32, 32)
	## Minimal legacy source so erase_cell is meaningful after set_cell.
	var atlas := TileSetAtlasSource.new()
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.5, 0.2, 1))
	atlas.texture = ImageTexture.create_from_image(img)
	atlas.texture_region_size = Vector2i(32, 32)
	atlas.create_tile(Vector2i(0, 0))
	legacy.tile_set.add_source(atlas, 0)
	for y in range(RoyalKeepPilot.TOWN_Y0, RoyalKeepPilot.TOWN_Y1 + 1):
		for x in range(RoyalKeepPilot.TOWN_X0, RoyalKeepPilot.TOWN_X1 + 1):
			legacy.set_cell(Vector2i(x, y), 0, Vector2i(0, 0))

	var rk := TileMapLayer.new()
	rk.tile_set = ts
	rk.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var stats: Dictionary = RoyalKeepPilot.paint_town_pilot(legacy, rk, ground, cols, rows, solid)
	lines.append("stats %s" % str(stats))
	if not bool(stats.get("ok", false)):
		ok = false
		lines.append("FAIL paint_town_pilot ok=false")
	if int(stats.get("cells", 0)) < 20:
		ok = false
		lines.append("FAIL expected many pilot cells")
	if int(stats.get("cobble", 0)) < 8:
		ok = false
		lines.append("FAIL expected cobble cells in corridor/plaza")

	## Used cells on RK layer.
	var used := rk.get_used_cells()
	lines.append("rk used_cells=%d" % used.size())
	if used.size() < int(stats.get("cells", 0)):
		## Terrain connect may leave some empty if peering fails; allow small slack.
		if used.size() < int(stats.get("cells", 0)) - 4:
			ok = false
			lines.append("FAIL RK layer under-painted")

	if not used.has(corridor) and not used.has(gate):
		ok = false
		lines.append("FAIL corridor/gate missing on RK layer")

	## Legacy cells in pilot should be cleared.
	var legacy_left := 0
	for y in range(RoyalKeepPilot.TOWN_Y0, RoyalKeepPilot.TOWN_Y1 + 1):
		for x in range(RoyalKeepPilot.TOWN_X0, RoyalKeepPilot.TOWN_X1 + 1):
			if legacy.get_cell_source_id(Vector2i(x, y)) != -1:
				legacy_left += 1
	lines.append("legacy cells left in pilot=%d" % legacy_left)
	if legacy_left > int(stats.get("skipped", 0)) + 2:
		ok = false
		lines.append("FAIL legacy ground not erased under pilot")

	## Mapping sanity.
	if RoyalKeepPilot.tile_id_to_terrain(TileIds.COBBLE) != RoyalKeepPilot.T_COBBLE:
		ok = false
		lines.append("FAIL cobble terrain map")
	if RoyalKeepPilot.tile_id_to_terrain(TileIds.GRASS) != RoyalKeepPilot.T_MEADOW:
		ok = false
		lines.append("FAIL grass terrain map")

	## Logic unchanged after paint (we never wrote solid/warps).
	if bool(solid[gate.y][gate.x]) != solid_gate_before:
		ok = false
		lines.append("FAIL solid gate mutated")
	if bool(solid[corridor.y][corridor.x]) != solid_corridor_before:
		ok = false
		lines.append("FAIL solid corridor mutated")
	if warps.has(gate) != had_warp:
		ok = false
		lines.append("FAIL warps mutated")

	## Side grass in AABB should map to meadow when ground is grass.
	var side_tid: int = int(ground[grass_side.y][grass_side.x])
	lines.append("side cell %s tile=%d" % [str(grass_side), side_tid])

	var rect: Rect2i = RoyalKeepPilot.pilot_rect()
	lines.append("pilot rect=%s" % str(rect))
	if rect.position != Vector2i(28, 36) or rect.size != Vector2i(16, 9):
		ok = false
		lines.append("FAIL unexpected pilot rect")

	legacy.free()
	rk.free()

	for L in lines:
		print(L)
	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)

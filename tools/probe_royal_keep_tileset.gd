extends SceneTree
## Headless B1: Royal Keep TileSet loads from assets/, 32px, terrains, atlas Nearest project default.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ArtCatalog = load("res://scripts/presentation/art_catalog.gd")
	var ok := true
	var lines: PackedStringArray = []

	var path: String = ArtCatalog.royal_keep_tileset_path(false)
	var path_baked: String = ArtCatalog.royal_keep_tileset_path(true)
	lines.append("tileset path=%s" % path)
	lines.append("baked path=%s" % path_baked)

	if not ResourceLoader.exists(path):
		ok = false
		lines.append("FAIL missing %s" % path)
	if not ResourceLoader.exists(path_baked):
		ok = false
		lines.append("FAIL missing %s" % path_baked)

	var atlas_path: String = ArtCatalog.royal_keep_atlas_path(false)
	var atlas: Texture2D = ArtCatalog.load_texture(atlas_path)
	if atlas == null:
		ok = false
		lines.append("FAIL atlas texture null: %s" % atlas_path)
	else:
		lines.append("atlas size=%dx%d" % [atlas.get_width(), atlas.get_height()])
		if atlas.get_width() < 32 or atlas.get_height() < 32:
			ok = false
			lines.append("FAIL atlas too small")

	var ts: TileSet = ArtCatalog.load_royal_keep_tileset(false)
	if ts == null:
		ok = false
		lines.append("FAIL load_royal_keep_tileset returned null")
	else:
		lines.append("tile_size=%s" % str(ts.tile_size))
		if ts.tile_size != Vector2i(32, 32):
			ok = false
			lines.append("FAIL expected tile_size 32x32")
		var src_count := ts.get_source_count()
		lines.append("source_count=%d" % src_count)
		if src_count < 1:
			ok = false
			lines.append("FAIL no atlas sources")
		else:
			var sid := ts.get_source_id(0)
			var src = ts.get_source(sid)
			if src is TileSetAtlasSource:
				var atlas_src := src as TileSetAtlasSource
				lines.append("atlas_region=%s" % str(atlas_src.texture_region_size))
				if atlas_src.texture_region_size != Vector2i(32, 32):
					ok = false
					lines.append("FAIL atlas region not 32x32")
				if atlas_src.texture == null:
					ok = false
					lines.append("FAIL atlas source texture null")
				## Spot-check a named grass tile via custom data if present.
				var has_name_layer := false
				for li in ts.get_custom_data_layers_count():
					if str(ts.get_custom_data_layer_name(li)) == "name":
						has_name_layer = true
						break
				lines.append("custom_data_name_layer=%s" % str(has_name_layer))
				if not has_name_layer:
					ok = false
					lines.append("FAIL missing custom_data layer 'name'")
			else:
				ok = false
				lines.append("FAIL source 0 is not TileSetAtlasSource")

		var terrain_sets := ts.get_terrain_sets_count()
		lines.append("terrain_sets=%d" % terrain_sets)
		if terrain_sets < 1:
			ok = false
			lines.append("FAIL expected at least one terrain set")
		else:
			var terrains := ts.get_terrains_count(0)
			lines.append("terrains_in_set0=%d" % terrains)
			## Pack documents 8 grounds (dgrass..wall).
			if terrains < 8:
				ok = false
				lines.append("FAIL expected >=8 terrains in set 0")

	var ts_baked: TileSet = ArtCatalog.load_royal_keep_tileset(true)
	if ts_baked == null:
		ok = false
		lines.append("FAIL baked tileset null")
	else:
		lines.append("baked tile_size=%s sources=%d" % [str(ts_baked.tile_size), ts_baked.get_source_count()])

	## Project default canvas texture filter should be Nearest (0) for pixel art.
	var filter_default := int(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter", -1))
	lines.append("project default_texture_filter=%d (0=Nearest)" % filter_default)
	if filter_default != 0:
		ok = false
		lines.append("FAIL expected default_texture_filter=0 (Nearest)")

	## Smoke: assign TileSet to a throwaway layer (no paint / no field_world change).
	if ts != null:
		var layer := TileMapLayer.new()
		layer.tile_set = ts
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if layer.tile_set == null:
			ok = false
			lines.append("FAIL TileMapLayer.tile_set assign failed")
		else:
			lines.append("TileMapLayer assign OK filter=NEAREST")
		layer.free()

	for L in lines:
		print(L)
	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)

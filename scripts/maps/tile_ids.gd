class_name TileIds
extends RefCounted
## Logical ground tile ids. Texture paths live in ArtCatalog.


const GRASS := 0
const WILD := 1
const COBBLE := 2
const DIRT := 3
const WATER := 4
const WOOD := 5

const _Art = preload("res://scripts/presentation/art_catalog.gd")


static func path(tile_id: int) -> String:
	return _Art.tile_path(tile_id)


static func texture(tile_id: int) -> Texture2D:
	return _Art.load_texture(_Art.tile_path(tile_id))

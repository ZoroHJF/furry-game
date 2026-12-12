class_name RoyalKeepProps
extends RefCounted
## B3: Royal Keep prop/building metadata (origin / footprint) and visual remaps.
## Collision stays on map grid; this only affects sprites.


const _Art = preload("res://scripts/presentation/art_catalog.gd")
const RoyalKeepPilot = preload("res://scripts/maps/royal_keep_pilot.gd")

const PROPS_JSON := "res://assets/props/royal_keep/props.json"
const PROP_ROOT := "res://assets/props/royal_keep/"

## Town visual id → Royal Keep prop id (filename stem).
const BUILDING_REMAP := {
	"castle": "keep",
	"church": "chapel",
	"house": "house_gable_slate",
	"house-b": "house_gable_plum",
	"house-c": "cottage_tile",
	"shop": "inn",
	"equip": "smithy",
	"well": "well",
}

const PROP_REMAP := {
	"lamp": "lantern_post",
	"bench": "bench",
	"well": "well",
}

static var _meta: Dictionary = {} # id -> {group, origin, size, footprint?}
static var _loaded := false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_meta.clear()
	if not FileAccess.file_exists(PROPS_JSON) and not ResourceLoader.exists(PROPS_JSON):
		push_warning("Royal Keep props.json missing: %s" % PROPS_JSON)
		return
	var abs_path := ProjectSettings.globalize_path(PROPS_JSON)
	var txt := FileAccess.get_file_as_string(abs_path)
	if txt.is_empty():
		## Fallback via res load as text not available; try JSON file read.
		var f := FileAccess.open(PROPS_JSON, FileAccess.READ)
		if f:
			txt = f.get_as_text()
	if txt.is_empty():
		push_warning("Royal Keep props.json empty")
		return
	var data = JSON.parse_string(txt)
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("Royal Keep props.json parse failed")
		return
	_meta = data


static func meta_of(prop_id: String) -> Dictionary:
	ensure_loaded()
	var m = _meta.get(prop_id, {})
	if typeof(m) == TYPE_DICTIONARY:
		return m
	return {}


static func has_prop_meta(prop_id: String) -> bool:
	return not meta_of(prop_id).is_empty()


static func remap_building_visual(visual_id: String) -> String:
	return str(BUILDING_REMAP.get(visual_id, ""))


static func remap_prop_visual(visual_id: String) -> String:
	return str(PROP_REMAP.get(visual_id, ""))


static func _path_exists(path: String) -> bool:
	return ResourceLoader.exists(path) or FileAccess.file_exists(ProjectSettings.globalize_path(path))


static func texture_path(prop_id: String) -> String:
	ensure_loaded()
	var m: Dictionary = meta_of(prop_id)
	var group := str(m.get("group", ""))
	if group.is_empty():
		for g in ["buildings", "castle", "town", "walls"]:
			var p := "%s%s/%s.png" % [PROP_ROOT, g, prop_id]
			if _path_exists(p):
				return p
		return ""
	var path := "%s%s/%s.png" % [PROP_ROOT, group, prop_id]
	if _path_exists(path):
		return path
	return ""


static func load_texture(prop_id: String) -> Texture2D:
	return _Art.load_texture(texture_path(prop_id))


## Place sprite so props.json origin lands on foot_world. Optional footprint scales to cell box.
## Returns false if texture/meta missing.
static func apply_sprite(
	spr: Sprite2D,
	prop_id: String,
	foot_world: Vector2,
	fit_cells: Vector2i = Vector2i.ZERO
) -> bool:
	var tex: Texture2D = load_texture(prop_id)
	var m: Dictionary = meta_of(prop_id)
	if tex == null or m.is_empty():
		return false
	var origin_v = m.get("origin", [tex.get_width() / 2, tex.get_height()])
	var ox := float(origin_v[0]) if typeof(origin_v) == TYPE_ARRAY and origin_v.size() >= 2 else float(tex.get_width()) * 0.5
	var oy := float(origin_v[1]) if typeof(origin_v) == TYPE_ARRAY and origin_v.size() >= 2 else float(tex.get_height())
	var s := 1.0
	var fp = m.get("footprint", null)
	if fit_cells.x > 0 and fit_cells.y > 0 and typeof(fp) == TYPE_ARRAY and fp.size() >= 2:
		var fw := maxf(1.0, float(fp[0]))
		var fh := maxf(1.0, float(fp[1]))
		var sx := float(fit_cells.x * 32) / fw
		var sy := float(fit_cells.y * 32) / fh
		s = minf(sx, sy)
	spr.texture = tex
	spr.centered = false
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(s, s)
	spr.position = foot_world - Vector2(ox, oy) * s
	spr.z_index = int(foot_world.y)
	return true


static func south_wall_in_pilot(x: int) -> bool:
	## South wall cells inside the B2 pilot X range (gate opening excluded by caller).
	return x >= RoyalKeepPilot.TOWN_X0 and x <= RoyalKeepPilot.TOWN_X1

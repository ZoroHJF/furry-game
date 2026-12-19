class_name ArtCatalog
extends RefCounted
## Single place for gameplay-id → asset path conventions.
## Swap art packs by replacing assets/ and/or adjusting these path helpers.
## Does not own combat, inventory, or story rules.


const HERO_DIR := "res://assets/characters/heroes/"
const NPC_DIR := "res://assets/characters/npc/"
const MONSTER_DIR := "res://assets/characters/monsters/"
const ICON_DIR := "res://assets/icons/"
const TILE_DIR := "res://assets/tiles/"
## Runtime copy of Royal Keep atlas + TileSet (vendor pack stays in map/royal_keep/).
const ROYAL_KEEP_TILE_DIR := "res://assets/tiles/royal_keep/"
const FX_DIR := "res://assets/fx/"
const BUILDING_DIR := "res://assets/buildings/"
const PROP_DIR := "res://assets/props/"
const UI_DIR := "res://assets/ui/"
## Dialogue faces: {id}_{expr}.png. 0 is {id}_0.png. Old {id}-{expr}.png is only a fallback.
const DIALOG_PORTRAIT_DIR := "res://assets/portraits/dialog/"
## Field party HUD faces. 46×46, scaled from dialog {id}_7.png.
const HUD_AVATAR_DIR := "res://assets/portraits/avatar/"
## Party cards, save icons, and gear-bar faces. 106×106, scaled from dialog {id}_1.png.
const CARD_AVATAR_DIR := "res://assets/portraits/avatar/card/"

const _WALK_DIRS := ["down", "up", "right", "left"]
const _WALK_SUFFIXES := ["", "-1", "", "-3"]
const _WALK6_FRAMES := 6

## Map visual ids that live under props/ even when used as "buildings" (e.g. well).
const _BUILDING_IN_PROPS := {
	"well": true,
}

const _TILE_FILES := {
	0: "grass.png", # TileIds.GRASS
	1: "wild.png",
	2: "cobble.png",
	3: "dirt.png",
	4: "water.png",
	5: "wood.png",
}

const _FX_FILES := {
	"jaws-open": "jaws-open.png",
	"jaws-shut": "jaws-shut.png",
	"clam": "clam.png",
	"heart": "heart.png",
	"water-jet": "water-jet.png",
	"water-splash": "water-splash.png",
	"rope": "rope.png",
	"egg": "egg.png",
	"hand": "hand.png",
	"egg-crush": "egg-crush.png",
	"spear": "spear.png",
	"bandaid": "bandaid.png",
}

## Title / HUD UI stems under assets/ui/.
const _UI_FILES := {
	"cover": "cover.png",
	"title-logo": "title-logo.png",
	"title-btn": "title-btn.png",
	"title-btn-on": "title-btn-on.png",
	"title-cloud1": "title-cloud1.png",
	"title-cloud2": "title-cloud2.png",
	"title-cloud3": "title-cloud3.png",
	"title-cloud4": "title-cloud4.png",
	"title-leaf1": "title-leaf1.png",
	"title-leaf2": "title-leaf2.png",
	"title-leaf3": "title-leaf3.png",
	"quest-book": "quest-book.png",
	"menu": "menu.png",
	"leader-flag": "leader-flag.png",
}


static func walk_prefix(member_id: String) -> String:
	match member_id:
		"ray":
			return "ray"
		"shadow":
			return "shadow"
		_:
			return "zoro"


static func walk_frame_paths(member_id: String) -> Dictionary:
	## { "down": [path, ...], "up": ..., "right": ..., "left": ... }
	## Party ids stay on the hero sheets. Anyone else uses npc/walk only.
	## A missing sheet is empty, so an unknown id does not borrow zoro.
	if member_id in ["zoro", "ray", "shadow"]:
		return _hero_walk_frame_paths(walk_prefix(member_id))
	return _npc_walk_frame_paths(member_id)


static func _hero_walk_frame_paths(prefix: String) -> Dictionary:
	var out: Dictionary = {}
	for dir in _WALK_DIRS:
		var six: Array = []
		for i in _WALK6_FRAMES:
			## Zero-padded: legacy 4-frame sheets already use "{id}-{dir}-1/-3.png".
			six.append("%s%s-%s-%02d.png" % [HERO_DIR, prefix, dir, i])
		if _exists(str(six[0])):
			out[dir] = six
			continue
		var frames: Array = []
		for suf in _WALK_SUFFIXES:
			frames.append("%s%s-%s%s.png" % [HERO_DIR, prefix, dir, suf])
		out[dir] = frames
	return out


static func _npc_walk_frame_paths(actor_id: String) -> Dictionary:
	## Consecutive "{id}-{dir}-00.png" frames under npc/walk. Stop at the first gap.
	if actor_id == "":
		return {}
	var down0 := "%swalk/%s-down-00.png" % [NPC_DIR, actor_id]
	if not _exists(down0):
		return {}
	var out: Dictionary = {}
	for dir in _WALK_DIRS:
		var frames: Array = []
		for i in 32:
			var path := "%swalk/%s-%s-%02d.png" % [NPC_DIR, actor_id, dir, i]
			if not _exists(path):
				break
			frames.append(path)
		if not frames.is_empty():
			out[dir] = frames
	return out


static func dialog_portrait_file(actor_id: String, expr: int = 0) -> String:
	## Existing file for this face, or "". Numbered faces prefer {id}_{n}.png, then old {id}-{n}.png.
	## Default (0) is {id}_0.png, then {id}-0.png, then {id}.png, then {id}_1.png.
	## A missing number uses that same default chain.
	## Party bust fallback stays in the dialog box; this only looks in portraits/dialog.
	if actor_id == "":
		return ""
	var n := expr if expr > 0 else 0
	var numbered := _portrait_numbered(actor_id, n)
	if numbered != "":
		return numbered
	if n != 0:
		var zero := _portrait_numbered(actor_id, 0)
		if zero != "":
			return zero
	return _portrait_plain_or_first(actor_id)


## Nose direction of the drawn dialog bust. One row per character.
## A key like "shadow_4" overrides that expression only.
## Missing ids face the camera and are not mirrored.
const PORTRAIT_LOOK := {
	"zoro": "right",
	"ray": "right",
	"shadow": "right",
	"town_baicai": "right",
	"town_bear": "right",
	"town_bull": "right",
	"town_dog": "right",
	"town_dragon": "right",
	"town_fox": "right",
	"town_lion": "right",
	"town_panther": "right",
	"town_shark": "right",
	"town_tiger": "right",
}


static func portrait_should_flip(actor_id: String, expr: int, on_left: bool) -> bool:
	## The left bust should look right, toward the text. The right bust looks left.
	var look := _portrait_look(actor_id, expr)
	if look == "right":
		return not on_left
	if look == "left":
		return on_left
	return false


static func _portrait_look(actor_id: String, expr: int) -> String:
	var specific := "%s_%d" % [actor_id, expr]
	if PORTRAIT_LOOK.has(specific):
		return str(PORTRAIT_LOOK[specific])
	return str(PORTRAIT_LOOK.get(actor_id, ""))


static func _portrait_numbered(actor_id: String, n: int) -> String:
	var under := "%s%s_%d.png" % [DIALOG_PORTRAIT_DIR, actor_id, n]
	if _exists(under):
		return under
	var hyphen := "%s%s-%d.png" % [DIALOG_PORTRAIT_DIR, actor_id, n]
	if _exists(hyphen):
		return hyphen
	return ""


static func _portrait_plain_or_first(actor_id: String) -> String:
	var plain := "%s%s.png" % [DIALOG_PORTRAIT_DIR, actor_id]
	if _exists(plain):
		return plain
	var first := "%s%s_1.png" % [DIALOG_PORTRAIT_DIR, actor_id]
	if _exists(first):
		return first
	return ""


static func hud_avatar_path(member_id: String) -> String:
	## Square face for the top-left field party bar. Empty if this member has none.
	var path := "%s%s.png" % [HUD_AVATAR_DIR, member_id]
	if _exists(path):
		return path
	return ""


static func card_avatar_path(member_id: String) -> String:
	## Shared face for party cards, save icons, and the gear bar. Empty if missing.
	var path := "%s%s.png" % [CARD_AVATAR_DIR, member_id]
	if _exists(path):
		return path
	return ""


static func bust_path(member_id: String) -> String:
	## Square face crop source (battle cards, shop revive, dialog fallback).
	match member_id:
		"ray":
			return HERO_DIR + "ray-bust.png"
		"shadow":
			return HERO_DIR + "shadow-bust.png"
		_:
			return HERO_DIR + "zoro-bust.png"


static func figure_path(member_id: String) -> String:
	## Full front portrait for the party center and the gear doll.
	match member_id:
		"ray":
			return HERO_DIR + "ray-figure.png"
		"shadow":
			return HERO_DIR + "shadow-figure.png"
		_:
			return HERO_DIR + "zoro-figure.png"


static func battle_art_path(member_id: String) -> String:
	match member_id:
		"ray":
			return HERO_DIR + "ray-battle.png"
		"shadow":
			return HERO_DIR + "shadow-battle.png"
		_:
			return HERO_DIR + "zoro-battle.png"


static func monster_art_path(monster_id: String) -> String:
	for ext in ["png", "jpg", "jpeg", "webp"]:
		var path := "%s%s.%s" % [MONSTER_DIR, monster_id, ext]
		if _exists(path):
			return path
	var fallback := MONSTER_DIR + "minotaur.png"
	if _exists(fallback):
		return fallback
	return ""


static func icon_path(item_id: String) -> String:
	## Plain item/gear icon by id. Skill books use skillbook_icon_path(grade).
	var path := "%s%s.png" % [ICON_DIR, item_id]
	if _exists(path):
		return path
	return ""


static func skillbook_icon_path(grade: int) -> String:
	var g := clampi(grade, 1, 4)
	return "%sskillbook%d.png" % [ICON_DIR, g]


static func tile_path(tile_id: int) -> String:
	var file := str(_TILE_FILES.get(tile_id, ""))
	if file.is_empty():
		return ""
	return TILE_DIR + file


static func tile_ids() -> Array:
	return _TILE_FILES.keys()


## Godot TileSet resource for Royal Keep (see docs/ART_ASSETS_PLAN.md B1).
## baked=false: see-through ground edges (multi-layer friendly).
## baked=true: edges painted over grass (single-layer friendly).
static func royal_keep_tileset_path(baked: bool = false) -> String:
	if baked:
		return ROYAL_KEEP_TILE_DIR + "royal_keep_tiles_baked.tres"
	return ROYAL_KEEP_TILE_DIR + "royal_keep_tiles.tres"


static func royal_keep_atlas_path(baked: bool = false) -> String:
	if baked:
		return ROYAL_KEEP_TILE_DIR + "royal_keep_tiles_baked.png"
	return ROYAL_KEEP_TILE_DIR + "royal_keep_tiles.png"


static func load_royal_keep_tileset(baked: bool = false) -> TileSet:
	var path := royal_keep_tileset_path(baked)
	if not _exists(path):
		return null
	var res = load(path)
	if res is TileSet:
		return res as TileSet
	return null


static func fx_path(fx_key: String) -> String:
	var file := str(_FX_FILES.get(fx_key, ""))
	if file.is_empty():
		return ""
	return FX_DIR + file


static func ui_path(ui_key: String) -> String:
	var file := str(_UI_FILES.get(ui_key, ""))
	if file.is_empty():
		return ""
	return UI_DIR + file


static func ui_texture(ui_key: String) -> Texture2D:
	return load_texture(ui_path(ui_key))


static func title_cloud_paths() -> Array:
	return [ui_path("title-cloud1"), ui_path("title-cloud2"), ui_path("title-cloud3"), ui_path("title-cloud4")]


static func title_leaf_paths() -> Array:
	return [ui_path("title-leaf1"), ui_path("title-leaf2"), ui_path("title-leaf3")]


static func building_path(visual_id: String) -> String:
	## Stem only, e.g. "castle", "house-b", "eastkeep". Well resolves under props/.
	if visual_id.is_empty():
		return ""
	if _BUILDING_IN_PROPS.get(visual_id, false):
		return prop_path(visual_id)
	var path := "%s%s.png" % [BUILDING_DIR, visual_id]
	if _exists(path):
		return path
	return ""


static func prop_path(visual_id: String) -> String:
	if visual_id.is_empty():
		return ""
	var path := "%s%s.png" % [PROP_DIR, visual_id]
	if _exists(path):
		return path
	return ""


static func npc_sprite_path(visual_id: String) -> String:
	## Standing field NPC art (not walk frames / bust / battle).
	if visual_id.is_empty():
		return ""
	for ext in ["png", "jpg", "jpeg", "webp"]:
		var path := "%s%s.%s" % [NPC_DIR, visual_id, ext]
		if _exists(path):
			return path
	return ""


static func wall_h_path() -> String:
	return PROP_DIR + "townwall.png"


static func wall_v_path() -> String:
	return PROP_DIR + "townwall-side.png"


static func map_entry_path(entry: Dictionary) -> String:
	## Resolve a building / prop / npc dict to a texture path.
	## Prefer visual / monster_id; keep legacy full `tex` for compatibility.
	var legacy := str(entry.get("tex", ""))
	if legacy.begins_with("res://"):
		return legacy
	var mid := str(entry.get("monster_id", ""))
	if mid != "":
		return monster_art_path(mid)
	var visual := str(entry.get("visual", ""))
	if visual.is_empty() and legacy != "" and not legacy.begins_with("res://"):
		visual = legacy
	if visual.is_empty():
		return ""
	var kind := str(entry.get("visual_kind", entry.get("kind", "")))
	match kind:
		"building":
			return building_path(visual)
		"prop":
			return prop_path(visual)
		"npc", "character":
			return npc_sprite_path(visual)
		_:
			pass
	## Infer by folder probe order when kind omitted.
	var p := building_path(visual)
	if p != "":
		return p
	p = prop_path(visual)
	if p != "":
		return p
	p = npc_sprite_path(visual)
	if p != "":
		return p
	return ""


static func map_entry_texture(entry: Dictionary) -> Texture2D:
	return load_texture(map_entry_path(entry))


static func load_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if not _exists(path):
		return null
	var abs_path := ProjectSettings.globalize_path(path)
	var ext := path.get_extension().to_lower()
	## Raster sources: load pixels directly so a stale .ctex cannot break UI (quest-book).
	if ext in ["png", "jpg", "jpeg", "webp"] and FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	var tex = load(path)
	if tex is Texture2D:
		return tex
	return null


static func _exists(path: String) -> bool:
	return ResourceLoader.exists(path) or FileAccess.file_exists(path)

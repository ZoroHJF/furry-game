class_name ActorVisual
extends RefCounted
## Field / UI visual helpers for party members. No gameplay rules.


const _Art = preload("res://scripts/presentation/art_catalog.gd")


static func load_walk_frames(member_id: String) -> Dictionary:
	## { facing: Array[Texture2D] } — missing files become null slots.
	var paths: Dictionary = _Art.walk_frame_paths(member_id)
	var out: Dictionary = {}
	for dir in paths.keys():
		var list: Array = []
		for p in paths[dir]:
			list.append(_Art.load_texture(str(p)))
		out[dir] = list
	return out


static func walk_frame_index(walk_t: float, frame_sec: float, frame_count: int = 4) -> int:
	## Presentation-only cycle index. Callers pass frame_sec (e.g. Game.WALK_FRAME_SEC).
	var n := maxi(1, frame_count)
	if frame_sec <= 0.0:
		return 0
	return int(walk_t / frame_sec) % n


static func apply_walk_frame(sprite: Sprite2D, frames: Dictionary, facing: String, index: int) -> void:
	if sprite == null:
		return
	var list: Array = frames.get(facing, frames.get("down", []))
	if list.is_empty():
		return
	var tex: Texture2D = list[clampi(index, 0, list.size() - 1)]
	_fit_sprite(sprite, tex)


static func _fit_sprite(sprite: Sprite2D, tex: Texture2D) -> void:
	if sprite == null or tex == null:
		return
	sprite.texture = tex
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# 64x64 canvas leaves 4 px under the feet; +11 matches the player foot baseline.
	var foot_pad := 11.0 if tex.get_height() <= 64 else 8.0
	sprite.offset = Vector2(0, -tex.get_height() * 0.5 + foot_pad)


static func bust_atlas(path: String) -> AtlasTexture:
	## Top-center crop used by party HUD / save cards / battle cards.
	var src: Texture2D = _Art.load_texture(path)
	var atlas := AtlasTexture.new()
	atlas.atlas = src
	if src == null:
		return atlas
	var side := int(round(float(src.get_width()) * 0.78))
	if side > src.get_height():
		side = src.get_height()
	var sx := maxi(0, int(round((src.get_width() - side) / 2.0)))
	atlas.region = Rect2(sx, 0, side, side)
	return atlas


static func bust_atlas_for(member_id: String) -> AtlasTexture:
	## Square top-center crop for small face slots (party list / HUD / save cards).
	return bust_atlas(_Art.bust_path(member_id))


static func bust_texture_for(member_id: String) -> Texture2D:
	## Full front portrait (assets/*-figure.png), no crop — party figure / gear doll.
	return _Art.load_texture(_Art.figure_path(member_id))


static func battle_texture_for(member_id: String) -> Texture2D:
	## Back-view battle stand (assets/*-battle.png).
	return _Art.load_texture(_Art.battle_art_path(member_id))

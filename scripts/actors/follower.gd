extends Node2D
## Map follower for a deployed party member (not the leader / player).

var member_id: String = ""
var facing: String = "down"
var _frames: Dictionary = {}
var _sprite: Sprite2D
var _shadow: Polygon2D


func _ready() -> void:
	_shadow = Polygon2D.new()
	_shadow.z_index = -1
	add_child(_shadow)
	_rebuild_shadow()
	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.centered = true
	add_child(_sprite)


func setup(id: String) -> void:
	member_id = id
	_load_frames()
	apply_frame(0)


func apply_pose(world_pos: Vector2, face: String, frame: int) -> void:
	facing = face if face in ["up", "down", "left", "right"] else "down"
	global_position = world_pos
	z_index = int(world_pos.y)
	apply_frame(frame)


func apply_frame(index: int) -> void:
	if _sprite == null:
		return
	var list: Array = _frames.get(facing, _frames.get("down", []))
	if list.is_empty():
		return
	var tex: Texture2D = list[clampi(index, 0, list.size() - 1)]
	_sprite.texture = tex
	if tex:
		_sprite.offset = Vector2(0, -tex.get_height() * 0.5 + 8.0)


func _load_frames() -> void:
	var prefix := "zoro"
	match member_id:
		"ray":
			prefix = "ray"
		"shadow":
			prefix = "shadow"
		_:
			prefix = "zoro"
	_frames = {
		"down": [
			load("res://assets/characters/%s-down.png" % prefix),
			load("res://assets/characters/%s-down-1.png" % prefix),
			load("res://assets/characters/%s-down.png" % prefix),
			load("res://assets/characters/%s-down-3.png" % prefix),
		],
		"up": [
			load("res://assets/characters/%s-up.png" % prefix),
			load("res://assets/characters/%s-up-1.png" % prefix),
			load("res://assets/characters/%s-up.png" % prefix),
			load("res://assets/characters/%s-up-3.png" % prefix),
		],
		"right": [
			load("res://assets/characters/%s-right.png" % prefix),
			load("res://assets/characters/%s-right-1.png" % prefix),
			load("res://assets/characters/%s-right.png" % prefix),
			load("res://assets/characters/%s-right-3.png" % prefix),
		],
		"left": [
			load("res://assets/characters/%s-left.png" % prefix),
			load("res://assets/characters/%s-left-1.png" % prefix),
			load("res://assets/characters/%s-left.png" % prefix),
			load("res://assets/characters/%s-left-3.png" % prefix),
		],
	}


func _rebuild_shadow() -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * float(i) / 16.0
		pts.append(Vector2(cos(a) * 14.0, sin(a) * 5.0))
	_shadow.polygon = pts
	_shadow.color = Color(0.16, 0.12, 0.08, 0.32)
	_shadow.position = Vector2(0, 10)

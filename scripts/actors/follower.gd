extends Node2D
## Map follower for a deployed party member (not the leader / player).
## Pose is driven by FieldWorld trail data; frames via WalkAnimator.

const _WalkAnimator = preload("res://scripts/presentation/walk_animator.gd")

var member_id: String = ""
var facing: String = "down"
var _walk = null
var _idle_mode := false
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
	_walk = _WalkAnimator.new()
	_walk.bind(_sprite)


func setup(id: String) -> void:
	member_id = id
	if _walk == null:
		_walk = _WalkAnimator.new()
		_walk.bind(_sprite)
	_walk.load_member(member_id)


func apply_pose(world_pos: Vector2, face: String, frame: int) -> void:
	_idle_mode = false
	_place(world_pos, face)
	if _walk:
		_walk.apply_frame(frame)


func apply_pose_phase(world_pos: Vector2, face: String, phase: float) -> void:
	_idle_mode = false
	_place(world_pos, face)
	if _walk:
		_walk.apply_phase(phase)


func apply_idle_pose(world_pos: Vector2, face: String) -> void:
	_idle_mode = true
	_place(world_pos, face)
	if _walk:
		_walk.apply_idle()


func _process(delta: float) -> void:
	if _idle_mode and _walk:
		_walk.tick_idle(delta)


func _place(world_pos: Vector2, face: String) -> void:
	facing = face if face in ["up", "down", "left", "right"] else "down"
	global_position = world_pos
	## Same z band as player so Entities Y-sort works with walls.
	z_index = 0
	if _walk:
		_walk.set_facing(facing)


func apply_frame(index: int) -> void:
	_idle_mode = false
	if _walk:
		_walk.apply_frame(index)


func _rebuild_shadow() -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * float(i) / 16.0
		pts.append(Vector2(cos(a) * 14.0, sin(a) * 5.0))
	_shadow.polygon = pts
	_shadow.color = Color(0.16, 0.12, 0.08, 0.32)
	_shadow.position = Vector2(0, 10)

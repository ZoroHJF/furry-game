extends CharacterBody2D
## Grid-locked walker. Z = interact / advance dialog.

@onready var sprite: Sprite2D = $Sprite
@onready var shadow: Polygon2D = $Shadow
@onready var camera: Camera2D = $Camera2D

var world: Node = null
var cell: Vector2i = Vector2i.ZERO
var facing: String = "down"
var moving: bool = false
var move_t: float = 0.0
var from_pos: Vector2 = Vector2.ZERO
var to_pos: Vector2 = Vector2.ZERO
var walk_t: float = 0.0
var leader_id: String = "zoro"
var _frames: Dictionary = {}


func _ready() -> void:
	_load_frames(leader_id)
	_rebuild_shadow()
	_apply_frame(0)


func setup(field_world: Node, spawn: Vector2i, face: String = "down") -> void:
	world = field_world
	cell = spawn
	facing = face if face in ["up", "down", "left", "right"] else "down"
	moving = false
	move_t = 0.0
	if has_meta("next_cell"):
		remove_meta("next_cell")
	global_position = Game.cell_to_world(spawn)
	z_index = int(global_position.y)
	_snap_camera()
	_apply_frame(0)


func set_leader(id: String) -> void:
	## First deployed member stands on the player cell with their own walk frames.
	var next := id if id != "" else "zoro"
	if next == leader_id and not _frames.is_empty():
		return
	leader_id = next
	_load_frames(leader_id)
	_apply_frame(0)


func _snap_camera() -> void:
	## Map changes teleport the player; smoothing would slide the whole map on screen.
	if camera == null:
		return
	camera.position_smoothing_enabled = false
	camera.reset_smoothing()
	camera.force_update_scroll()
	# Keep smoothing off: grid steps already feel steady without camera drift.


func _physics_process(delta: float) -> void:
	if Game.transitioning:
		return

	if Input.is_action_just_pressed("interact"):
		## Menu / battle consume Z themselves; only field dialog may still use interact.
		if Game.menu_open or Game.in_battle:
			return
		if world and world.has_method("try_interact"):
			world.try_interact(cell, facing)
		return

	if Game.input_blocked():
		return

	if moving:
		move_t += delta / Game.STEP_SEC
		walk_t += delta
		var frame := int(walk_t / Game.WALK_FRAME_SEC) % 4
		_apply_frame(frame)
		if move_t >= 1.0:
			move_t = 1.0
			moving = false
			var from_cell := cell
			if has_meta("next_cell"):
				cell = get_meta("next_cell")
				remove_meta("next_cell")
			global_position = Game.cell_to_world(cell)
			if world and world.has_method("on_player_step_finished"):
				world.on_player_step_finished(from_cell, facing)
			if world and world.has_method("on_player_cell"):
				world.on_player_cell(cell)
			_apply_frame(0)
		else:
			global_position = from_pos.lerp(to_pos, move_t)
		z_index = int(global_position.y)
		return

	var dir := _desired_dir()
	if dir == Vector2i.ZERO:
		_apply_frame(0)
		return
	_face_from_dir(dir)
	var next := cell + dir
	if world and world.has_method("is_solid") and world.is_solid(next):
		_apply_frame(0)
		return
	_begin_move(next)


func _desired_dir() -> Vector2i:
	if Input.is_action_pressed("move_up"):
		return Vector2i(0, -1)
	if Input.is_action_pressed("move_down"):
		return Vector2i(0, 1)
	if Input.is_action_pressed("move_left"):
		return Vector2i(-1, 0)
	if Input.is_action_pressed("move_right"):
		return Vector2i(1, 0)
	return Vector2i.ZERO


func _face_from_dir(dir: Vector2i) -> void:
	if dir.y < 0:
		facing = "up"
	elif dir.y > 0:
		facing = "down"
	elif dir.x < 0:
		facing = "left"
	elif dir.x > 0:
		facing = "right"


func _begin_move(next: Vector2i) -> void:
	moving = true
	move_t = 0.0
	walk_t = 0.0
	from_pos = Game.cell_to_world(cell)
	to_pos = Game.cell_to_world(next)
	set_meta("next_cell", next)


func _load_frames(member_id: String = "zoro") -> void:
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


func _apply_frame(index: int) -> void:
	var list: Array = _frames.get(facing, _frames["down"])
	var tex: Texture2D = list[clampi(index, 0, list.size() - 1)]
	sprite.texture = tex
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if tex:
		sprite.offset = Vector2(0, -tex.get_height() * 0.5 + 8.0)


func _rebuild_shadow() -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * float(i) / 16.0
		pts.append(Vector2(cos(a) * 14.0, sin(a) * 5.0))
	shadow.polygon = pts
	shadow.color = Color(0.16, 0.12, 0.08, 0.32)
	shadow.position = Vector2(0, 10)

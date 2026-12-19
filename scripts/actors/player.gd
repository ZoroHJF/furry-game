extends CharacterBody2D
## Grid-locked walker. Z = interact / advance dialog.
## Walk presentation is WalkAnimator — movement never reads texture size for collision.

const _WalkAnimator = preload("res://scripts/presentation/walk_animator.gd")

@onready var sprite: Sprite2D = $Sprite
@onready var shadow: Polygon2D = $Shadow
@onready var camera: Camera2D = $Camera2D

var world: Node = null
var cell: Vector2i = Vector2i.ZERO
var facing: String = "down"
var moving: bool = false
## Cutscene is sliding this body itself. Physics must not also step it.
var cutscene_sliding: bool = false
var move_t: float = 0.0
var from_pos: Vector2 = Vector2.ZERO
var to_pos: Vector2 = Vector2.ZERO
var leader_id: String = "zoro"
## Cutscene back-view. Idle ticks must not swap this for the standing frame.
var pose_hold: bool = false
var _walk = null


## Compat for followers syncing to leader cycle (read-only presentation clock).
var walk_t: float:
	get:
		return _walk.walk_t if _walk != null else 0.0


func _ready() -> void:
	_walk = _WalkAnimator.new()
	_walk.bind(sprite)
	_walk.load_member(leader_id)
	_rebuild_shadow()


func setup(field_world: Node, spawn: Vector2i, face: String = "down") -> void:
	world = field_world
	cell = spawn
	facing = face if face in ["up", "down", "left", "right"] else "down"
	moving = false
	cutscene_sliding = false
	move_t = 0.0
	if has_meta("next_cell"):
		remove_meta("next_cell")
	global_position = Game.cell_to_world(spawn)
	## Y-sort with walls/props via Entities.y_sort_enabled (same z_index band).
	z_index = 0
	_snap_camera()
	if _walk:
		_walk.set_facing(facing)
		_walk.apply_idle()


func set_leader(id: String) -> void:
	## First deployed member stands on the player cell with their own walk frames.
	var next := id if id != "" else "zoro"
	if next == leader_id and _walk != null and not _walk.frames.is_empty():
		return
	leader_id = next
	if _walk:
		_walk.load_member(leader_id)
		_walk.set_facing(facing)


func walk_frame_sec() -> float:
	## 6-frame gait spans two grid steps; legacy 4-frame sheets keep the old cadence.
	if _walk == null:
		return Game.WALK_FRAME_SEC
	var n: int = int(_walk.frame_count())
	if n >= 6:
		return Game.STEP_SEC * 2.0 / float(n)
	return Game.WALK_FRAME_SEC


func walk_frame() -> int:
	## Presentation frame for followers; 0 when idle.
	if _walk == null or not moving:
		return 0
	return _walk.current_frame(walk_frame_sec())


func walk_phase() -> float:
	## 0..1 gait phase for followers with their own frame counts.
	if _walk == null:
		return 0.0
	return _walk.current_phase(walk_frame_sec())


func wants_walk() -> bool:
	## True on the single frame between two grid steps too, so followers keep their
	## walk pose instead of flashing the standing one at every cell boundary.
	if moving:
		return true
	if Game.transitioning or Game.input_blocked():
		return false
	var dir := _desired_dir()
	if dir == Vector2i.ZERO:
		return false
	if world and world.has_method("is_solid") and world.is_solid(cell + dir):
		return false
	return true


func _snap_camera() -> void:
	## Map changes teleport the player; smoothing would slide the whole map on screen.
	if camera == null:
		return
	camera.position_smoothing_enabled = false
	camera.reset_smoothing()
	camera.force_update_scroll()
	# Keep smoothing off: grid steps already feel steady without camera drift.


func _physics_process(delta: float) -> void:
	if cutscene_sliding:
		if _walk:
			_walk.tick(delta, walk_frame_sec())
		return
	if Game.transitioning:
		return

	if Input.is_action_just_pressed("interact"):
		## The quest confirm closes before this runs, so remember that Z until it is released.
		var swallow := Game.quest_offer_open or Game.quest_claim_open or Game.item_gain_open or Game.block_interact_hold
		if Game.block_interact_hold and not Input.is_action_pressed("interact"):
			Game.block_interact_hold = false
		if Game.menu_open or Game.in_battle or swallow:
			return
		## Z still advances a cutscene line. It must not talk or enter a door behind the camera.
		if Game.cutscene_open and not Game.dialog_open:
			return
		if world and world.has_method("try_interact"):
			world.try_interact(cell, facing)
		return
	if Game.block_interact_hold and not Input.is_action_pressed("interact"):
		Game.block_interact_hold = false

	## A step that already started (including the scripted step back from the east gate)
	## finishes even if a dialog just opened. New steps stay blocked.
	if moving:
		move_t += delta / Game.STEP_SEC
		if _walk:
			_walk.tick(delta, walk_frame_sec())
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
		else:
			global_position = from_pos.lerp(to_pos, move_t)
		z_index = 0
		return

	if Game.input_blocked():
		## Menus / battle own the input; keep the standing bob alive.
		## A held up-walk pose (king scene) stays until the lock ends and the player steps.
		if _walk and not moving and not pose_hold:
			_walk.tick_idle(delta)
		return

	## Not moving yet: a step may start this frame. Stand only when it does not, so
	## the frame between two steps keeps the walk texture instead of showing idle.
	var dir := _desired_dir()
	if dir != Vector2i.ZERO:
		pose_hold = false
		_face_from_dir(dir)
		var next := cell + dir
		if not (world and world.has_method("is_solid") and world.is_solid(next)):
			_begin_move(next)
			return
	if pose_hold:
		return
	if _walk:
		_walk.reset_cycle()
		_walk.tick_idle(delta)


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
	var prev := facing
	if dir.y < 0:
		facing = "up"
	elif dir.y > 0:
		facing = "down"
	elif dir.x < 0:
		facing = "left"
	elif dir.x > 0:
		facing = "right"
	if _walk:
		_walk.set_facing(facing)
		if facing != prev:
			_walk.reset_cycle()


func show_up_walk() -> void:
	## One stride of the upward walk, so the player is seen from behind.
	facing = "up"
	if _walk == null:
		pose_hold = true
		return
	_walk.set_facing("up")
	var stride := 1 if _walk.frame_count() > 1 else 0
	_walk.apply_frame(stride)
	pose_hold = true


func script_step(next: Vector2i) -> void:
	## One grid step started by the story, not by the keyboard.
	pose_hold = false
	if moving:
		return
	if world and world.has_method("is_solid") and world.is_solid(next):
		return
	_face_from_dir(next - cell)
	_begin_move(next)


func _begin_move(next: Vector2i) -> void:
	moving = true
	move_t = 0.0
	from_pos = Game.cell_to_world(cell)
	to_pos = Game.cell_to_world(next)
	set_meta("next_cell", next)
	if _walk:
		_walk.resume_walk(walk_frame_sec())


func _rebuild_shadow() -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * float(i) / 16.0
		pts.append(Vector2(cos(a) * 14.0, sin(a) * 5.0))
	shadow.polygon = pts
	shadow.color = Color(0.16, 0.12, 0.08, 0.32)
	shadow.position = Vector2(0, 10)

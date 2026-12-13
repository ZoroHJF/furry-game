class_name WalkAnimator
extends RefCounted
## Field walk-cycle presentation. Owns frame timing; no movement / collision rules.
## Swap to AnimationPlayer later by replacing this type's internals only.


const _ActorVisual = preload("res://scripts/presentation/actor_visual.gd")

var sprite: Sprite2D
var frames: Dictionary = {}
var facing: String = "down"
var walk_t: float = 0.0
var member_id: String = ""


func bind(spr: Sprite2D) -> void:
	sprite = spr


func load_member(id: String) -> void:
	member_id = id if id != "" else "zoro"
	frames = _ActorVisual.load_walk_frames(member_id)
	apply_idle()


func set_facing(face: String) -> void:
	facing = face if face in ["up", "down", "left", "right"] else "down"


func reset_cycle() -> void:
	walk_t = 0.0


func tick(delta: float, frame_sec: float) -> void:
	walk_t += delta
	apply_frame(current_frame(frame_sec))


func apply_idle() -> void:
	apply_frame(0)


func apply_frame(index: int) -> void:
	_ActorVisual.apply_walk_frame(sprite, frames, facing, index)


func current_frame(frame_sec: float) -> int:
	return _ActorVisual.walk_frame_index(walk_t, frame_sec, frame_count())


func current_phase(frame_sec: float) -> float:
	## 0..1 gait phase; lets followers with a different frame count stay in step.
	var cycle := frame_sec * float(frame_count())
	if cycle <= 0.0:
		return 0.0
	return fmod(walk_t / cycle, 1.0)


func apply_phase(phase: float) -> void:
	var n := frame_count()
	apply_frame(int(floor(phase * float(n))) % n)


func frame_count() -> int:
	var list: Array = frames.get(facing, frames.get("down", []))
	return maxi(1, list.size())

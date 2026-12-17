class_name WalkAnimator
extends RefCounted
## Field walk-cycle presentation. Owns frame timing; no movement / collision rules.
## Swap to AnimationPlayer later by replacing this type's internals only.


const _ActorVisual = preload("res://scripts/presentation/actor_visual.gd")

## 1 px lift, eased; feet never drop below the walk baseline.
const IDLE_BOB_PX := 1.0
const IDLE_BOB_SEC := 1.4

## Neutral walk frame per character and direction: both feet planted, no obvious stride.
## Standing reuses walk art, so size and foot line match without extra assets.
## Missing ids fall back to frame 0 (legacy 4-frame sheets).
const REST_FRAME := {
	"ray": {"down": 4, "up": 4, "right": 0, "left": 4},
	"zoro": {"down": 0, "up": 0, "right": 0, "left": 0},
	"shadow": {"down": 0, "up": 0, "right": 0, "left": 0},
}

var sprite: Sprite2D
var frames: Dictionary = {}
var facing: String = "down"
var walk_t: float = 0.0
var idle_t: float = 0.0
var idle_active := false
var member_id: String = ""


func bind(spr: Sprite2D) -> void:
	sprite = spr


func load_member(id: String) -> void:
	member_id = id if id != "" else "zoro"
	frames = _ActorVisual.load_walk_frames(member_id)
	idle_active = false
	idle_t = 0.0
	apply_idle()


func set_facing(face: String) -> void:
	facing = face if face in ["up", "down", "left", "right"] else "down"


func reset_cycle() -> void:
	walk_t = 0.0


func tick(delta: float, frame_sec: float) -> void:
	walk_t += delta
	apply_frame(current_frame(frame_sec))


func apply_idle() -> void:
	## Enter (or refresh) the standing pose without restarting the bob mid-cycle.
	if sprite == null:
		return
	if not idle_active:
		idle_active = true
		idle_t = 0.0
		_bob(0.0)
	_ActorVisual.apply_walk_frame(sprite, frames, facing, rest_frame())


func tick_idle(delta: float) -> void:
	## Called every physics frame while standing; keeps the bob running and picks
	## up facing changes made while blocked.
	if sprite == null:
		return
	if not idle_active:
		idle_active = true
		idle_t = 0.0
	idle_t += delta
	_bob(idle_bob_dy(idle_t))
	_ActorVisual.apply_walk_frame(sprite, frames, facing, rest_frame())


func resume_walk(frame_sec: float) -> void:
	## First frame of a step: show a gait frame now, so the standing pose never
	## shows while the actor is already moving.
	apply_frame(current_frame(frame_sec))


func stop_idle() -> void:
	idle_active = false
	idle_t = 0.0
	_bob(0.0)


func apply_frame(index: int) -> void:
	stop_idle()
	_ActorVisual.apply_walk_frame(sprite, frames, facing, index)


static func idle_bob_dy(elapsed: float) -> float:
	## 0 at the baseline, -IDLE_BOB_PX at mid-cycle. Feet never drop below the baseline.
	return -IDLE_BOB_PX * 0.5 * (1.0 - cos(TAU * elapsed / IDLE_BOB_SEC))


func _bob(dy: float) -> void:
	if sprite:
		sprite.position.y = dy


func current_frame(frame_sec: float) -> int:
	return _ActorVisual.walk_frame_index(walk_t, frame_sec, frame_count())


func rest_frame() -> int:
	## Neutral frame for this character's facing. Unknown ids and short sheets use 0.
	var by_member: Dictionary = REST_FRAME.get(member_id, {})
	var idx: int = int(by_member.get(facing, 0))
	return idx if idx < frame_count() else 0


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

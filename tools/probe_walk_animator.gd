extends SceneTree
## Headless: WalkAnimator frame index + battle FX contract methods exist.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var vis = load("res://scripts/presentation/actor_visual.gd")
	var walk_scr = load("res://scripts/presentation/walk_animator.gd")
	var fx_scr = load("res://scripts/combat/battle_fx.gd")
	var ok := true

	if int(vis.walk_frame_index(0.0, 0.14, 4)) != 0:
		push_error("frame 0 expected at t=0")
		ok = false
	if int(vis.walk_frame_index(0.14, 0.14, 4)) != 1:
		push_error("frame 1 expected at t=frame_sec")
		ok = false
	if int(vis.walk_frame_index(0.56, 0.14, 4)) != 0:
		push_error("frame wrap expected")
		ok = false

	var anim = walk_scr.new()
	anim.load_member("zoro")
	if anim.frame_count() < 1:
		push_error("zoro walk frames empty")
		ok = false
	anim.tick(0.14, 0.14)
	if int(anim.current_frame(0.14)) != 1:
		push_error("WalkAnimator tick frame mismatch")
		ok = false

	var fx = fx_scr.new()
	if not fx.has_method("play_skill_fx") or not fx.has_method("hit_react"):
		push_error("BattleFx missing play_skill_fx/hit_react contract")
		ok = false

	if ok:
		print("PROBE_WALK_ANIMATOR: PASS")
		quit(0)
	else:
		print("PROBE_WALK_ANIMATOR: FAIL")
		quit(1)

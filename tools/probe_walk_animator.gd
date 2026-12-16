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

	anim.load_member("ray")
	if anim.frame_count() != 6:
		push_error("ray expected 6 walk frames, got %d" % anim.frame_count())
		ok = false
	var ray_frames: Dictionary = vis.load_walk_frames("ray")
	for dir in ["down", "up", "right", "left"]:
		var list: Array = ray_frames.get(dir, [])
		if list.size() != 6:
			push_error("ray %s expected 6 frames, got %d" % [dir, list.size()])
			ok = false
			continue
		for tex in list:
			if tex == null or tex.get_width() != 64 or tex.get_height() != 64:
				push_error("ray %s frame expected 64x64" % dir)
				ok = false
				break
	var zoro_frames: Dictionary = vis.load_walk_frames("zoro")
	for dir in ["down", "up", "right", "left"]:
		var zlist: Array = zoro_frames.get(dir, [])
		if zlist.size() != 6:
			push_error("zoro %s expected 6 frames, got %d" % [dir, zlist.size()])
			ok = false
			continue
		for tex in zlist:
			if tex == null or tex.get_width() != 64 or tex.get_height() != 64:
				push_error("zoro %s frame expected 64x64" % dir)
				ok = false
				break
	var shadow_frames: Dictionary = vis.load_walk_frames("shadow")
	for dir in ["down", "up", "right", "left"]:
		var slist: Array = shadow_frames.get(dir, [])
		if slist.size() != 6:
			push_error("shadow %s expected 6 frames, got %d" % [dir, slist.size()])
			ok = false
			continue
		for tex in slist:
			if tex == null or tex.get_width() != 64 or tex.get_height() != 64:
				push_error("shadow %s frame expected 64x64" % dir)
				ok = false
				break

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

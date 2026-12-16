extends SceneTree
## Headless: the standing pose is the neutral walk frame per direction, plus the bob.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var walk_scr = load("res://scripts/presentation/walk_animator.gd")
	var ok := true
	var want_rest := {"down": 4, "up": 4, "right": 0, "left": 4}

	var spr := Sprite2D.new()
	var anim = walk_scr.new()
	anim.bind(spr)
	anim.load_member("ray")
	## Same dictionary the animator applies from, so identity checks are meaningful.
	var frames: Dictionary = anim.frames

	for dir in want_rest.keys():
		anim.set_facing(dir)
		anim.apply_idle()
		var frame := int(want_rest[dir])
		if anim.rest_frame() != frame or not anim.idle_active:
			push_error("rest frame %s -> %d (idle=%s), want %d" % [dir, anim.rest_frame(), str(anim.idle_active), frame])
			ok = false
		var list: Array = frames[dir]
		var want_tex: Texture2D = list[clampi(frame, 0, list.size() - 1)]
		if spr.texture != want_tex:
			push_error("standing texture %s is not walk frame %d" % [dir, frame])
			ok = false
		if spr.texture.get_width() != 64 or spr.texture.get_height() != 64:
			push_error("standing texture expected 64x64")
			ok = false
		if not spr.offset.is_equal_approx(Vector2(0, -21)):
			push_error("standing offset expected (0,-21), got %s" % str(spr.offset))
			ok = false

	## Half of the 1.4 s bob cycle lifts by exactly 1 px, pose unchanged.
	anim.set_facing("down")
	anim.apply_idle()
	anim.tick_idle(0.7)
	if absf(spr.position.y + 1.0) > 0.01:
		push_error("idle bob expected -1 px mid-cycle, got %.3f" % spr.position.y)
		ok = false

	## Starting a step shows the gait at once and drops the bob.
	anim.reset_cycle()
	anim.resume_walk(0.14)
	if anim.idle_active:
		push_error("resume_walk should leave the idle state")
		ok = false
	if spr.position.y != 0.0:
		push_error("resume_walk should reset the bob, got %.3f" % spr.position.y)
		ok = false
	if spr.texture != frames["down"][0]:
		push_error("resume_walk at walk_t 0 should show walk frame 0")
		ok = false

	## Turning while standing refreshes the pose to the new direction.
	anim.apply_idle()
	anim.set_facing("left")
	anim.tick_idle(0.0)
	if spr.texture != frames["left"][4]:
		push_error("facing change while standing should refresh the standing pose")
		ok = false

	## Zoro's 64x64 sheet stands on frame 0 in every direction. Same foot offset as ray.
	var zoro_anim = walk_scr.new()
	zoro_anim.bind(spr)
	zoro_anim.load_member("zoro")
	var zoro_frames: Dictionary = zoro_anim.frames
	for dir in ["down", "up", "right", "left"]:
		zoro_anim.set_facing(dir)
		zoro_anim.apply_idle()
		if zoro_anim.rest_frame() != 0 or not zoro_anim.idle_active:
			push_error("zoro rest frame %s -> %d, want 0" % [dir, zoro_anim.rest_frame()])
			ok = false
		var zlist: Array = zoro_frames[dir]
		if spr.texture != zlist[0]:
			push_error("zoro standing texture %s is not walk frame 0" % dir)
			ok = false
		if spr.texture == null or spr.texture.get_width() != 64 or not spr.offset.is_equal_approx(Vector2(0, -21)):
			push_error("zoro standing offset expected (0,-21) on 64x64, got %s" % str(spr.offset))
			ok = false

	## Shadow's 64x64 sheet also stands on frame 0 in every direction.
	var shadow_anim = walk_scr.new()
	shadow_anim.bind(spr)
	shadow_anim.load_member("shadow")
	var shadow_frames: Dictionary = shadow_anim.frames
	for dir in ["down", "up", "right", "left"]:
		shadow_anim.set_facing(dir)
		shadow_anim.apply_idle()
		if shadow_anim.rest_frame() != 0 or not shadow_anim.idle_active:
			push_error("shadow rest frame %s -> %d, want 0" % [dir, shadow_anim.rest_frame()])
			ok = false
		var shlist: Array = shadow_frames[dir]
		if spr.texture != shlist[0]:
			push_error("shadow standing texture %s is not walk frame 0" % dir)
			ok = false
		if spr.texture == null or spr.texture.get_width() != 64 or not spr.offset.is_equal_approx(Vector2(0, -21)):
			push_error("shadow standing offset expected (0,-21) on 64x64, got %s" % str(spr.offset))
			ok = false

	spr.free()
	if ok:
		print("PROBE_IDLE: PASS")
		quit(0)
	else:
		print("PROBE_IDLE: FAIL")
		quit(1)

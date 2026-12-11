extends Node
## Skill FX player (presentation only).
##
## Contract for battle_overlay (H-B):
##   await play_skill_fx(anim, ctx)  — finishes when FX is done; does NOT compute damage.
##   await hit_react(target)         — optional flinch after a hit lands.
## ctx keys: caster (CanvasItem/Node2D), target_pos (Vector2), target_sprite (CanvasItem).
## Missing FX textures degrade to timed pauses; combat still settles.

const _Art = preload("res://scripts/presentation/art_catalog.gd")

const DURATION := 2.4

var _stage: Node2D
var _layer: Node2D


func setup(stage: Node2D) -> void:
	_stage = stage
	_layer = Node2D.new()
	_layer.name = "FxLayer"
	_layer.z_index = 50
	_stage.add_child(_layer)


func clear() -> void:
	if _layer == null:
		return
	for c in _layer.get_children():
		c.queue_free()


func play_skill_fx(anim: String, ctx: Dictionary = {}) -> void:
	## Preferred battle presentation entry. Overlay should call this, not play().
	var caster = ctx.get("caster", null)
	var target_pos: Vector2 = ctx.get("target_pos", Vector2.ZERO)
	var target_sprite = ctx.get("target_sprite", null)
	await play(anim, caster as Sprite2D, target_pos, target_sprite as Sprite2D)


func hit_react(target: CanvasItem, strength: float = 8.0, ticks: int = 8) -> void:
	await shake(target, strength, ticks)


func play(anim: String, caster: Sprite2D, target_pos: Vector2, target_sprite: Sprite2D = null) -> void:
	## Low-level FX; prefer play_skill_fx from battle orchestration.
	## target_sprite used for spin / bandage body FX; target_pos is impact point.
	if _stage == null or anim == "" or anim == "hit":
		await get_tree().create_timer(0.2).timeout
		return
	clear()
	var home := Vector2.ZERO
	var home_rot := 0.0
	var home_mod := Color.WHITE
	if caster != null and is_instance_valid(caster):
		home = caster.position
		home_rot = caster.rotation
		home_mod = caster.modulate
	match anim:
		"basic", "attack":
			## Normal attack: shorter/faster lunge than skill poses (half distance & duration).
			await _pose_dash(caster, home, 0.5, 0.5)
		"teeth":
			await _pose_dash(caster, home)
			await _overlay_teeth(target_pos)
		"clam":
			await _pose_dash(caster, home)
			await _overlay_clam(target_pos)
		"heart":
			await _pose_wobble(caster, home)
			await _overlay_heart(home + Vector2(0, -120), target_pos)
		"water":
			await _pose_lean(caster, home)
			await _overlay_water(home + Vector2(0, -120), target_pos)
		"spin":
			await _overlay_spin(caster, home, target_pos)
		"rope":
			await _pose_wobble(caster, home)
			await _overlay_rope(target_pos)
		"egg":
			await _overlay_egg(caster, home, target_pos)
		"spear":
			## Dash and spear overlap by starting spear mid-dash.
			await _spear_combo(caster, home, target_pos)
		"bandage":
			await _overlay_bandage(target_pos)
		_:
			await get_tree().create_timer(0.35).timeout
	if caster != null and is_instance_valid(caster):
		caster.position = home
		caster.rotation = home_rot
		caster.modulate = home_mod
	clear()


func attack_lunge(caster: Sprite2D) -> void:
	## Basic attack presentation: lean/dash toward foes then snap home.
	await play_skill_fx("basic", {"caster": caster})


func shake(sprite: CanvasItem, strength: float = 8.0, ticks: int = 8) -> void:
	if sprite == null or not is_instance_valid(sprite):
		return
	var base := Vector2.ZERO
	var is_ctrl := sprite is Node2D
	if is_ctrl:
		base = (sprite as Node2D).position
	for i in ticks:
		var side := strength if i % 2 == 0 else -strength
		if is_ctrl:
			(sprite as Node2D).position = base + Vector2(side, 0)
		if sprite is CanvasItem:
			sprite.modulate.a = 0.45 if i % 2 == 1 else 1.0
		await get_tree().create_timer(0.04).timeout
	if is_ctrl:
		(sprite as Node2D).position = base
	sprite.modulate.a = 1.0


func _tex(fx_key: String) -> Texture2D:
	return _Art.load_texture(_Art.fx_path(fx_key))


func _blit(tex: Texture2D, pos: Vector2, size: Vector2, rot: float = 0.0, alpha: float = 1.0, flip_x: bool = false) -> Sprite2D:
	if tex == null:
		return null
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = true
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.position = pos
	s.rotation = rot
	s.modulate = Color(1, 1, 1, alpha)
	s.scale = Vector2(
		(size.x / float(tex.get_width())) * (-1.0 if flip_x else 1.0),
		size.y / float(tex.get_height())
	)
	_layer.add_child(s)
	return s


func _pose_dash(caster: Sprite2D, home: Vector2, dist_scale: float = 1.0, time_scale: float = 1.0) -> void:
	if caster == null:
		await get_tree().create_timer(0.45 * time_scale).timeout
		return
	var offset := Vector2(54, -26) * dist_scale
	var out_t := 0.22 * time_scale
	var back_t := 0.28 * time_scale
	var tw := create_tween()
	tw.tween_property(caster, "position", home + offset, out_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(caster, "position", home, back_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished


func _pose_wobble(caster: Sprite2D, home: Vector2) -> void:
	if caster == null:
		await get_tree().create_timer(0.7).timeout
		return
	var tw := create_tween()
	tw.tween_property(caster, "position:x", home.x + 16, 0.12)
	tw.tween_property(caster, "position:x", home.x - 16, 0.18)
	tw.tween_property(caster, "position:x", home.x + 16, 0.18)
	tw.tween_property(caster, "position:x", home.x, 0.18)
	await tw.finished


func _pose_lean(caster: Sprite2D, home: Vector2) -> void:
	if caster == null:
		await get_tree().create_timer(0.35).timeout
		return
	var tw := create_tween()
	tw.tween_property(caster, "position", home + Vector2(14, 0), 0.16)
	tw.tween_property(caster, "position", home, 0.2)
	await tw.finished


func _miss_fx(sec: float = 0.45) -> void:
	await get_tree().create_timer(sec).timeout


func _overlay_teeth(at: Vector2) -> void:
	var open_tex := _tex("jaws-open")
	var shut_tex := _tex("jaws-shut")
	var s := _blit(open_tex, at, Vector2(240, 240), 0, 0.0)
	if s == null:
		await _miss_fx(1.9)
		return
	var tw := create_tween()
	tw.tween_property(s, "modulate:a", 1.0, 0.12)
	await tw.finished
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 1600:
		var odd := int((Time.get_ticks_msec() - t0) / 90) % 2 == 1
		s.texture = shut_tex if odd else open_tex
		var pulse := 1.0 + sin(float(Time.get_ticks_msec() - t0) * 0.03) * 0.05
		if open_tex:
			s.scale = Vector2(pulse * 240.0 / float(open_tex.get_width()), pulse * 240.0 / float(open_tex.get_height()))
		await get_tree().process_frame
	var fade := create_tween()
	fade.tween_property(s, "modulate:a", 0.0, 0.2)
	await fade.finished


func _overlay_clam(at: Vector2) -> void:
	var tex := _tex("clam")
	var s := _blit(tex, at + Vector2(0, -360), Vector2(250, 240), -0.4, 0.0)
	if s == null:
		await _miss_fx(1.5)
		return
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(s, "modulate:a", 1.0, 0.1)
	tw.tween_property(s, "position", at, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(s, "rotation", 0.0, 0.55)
	await tw.finished
	var squash := create_tween()
	squash.tween_property(s, "scale:y", s.scale.y * 0.82, 0.08)
	squash.tween_property(s, "scale:y", s.scale.y, 0.12)
	await squash.finished
	await get_tree().create_timer(0.7).timeout
	var fade := create_tween()
	fade.tween_property(s, "modulate:a", 0.0, 0.25)
	await fade.finished


func _overlay_heart(from: Vector2, to: Vector2) -> void:
	var tex := _tex("heart")
	var s := _blit(tex, from, Vector2(96, 88), 0, 1.0)
	if s == null:
		await _miss_fx(1.6)
		return
	var tw := create_tween()
	tw.tween_method(func(p: float):
		s.position = from.lerp(to, p) + Vector2(0, -sin(p * PI) * 72.0)
	, 0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	await tw.finished
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 900:
		var beat := 1.0 + sin(float(Time.get_ticks_msec() - t0) * 0.016) * 0.14
		if tex:
			s.scale = Vector2(beat * 96.0 / float(tex.get_width()), beat * 88.0 / float(tex.get_height()))
		await get_tree().process_frame
	var fade := create_tween()
	fade.tween_property(s, "modulate:a", 0.0, 0.2)
	await fade.finished


func _overlay_water(from: Vector2, to: Vector2) -> void:
	var jet := _tex("water-jet")
	var splash := _tex("water-splash")
	var ang := (to - from).angle()
	var dist := from.distance_to(to)
	var s := _blit(jet, from, Vector2(40, 56), ang, 0.0, true)
	if s == null:
		await _miss_fx(1.4)
		return
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(s, "modulate:a", 1.0, 0.08)
	tw.tween_method(func(p: float):
		var len := maxf(40.0, dist * p)
		s.position = from + (to - from).normalized() * (len * 0.5)
		if jet:
			s.scale = Vector2(len / float(jet.get_width()), 56.0 / float(jet.get_height()))
	, 0.0, 1.0, 0.55)
	await tw.finished
	s.queue_free()
	var sp := _blit(splash, to, Vector2(180, 150), 0, 0.0)
	if sp == null:
		await _miss_fx(0.5)
		return
	var tw2 := create_tween()
	tw2.set_parallel(true)
	tw2.tween_property(sp, "modulate:a", 1.0, 0.1)
	tw2.tween_property(sp, "scale", sp.scale * 1.25, 0.45)
	await tw2.finished
	var fade := create_tween()
	fade.tween_property(sp, "modulate:a", 0.0, 0.25)
	await fade.finished


func _overlay_spin(caster: Sprite2D, home: Vector2, to: Vector2) -> void:
	if caster == null:
		await get_tree().create_timer(1.0).timeout
		return
	var dest := to + Vector2(0, 40)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(caster, "position", dest, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(caster, "rotation", TAU * 2.0, 0.85)
	await tw.finished
	await get_tree().create_timer(0.25).timeout
	var back := create_tween()
	back.set_parallel(true)
	back.tween_property(caster, "position", home, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	back.tween_property(caster, "rotation", TAU * 4.0, 0.95)
	await back.finished
	caster.rotation = 0.0


func _overlay_rope(at: Vector2) -> void:
	var tex := _tex("rope")
	var a := _blit(tex, at + Vector2(0, 8), Vector2(120, 90), 0, 0.0)
	var b := _blit(tex, at + Vector2(0, 40), Vector2(100, 70), 0, 0.0)
	if a == null or b == null:
		await _miss_fx(1.4)
		return
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(a, "modulate:a", 1.0, 0.15)
	tw.tween_property(b, "modulate:a", 0.85, 0.15)
	tw.tween_property(a, "scale", a.scale * 2.2, 0.45)
	tw.tween_property(b, "scale", b.scale * 2.0, 0.45)
	tw.tween_property(a, "rotation", 0.12, 0.45)
	tw.tween_property(b, "rotation", -0.08, 0.45)
	await tw.finished
	await get_tree().create_timer(0.7).timeout
	var fade := create_tween()
	fade.set_parallel(true)
	fade.tween_property(a, "modulate:a", 0.0, 0.25)
	fade.tween_property(b, "modulate:a", 0.0, 0.25)
	await fade.finished


func _overlay_egg(caster: Sprite2D, home: Vector2, at: Vector2) -> void:
	var egg := _tex("egg")
	var hand := _tex("hand")
	var crush := _tex("egg-crush")
	var e := _blit(egg, at + Vector2(0, -240), Vector2(78, 100), 0.5, 0.0)
	if e == null:
		await _miss_fx(1.6)
		return
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(e, "modulate:a", 1.0, 0.08)
	tw.tween_property(e, "position", at, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(e, "rotation", 0.0, 0.5)
	await tw.finished
	var h := _blit(hand, at + Vector2(80, -40), Vector2(110, 110), 0, 0.0)
	if h != null:
		var tw2 := create_tween()
		tw2.set_parallel(true)
		tw2.tween_property(h, "modulate:a", 1.0, 0.1)
		tw2.tween_property(h, "position", at + Vector2(10, -10), 0.25)
		await tw2.finished
	if caster != null and is_instance_valid(caster):
		var shake_tw := create_tween()
		shake_tw.tween_property(caster, "position:y", home.y - 14, 0.12)
		shake_tw.tween_property(caster, "position:y", home.y, 0.16)
		await shake_tw.finished
	if crush:
		e.texture = crush
	await get_tree().create_timer(0.55).timeout
	var fade := create_tween()
	fade.set_parallel(true)
	fade.tween_property(e, "modulate:a", 0.0, 0.25)
	if h != null:
		fade.tween_property(h, "modulate:a", 0.0, 0.25)
	await fade.finished


func _spear_combo(caster: Sprite2D, home: Vector2, at: Vector2) -> void:
	var tex := _tex("spear")
	var s := _blit(tex, at + Vector2(0, 160), Vector2(80, 280), 0, 0.0)
	var tw := create_tween()
	tw.set_parallel(true)
	if caster != null and is_instance_valid(caster):
		tw.tween_property(caster, "position", home + Vector2(54, -26), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if s != null:
		tw.tween_property(s, "modulate:a", 1.0, 0.08)
		tw.tween_property(s, "position", at + Vector2(0, -40), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw.finished
	if caster != null and is_instance_valid(caster):
		var back := create_tween()
		back.tween_property(caster, "position", home, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await back.finished
	await get_tree().create_timer(0.45).timeout
	if s != null:
		var fade := create_tween()
		fade.tween_property(s, "modulate:a", 0.0, 0.2)
		await fade.finished


func _overlay_bandage(at: Vector2) -> void:
	var tex := _tex("bandaid")
	var s := _blit(tex, at + Vector2(0, -80), Vector2(120, 70), -0.3, 0.0)
	if s == null:
		await _miss_fx(0.7)
		return
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(s, "modulate:a", 1.0, 0.08)
	tw.tween_property(s, "position", at, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "rotation", 0.0, 0.22)
	await tw.finished
	await get_tree().create_timer(0.35).timeout
	var fade := create_tween()
	fade.tween_property(s, "modulate:a", 0.0, 0.2)
	await fade.finished

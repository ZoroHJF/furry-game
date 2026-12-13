extends SceneTree
## Headless: the standing pose must never show while a step chain is running,
## including the single frame between two grid steps.


class StubWorld extends Node:
	var solid: Dictionary = {}

	func is_solid(cell: Vector2i) -> bool:
		return solid.has(cell)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	paused = true
	var Game = get_root().get_node("Game")
	Game.title_open = false
	var scene: PackedScene = load("res://scenes/actors/player.tscn")
	if scene == null:
		push_error("player scene missing")
		quit(1)
		return

	var player = scene.instantiate()
	var world := StubWorld.new()
	get_root().add_child(player)
	get_root().add_child(world)
	player.setup(world, Vector2i(5, 5), "down")
	player.set_leader("ray")

	var ok := true
	var sprite: Sprite2D = player.sprite
	var rest_tex: Texture2D = player._walk.frames["down"][4]
	## Same dictionary the animator applies from; load_texture builds fresh
	## ImageTextures per call, so cross-load identity checks would always fail.

	## Hold a direction for three steps (0.24 s each at 60 fps), check every frame.
	Input.action_press("move_down")
	for i in 60:
		player._physics_process(1.0 / 60.0)
		if player._walk.idle_active:
			push_error("standing pose leaked into walking on frame %d" % i)
			ok = false
			break
		if absf(sprite.position.y) > 0.001:
			push_error("idle bob leaked into walking on frame %d" % i)
			ok = false
			break
		if not player.wants_walk():
			push_error("wants_walk false while a direction is held (frame %d)" % i)
			ok = false
			break
	Input.action_release("move_down")

	## Releasing the key settles on the neutral walk frame with the bob running.
	var idle_seen := 0
	for i in 40:
		player._physics_process(1.0 / 60.0)
		if player.moving:
			continue
		if player.wants_walk():
			push_error("wants_walk still true after release")
			ok = false
		if player._walk.idle_active and sprite.texture == rest_tex:
			idle_seen += 1
	if idle_seen == 0:
		push_error("standing pose never appeared after release")
		ok = false

	## A blocked direction stands still, keeps the standing pose, and reads as
	## "not walking" for followers.
	world.solid[player.cell + Vector2i(0, 1)] = true
	Input.action_press("move_down")
	for i in 6:
		player._physics_process(1.0 / 60.0)
	if player.moving:
		push_error("blocked cell should not start a step")
		ok = false
	if not player._walk.idle_active or sprite.texture != rest_tex:
		push_error("blocked stand should show the neutral walk frame")
		ok = false
	if player.wants_walk():
		push_error("wants_walk should be false when the next cell is solid")
		ok = false
	Input.action_release("move_down")

	player.queue_free()
	world.queue_free()
	if ok:
		print("PROBE_WALK_IDLE_SWITCH: PASS")
		quit(0)
	else:
		print("PROBE_WALK_IDLE_SWITCH: FAIL")
		quit(1)

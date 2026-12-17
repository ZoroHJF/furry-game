extends SceneTree
## Headless: talk NPCs use the hero idle bob. The foot anchor does not move.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world_scr = load("res://scripts/maps/field_world.gd")
	var walk_scr = load("res://scripts/presentation/walk_animator.gd")
	var world = world_scr.new()
	var host := Node2D.new()
	root.add_child(host)
	world.entities = host
	world._spawn_npcs([
		{"x": 2, "y": 3, "visual": "demo_cat"},
		{"x": 4, "y": 5, "visual": "clerk"},
	])

	var ok := true
	if host.get_child_count() != 2 or world._npc_bobs.size() != 2:
		push_error("expected 2 npc anchors, got %d" % host.get_child_count())
		ok = false

	var anchor: Node2D = host.get_child(0)
	var foot := anchor.position
	if not anchor.has_meta("map_cell") or anchor.get_meta("map_cell") != Vector2i(2, 3):
		push_error("map_cell must stay on the foot anchor")
		ok = false
	var spr: Sprite2D = anchor.get_child(0)
	if spr.texture == null:
		push_error("demo_cat texture missing")
		ok = false
	if absf(spr.position.y) > 0.001:
		push_error("npc bob should start at the baseline")
		ok = false

	world._tick_npc_idle(0.7)
	var want: float = walk_scr.idle_bob_dy(0.7)
	if absf(want + 1.0) > 0.01:
		push_error("shared bob at 0.7s should be -1 px, got %.3f" % want)
		ok = false
	if absf(spr.position.y - want) > 0.01:
		push_error("npc sprite bob got %.3f, want %.3f" % [spr.position.y, want])
		ok = false
	if not anchor.position.is_equal_approx(foot):
		push_error("foot anchor moved during the bob")
		ok = false

	var other: Node2D = host.get_child(1)
	var other_spr: Sprite2D = other.get_child(0)
	if absf(other_spr.position.y - want) > 0.01:
		push_error("second npc did not bob")
		ok = false

	## A removed npc drops out of the bob list.
	anchor.queue_free()
	world._tick_npc_idle(0.0)
	if world._npc_bobs.size() != 1:
		push_error("freed npc should leave the bob list, size %d" % world._npc_bobs.size())
		ok = false

	if ok:
		print("PROBE_NPC_IDLE: PASS")
		quit(0)
	else:
		print("PROBE_NPC_IDLE: FAIL")
		quit(1)

extends SceneTree
func _init() -> void:
	call_deferred("_run")
func _run() -> void:
	var s = load("res://scripts/combat/battle_overlay.gd")
	var n = s.new()
	print("overlay_class_ok")
	# Don't add to tree (needs full UI); just ensure script parses/instantiates
	n.free()
	print("RESULT: PASS")
	quit(0)

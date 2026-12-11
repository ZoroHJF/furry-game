extends SceneTree
func _init() -> void:
	call_deferred("_run")
func _run() -> void:
	var g = root.get_node("Game")
	var GD = load("res://scripts/data/game_data.gd")
	var ok := true
	var all := ["bite", "jnzhengbang", "jnseyou", "jnshuiqiang", "jnwuyazuofeiji"]
	g.learned["zoro"] = []
	for i in all.size():
		var sid := str(all[i])
		if GD.skill_by_id(sid).is_empty():
			ok = false
			print("FAIL missing ", sid)
			continue
		g.learn_skill("zoro", sid)
		var last = g.learned_of("zoro").back()
		var want_on := i < 4
		if bool(last.get("on", false)) != want_on:
			ok = false
			print("FAIL #", i + 1, " ", sid, " on=", last.on, " want=", want_on)
	print("learned=", g.learned_of("zoro"))
	print("RESULT: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)

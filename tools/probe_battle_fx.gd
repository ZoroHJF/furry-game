extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ok := true
	var lines: PackedStringArray = []
	var GD = load("res://scripts/data/game_data.gd")
	var expect := {
		"bite": "teeth",
		"jnzhengbang": "clam",
		"jnseyou": "heart",
		"jnshuiqiang": "water",
		"jnwuyazuofeiji": "spin",
		"jnkunbang": "rope",
		"jnbaoji": "egg",
		"jnjucilangzhinu": "spear",
		"jnjinjibaoza": "bandage",
	}
	for id in expect.keys():
		var sk: Dictionary = GD.skill_by_id(id)
		var anim := str(sk.get("anim", ""))
		lines.append("%s anim=%s" % [id, anim])
		if anim != expect[id]:
			ok = false
	var paths := [
		"res://assets/fx/jaws-open.png",
		"res://assets/fx/jaws-shut.png",
		"res://assets/fx/clam.png",
		"res://assets/fx/heart.png",
		"res://assets/fx/water-jet.png",
		"res://assets/fx/water-splash.png",
		"res://assets/fx/rope.png",
		"res://assets/fx/egg.png",
		"res://assets/fx/hand.png",
		"res://assets/fx/egg-crush.png",
		"res://assets/fx/spear.png",
		"res://assets/fx/bandaid.png",
	]
	for p in paths:
		if load(p) == null:
			ok = false
			lines.append("FAIL missing %s" % p)
		else:
			lines.append("ok %s" % p.get_file())
	var Fx = load("res://scripts/combat/battle_fx.gd")
	if Fx == null:
		ok = false
		lines.append("FAIL battle_fx")
	else:
		lines.append("battle_fx loaded")
	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	for line in lines:
		print(line)
	quit(0 if ok else 1)

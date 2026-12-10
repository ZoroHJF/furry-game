extends SceneTree
## Headless check: spawn parse + pools + art paths.


func _init() -> void:
	var GD = load("res://scripts/data/game_data.gd")
	var lines: PackedStringArray = []
	var ok := true

	var fixed: Array = GD.parse_spawns("east 50, 59")
	if fixed.size() != 1 or str(fixed[0].kind) != "fixed" or int(fixed[0].x) != 50:
		ok = false
		lines.append("FAIL fixed parse")
	else:
		lines.append("fixed parse ok")

	var zone: Array = GD.parse_spawns("east 高草")
	if zone.size() != 1 or str(zone[0].kind) != "zone" or str(zone[0].zone) != "高草":
		ok = false
		lines.append("FAIL zone parse got=%s" % str(zone))
	else:
		lines.append("zone parse ok")

	var whole: Array = GD.parse_spawns("east")
	if whole.size() != 1 or str(whole[0].kind) != "map":
		ok = false
		lines.append("FAIL map parse")
	else:
		lines.append("map parse ok")

	var east_fixed: Array = GD.fixed_spawns_on_map("east")
	lines.append("east fixed count=%d" % east_fixed.size())
	var has_mino := false
	for s in east_fixed:
		if str(s.get("monster_id", "")) == "minotaur":
			has_mino = true
	if not has_mino:
		ok = false
		lines.append("FAIL missing minotaur fixed")

	var grass: Array = GD.monsters_for_zone("east", "高草")
	lines.append("east 高草 pool=%d" % grass.size())
	var has_slime := false
	for m in grass:
		if str(m.get("id", "")) == "shilaimu":
			has_slime = true
			var p: float = float(GD.encounter_rate("east")) * float(m.get("encounter_rate", 1.0))
			lines.append("slime p=%.4f (map*mon)" % p)
	if not has_slime:
		ok = false
		lines.append("FAIL missing slime in 高草")

	var art: String = str(GD.monster_art_path("shilaimu"))
	lines.append("slime art=%s" % art)
	if art == "":
		ok = false
		lines.append("FAIL no slime art path")

	var mino: Dictionary = GD.monster_by_id("minotaur")
	lines.append("minotaur hp=%s atk=%s spawn=%s" % [mino.get("max_hp"), mino.get("atk"), mino.get("spawn_text")])

	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	for L in lines:
		print(L)
	quit(0 if ok else 1)

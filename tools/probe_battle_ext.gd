extends SceneTree
## Headless: skillbook icons by grade, battle line, tall grass, items.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var g = root.get_node_or_null("Game")
	if g == null:
		print("RESULT: FAIL missing Game")
		quit(1)
		return
	var ok := true
	var lines: PackedStringArray = []
	var GD = load("res://scripts/data/game_data.gd")
	var East = load("res://scripts/maps/east_data.gd")

	# Skill book icons by grade
	var expect := {
		"book_bite": 1,
		"book_jnzhengbang": 2,
		"book_jnwuyazuofeiji": 3,
		"book_jnbaoji": 4,
	}
	for id in expect.keys():
		var path: String = GD.icon_path(id)
		var want := "res://assets/icons/skillbook%d.png" % int(expect[id])
		lines.append("%s -> %s" % [id, path.get_file()])
		if path != want:
			ok = false
			lines.append("FAIL icon %s expected %s" % [id, want.get_file()])

	# Tall grass via zones
	var MZ = load("res://scripts/maps/map_zones.gd")
	var east: Dictionary = East.build()
	var zindex: Dictionary = MZ.index_from_zones(east.get("zones", []))
	var tall: Dictionary = MZ.cells_with_tag(zindex, "高草")
	lines.append("tall cells=%d" % tall.size())
	if tall.size() != 16 * 8:
		ok = false
		lines.append("FAIL tall grass size")
	if not tall.has(Vector2i(24, 32)) or not tall.has(Vector2i(39, 39)):
		ok = false
		lines.append("FAIL tall corners")
	var has_water_placeholder := false
	for z in east.get("zones", []):
		if str(z.get("id", "")) == "水面":
			has_water_placeholder = true
			break
	if not has_water_placeholder:
		ok = false
		lines.append("FAIL missing 水面 zone placeholder")
	lines.append("encounter rate=%.2f" % GD.encounter_rate())

	# Battle line with multi deploy
	g.join_party("ray")
	g.toggle_deploy("ray")
	g.start_battle(true)
	lines.append("battle_line=%s" % str(g.battle_line))
	if g.battle_line.size() < 2 or str(g.battle_line[0]) != "zoro":
		ok = false
		lines.append("FAIL battle line")
	var living: Array = g.battle_living_ids()
	lines.append("living=%s" % str(living))
	# Simulate ray KO
	var ray: Dictionary = g.member("ray")
	ray.hp = 0
	g.party.ray = ray
	g.mark_battle_ko("ray")
	living = g.battle_living_ids()
	lines.append("after ko living=%s deployed.ray=%s" % [str(living), g.deployed.ray])
	if living.has("ray") or bool(g.deployed.ray):
		ok = false
		lines.append("FAIL ko cleanup")

	# Item use
	g.add_item("potion", 1)
	var before_hp: int = int(g.member("zoro").hp)
	g.party.zoro.hp = maxi(1, before_hp - 30)
	var used: Dictionary = g.use_consumable("potion", "zoro")
	lines.append("potion=%s" % used.msg)
	if not bool(used.ok):
		ok = false

	# Restore and end battle path
	g.revive_at_town_gate()
	lines.append("after revive zoro.hp=%d deployed=%s" % [g.member("zoro").hp, str(g.deployed)])
	g.end_battle()

	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	for line in lines:
		print(line)
	quit(0 if ok else 1)

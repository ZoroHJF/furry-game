extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var g = root.get_node_or_null("Game")
	if g == null:
		print("RESULT: FAIL")
		print("Game autoload missing")
		quit(1)
		return
	var ok := true
	var lines: PackedStringArray = []
	var sheet: Dictionary = g.combat_sheet("zoro")
	lines.append("zoro atk=%s hp=%s/%s" % [sheet.atk, sheet.hp, sheet.max_hp])
	var before := int(sheet.atk)
	var note: String = g.wear_gear("zoro", "sword")
	lines.append("wear=%s" % note)
	var after: Dictionary = g.combat_sheet("zoro")
	lines.append("after atk=%s" % after.atk)
	if int(after.atk) <= before:
		ok = false
		lines.append("FAIL gear")
	var bag: Array = g.bag_entries_for("use")
	lines.append("bag use=%d" % bag.size())
	if bag.is_empty():
		ok = false
	var pool: Dictionary = g.member("zoro")
	pool.hp = maxi(1, int(pool.hp) - 20)
	g.party.zoro = pool
	var used: Dictionary = g.use_consumable("potion", "zoro")
	lines.append("potion=%s" % used.msg)
	if not bool(used.ok):
		ok = false
	g.take_off_gear("zoro", "weapon")
	g.join_party("ray")
	var dnote: String = g.toggle_deploy("ray")
	lines.append("deploy=%s count=%d" % [dnote, g.deployed_count()])
	if g.deployed_count() < 2:
		ok = false
	g.add_item("book_jnshuiqiang", 1)
	if g.learn_skill("ray", "jnshuiqiang"):
		lines.append("learned ok")
	else:
		ok = false
		lines.append("FAIL learn")
	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	for line in lines:
		print(line)
	quit(0 if ok else 1)

extends SceneTree
## Headless: monster acts/skills/cd_divisor export + cooldown math + battle enemy wiring.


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
	var GameData = load("res://scripts/data/game_data.gd")

	# Export fields present; current stock acts=1, empty skills
	var all: Array = GameData.all_monsters()
	lines.append("monsters=%d" % all.size())
	if all.is_empty():
		ok = false
		lines.append("FAIL no monsters")
	for m in all:
		var acts: int = int(m.get("acts", 0))
		if acts != 1:
			ok = false
			lines.append("FAIL %s acts=%d expected 1" % [m.get("id", "?"), acts])
		if not m.has("skills") or not m.has("cd_divisor"):
			ok = false
			lines.append("FAIL %s missing skills/cd_divisor" % m.get("id", "?"))
	lines.append("sample minotaur acts=%s skills=%s cd=%s" % [
		GameData.monster_by_id("minotaur").get("acts", "?"),
		str(GameData.monster_by_id("minotaur").get("skills", [])),
		GameData.monster_by_id("minotaur").get("cd_divisor", "?"),
	])

	# Parse helpers
	var parsed: Array = GameData.parse_monster_skill_ids("bite；jnbaoji; jnshuiqiang")
	lines.append("parse=%s" % str(parsed))
	if parsed.size() != 3 or str(parsed[0]) != "bite" or str(parsed[1]) != "jnbaoji":
		ok = false
		lines.append("FAIL parse_monster_skill_ids")

	# Cooldown: ceil(mp / divisor)
	var cd4: int = GameData.monster_skill_cooldown_turns(20, 5)
	var cd5: int = GameData.monster_skill_cooldown_turns(20, 4)
	var cd_ceil: int = GameData.monster_skill_cooldown_turns(15, 4)
	var cd0: int = GameData.monster_skill_cooldown_turns(20, 0)
	lines.append("cd 20/5=%d 20/4=%d 15/4=%d 20/0=%d" % [cd4, cd5, cd_ceil, cd0])
	if cd4 != 4 or cd5 != 5 or cd_ceil != 4 or cd0 != 0:
		ok = false
		lines.append("FAIL cooldown math")

	# Battle enemy gets acts/skills/skill_cd
	g._build_battle_enemies(false, "minotaur")
	if g.battle_enemies.is_empty():
		ok = false
		lines.append("FAIL battle_enemies empty")
		_finish(ok, lines)
		return
	var foe: Dictionary = g.battle_enemies[0]
	lines.append("foe acts=%s skills=%s cd_div=%s skill_cd=%s" % [
		foe.get("acts", "?"), str(foe.get("skills", [])), foe.get("cd_divisor", "?"), str(foe.get("skill_cd", {}))
	])
	if int(foe.get("acts", 0)) != 1:
		ok = false
		lines.append("FAIL foe acts")

	# Inject skills + divisor and verify ready / tick / use CD
	g.update_battle_enemy(str(foe.uid), {
		"skills": ["bite", "jnbaoji"],
		"cd_divisor": 5,
		"skill_cd": {"bite": 0, "jnbaoji": 0},
	})
	var ready0: Array = g.enemy_ready_skills(str(foe.uid))
	lines.append("ready0=%s" % str(ready0))
	if ready0.size() != 2:
		ok = false
		lines.append("FAIL ready skills")

	# Simulate using jnbaoji: mp20 / 5 = 4
	var sk: Dictionary = GameData.skill_by_id("jnbaoji")
	var turns: int = GameData.monster_skill_cooldown_turns(int(sk.mp), 5)
	g.update_battle_enemy(str(foe.uid), {"skill_cd": {"bite": 0, "jnbaoji": turns}})
	var ready1: Array = g.enemy_ready_skills(str(foe.uid))
	lines.append("after jnbaoji cd ready=%s turns=%d" % [str(ready1), turns])
	if ready1.has("jnbaoji") or not ready1.has("bite") or turns != 4:
		ok = false
		lines.append("FAIL skill CD gate")

	g.tick_enemy_skill_cooldowns(str(foe.uid))
	var e2: Dictionary = g.battle_enemy_by_uid(str(foe.uid))
	var left: int = int(e2.skill_cd.get("jnbaoji", -1))
	lines.append("after tick jnbaoji cd=%d" % left)
	if left != 3:
		ok = false
		lines.append("FAIL tick cooldown")

	# Multi-act field
	g.update_battle_enemy(str(foe.uid), {"acts": 2})
	if int(g.battle_enemy_by_uid(str(foe.uid)).get("acts", 0)) != 2:
		ok = false
		lines.append("FAIL set acts=2")

	_finish(ok, lines)


func _finish(ok: bool, lines: PackedStringArray) -> void:
	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	for line in lines:
		print(line)
	quit(0 if ok else 1)

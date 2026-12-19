extends SceneTree
## Headless: MonsterAI scoring — tactical target by equipped skills, heal gate, CD.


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
	var MonsterAI = load("res://scripts/combat/monster_ai.gd")

	# Ensure zoro has a heal/support skill on for tactical tag; ray damage-only if possible.
	# starting kits may already include skills — force known set for probe.
	g.learned = {
		"zoro": [{"id": "jnjinjibaoza", "on": true}, {"id": "bite", "on": true}],
		"ray": [{"id": "bite", "on": true}],
		"shadow": [{"id": "jnzhengbang", "on": true}],
	}
	g.join_party("ray")
	g.join_party("shadow")
	g.deployed = {"zoro": true, "ray": true, "shadow": true}
	g.battle_line = ["zoro", "ray", "shadow"]
	g.in_battle = true
	# Damage both so HP ratios matter; zoro lower.
	var z: Dictionary = g.member("zoro")
	var zs: Dictionary = g.combat_sheet("zoro")
	z.hp = maxi(1, int(floor(float(zs.max_hp) * 0.15)))
	g.party.zoro = z
	var r: Dictionary = g.member("ray")
	var rs: Dictionary = g.combat_sheet("ray")
	r.hp = int(rs.max_hp)
	g.party.ray = r
	var sh: Dictionary = g.member("shadow")
	var ss: Dictionary = g.combat_sheet("shadow")
	sh.hp = int(ss.max_hp)
	g.party.shadow = sh

	var tac_z: bool = MonsterAI.is_tactical_target("zoro")
	var tac_r: bool = MonsterAI.is_tactical_target("ray")
	lines.append("tactical zoro=%s ray=%s" % [tac_z, tac_r])
	if not tac_z or tac_r:
		ok = false
		lines.append("FAIL tactical tag should be zoro only (heal skill on)")

	g._build_battle_enemies(false, "minotaur")
	var foe: Dictionary = g.battle_enemies[0]
	foe = g.battle_enemy_by_uid(str(foe.uid))
	lines.append("foe ai=%s skills=%s" % [foe.get("ai", "?"), str(foe.get("skills", []))])
	if str(GameData.normalize_monster_ai(str(foe.get("ai", "")))) == "":
		ok = false

	# Fixed RNG: decide should prefer low-HP tactical zoro over full-HP ray often.
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var zoro_picks := 0
	var n := 40
	for i in n:
		var plan: Dictionary = MonsterAI.decide(foe, rng, {})
		if str(plan.get("target_id", "")) == "zoro":
			zoro_picks += 1
	lines.append("seed42 zoro_target_picks=%d/%d" % [zoro_picks, n])
	if zoro_picks < int(n * 0.45):
		ok = false
		lines.append("FAIL expected zoro preferred as low-HP tactical target")

	# Full HP foe: heal skill should lose to attacks.
	g.update_battle_enemy(str(foe.uid), {
		"hp": int(foe.max_hp),
		"skills": ["jnjinjibaoza", "jnshuiqiang"],
		"skill_cd": {"jnjinjibaoza": 0, "jnshuiqiang": 0},
		"ai": "aggressive",
		"cd_divisor": 5,
	})
	foe = g.battle_enemy_by_uid(str(foe.uid))
	rng.seed = 7
	var heal_picks := 0
	for j in 20:
		var p2: Dictionary = MonsterAI.decide(foe, rng, {})
		if str(p2.get("skill_id", "")) == "jnjinjibaoza":
			heal_picks += 1
	lines.append("fullhp heal_picks=%d/20" % heal_picks)
	if heal_picks > 2:
		ok = false
		lines.append("FAIL heal should rarely win at full HP")

	# Low HP + support AI: heal preferred.
	g.update_battle_enemy(str(foe.uid), {
		"hp": maxi(1, int(floor(float(foe.max_hp) * 0.25))),
		"ai": "support",
		"skill_cd": {"jnjinjibaoza": 0, "jnshuiqiang": 0},
	})
	foe = g.battle_enemy_by_uid(str(foe.uid))
	rng.seed = 3
	var heal2 := 0
	for k in 20:
		var p3: Dictionary = MonsterAI.decide(foe, rng, {})
		if str(p3.get("skill_id", "")) == "jnjinjibaoza":
			heal2 += 1
	lines.append("lowhp support heal_picks=%d/20" % heal2)
	if heal2 < 10:
		ok = false
		lines.append("FAIL support AI should heal when low HP")

	# CD blocks skill
	g.update_battle_enemy(str(foe.uid), {"skill_cd": {"jnjinjibaoza": 3, "jnshuiqiang": 3}})
	var ready: Array = g.enemy_ready_skills(str(foe.uid))
	lines.append("on_cd ready=%s" % str(ready))
	if not ready.is_empty():
		ok = false
		lines.append("FAIL ready skills should be empty when all on CD")

	# --- Phase B: focus fire + heal reserve ---
	var BattleAiContext = load("res://scripts/combat/battle_ai_context.gd")
	var ctx = BattleAiContext.new()
	ctx.reserve_focus("zoro")
	g.update_battle_enemy(str(foe.uid), {
		"hp": int(foe.max_hp),
		"ai": "aggressive",
		"skills": ["jnshuiqiang"],
		"skill_cd": {"jnshuiqiang": 0},
	})
	foe = g.battle_enemy_by_uid(str(foe.uid))
	# Raise ray/shadow also low so focus bias is the differentiator vs random low-HP.
	r.hp = maxi(1, int(floor(float(rs.max_hp) * 0.15)))
	g.party.ray = r
	sh.hp = maxi(1, int(floor(float(ss.max_hp) * 0.15)))
	g.party.shadow = sh
	rng.seed = 11
	var focus_picks := 0
	for fi in 30:
		var pf: Dictionary = MonsterAI.decide(foe, rng, ctx)
		if str(pf.get("target_id", "")) == "zoro":
			focus_picks += 1
	lines.append("focus_bias zoro_picks=%d/30" % focus_picks)
	if focus_picks < 18:
		ok = false
		lines.append("FAIL focus_id should pull attacks onto zoro")

	# Two supports: second should not heal same reserved ally.
	g.battle_enemies = [
		{
			"uid": "e1", "id": "pinru", "name": "A", "hp": 20, "max_hp": 100,
			"atk": 10, "def": 5, "crit": 0, "tough": 0, "hit": 0, "dodge": 0,
			"element": "", "acts": 1, "skills": ["jnjinjibaoza"], "cd_divisor": 5,
			"skill_cd": {"jnjinjibaoza": 0}, "ai": "support", "rank": 2, "last_skill_id": "",
		},
		{
			"uid": "e2", "id": "shixian", "name": "B", "hp": 90, "max_hp": 100,
			"atk": 10, "def": 5, "crit": 0, "tough": 0, "hit": 0, "dodge": 0,
			"element": "", "acts": 1, "skills": ["jnjinjibaoza"], "cd_divisor": 5,
			"skill_cd": {"jnjinjibaoza": 0}, "ai": "support", "rank": 2, "last_skill_id": "",
		},
	]
	var ctx2 = BattleAiContext.new()
	var a: Dictionary = g.battle_enemy_by_uid("e1")
	var b: Dictionary = g.battle_enemy_by_uid("e2")
	rng.seed = 5
	var plan_a: Dictionary = MonsterAI.decide(a, rng, ctx2)
	lines.append("support A plan=%s target=%s" % [plan_a.get("skill_id", ""), plan_a.get("target_id", "")])
	if str(plan_a.get("skill_id", "")) == "jnjinjibaoza":
		ctx2.reserve_heal(str(plan_a.get("target_id", "")))
	rng.seed = 5
	var plan_b: Dictionary = MonsterAI.decide(b, rng, ctx2)
	lines.append("support B plan=%s target=%s reserved=%s" % [
		plan_b.get("skill_id", ""), plan_b.get("target_id", ""), str(ctx2.heal_reserved)
	])
	# B should not heal e1 if A already reserved e1 heal.
	if ctx2.is_heal_reserved("e1") and str(plan_b.get("skill_id", "")) == "jnjinjibaoza" and str(plan_b.get("target_id", "")) == "e1":
		ok = false
		lines.append("FAIL second support should not double-heal reserved e1")

	# Exported AI diversity
	var pin: Dictionary = GameData.monster_by_id("pinru")
	var ail: Dictionary = GameData.monster_by_id("aili")
	lines.append("export pinru.ai=%s aili.ai=%s" % [pin.get("ai", "?"), ail.get("ai", "?")])
	if str(pin.get("ai", "")) != "support" or str(ail.get("ai", "")) != "tactical":
		ok = false
		lines.append("FAIL expected pinru=support aili=tactical in export")

	# --- Boss (medium): export + HP phase skill preference ---
	var mino: Dictionary = GameData.monster_by_id("minotaur")
	var mino_ai: String = GameData.normalize_monster_ai(str(mino.get("ai", "")))
	var mino_skills: Array = GameData.parse_monster_skill_ids(mino.get("skills", []))
	lines.append("export minotaur.ai=%s skills=%d acts=%s hp=%s" % [
		mino_ai, mino_skills.size(), str(mino.get("acts", "?")), str(mino.get("max_hp", "?"))
	])
	if mino_ai != "boss":
		ok = false
		lines.append("FAIL minotaur AI should be boss in export")
	if mino_skills.size() < 6:
		ok = false
		lines.append("FAIL minotaur should have 6 skills")

	g._build_battle_enemies(false, "minotaur")
	var boss: Dictionary = g.battle_enemies[0]
	boss = g.battle_enemy_by_uid(str(boss.uid))
	var cds: Dictionary = {}
	for sid0 in boss.get("skills", []):
		cds[str(sid0)] = 0
	g.update_battle_enemy(str(boss.uid), {
		"ai": "boss",
		"hp": int(boss.max_hp),
		"skill_cd": cds,
		"last_skill_id": "",
	})
	boss = g.battle_enemy_by_uid(str(boss.uid))
	var ph1: int = MonsterAI.boss_phase(boss)
	lines.append("boss phase fullhp=%d" % ph1)
	if ph1 != 1:
		ok = false
		lines.append("FAIL full HP boss should be phase 1")

	# Phase 1: control (jnseyou) should win often vs pure nuke when all ready.
	rng.seed = 21
	var control_picks := 0
	var skill_picks := 0
	var n_boss := 30
	for bi in n_boss:
		var pb: Dictionary = MonsterAI.decide(boss, rng, {})
		var sidb := str(pb.get("skill_id", ""))
		if sidb != "":
			skill_picks += 1
		if sidb == "jnseyou":
			control_picks += 1
	lines.append("phase1 skill_picks=%d/%d jnseyou=%d" % [skill_picks, n_boss, control_picks])
	if skill_picks < int(n_boss * 0.7):
		ok = false
		lines.append("FAIL boss should prefer skills over basic in phase 1")
	if control_picks < 6:
		ok = false
		lines.append("FAIL phase1 should often pick control (jnseyou)")

	# Phase 2: low HP → prefer hard damage (jnbaoji 350%) over control.
	g.update_battle_enemy(str(boss.uid), {
		"hp": maxi(1, int(floor(float(boss.max_hp) * 0.35))),
		"skill_cd": cds.duplicate(true),
		"last_skill_id": "",
	})
	boss = g.battle_enemy_by_uid(str(boss.uid))
	var ph2: int = MonsterAI.boss_phase(boss)
	lines.append("boss phase lowhp=%d" % ph2)
	if ph2 != 2:
		ok = false
		lines.append("FAIL low HP boss should be phase 2")
	rng.seed = 33
	var nuke_picks := 0
	var seyou_p2 := 0
	for bj in n_boss:
		var pb2: Dictionary = MonsterAI.decide(boss, rng, {})
		var sid2 := str(pb2.get("skill_id", ""))
		if sid2 == "jnbaoji":
			nuke_picks += 1
		if sid2 == "jnseyou":
			seyou_p2 += 1
	lines.append("phase2 jnbaoji=%d jnseyou=%d /%d" % [nuke_picks, seyou_p2, n_boss])
	if nuke_picks < seyou_p2:
		ok = false
		lines.append("FAIL phase2 should prefer nuke (jnbaoji) over control")
	if nuke_picks < 8:
		ok = false
		lines.append("FAIL phase2 should pick jnbaoji often")

	# Rotation: last_skill penalty — after jnbaoji, next pick should rarely be jnbaoji again.
	g.update_battle_enemy(str(boss.uid), {
		"hp": maxi(1, int(floor(float(boss.max_hp) * 0.35))),
		"skill_cd": cds.duplicate(true),
		"last_skill_id": "jnbaoji",
	})
	boss = g.battle_enemy_by_uid(str(boss.uid))
	rng.seed = 44
	var same_again := 0
	for bk in 25:
		var pb3: Dictionary = MonsterAI.decide(boss, rng, {})
		if str(pb3.get("skill_id", "")) == "jnbaoji":
			same_again += 1
	lines.append("after jnbaoji repeat=%d/25" % same_again)
	if same_again > 8:
		ok = false
		lines.append("FAIL boss should rotate away from last_skill more often")

	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	for line in lines:
		print(line)
	quit(0 if ok else 1)

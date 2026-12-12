extends SceneTree
## Headless: BattleStatus store, modified_stat, tick, skip, skill effect apply/heal.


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
	var BattleStatus = load("res://scripts/combat/battle_status.gd")
	var GameData = load("res://scripts/data/game_data.gd")

	BattleStatus.clear_all()
	var ally: String = BattleStatus.ally_key("zoro")
	var foe: String = BattleStatus.foe_key("e0")

	# --- modified_stat stacking ---
	BattleStatus.add_status(ally, "statpct", "atk", -20, 2, "jnseyou")
	BattleStatus.add_status(ally, "statpct", "def", -20, 2, "jnseyou")
	var atk100: int = BattleStatus.modified_stat(ally, 100, "atk")
	var def100: int = BattleStatus.modified_stat(ally, 100, "def")
	lines.append("modified atk100->%d def100->%d" % [atk100, def100])
	if atk100 != 80 or def100 != 80:
		ok = false
		lines.append("FAIL expected 80/80 after -20%% atk/def")

	# Same effect+param refresh keeps turns (max), does not stack multipliers twice.
	BattleStatus.add_status(ally, "statpct", "atk", -20, 1, "jnseyou")
	var atk2: int = BattleStatus.modified_stat(ally, 100, "atk")
	lines.append("after refresh atk=%d turns_atk=%s" % [atk2, str(_turns_of(BattleStatus, ally, "statpct", "atk"))])
	if atk2 != 80:
		ok = false
		lines.append("FAIL refresh must not double-stack atk debuff")

	# --- tick durations ---
	BattleStatus.tick(ally)
	var left_atk: int = _turns_of(BattleStatus, ally, "statpct", "atk")
	lines.append("after 1 tick atk turns=%d" % left_atk)
	if left_atk != 1:
		ok = false
		lines.append("FAIL expected 1 turn left after first tick (had max 2)")
	BattleStatus.tick(ally)
	if BattleStatus.has_effect(ally, "statpct", "atk"):
		ok = false
		lines.append("FAIL atk debuff should expire after second tick")
	else:
		lines.append("atk debuff expired OK")

	# --- skip ---
	BattleStatus.clear_all()
	BattleStatus.add_status(foe, "skip", "", 0, 1, "jnkunbang")
	if not BattleStatus.has_skip(foe):
		ok = false
		lines.append("FAIL has_skip after add")
	BattleStatus.tick(foe)
	if BattleStatus.has_skip(foe):
		ok = false
		lines.append("FAIL skip should expire after 1 tick")
	else:
		lines.append("skip expire OK")

	# --- apply_skill_effects from table (jnseyou) ---
	BattleStatus.clear_all()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var notes: PackedStringArray = BattleStatus.apply_skill_effects("jnseyou", foe, rng)
	lines.append("jnseyou notes=%s" % ",".join(notes))
	if not BattleStatus.has_effect(foe, "statpct", "atk") or not BattleStatus.has_effect(foe, "statpct", "def"):
		ok = false
		lines.append("FAIL jnseyou should apply atk+def statpct")
	var m_atk: int = BattleStatus.modified_stat(foe, 50, "atk")
	if m_atk != 40:
		ok = false
		lines.append("FAIL jnseyou 50 atk -> expect 40 got %d" % m_atk)

	# --- heal from jnjinjibaoza ---
	var heal25: int = BattleStatus.heal_amount_from_skill("jnjinjibaoza", 200)
	lines.append("jnjinjibaoza heal on 200 max=%d" % heal25)
	if heal25 != 50:
		ok = false
		lines.append("FAIL heal 25%% of 200 expect 50")
	if int(BattleStatus.heal_amount_from_skill("jnseyou", 200)) != 0:
		ok = false
		lines.append("FAIL non-heal skill must return heal 0")
	if not bool(BattleStatus.skill_has_heal_effect("jnjinjibaoza")):
		ok = false
		lines.append("FAIL skill_has_heal_effect jnjinjibaoza")
	if bool(BattleStatus.skill_has_damage_effect("jnseyou")):
		ok = false
		lines.append("FAIL jnseyou must not report damage effect")
	if not bool(BattleStatus.skill_has_damage_effect("bite")):
		ok = false
		lines.append("FAIL bite must report damage effect")

	# --- chance: jnkunbang skip 50% ---
	BattleStatus.clear_all()
	var skip_hits: int = 0
	for i in 40:
		BattleStatus.clear_all()
		var r2 := RandomNumberGenerator.new()
		r2.seed = i + 7
		BattleStatus.apply_skill_effects("jnkunbang", ally, r2)
		if BattleStatus.has_skip(ally):
			skip_hits += 1
	lines.append("jnkunbang skip hits=%d/40 (chance~50%%)" % skip_hits)
	if skip_hits < 8 or skip_hits > 32:
		ok = false
		lines.append("FAIL skip chance far from ~50%%")

	# --- AI redundant penalty reads live store ---
	var MonsterAI = load("res://scripts/combat/monster_ai.gd")
	BattleStatus.clear_all()
	var zoro_k: String = BattleStatus.ally_key("zoro")
	BattleStatus.add_status(zoro_k, "statpct", "atk", -20, 2, "jnseyou")
	BattleStatus.add_status(zoro_k, "statpct", "def", -20, 2, "jnseyou")
	var pen: float = MonsterAI._redundant_status_penalty("jnseyou", zoro_k)
	lines.append("redundant jnseyou pen=%.1f" % pen)
	if pen > -79.0:
		ok = false
		lines.append("FAIL expected ~-80 for both atk+def already present")

	# --- battle clear hooks exist on Game ---
	g.in_battle = true
	BattleStatus.add_status(ally, "skip", "", 0, 2, "x")
	g.end_battle()
	if BattleStatus.has_skip(ally) or BattleStatus.list_of(ally).size() > 0:
		ok = false
		lines.append("FAIL end_battle should clear_all statuses")
	else:
		lines.append("end_battle clear_all OK")

	# --- action-end tick contract (flee fail / attack / item / skill all must tick once) ---
	# Simulates "member spent their turn without _finish_player_action" then manual tick,
	# matching battle_overlay failed-flee path after the 2026-12-12 fix.
	BattleStatus.clear_all()
	BattleStatus.add_status(ally, "statpct", "atk", -20, 2, "jnseyou")
	BattleStatus.add_status(ally, "skip", "", 0, 1, "jnkunbang")
	BattleStatus.tick(ally)
	var after_action_atk: int = _turns_of(BattleStatus, ally, "statpct", "atk")
	var after_action_skip: bool = BattleStatus.has_skip(ally)
	lines.append("action-end tick atk_turns=%d skip=%s" % [after_action_atk, str(after_action_skip)])
	if after_action_atk != 1:
		ok = false
		lines.append("FAIL action-end tick must leave atk at 1 turn")
	if after_action_skip:
		ok = false
		lines.append("FAIL action-end tick must expire 1-turn skip")

	# Table sanity: effects rows exist
	var fx_count: int = GameData.skill_effects_of("jnseyou").size()
	lines.append("jnseyou effect rows=%d" % fx_count)
	if fx_count < 2:
		ok = false

	for L in lines:
		print(L)
	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)


func _turns_of(BattleStatus, key: String, effect: String, param: String) -> int:
	for s in BattleStatus.list_of(key):
		if typeof(s) != TYPE_DICTIONARY:
			continue
		if str(s.get("effect", "")) == effect and str(s.get("param", "")) == param:
			return int(s.get("turns", 0))
	return 0

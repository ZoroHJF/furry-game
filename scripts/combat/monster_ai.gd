class_name MonsterAI
extends RefCounted
## Utility-style monster decision: scores (action, target) pairs and returns a plan.
## Does not apply damage, FX, or cooldowns — battle_overlay executes the plan.
## Phase B: personality weights + BattleAiContext (focus fire / heal reserve).
## Boss (medium): HP phase (>50% / ≤50%) skill preference + stronger rotation.

const _GameData = preload("res://scripts/data/game_data.gd")
const _BattleStatus = preload("res://scripts/combat/battle_status.gd")

## Boss phase split: ratio > this → phase 1 (setup); else phase 2 (pressure).
const BOSS_PHASE2_HP := 0.5

## Debug: last decide() candidate scores (newest first truncated).
static var last_debug: Array = []


static func noise_for_rank(rank: int) -> int:
	match clampi(rank, 1, 4):
		1:
			return 10
		2, 3:
			return 6
		_:
			return 3


static func normalize_ai(raw: String) -> String:
	var s := raw.strip_edges().to_lower()
	match s:
		"aggressive", "攻击", "进攻":
			return "aggressive"
		"tactical", "战术":
			return "tactical"
		"support", "辅助":
			return "support"
		"defensive", "防御":
			return "defensive"
		"boss", "首领", "头目":
			return "boss"
		_:
			return "aggressive"


## 1 = setup/control bias; 2 = damage pressure. Non-boss always 0.
static func boss_phase(foe: Dictionary) -> int:
	if normalize_ai(str(foe.get("ai", ""))) != "boss":
		return 0
	if _hp_ratio_foe(foe) > BOSS_PHASE2_HP:
		return 1
	return 2


## Party member is a high-value tactical target if an active battle skill
## is heal / buff-debuff / control (not pure damage).
static func is_tactical_target(member_id: String) -> bool:
	for rec in Game.learned_of(member_id):
		if typeof(rec) != TYPE_DICTIONARY or not bool(rec.get("on", false)):
			continue
		if _skill_is_support_or_control(str(rec.get("id", ""))):
			return true
	return false


static func _skill_is_support_or_control(skill_id: String) -> bool:
	var sk: Dictionary = _GameData.skill_by_id(skill_id)
	if sk.is_empty():
		return false
	var kind := str(sk.get("kind", ""))
	if kind.find("回复") >= 0 or kind.find("heal") >= 0:
		return true
	if kind.find("变化") >= 0 or kind.find("辅助") >= 0:
		return true
	for fx in _GameData.skill_effects_of(skill_id):
		if typeof(fx) != TYPE_DICTIONARY:
			continue
		var eff := str(fx.get("effect", ""))
		if eff == "heal" or eff == "statpct" or eff == "skip":
			return true
	return false


static func _is_heal_skill(skill_id: String, sk: Dictionary) -> bool:
	var kind := str(sk.get("kind", ""))
	if kind.find("回复") >= 0 or kind.find("heal") >= 0:
		return true
	if str(sk.get("target", "")) == "self" and int(sk.get("atk_percent", 0)) <= 0:
		for fx in _GameData.skill_effects_of(skill_id):
			if typeof(fx) == TYPE_DICTIONARY and str(fx.get("effect", "")) == "heal":
				return true
	return false


static func _ctx_focus(context) -> String:
	if context == null:
		return ""
	if typeof(context) == TYPE_DICTIONARY:
		return str(context.get("focus_id", ""))
	if context is Object and context.get("focus_id") != null:
		return str(context.focus_id)
	return ""


static func _ctx_heal_reserved(context, foe_uid: String) -> bool:
	if context == null:
		return false
	if typeof(context) == TYPE_DICTIONARY:
		var hr = context.get("heal_reserved", {})
		if typeof(hr) == TYPE_DICTIONARY:
			return bool(hr.get(foe_uid, false))
		return false
	if context is Object and context.has_method("is_heal_reserved"):
		return bool(context.is_heal_reserved(foe_uid))
	return false


## Returns { action: "attack"|"skill", skill_id, target_id, score, reason }.
## target_id: party member id for attacks; foe uid for heals.
static func decide(foe: Dictionary, rng: RandomNumberGenerator = null, context = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var uid := str(foe.get("uid", ""))
	var ai := normalize_ai(str(foe.get("ai", "aggressive")))
	var noise_cap := int(foe.get("ai_noise", 0))
	if noise_cap <= 0:
		noise_cap = noise_for_rank(int(foe.get("rank", 1)))
	var last_skill := str(foe.get("last_skill_id", ""))
	var focus := _ctx_focus(context)
	var candidates: Array = []

	var phase := boss_phase(foe)
	## Boss rotates harder so a 350% nuke cannot lock every action.
	var repeat_pen := 55.0 if ai == "boss" else 15.0

	# Basic attacks vs each living party member.
	for pid in Game.battle_living_ids():
		var score := _score_attack(foe, str(pid), ai, false, "", focus, phase)
		## Boss prefers skills over basic when any skill is ready.
		if ai == "boss":
			score -= 18.0
		score += rng.randi_range(0, maxi(0, noise_cap))
		candidates.append({
			"action": "attack",
			"skill_id": "",
			"target_id": str(pid),
			"score": score,
			"reason": "attack",
		})

	# Ready skills.
	for sid in Game.enemy_ready_skills(uid):
		var sk: Dictionary = _GameData.skill_by_id(str(sid))
		if sk.is_empty():
			continue
		var skill_id := str(sid)
		if _is_heal_skill(skill_id, sk) or str(sk.get("target", "enemy")) == "self":
			# Self + living ally foes (support/defensive prefer allies in need).
			var heal_targets: Array = _heal_target_foes(foe, ai)
			for ht in heal_targets:
				var tuid := str(ht.get("uid", ""))
				var hs := _score_heal_on(foe, ht, skill_id, sk, ai, context, phase)
				if last_skill == skill_id:
					hs -= repeat_pen
				hs += rng.randi_range(0, maxi(0, noise_cap))
				candidates.append({
					"action": "skill",
					"skill_id": skill_id,
					"target_id": tuid,
					"score": hs,
					"reason": "heal" if tuid == uid else "heal_ally",
				})
			continue
		# Offensive / status vs party.
		for pid2 in Game.battle_living_ids():
			var ss := _score_attack(foe, str(pid2), ai, true, skill_id, focus, phase)
			ss += _skill_base_bonus(skill_id, sk, ai, phase)
			ss += _redundant_status_penalty(skill_id, _BattleStatus.ally_key(str(pid2)))
			if last_skill == skill_id:
				ss -= repeat_pen
			ss += rng.randi_range(0, maxi(0, noise_cap))
			candidates.append({
				"action": "skill",
				"skill_id": skill_id,
				"target_id": str(pid2),
				"score": ss,
				"reason": "skill",
			})

	if candidates.is_empty():
		return {"action": "attack", "skill_id": "", "target_id": "", "score": 0, "reason": "empty"}

	candidates.sort_custom(func(a, b): return float(a.score) > float(b.score))
	last_debug = candidates.slice(0, mini(5, candidates.size()))
	return candidates[0]


## Who may receive a heal from this foe under current AI type.
static func _heal_target_foes(self_foe: Dictionary, ai: String) -> Array:
	var self_uid := str(self_foe.get("uid", ""))
	var out: Array = []
	# Always can consider self.
	out.append(self_foe)
	## Boss / aggressive: self only (solo focus).
	if ai == "aggressive" or ai == "boss":
		return out
	# Support / defensive / tactical: also injured allies.
	for e in Game.living_battle_enemies():
		var ouid := str(e.get("uid", ""))
		if ouid == self_uid:
			continue
		if _hp_ratio_foe(e) >= 0.99:
			continue
		out.append(e)
	return out


static func _hp_ratio_member(member_id: String) -> float:
	var sheet: Dictionary = Game.combat_sheet(member_id)
	var pool: Dictionary = Game.member(member_id)
	var mx := maxi(1, int(sheet.get("max_hp", 1)))
	return float(pool.get("hp", 0)) / float(mx)


static func _hp_ratio_foe(foe: Dictionary) -> float:
	var mx := maxi(1, int(foe.get("max_hp", 1)))
	return float(foe.get("hp", 0)) / float(mx)


static func _score_attack(
	foe: Dictionary,
	target_id: String,
	ai: String,
	is_skill: bool,
	_skill_id: String,
	focus: String,
	phase: int = 0
) -> float:
	var score := 30.0
	if is_skill:
		score = 40.0
	var ratio := _hp_ratio_member(target_id)
	if ratio < 0.2:
		score += 50.0
	elif ratio < 0.4:
		score += 30.0
	elif ratio < 0.6:
		score += 15.0
	if is_tactical_target(target_id):
		score += 20.0
		if ai == "tactical":
			score += 35.0
		elif ai == "boss":
			score += 18.0
	# Pack focus (phase B).
	if focus != "" and focus == target_id:
		score += 28.0
		if ai == "aggressive" or ai == "boss":
			score += 8.0

	match ai:
		"aggressive":
			score += 12.0
			if ratio < 0.4:
				score += 18.0
		"tactical":
			score += 4.0
		"support":
			score -= 18.0
		"defensive":
			if _hp_ratio_foe(foe) < 0.45:
				score -= 22.0
			elif is_tactical_target(target_id) or ratio < 0.35:
				score += 12.0
		"boss":
			score += 10.0
			if is_skill:
				score += 16.0
			## Phase 2: finish wounded harder.
			if phase >= 2:
				score += 14.0
				if ratio < 0.45:
					score += 22.0
			elif ratio < 0.35:
				score += 10.0
		_:
			pass
	return score


static func _skill_base_bonus(skill_id: String, sk: Dictionary, ai: String, phase: int = 0) -> float:
	var atk_pct := int(sk.get("atk_percent", 0))
	var bonus := float(atk_pct) / 10.0
	var kind := str(sk.get("kind", ""))
	var control := kind.find("变化") >= 0 or _skill_is_support_or_control(skill_id)
	var is_heal := _is_heal_skill(skill_id, sk)
	## Pure setup: no meaningful damage row (色诱 etc.).
	var pure_control := control and not is_heal and atk_pct <= 0
	var hybrid_control := control and not is_heal and atk_pct > 0
	if control and not is_heal:
		if ai == "tactical":
			bonus += 28.0
		elif ai == "support":
			bonus += 8.0
		elif ai == "boss":
			if phase <= 1:
				if pure_control:
					bonus += 60.0
				elif hybrid_control:
					bonus += 12.0
			else:
				if pure_control:
					bonus += 6.0
				elif hybrid_control:
					bonus += 4.0
		else:
			bonus += 5.0
	if ai == "aggressive" and atk_pct >= 200:
		bonus += 15.0
	if ai == "boss":
		if phase >= 2:
			## Phase 2: lean into hard hitters; pure control drops off.
			if pure_control:
				bonus -= 20.0
			if atk_pct >= 300:
				bonus += 48.0
			elif atk_pct >= 150:
				bonus += 24.0
			elif atk_pct >= 100:
				bonus += 12.0
		else:
			## Phase 1: prefer setup; keep nukes available but not dominant.
			if atk_pct >= 300:
				bonus -= 12.0
			elif atk_pct >= 150:
				bonus += 8.0
			elif atk_pct > 0 and not hybrid_control:
				bonus += 6.0
	return bonus


## Same debuff already on target → discourage re-applying.
static func _redundant_status_penalty(skill_id: String, target_key: String) -> float:
	var pen := 0.0
	for fx in _GameData.skill_effects_of(skill_id):
		if typeof(fx) != TYPE_DICTIONARY:
			continue
		var eff := str(fx.get("effect", ""))
		if eff == "statpct":
			if _BattleStatus.has_effect(target_key, "statpct", str(fx.get("param", ""))):
				pen -= 40.0
		elif eff == "skip":
			if _BattleStatus.has_skip(target_key):
				pen -= 40.0
	return pen


static func _score_heal_on(
	caster: Dictionary,
	target_foe: Dictionary,
	_skill_id: String,
	_sk: Dictionary,
	ai: String,
	context,
	phase: int = 0
) -> float:
	var tuid := str(target_foe.get("uid", ""))
	var self_uid := str(caster.get("uid", ""))
	var ratio := _hp_ratio_foe(target_foe)
	if ratio >= 0.99:
		return -100.0
	# Another monster already reserved healing this ally.
	if _ctx_heal_reserved(context, tuid):
		return -90.0

	var score := 20.0
	if ratio < 0.3:
		score += 90.0
	elif ratio < 0.5:
		score += 60.0
	elif ratio < 0.7:
		score += 25.0
	else:
		score += 5.0

	var is_self := tuid == self_uid
	if not is_self:
		# Ally heal: support/defensive only get meaningful scores.
		match ai:
			"support":
				score += 20.0
			"defensive":
				score += 12.0
			"tactical":
				score -= 5.0
			"aggressive", "boss":
				score -= 40.0
			_:
				score -= 10.0
		# Prefer healing the most injured ally.
		if ratio < 0.35:
			score += 10.0

	match ai:
		"support":
			score += 30.0
		"defensive":
			score += 20.0
			if is_self and ratio < 0.45:
				score += 15.0
		"aggressive":
			score -= 35.0
			if not is_self:
				score -= 20.0
		"tactical":
			score -= 12.0
		"boss":
			## Phase 1: almost never heal. Phase 2: only when critically low.
			if phase <= 1:
				score -= 50.0
			elif ratio < 0.28:
				score += 35.0
			elif ratio < 0.4:
				score += 5.0
			else:
				score -= 25.0
		_:
			pass
	return score

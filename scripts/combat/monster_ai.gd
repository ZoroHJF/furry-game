class_name MonsterAI
extends RefCounted
## Utility-style monster decision: scores (action, target) pairs and returns a plan.
## Does not apply damage, FX, or cooldowns — battle_overlay executes the plan.

const _GameData = preload("res://scripts/data/game_data.gd")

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
		"boss":
			return "boss"
		_:
			return "aggressive"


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


## snapshot keys used: party living ids via Game; optional context (phase B).
## Returns { action: "attack"|"skill", skill_id, target_id, score, reason }.
static func decide(foe: Dictionary, rng: RandomNumberGenerator = null, context: Dictionary = {}) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var uid := str(foe.get("uid", ""))
	var ai := normalize_ai(str(foe.get("ai", "aggressive")))
	var noise_cap := int(foe.get("ai_noise", 0))
	if noise_cap <= 0:
		noise_cap = noise_for_rank(int(foe.get("rank", 1)))
	var last_skill := str(foe.get("last_skill_id", ""))
	var candidates: Array = []

	# Basic attacks vs each living party member.
	for pid in Game.battle_living_ids():
		var score := _score_attack(foe, str(pid), ai, false, "")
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
			var hs := _score_heal(foe, skill_id, sk, ai)
			if last_skill == skill_id:
				hs -= 15
			hs += rng.randi_range(0, maxi(0, noise_cap))
			candidates.append({
				"action": "skill",
				"skill_id": skill_id,
				"target_id": uid, # self
				"score": hs,
				"reason": "heal_self",
			})
			continue
		# Offensive / status vs party.
		for pid2 in Game.battle_living_ids():
			var ss := _score_attack(foe, str(pid2), ai, true, skill_id)
			ss += _skill_base_bonus(skill_id, sk, ai)
			if last_skill == skill_id:
				ss -= 15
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
	var best: Dictionary = candidates[0]
	# Soft focus hint for phase B (ignored if empty).
	if context.has("focus_id") and str(context.focus_id) != "":
		pass
	return best


static func _hp_ratio_member(member_id: String) -> float:
	var sheet: Dictionary = Game.combat_sheet(member_id)
	var pool: Dictionary = Game.member(member_id)
	var mx := maxi(1, int(sheet.get("max_hp", 1)))
	return float(pool.get("hp", 0)) / float(mx)


static func _hp_ratio_foe(foe: Dictionary) -> float:
	var mx := maxi(1, int(foe.get("max_hp", 1)))
	return float(foe.get("hp", 0)) / float(mx)


static func _score_attack(foe: Dictionary, target_id: String, ai: String, is_skill: bool, skill_id: String) -> float:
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
			score += 25.0
	match ai:
		"aggressive":
			score += 8.0
			if ratio < 0.4:
				score += 10.0
		"support":
			score -= 10.0
		"defensive":
			if _hp_ratio_foe(foe) < 0.4:
				score -= 15.0
		_:
			pass
	# Phase-B focus bias if present on foe runtime (optional).
	if str(foe.get("focus_bias_id", "")) == target_id:
		score += 18.0
	return score


static func _skill_base_bonus(skill_id: String, sk: Dictionary, ai: String) -> float:
	var bonus := float(int(sk.get("atk_percent", 0))) / 10.0
	var kind := str(sk.get("kind", ""))
	if kind.find("变化") >= 0 or _skill_is_support_or_control(skill_id):
		if ai == "tactical":
			bonus += 20.0
		else:
			bonus += 5.0
	return bonus


static func _score_heal(foe: Dictionary, skill_id: String, sk: Dictionary, ai: String) -> float:
	var ratio := _hp_ratio_foe(foe)
	if ratio >= 0.99:
		return -100.0
	var score := 20.0
	if ratio < 0.3:
		score += 90.0
	elif ratio < 0.5:
		score += 60.0
	elif ratio < 0.7:
		score += 25.0
	else:
		score += 5.0
	match ai:
		"support":
			score += 25.0
		"defensive":
			score += 15.0
		"aggressive":
			score -= 25.0
		"tactical":
			score -= 10.0
		_:
			pass
	return score

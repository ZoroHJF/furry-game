class_name CombatLogic
extends RefCounted
## Port of legacy js/logic.js combat helpers.


static func damage_of(atk: int, def: int) -> int:
	return maxi(1, atk - def)


static func crit_rate(atk_crit: int, def_tough: int, rule: Dictionary) -> float:
	var base := float(rule.get("base", 10))
	var point := float(rule.get("point", 1))
	var cap := float(rule.get("cap", 50))
	var rate := (float(atk_crit - def_tough) * (point / 100.0)) + (base / 100.0)
	return minf(rate, cap / 100.0)


static func hit_rate(atk_hit: int, def_dodge: int, point: float = 1.0) -> float:
	var rate := 1.0 - float(def_dodge - atk_hit) * (point / 100.0)
	return clampf(rate, 0.0, 1.0)


static func skill_hit_rate(atk_hit: int, def_dodge: int, skill_hit: int, point: float = 1.0) -> float:
	return clampf(hit_rate(atk_hit, def_dodge, point) * (float(skill_hit) / 100.0), 0.0, 1.0)


static func element_mult(atk_el: String, def_el: String, rule: Dictionary) -> float:
	if atk_el.is_empty() or def_el.is_empty():
		return 1.0
	var beats: Dictionary = rule.get("beats", {})
	var adv := float(rule.get("adv", 2))
	var dis := float(rule.get("dis", 0.5))
	if beats.get(atk_el, "") == def_el:
		return adv
	if beats.get(def_el, "") == atk_el:
		return dis
	return 1.0


static func scaled_atk(atk: int, percent: int) -> int:
	return int(floor(float(atk) * float(percent) / 100.0))


static func strike(
	atk: int,
	def: int,
	atk_crit: int,
	def_tough: int,
	atk_el: String,
	def_el: String,
	atk_hit: int,
	def_dodge: int,
	crit_rule: Dictionary,
	hit_rule: Dictionary,
	elem_rule: Dictionary,
	atk_percent: int = 100,
	skill_hit: int = 100
) -> Dictionary:
	var point := float(hit_rule.get("point", 1))
	var h_rate := skill_hit_rate(atk_hit, def_dodge, skill_hit, point) if skill_hit != 100 or atk_percent != 100 else hit_rate(atk_hit, def_dodge, point)
	# Always use skill_hit_rate path when percent/skill provided; for normal attack skill_hit=100 atk_percent=100 equals hit_rate.
	h_rate = skill_hit_rate(atk_hit, def_dodge, skill_hit, point)
	var did_hit := randf() < h_rate
	if not did_hit:
		return {"amount": 0, "crit": false, "hit": false, "hit_rate": h_rate, "elem": 1.0}
	var amount := damage_of(scaled_atk(atk, atk_percent), def)
	var elem := element_mult(atk_el, def_el, elem_rule)
	amount = maxi(1, int(floor(float(amount) * elem)))
	var rate := crit_rate(atk_crit, def_tough, crit_rule)
	var crit := randf() < rate
	if crit:
		amount *= int(crit_rule.get("mult", 2))
	return {"amount": amount, "crit": crit, "hit": true, "hit_rate": h_rate, "elem": elem}


static func apply_damage(hp: int, amount: int) -> int:
	return maxi(0, hp - amount)


static func heal(hp: int, max_hp: int, amount: int) -> int:
	return mini(max_hp, hp + amount)


static func trait_scale(value: int, mult) -> int:
	var m := 1.0
	if typeof(mult) == TYPE_FLOAT or typeof(mult) == TYPE_INT:
		m = float(mult)
	return int(round(float(value) * m))


static func level_row(rows: Array, level: int) -> Dictionary:
	## Compact row [exp, hp, mp, atk, def, spd] → named dict. Empty if no table.
	if rows.is_empty():
		return {}
	var i := clampi(level - 1, 0, rows.size() - 1)
	var row = rows[i]
	if typeof(row) != TYPE_ARRAY or row.size() < 6:
		return {}
	return {
		"exp": int(row[0]),
		"hp": int(row[1]),
		"mp": int(row[2]),
		"atk": int(row[3]),
		"def": int(row[4]),
		"spd": int(row[5]),
	}


static func grant_exp(exp: int, level: int, rows: Array, max_level: int) -> Dictionary:
	## Spend current exp against each level's need; returns {exp, level, gained}.
	var next_exp := exp
	var next_level := level
	var cap := max_level if max_level > 0 else (rows.size() if not rows.is_empty() else next_level)
	var gained := 0
	while next_level < cap and next_level - 1 < rows.size():
		var row = rows[next_level - 1]
		if typeof(row) != TYPE_ARRAY or row.is_empty():
			break
		var need := int(row[0])
		if next_exp < need:
			break
		next_exp -= need
		next_level += 1
		gained += 1
	return {"exp": next_exp, "level": next_level, "gained": gained}


static func retune_max(current: int, old_max: int, new_max: int) -> int:
	## Keep current HP/MP when max grows; clamp when max shrinks.
	var next := current
	if new_max > old_max:
		next += new_max - old_max
	if next > new_max:
		next = new_max
	if next < 0:
		next = 0
	return next


static func gear_totals(pieces: Array) -> Dictionary:
	var sum := {"atk": 0, "def": 0, "spd": 0, "hp": 0, "mp": 0, "crit": 0, "tough": 0, "hit": 0, "dodge": 0}
	for row in pieces:
		if typeof(row) != TYPE_DICTIONARY:
			continue
		for k in sum.keys():
			sum[k] = int(sum[k]) + int(row.get(k, 0))
	return sum


static func retune_vital(current: int, base_max: int, before_bonus: int, after_bonus: int) -> int:
	var next := current
	var delta := after_bonus - before_bonus
	if delta > 0:
		next += delta
	var mx := base_max + after_bonus
	if next > mx:
		next = mx
	if next < 0:
		next = 0
	return next


static func gold_after_defeat(gold: int) -> int:
	return int(floor(float(gold) * GameData.defeat_gold_keep()))


static func flee_chance(rank: int, ally_level: int, monster_level: int, rule: Dictionary) -> Dictionary:
	if rank == int(rule.get("block_rank", 4)):
		return {"blocked": true, "chance": 0}
	var by_rank: Dictionary = rule.get("by_rank", {})
	if not by_rank.has(rank):
		return {"blocked": false, "chance": 0}
	var chance := int(by_rank[rank])
	var step := int(rule.get("level_step", 1))
	var diff := ally_level - monster_level
	if diff >= 1:
		chance += diff * step
	chance = clampi(chance, 0, 100)
	return {"blocked": false, "chance": chance}

class_name BattleStatus
extends RefCounted
## Battle-only status effects from skill_effects.json (statpct / skip / heal helpers).
## Keys: "ally:<member_id>" | "foe:<uid>". Cleared each battle.

const _GameData = preload("res://scripts/data/game_data.gd")
const _Logic = preload("res://scripts/combat/combat_logic.gd")

## key -> Array[{ effect, param, value, turns, skill_id }]
static var _store: Dictionary = {}


static func clear_all() -> void:
	_store.clear()


static func ally_key(member_id: String) -> String:
	return "ally:%s" % member_id


static func foe_key(uid: String) -> String:
	return "foe:%s" % uid


static func list_of(key: String) -> Array:
	var arr = _store.get(key, [])
	if typeof(arr) != TYPE_ARRAY:
		return []
	return arr


static func has_effect(key: String, effect: String, param: String = "") -> bool:
	for s in list_of(key):
		if typeof(s) != TYPE_DICTIONARY:
			continue
		if str(s.get("effect", "")) != effect:
			continue
		if param != "" and str(s.get("param", "")) != param:
			continue
		if int(s.get("turns", 0)) > 0:
			return true
	return false


static func has_skip(key: String) -> bool:
	return has_effect(key, "skip")


## Apply (1 + value/100) for each matching statpct. value may be negative (debuff).
static func modified_stat(key: String, base: int, stat: String) -> int:
	var mult := 1.0
	for s in list_of(key):
		if typeof(s) != TYPE_DICTIONARY:
			continue
		if str(s.get("effect", "")) != "statpct":
			continue
		if str(s.get("param", "")) != stat:
			continue
		if int(s.get("turns", 0)) <= 0:
			continue
		mult *= 1.0 + float(int(s.get("value", 0))) / 100.0
	return maxi(0, int(round(float(base) * mult)))


static func _set_list(key: String, arr: Array) -> void:
	if arr.is_empty():
		_store.erase(key)
	else:
		_store[key] = arr


## Replace same effect+param (refresh turns); otherwise append.
static func add_status(key: String, effect: String, param: String, value: int, turns: int, skill_id: String = "") -> void:
	if turns <= 0 and effect != "heal":
		return
	var arr: Array = list_of(key).duplicate(true)
	var replaced := false
	for i in arr.size():
		var s: Dictionary = arr[i]
		if str(s.get("effect", "")) == effect and str(s.get("param", "")) == param:
			s.effect = effect
			s.param = param
			s.value = value
			s.turns = maxi(int(s.get("turns", 0)), turns)
			s.skill_id = skill_id
			arr[i] = s
			replaced = true
			break
	if not replaced:
		arr.append({
			"effect": effect,
			"param": param,
			"value": value,
			"turns": turns,
			"skill_id": skill_id,
		})
	_set_list(key, arr)


## Tick durations after a unit's action opportunity (acted or skipped).
static func tick(key: String) -> Array:
	var expired: Array = []
	var arr: Array = list_of(key).duplicate(true)
	var next: Array = []
	for s in arr:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		var left := int(s.get("turns", 0)) - 1
		if left <= 0:
			expired.append(s)
			continue
		s.turns = left
		next.append(s)
	_set_list(key, next)
	return expired


static func skill_has_damage_effect(skill_id: String) -> bool:
	if skill_id == "":
		return true ## basic attack
	for fx in _GameData.skill_effects_of(skill_id):
		if typeof(fx) == TYPE_DICTIONARY and str(fx.get("effect", "")) == "damage":
			return true
	return false


## Roll and apply non-damage effects onto target_key. Returns log fragments.
static func apply_skill_effects(skill_id: String, target_key: String, rng: RandomNumberGenerator = null) -> PackedStringArray:
	var notes: PackedStringArray = []
	if skill_id == "" or target_key == "":
		return notes
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	for fx in _GameData.skill_effects_of(skill_id):
		if typeof(fx) != TYPE_DICTIONARY:
			continue
		var eff := str(fx.get("effect", ""))
		if eff == "damage":
			continue
		var chance := int(fx.get("chance", 100))
		if chance < 100 and rng.randi_range(1, 100) > chance:
			continue
		match eff:
			"statpct":
				var param := str(fx.get("param", ""))
				var value := int(fx.get("value", 0))
				var dur := maxi(1, int(fx.get("duration", 1)))
				add_status(target_key, "statpct", param, value, dur, skill_id)
				var label := param
				if param == "atk":
					label = "攻击"
				elif param == "def":
					label = "防御"
				if value < 0:
					notes.append("%s下降了。" % label)
				else:
					notes.append("%s上升了。" % label)
			"skip":
				var dur2 := maxi(1, int(fx.get("duration", 1)))
				add_status(target_key, "skip", "", 0, dur2, skill_id)
				notes.append("行动被封禁了。")
			"heal":
				## Heal is applied by caller with HP numbers; note only if needed.
				pass
			_:
				pass
	return notes


## True if skill_effects has a heal row.
static func skill_has_heal_effect(skill_id: String) -> bool:
	if skill_id == "":
		return false
	for fx in _GameData.skill_effects_of(skill_id):
		if typeof(fx) == TYPE_DICTIONARY and str(fx.get("effect", "")) == "heal":
			return true
	return false


## Resolve heal amount from skill_effects heal row. No heal row → 0 (no silent fallback).
static func heal_amount_from_skill(skill_id: String, max_hp: int) -> int:
	for fx in _GameData.skill_effects_of(skill_id):
		if typeof(fx) != TYPE_DICTIONARY:
			continue
		if str(fx.get("effect", "")) != "heal":
			continue
		var param := str(fx.get("param", ""))
		var value := int(fx.get("value", 25))
		if param == "maxHpPercent":
			return int(floor(float(max_hp) * float(value) / 100.0))
		if param == "flat" or param == "":
			return value
	return 0

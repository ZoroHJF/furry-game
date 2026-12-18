extends RefCounted
## Battle formation: trait→slot assignment, feet positions, UI order helpers.
## Slots after 2↔3 swap: 3 TL, 1 TR, 4 BL, 2 BR. Array rotated 30° CCW on stage.

const CARD_SLOT_ORDER: Array = [4, 3, 2, 1] ## left → right
const HP_SLOT_ORDER: Array = [1, 2, 3, 4] ## top → bottom

## Confirmed mockup feet (stage 1280×500), 30° CCW near-square, party BL / enemy TR.
## Party 2/3 swapped vs original mockup corners.
## Shifted up 40px so the front rank clears the log bar under the stage.
const _PARTY_FEET: Dictionary = {
	3: Vector2(172, 235),
	1: Vector2(318, 314),
	4: Vector2(102, 346),
	2: Vector2(248, 425),
}
const _ENEMY_FEET: Dictionary = {
	3: Vector2(1078, 145),
	1: Vector2(932, 224),
	4: Vector2(1148, 254),
	2: Vector2(1002, 335),
}

const _TRAIT_DEF := "防御"
const _TRAIT_ATK := "攻击"
const _TRAIT_AID := "辅助"


static func party_feet(slot: int) -> Vector2:
	return _PARTY_FEET.get(slot, Vector2(220, 350))


static func enemy_feet(slot: int) -> Vector2:
	return _ENEMY_FEET.get(slot, Vector2(1000, 260))


static func trait_of_member(member_id: String) -> String:
	var m: Dictionary = Game.member(member_id)
	var t := str(m.get("trait", ""))
	if t == _TRAIT_DEF or t == _TRAIT_ATK or t == _TRAIT_AID:
		return t
	## Unknown trait fills like attack.
	return _TRAIT_ATK


## Returns Dictionary slot(int 1..4) -> member_id (String). Missing keys = empty.
static func assign_party_slots(member_ids: Array) -> Dictionary:
	var slots: Dictionary = {}
	var placed: Dictionary = {} ## id -> true
	var defs: Array = []
	var atks: Array = []
	var aids: Array = []
	for raw in member_ids:
		var id := str(raw)
		if id == "" or placed.has(id):
			continue
		match trait_of_member(id):
			_TRAIT_DEF:
				defs.append(id)
			_TRAIT_AID:
				aids.append(id)
			_:
				atks.append(id)

	## Primary seats.
	if defs.size() > 0:
		_put(slots, placed, 1, str(defs[0]))
	if atks.size() > 0:
		_put(slots, placed, 2, str(atks[0]))
	if atks.size() > 1:
		_put(slots, placed, 3, str(atks[1]))
	if aids.size() > 0:
		_put(slots, placed, 4, str(aids[0]))

	## Overflow: extra 防御 → 2,3,4
	for i in range(1, defs.size()):
		_put_first_free(slots, placed, [2, 3, 4], str(defs[i]))
	## Extra 辅助 → 2,3,1
	for i in range(1, aids.size()):
		_put_first_free(slots, placed, [2, 3, 1], str(aids[i]))
	## Extra 攻击 (>2) → 4,1
	for i in range(2, atks.size()):
		_put_first_free(slots, placed, [4, 1], str(atks[i]))

	## Any still unplaced (safety) → 1,2,3,4
	for raw in member_ids:
		var id2 := str(raw)
		if id2 == "" or placed.has(id2):
			continue
		_put_first_free(slots, placed, [1, 2, 3, 4], id2)
	return slots


## Fill enemy slots 1..n in order for n foes (formation seats, not trait-based).
static func assign_enemy_slots(count: int) -> Array:
	var out: Array = []
	var n := clampi(count, 0, 4)
	for s in range(1, n + 1):
		out.append(s)
	return out


## Compact UI list: for each slot in order, if occupied append value from slot_map.
static func compact_ids(slot_map: Dictionary, order: Array) -> Array:
	var out: Array = []
	for s in order:
		var id := str(slot_map.get(int(s), ""))
		if id != "":
			out.append(id)
	return out


## Display labels: "Lv N  name" (+ a/b/c/d when the same base name appears more than once).
static func display_names_for_enemies(enemies: Array) -> Array:
	var counts: Dictionary = {}
	for e in enemies:
		var base := str(e.get("name", e.get("id", "?")))
		counts[base] = int(counts.get(base, 0)) + 1
	var seen: Dictionary = {}
	var labels: Array = []
	var letters := ["a", "b", "c", "d"]
	for e in enemies:
		var base2 := str(e.get("name", e.get("id", "?")))
		var lv := int(e.get("level", 1))
		var bare: String = base2
		if int(counts.get(base2, 0)) > 1:
			var i := int(seen.get(base2, 0))
			seen[base2] = i + 1
			var suf: String = str(letters[mini(i, letters.size() - 1)])
			bare = "%s%s" % [base2, suf]
		labels.append("Lv%d %s" % [lv, bare])
	return labels


static func _put(slots: Dictionary, placed: Dictionary, slot: int, id: String) -> bool:
	if id == "" or placed.has(id):
		return false
	if str(slots.get(slot, "")) != "":
		return false
	slots[slot] = id
	placed[id] = true
	return true


static func _put_first_free(slots: Dictionary, placed: Dictionary, order: Array, id: String) -> bool:
	for s in order:
		if _put(slots, placed, int(s), id):
			return true
	return false

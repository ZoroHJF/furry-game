extends RefCounted
class_name CraftRules
## Match craft recipes against the materials of the one public recipe the player selected.
## A hidden recipe (any slot) is not listed. It still fits when each of its slots can be
## filled from those materials. A shorter pattern fits; an empty any slot does not.
## Hidden recipes never raise the material cost. Their chances are summed for the
## "N%可获得额外道具" line, then each one is rolled on its own.


static func plan(recipes: Array, recipe_id: String, owned: Dictionary) -> Dictionary:
	var selected: Dictionary = {}
	for row in recipes:
		if typeof(row) != TYPE_DICTIONARY:
			continue
		if str(row.get("id", "")) == recipe_id:
			selected = row
			break
	if selected.is_empty() or bool(selected.get("hidden", false)):
		return {"ok": false, "reason": "找不到这条配方。", "materials": [], "max_batch": 0, "hidden": [], "hidden_chance": 0}
	var slots: Array = selected.get("slots", [])
	var cost := _cost_of(slots)
	if cost.is_empty():
		return {"ok": false, "reason": "这条配方没有材料。", "materials": [], "max_batch": 0, "hidden": [], "hidden_chance": 0}
	var materials: Array = []
	var batch := 999999
	for slot in slots:
		if typeof(slot) != TYPE_DICTIONARY:
			continue
		var iid := str(slot.get("id", ""))
		if iid == "" or iid == "any":
			continue
		var need := maxi(1, int(slot.get("count", 1)))
		var have := int(owned.get(iid, 0))
		materials.append({"id": iid, "count": need, "have": have})
		batch = mini(batch, int(have / need))
	if materials.is_empty():
		return {"ok": false, "reason": "这条配方没有材料。", "materials": [], "max_batch": 0, "hidden": [], "hidden_chance": 0}
	if batch == 999999:
		batch = 0
	batch = maxi(0, batch)
	var have_ids: Array = []
	for slot in slots:
		if typeof(slot) != TYPE_DICTIONARY:
			continue
		var sid := str(slot.get("id", ""))
		if sid != "" and sid != "any":
			have_ids.append(sid)
	var hidden: Array = []
	var hidden_chance := 0
	for row in recipes:
		if typeof(row) != TYPE_DICTIONARY or not bool(row.get("hidden", false)):
			continue
		if str(row.get("id", "")) == recipe_id:
			continue
		if not _hidden_fits(row.get("slots", []), have_ids, cost):
			continue
		var chance := clampi(int(row.get("chance", 0)), 0, 100)
		hidden.append({
			"id": str(row.get("id", "")),
			"output": str(row.get("output", "")),
			"chance": chance,
		})
		hidden_chance += chance
	var ok := batch >= 1
	return {
		"ok": ok,
		"reason": "" if ok else "材料不足。",
		"recipe_id": recipe_id,
		"materials": materials,
		"chance": clampi(int(selected.get("chance", 0)), 0, 100),
		"output": str(selected.get("output", "")),
		"max_batch": batch,
		"hidden": hidden,
		"hidden_chance": hidden_chance,
	}


static func roll_success(chance: int, roll: int) -> bool:
	if chance >= 100:
		return true
	if chance <= 0:
		return false
	return roll >= 1 and roll <= chance


static func _cost_of(slots: Array) -> Dictionary:
	var cost := {}
	for slot in slots:
		if typeof(slot) != TYPE_DICTIONARY:
			continue
		var iid := str(slot.get("id", ""))
		if iid == "" or iid == "any":
			continue
		var need := maxi(1, int(slot.get("count", 1)))
		cost[iid] = int(cost.get(iid, 0)) + need
	return cost


static func _hidden_fits(slots: Array, have_ids: Array, concrete_cost: Dictionary) -> bool:
	if typeof(slots) != TYPE_ARRAY or slots.is_empty():
		return false
	if slots.size() > have_ids.size():
		return false
	var pool: Array = have_ids.duplicate()
	var anys: Array = []
	for slot in slots:
		if typeof(slot) != TYPE_DICTIONARY:
			return false
		var sid := str(slot.get("id", ""))
		var cnt := maxi(1, int(slot.get("count", 1)))
		if sid == "any":
			anys.append(cnt)
			continue
		var idx := pool.find(sid)
		if idx < 0:
			return false
		if cnt > int(concrete_cost.get(sid, 0)):
			return false
		pool.remove_at(idx)
	if pool.size() < anys.size():
		return false
	for cnt in anys:
		var bound := str(pool.pop_front())
		if int(cnt) > int(concrete_cost.get(bound, 0)):
			return false
	return true

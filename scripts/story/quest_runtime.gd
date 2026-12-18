extends RefCounted
## Quest log, objective progress, and tracked (pinned) quests.
## Access Game via _game() so this script can compile while the Game autoload loads.


const _GameData = preload("res://scripts/data/game_data.gd")
const _EVENT_PATH := "res://scripts/story/event_runtime.gd"

const STATUS_NONE := "none"
const STATUS_ACTIVE := "active"
## Objectives are done, but rewards stay locked until the player claims them.
const STATUS_CLAIMABLE := "claimable"
const STATUS_COMPLETED := "completed"
const STATUS_FAILED := "failed"
const STATUS_ABANDONED := "abandoned"

const MAX_TRACKED := 2


static func _game() -> Node:
	return Engine.get_main_loop().root.get_node("Game")


static func _events():
	return load(_EVENT_PATH)


static func _notify_status(quest_id: String, to_status: String) -> void:
	_events().on_quest_status(quest_id, to_status)


static func clear_all() -> void:
	var g := _game()
	g.quest_log.clear()
	g.tracked_quests.clear()


static func quest_status(quest_id: String) -> String:
	var g := _game()
	if not g.quest_log.has(quest_id):
		return STATUS_NONE
	var row: Dictionary = g.quest_log[quest_id]
	return str(row.get("status", STATUS_NONE))


static func is_objective_done(quest_id: String, obj_id: String) -> bool:
	var g := _game()
	if not g.quest_log.has(quest_id):
		return false
	var row: Dictionary = g.quest_log[quest_id]
	var objs = row.get("objs", {})
	if typeof(objs) != TYPE_DICTIONARY:
		return false
	return bool(objs.get(obj_id, false))


static func start_quest(quest_id: String) -> bool:
	var g := _game()
	var def: Dictionary = _GameData.quest_by_id(quest_id)
	if def.is_empty():
		push_warning("QuestRuntime.start_quest unknown id: %s" % quest_id)
		return false
	var st := quest_status(quest_id)
	if st == STATUS_ACTIVE or st == STATUS_CLAIMABLE or st == STATUS_COMPLETED:
		return false
	var objs := {}
	for row in _GameData.objectives_of_quest(quest_id):
		objs[str(row.get("id", ""))] = false
	g.quest_log[quest_id] = {
		"status": STATUS_ACTIVE,
		"objs": objs,
	}
	## Auto-pin newly accepted quests into the guide when a slot is free.
	if g.tracked_quests.size() < MAX_TRACKED and not g.tracked_quests.has(quest_id):
		g.tracked_quests.append(quest_id)
	_emit()
	_notify_status(quest_id, STATUS_ACTIVE)
	return true


static func abandon_quest(quest_id: String) -> bool:
	var g := _game()
	var def: Dictionary = _GameData.quest_by_id(quest_id)
	if def.is_empty():
		return false
	if not bool(def.get("abandonable", false)):
		return false
	if quest_status(quest_id) != STATUS_ACTIVE:
		return false
	untrack_quest(quest_id)
	## Wipe log entry so status returns to none — player can accept again.
	g.quest_log.erase(quest_id)
	_clear_quest_side_effects(quest_id)
	_emit()
	_notify_status(quest_id, STATUS_ABANDONED)
	return true


static func _clear_quest_side_effects(quest_id: String) -> void:
	## Reset once-events / flags that belong to this quest so offer can repeat.
	var story = load("res://scripts/story/story_state.gd")
	for row in _GameData.all_events():
		if typeof(row) != TYPE_DICTIONARY:
			continue
		var blob := "%s|%s|%s|%s" % [
			str(row.get("id", "")),
			str(row.get("condition", "")),
			str(row.get("actions", "")),
			str(row.get("trigger_arg", "")),
		]
		if blob.find(quest_id) >= 0:
			story.unmark_event_fired(str(row.get("id", "")))


static func complete_obj(obj_id: String) -> bool:
	var g := _game()
	var odef: Dictionary = _GameData.objective_by_id(obj_id)
	if odef.is_empty():
		push_warning("QuestRuntime.complete_obj unknown id: %s" % obj_id)
		return false
	var quest_id := str(odef.get("quest_id", ""))
	if quest_status(quest_id) != STATUS_ACTIVE:
		return false
	if is_objective_done(quest_id, obj_id):
		return false
	var row: Dictionary = g.quest_log[quest_id]
	var objs: Dictionary = row.get("objs", {}).duplicate(true)
	objs[obj_id] = true
	row["objs"] = objs
	g.quest_log[quest_id] = row
	_emit()
	if _all_objectives_done(quest_id):
		_ready_to_claim(quest_id)
	return true


static func complete_quest(quest_id: String) -> bool:
	## Table action. Opens the claim popup. Rewards wait for claim_quest.
	return _ready_to_claim(quest_id)


static func _ready_to_claim(quest_id: String) -> bool:
	var g := _game()
	if quest_status(quest_id) != STATUS_ACTIVE:
		return false
	var row: Dictionary = g.quest_log[quest_id]
	row["status"] = STATUS_CLAIMABLE
	var objs: Dictionary = row.get("objs", {}).duplicate(true)
	for o in _GameData.objectives_of_quest(quest_id):
		objs[str(o.get("id", ""))] = true
	row["objs"] = objs
	g.quest_log[quest_id] = row
	untrack_quest(quest_id)
	_emit()
	g.present_quest_claim(quest_id)
	return true


static func claim_quest(quest_id: String) -> bool:
	## The claim button. This is the only path that grants rewards.
	var g := _game()
	if quest_status(quest_id) != STATUS_CLAIMABLE:
		return false
	var row: Dictionary = g.quest_log[quest_id]
	row["status"] = STATUS_COMPLETED
	g.quest_log[quest_id] = row
	_grant_rewards(quest_id)
	_emit()
	_notify_status(quest_id, STATUS_COMPLETED)
	return true


static func _grant_rewards(quest_id: String) -> void:
	var g := _game()
	var rewards: Dictionary = _GameData.quest_rewards(quest_id)
	var gold: int = int(rewards.get("gold", 0))
	if gold > 0:
		g.gold = int(g.gold) + gold
	var exp_amt: int = int(rewards.get("exp", 0))
	if exp_amt > 0:
		for id in g.roster_ids():
			g.give_exp(str(id), exp_amt)
	for it in rewards.get("items", []):
		if typeof(it) != TYPE_DICTIONARY:
			continue
		var iid := str(it.get("id", ""))
		var cnt: int = int(it.get("count", 1))
		if iid != "" and cnt > 0:
			g.add_item(iid, cnt)


static func fail_quest(quest_id: String) -> bool:
	var g := _game()
	if quest_status(quest_id) != STATUS_ACTIVE:
		return false
	var row: Dictionary = g.quest_log[quest_id]
	row["status"] = STATUS_FAILED
	g.quest_log[quest_id] = row
	untrack_quest(quest_id)
	_emit()
	_notify_status(quest_id, STATUS_FAILED)
	return true


static func track_quest(quest_id: String) -> bool:
	var g := _game()
	if quest_status(quest_id) != STATUS_ACTIVE:
		return false
	if g.tracked_quests.has(quest_id):
		return true
	if g.tracked_quests.size() >= MAX_TRACKED:
		return false
	g.tracked_quests.append(quest_id)
	_emit()
	return true


static func untrack_quest(quest_id: String) -> void:
	var g := _game()
	var next: Array = []
	for id in g.tracked_quests:
		if str(id) != quest_id:
			next.append(str(id))
	if next.size() == g.tracked_quests.size():
		return
	g.tracked_quests = next
	_emit()


static func sanitize_tracked() -> void:
	var g := _game()
	var next: Array = []
	for id in g.tracked_quests:
		var qid := str(id)
		if quest_status(qid) == STATUS_ACTIVE and not next.has(qid) and next.size() < MAX_TRACKED:
			next.append(qid)
	g.tracked_quests = next


static func active_quest_ids() -> Array:
	var g := _game()
	var out: Array = []
	for qid in g.quest_log.keys():
		var st := quest_status(str(qid))
		if st == STATUS_ACTIVE or st == STATUS_CLAIMABLE:
			out.append(str(qid))
	return out


static func completed_quest_ids() -> Array:
	var g := _game()
	var out: Array = []
	for qid in g.quest_log.keys():
		if quest_status(str(qid)) == STATUS_COMPLETED:
			out.append(str(qid))
	return out


static func first_open_objective(quest_id: String) -> Dictionary:
	for row in _GameData.objectives_of_quest(quest_id):
		var oid := str(row.get("id", ""))
		if not is_objective_done(quest_id, oid):
			return row
	return {}


static func parse_obj_params(params: String) -> Dictionary:
	var out := {}
	var normalized := params.replace("；", ";")
	for part in normalized.split(";", false):
		var p := part.strip_edges()
		if p == "" or not p.contains(":"):
			continue
		var bits := p.split(":", false, 1)
		if bits.size() >= 2:
			out[bits[0].strip_edges()] = bits[1].strip_edges()
	return out


static func objective_progress(obj: Dictionary) -> Dictionary:
	## Returns {current, need, label_suffix} for guide / detail. need<=0 means no fraction.
	var typ := str(obj.get("type", ""))
	var p: Dictionary = parse_obj_params(str(obj.get("params", "")))
	match typ:
		"collect":
			var item_id := str(p.get("item", ""))
			var need: int = int(p.get("count", 1))
			var cur: int = 0
			if item_id != "":
				cur = int(_game().item_count(item_id))
			if need < 1:
				need = 1
			var shown: int = mini(cur, need)
			return {"current": shown, "need": need, "label_suffix": "(%d/%d)" % [shown, need]}
		"kill":
			var need2: int = int(p.get("count", 1))
			if need2 < 1:
				need2 = 1
			## Kill progress not tracked yet beyond done flag.
			var oid := str(obj.get("id", ""))
			var qid := str(obj.get("quest_id", ""))
			var cur2: int = 1 if is_objective_done(qid, oid) else 0
			return {"current": cur2, "need": need2, "label_suffix": "(%d/%d)" % [cur2, need2]}
		"talk", "goto", "flag":
			var oid2 := str(obj.get("id", ""))
			var qid2 := str(obj.get("quest_id", ""))
			var cur3: int = 1 if is_objective_done(qid2, oid2) else 0
			return {"current": cur3, "need": 1, "label_suffix": "(%d/1)" % cur3}
		_:
			return {"current": 0, "need": 0, "label_suffix": ""}


static func objective_line(obj: Dictionary, with_check: bool = false) -> String:
	var guide := _GameData.quest_text(str(obj.get("guide_key", "")))
	if guide == "":
		guide = str(obj.get("id", ""))
	var prog: Dictionary = objective_progress(obj)
	var suffix := str(prog.get("label_suffix", ""))
	if suffix != "":
		guide = "%s %s" % [guide, suffix]
	if with_check:
		var oid := str(obj.get("id", ""))
		var qid := str(obj.get("quest_id", ""))
		var done := is_objective_done(qid, oid)
		var mark := "✓" if done else "□"
		return "%s %s" % [mark, guide]
	return guide


static func tracker_lines() -> PackedStringArray:
	## One block per pinned quest: title + every incomplete objective with (cur/need).
	sanitize_tracked()
	var lines := PackedStringArray()
	var g := _game()
	for qid in g.tracked_quests:
		var def: Dictionary = _GameData.quest_by_id(str(qid))
		var title := _GameData.quest_text(str(def.get("name_key", "")))
		if title == "":
			title = str(qid)
		var block := title
		var any_open := false
		for obj in _GameData.objectives_of_quest(str(qid)):
			var oid := str(obj.get("id", ""))
			if is_objective_done(str(qid), oid):
				continue
			any_open = true
			block += "\n" + objective_line(obj, false)
		if not any_open:
			## All marked done but quest not yet completed — still show title.
			pass
		lines.append(block)
	return lines


static func apply_snap(snap: Dictionary) -> void:
	var g := _game()
	g.quest_log.clear()
	g.tracked_quests.clear()
	if typeof(snap.get("quest_log", null)) == TYPE_DICTIONARY:
		for k in snap.quest_log.keys():
			var row = snap.quest_log[k]
			if typeof(row) != TYPE_DICTIONARY:
				continue
			var objs := {}
			var src_objs = row.get("objs", {})
			if typeof(src_objs) == TYPE_DICTIONARY:
				for ok in src_objs.keys():
					objs[str(ok)] = bool(src_objs[ok])
			g.quest_log[str(k)] = {
				"status": str(row.get("status", STATUS_NONE)),
				"objs": objs,
			}
	if typeof(snap.get("tracked_quests", null)) == TYPE_ARRAY:
		for id in snap.tracked_quests:
			g.tracked_quests.append(str(id))
	sanitize_tracked()


static func capture() -> Dictionary:
	var g := _game()
	return {
		"quest_log": g.quest_log.duplicate(true),
		"tracked_quests": g.tracked_quests.duplicate(),
	}


static func _all_objectives_done(quest_id: String) -> bool:
	for row in _GameData.objectives_of_quest(quest_id):
		var oid := str(row.get("id", ""))
		if oid == "":
			continue
		if not is_objective_done(quest_id, oid):
			return false
	return true


static func _emit() -> void:
	_game().quest_changed.emit()

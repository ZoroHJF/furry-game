extends RefCounted
## Story flags, once-event ledger, and shared condition parsing.
## Access Game via _game() so this script can compile while the Game autoload loads.


const _GameData = preload("res://scripts/data/game_data.gd")
const _QUEST_PATH := "res://scripts/story/quest_runtime.gd"


static func _game() -> Node:
	return Engine.get_main_loop().root.get_node("Game")


static func _quest():
	return load(_QUEST_PATH)


static func clear_all() -> void:
	var g := _game()
	g.story_flags.clear()
	g.fired_events.clear()
	for id in _GameData.story_flag_defaults().keys():
		g.story_flags[str(id)] = int(_GameData.story_flag_defaults()[id])


static func get_flag(id: String) -> int:
	var g := _game()
	if g.story_flags.has(id):
		return int(g.story_flags[id])
	var def: Dictionary = _GameData.story_flag_def(id)
	if def.is_empty():
		return 0
	return int(def.get("default", 0))


static func set_flag(id: String, value: int, emit_change: bool = true) -> void:
	var g := _game()
	g.story_flags[id] = value
	if emit_change:
		g.story_flags_changed.emit()


static func has_fired_event(event_id: String) -> bool:
	return bool(_game().fired_events.get(event_id, false))


static func mark_event_fired(event_id: String) -> void:
	if event_id == "":
		return
	_game().fired_events[event_id] = true


static func unmark_event_fired(event_id: String) -> void:
	if event_id == "":
		return
	_game().fired_events.erase(event_id)


static func apply_snap(snap: Dictionary) -> void:
	var g := _game()
	g.story_flags.clear()
	g.fired_events.clear()
	if typeof(snap.get("story_flags", null)) == TYPE_DICTIONARY:
		for k in snap.story_flags.keys():
			g.story_flags[str(k)] = int(snap.story_flags[k])
	else:
		for id in _GameData.story_flag_defaults().keys():
			g.story_flags[str(id)] = int(_GameData.story_flag_defaults()[id])
	if typeof(snap.get("fired_events", null)) == TYPE_DICTIONARY:
		for k in snap.fired_events.keys():
			if bool(snap.fired_events[k]):
				g.fired_events[str(k)] = true


static func capture() -> Dictionary:
	var g := _game()
	return {
		"story_flags": g.story_flags.duplicate(true),
		"fired_events": g.fired_events.duplicate(true),
	}


## Condition string: parts joined by Chinese/ASCII semicolon.
## Supported atoms:
##   flag:id=N | flag:id (truthy if != 0)
##   quest:id=status | quest:id=none
##   has_item:id>=N | has_item:id
##   leader:member_id  (effective captain, including the default first deployed)
static func eval_condition(condition: String) -> bool:
	var raw := condition.strip_edges()
	if raw == "":
		return true
	var parts: PackedStringArray = _split_list(raw)
	for part in parts:
		if not _eval_atom(part.strip_edges()):
			return false
	return true


static func _split_list(raw: String) -> PackedStringArray:
	var normalized := raw.replace("；", ";")
	return normalized.split(";", false)


static func _eval_atom(atom: String) -> bool:
	if atom == "":
		return true
	if atom.begins_with("flag:"):
		return _eval_flag(atom.substr(5))
	if atom.begins_with("quest:"):
		return _eval_quest(atom.substr(6))
	if atom.begins_with("has_item:"):
		return _eval_has_item(atom.substr(9))
	if atom.begins_with("leader:"):
		return _eval_leader(atom.substr(7))
	push_warning("StoryState unknown condition atom: %s" % atom)
	return false


static func _eval_leader(body: String) -> bool:
	return str(_game().effective_leader()) == body.strip_edges()


static func _eval_flag(body: String) -> bool:
	if body.contains("="):
		var bits := body.split("=", false)
		if bits.size() < 2:
			return false
		return get_flag(bits[0].strip_edges()) == int(bits[1].strip_edges())
	return get_flag(body.strip_edges()) != 0


static func _eval_quest(body: String) -> bool:
	var bits := body.split("=", false)
	if bits.size() < 2:
		return false
	var qid := bits[0].strip_edges()
	var want := bits[1].strip_edges()
	var st: String = _quest().quest_status(qid)
	return st == want


static func _eval_has_item(body: String) -> bool:
	var id := body
	var need := 1
	if body.contains(">="):
		var bits := body.split(">=", false)
		id = bits[0].strip_edges()
		need = int(bits[1].strip_edges()) if bits.size() > 1 else 1
	elif body.contains("="):
		var bits2 := body.split("=", false)
		id = bits2[0].strip_edges()
		need = int(bits2[1].strip_edges()) if bits2.size() > 1 else 1
	return _game().item_count(id) >= need

class_name SaveSystem
extends RefCounted
## Save book: one auto slot + three manual slots. Matches legacy workstation-save-v1 shape.

const SAVE_PATH := "user://workstation-save-v1.json"
const _STORY_PATH := "res://scripts/story/story_state.gd"
const _QUEST_PATH := "res://scripts/story/quest_runtime.gd"
const _Art = preload("res://scripts/presentation/art_catalog.gd")


static func _story():
	return load(_STORY_PATH)


static func _quest():
	return load(_QUEST_PATH)


static func empty_book() -> Dictionary:
	return {"auto": null, "manual": [null, null, null]}


static func read_book() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return empty_book()
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return empty_book()
	var raw := f.get_as_text()
	f.close()
	var data = JSON.parse_string(raw)
	if typeof(data) != TYPE_DICTIONARY:
		return empty_book()
	var manual: Array = [null, null, null]
	var src: Array = data.get("manual", [])
	for i in 3:
		if i < src.size():
			manual[i] = src[i]
	return {"auto": data.get("auto", null), "manual": manual}


static func write_book(book: Dictionary) -> bool:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(book))
	f.close()
	return true


static func map_title(room_id: String) -> String:
	match room_id:
		"town":
			return "主城"
		"east":
			return "加鲁瓦大陆东方"
		"shop":
			return "药店"
		"equip":
			return "装备店"
		"church":
			return "教堂"
		"castle":
			return "城堡"
		"house1", "house2", "house3":
			return "民居"
		_:
			return room_id


static func stamp(at_ms: float) -> String:
	var t := int(at_ms / 1000.0)
	var dict := Time.get_datetime_dict_from_unix_time(t)
	return "%04d-%02d-%02d %02d:%02d" % [
		dict.year, dict.month, dict.day, dict.hour, dict.minute
	]


static func lines(snap) -> PackedStringArray:
	if snap == null or typeof(snap) != TYPE_DICTIONARY:
		return PackedStringArray(["空存档"])
	var room := str(snap.get("room_id", "town"))
	var x := int(snap.get("x", 0))
	var y := int(snap.get("y", 0))
	var level := int(snap.get("level", 1))
	var gold := int(snap.get("gold", 0))
	var expv := int(snap.get("exp", 0))
	var at := float(snap.get("at", 0))
	return PackedStringArray([
		"%s  %d, %d    Lv %d" % [map_title(room), x, y, level],
		"金币 %d    经验 %d    %s" % [gold, expv, stamp(at)],
	])


static func faces(snap) -> PackedStringArray:
	var out := PackedStringArray()
	if snap == null or typeof(snap) != TYPE_DICTIONARY:
		return out
	var deployed = snap.get("deployed", {})
	if typeof(deployed) != TYPE_DICTIONARY:
		return out
	var order: Array = []
	if bool(deployed.get("zoro", false)):
		order.append("zoro")
	if bool(deployed.get("ray", false)):
		order.append("ray")
	if bool(deployed.get("shadow", false)):
		order.append("shadow")
	var lead := str(snap.get("leader_id", ""))
	if lead != "" and order.has(lead):
		order.erase(lead)
		order.push_front(lead)
	if order.size() > 4:
		order.resize(4)
	for id in order:
		out.append(str(id))
	return out


static func bust_path(id: String) -> String:
	return _Art.bust_path(id)


static func capture(field) -> Dictionary:
	var zoro: Dictionary = Game.member("zoro")
	var cell := Vector2i(35, 18)
	var facing := "down"
	if field and field.get("player"):
		cell = field.player.cell
		facing = field.player.facing
	var story: Dictionary = _story().capture()
	var quests: Dictionary = _quest().capture()
	return {
		"at": Time.get_unix_time_from_system() * 1000.0,
		"room_id": Game.map_id,
		"x": cell.x,
		"y": cell.y,
		"dir": facing,
		"return_x": Game.return_spot.x,
		"return_y": Game.return_spot.y,
		"gold": Game.gold,
		"horns": Game.horns,
		"minotaur_alive": Game.minotaur_alive,
		"cleared_fixed": Game.cleared_fixed.duplicate(true),
		"story_flags": story.get("story_flags", {}),
		"fired_events": story.get("fired_events", {}),
		"quest_log": quests.get("quest_log", {}),
		"tracked_quests": quests.get("tracked_quests", []),
		"level": zoro.get("level", 1),
		"exp": zoro.get("exp", 0),
		"hp": zoro.get("hp", 50),
		"max_hp": zoro.get("max_hp", 50),
		"mp": zoro.get("mp", 30),
		"max_mp": zoro.get("max_mp", 30),
		"atk": zoro.get("atk", 20),
		"def": zoro.get("def", 3),
		"spd": zoro.get("spd", 12),
		"party": Game.party.duplicate(true),
		"deployed": Game.deployed.duplicate(true),
		"leader_id": Game.leader_id,
		"respawn_map": Game.respawn_map,
		"respawn_x": Game.respawn_cell.x,
		"respawn_y": Game.respawn_cell.y,
		"learned": Game.learned.duplicate(true),
		"inventory": Game.inventory.duplicate(true),
		"gear_bag": Game.gear_bag.duplicate(true),
		"gear": Game.gear_sets.duplicate(true),
	}


static func write_auto(field) -> bool:
	var book := read_book()
	book.auto = capture(field)
	return write_book(book)


static func write_manual(index: int, field) -> bool:
	if index < 0 or index > 2:
		return false
	var book := read_book()
	var manual: Array = book.manual
	manual[index] = capture(field)
	book.manual = manual
	return write_book(book)


static func snap_at(book: Dictionary, index: int, loading: bool):
	## loading: 0=auto, 1..3=manual. saving: 0..2=manual only.
	if loading:
		if index == 0:
			return book.auto
		return book.manual[index - 1]
	return book.manual[index]


static func apply_snap(snap: Dictionary) -> void:
	Game.suppress_story_triggers = true
	Game.gold = int(snap.get("gold", Game.gold))
	Game.horns = int(snap.get("horns", 0))
	Game.minotaur_alive = bool(snap.get("minotaur_alive", true))
	if typeof(snap.get("cleared_fixed", null)) == TYPE_DICTIONARY:
		Game.cleared_fixed = snap.cleared_fixed.duplicate(true)
	else:
		Game.cleared_fixed.clear()
		if not Game.minotaur_alive:
			Game.cleared_fixed[Game.fixed_key("east", Vector2i(50, 59))] = true
	if typeof(snap.get("party", null)) == TYPE_DICTIONARY:
		Game.party = snap.party.duplicate(true)
	else:
		var zoro: Dictionary = Game.member("zoro")
		zoro.hp = int(snap.get("hp", zoro.hp))
		zoro.mp = int(snap.get("mp", zoro.mp))
		zoro.exp = int(snap.get("exp", zoro.exp))
		zoro.level = int(snap.get("level", zoro.level))
		Game.party.zoro = zoro
	Game.sync_all_base_stats()
	if typeof(snap.get("deployed", null)) == TYPE_DICTIONARY:
		Game.deployed = snap.deployed.duplicate(true)
		Game.party_changed.emit()
	Game.leader_id = str(snap.get("leader_id", ""))
	Game.respawn_map = str(snap.get("respawn_map", ""))
	var imprint_x = snap.get("respawn_x", null)
	var imprint_y = snap.get("respawn_y", null)
	if (typeof(imprint_x) == TYPE_FLOAT or typeof(imprint_x) == TYPE_INT) and (typeof(imprint_y) == TYPE_FLOAT or typeof(imprint_y) == TYPE_INT):
		Game.respawn_cell = Vector2i(int(imprint_x), int(imprint_y))
	else:
		Game.respawn_cell = Vector2i(-1, -1)
	if Game.leader_id != "" and not bool(Game.deployed.get(Game.leader_id, false)):
		Game.leader_id = ""
	if typeof(snap.get("learned", null)) == TYPE_DICTIONARY:
		Game.learned = snap.learned.duplicate(true)
	if typeof(snap.get("inventory", null)) == TYPE_DICTIONARY:
		Game.inventory = snap.inventory.duplicate(true)
	if typeof(snap.get("gear_bag", null)) == TYPE_DICTIONARY:
		Game.gear_bag = snap.gear_bag.duplicate(true)
	if typeof(snap.get("gear", null)) == TYPE_DICTIONARY:
		Game.gear_sets = snap.gear.duplicate(true)
	_story().apply_snap(snap)
	_quest().apply_snap(snap)
	Game.quest_changed.emit()
	Game.story_flags_changed.emit()
	var rx = snap.get("return_x", null)
	var ry = snap.get("return_y", null)
	if typeof(rx) == TYPE_FLOAT or typeof(rx) == TYPE_INT:
		if typeof(ry) == TYPE_FLOAT or typeof(ry) == TYPE_INT:
			Game.return_spot = Vector2i(int(rx), int(ry))
	var map_id := str(snap.get("room_id", "town"))
	var spawn := Vector2i(int(snap.get("x", 35)), int(snap.get("y", 18)))
	var facing := str(snap.get("dir", "down"))
	Game.goto_map(map_id, spawn, facing)
	## Clear after starting goto; enter_map hooks must check suppress or wait until false.
	Game.suppress_story_triggers = false

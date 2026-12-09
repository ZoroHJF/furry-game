extends Node
## Global game state, map transitions, party, and battle entry.

const TILE := 32
const STEP_SEC := 0.24
const WALK_FRAME_SEC := 0.14

const _TownData = preload("res://scripts/maps/town_data.gd")
const _EastData = preload("res://scripts/maps/east_data.gd")
const _RoomData = preload("res://scripts/maps/room_data.gd")
const _GameData = preload("res://scripts/data/game_data.gd")
const _Logic = preload("res://scripts/combat/combat_logic.gd")

var map_id: String = "town"
var gold: int = 2000
var horns: int = 0
var pending_spawn: Vector2i = Vector2i(35, 18)
var pending_facing: String = "down"
var return_spot: Vector2i = Vector2i(35, 18)
var dialog_open: bool = false
var transitioning: bool = false
var in_battle: bool = false
var menu_open: bool = false
var title_open: bool = true
var minotaur_alive: bool = true
var party: Dictionary = {}
var deployed: Dictionary = {"zoro": true, "ray": false, "shadow": false}
var learned: Dictionary = {}
var inventory: Dictionary = {} # item_id -> count
var gear_bag: Dictionary = {} # gear_id -> count
var gear_sets: Dictionary = {} # member_id -> slot -> gear_id
var battle_line: Array = [] # member ids frozen at battle start
var battle_deploy_snap: Dictionary = {}

signal map_reload_requested
signal dialog_requested(text: String)
signal dialog_closed
signal battle_started(wild: bool)
signal battle_ended
signal minotaur_cleared
signal menu_screen_open(kind: String)
signal menu_screen_closed
signal party_changed
signal title_opened
signal title_closed


func _ready() -> void:
	gold = _GameData.start_gold()
	_reset_party()


func _reset_party() -> void:
	party = {
		"zoro": _pack_member(_GameData.hero()),
		"ray": _pack_member(_GameData.ray()),
		"shadow": _pack_member(_GameData.shadow()),
	}
	deployed = {"zoro": true, "ray": false, "shadow": false}
	learned = {
		"zoro": [{"id": "bite", "on": true}],
		"ray": [],
		"shadow": [],
	}
	inventory = {"potion": 3}
	gear_bag = {"sword": 1}
	gear_sets = {
		"zoro": _GameData.empty_gear_set(),
		"ray": _GameData.empty_gear_set(),
		"shadow": _GameData.empty_gear_set(),
	}
	horns = 0
	for id in roster_ids():
		sync_base_stats(str(id))
		_fill_vitals(str(id))


func _fill_vitals(id: String) -> void:
	var sheet: Dictionary = combat_sheet(id)
	if sheet.is_empty():
		return
	var pool: Dictionary = member(id)
	pool.hp = int(sheet.max_hp)
	pool.mp = int(sheet.max_mp)
	party[id] = pool


func _pack_member(src: Dictionary) -> Dictionary:
	return {
		"id": src.id,
		"name": src.name,
		"title": src.title,
		"element": src.element,
		"race": src.race,
		"trait": src.trait,
		"level": src.level,
		"exp": 0,
		"max_hp": src.max_hp,
		"hp": src.max_hp,
		"max_mp": src.max_mp,
		"mp": src.max_mp,
		"atk": src.atk,
		"def": src.def,
		"spd": src.spd,
		"crit": src.crit,
		"tough": src.tough,
		"hit": src.hit,
		"dodge": src.dodge,
	}


func cell_to_world(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * TILE + TILE * 0.5, cell.y * TILE + TILE * 0.5)


func world_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / TILE), floori(pos.y / TILE))


func input_blocked() -> bool:
	return dialog_open or transitioning or in_battle or menu_open or title_open


func leave_title() -> void:
	title_open = false
	title_closed.emit()


func return_to_title() -> void:
	## Soft return: keep save data on disk, reset runtime to a clean town start under the title.
	if in_battle:
		end_battle()
	menu_open = false
	dialog_open = false
	transitioning = false
	reset_new_game()
	title_open = true
	title_opened.emit()
	goto_map("town", Vector2i(35, 18), "down")


func reset_new_game() -> void:
	gold = _GameData.start_gold()
	horns = 0
	minotaur_alive = true
	_reset_party()
	party_changed.emit()


func member(id: String) -> Dictionary:
	return party.get(id, {})


func roster_ids() -> Array:
	return ["zoro", "ray", "shadow"]


func item_count(id: String) -> int:
	if id == "horn":
		return horns
	if _GameData.gear_by_id(id):
		return int(gear_bag.get(id, 0))
	return int(inventory.get(id, 0))


func add_item(id: String, delta: int) -> void:
	if id == "horn":
		horns = maxi(0, horns + delta)
		return
	if _GameData.gear_by_id(id):
		gear_bag[id] = maxi(0, int(gear_bag.get(id, 0)) + delta)
		return
	inventory[id] = maxi(0, int(inventory.get(id, 0)) + delta)


func deployed_count() -> int:
	var n := 0
	for id in roster_ids():
		if bool(deployed.get(id, false)):
			n += 1
	return n


func deployed_ids() -> Array:
	var out: Array = []
	for id in roster_ids():
		if bool(deployed.get(id, false)):
			out.append(id)
	return out


func is_alive(id: String) -> bool:
	var m: Dictionary = member(id)
	return not m.is_empty() and int(m.get("hp", 0)) > 0


func toggle_deploy(id: String) -> String:
	if not is_alive(id):
		return "角色已死亡。"
	if bool(deployed.get(id, false)):
		if deployed_count() <= 1:
			return "至少要有一名伙伴出战。"
		deployed[id] = false
		party_changed.emit()
		return ""
	if deployed_count() >= _GameData.party_limit():
		return "出战已满 4 人。"
	deployed[id] = true
	party_changed.emit()
	return ""


func learned_of(id: String) -> Array:
	var list = learned.get(id, [])
	if typeof(list) != TYPE_ARRAY:
		return []
	return list


func active_skill_count(id: String) -> int:
	var n := 0
	for rec in learned_of(id):
		if typeof(rec) == TYPE_DICTIONARY and bool(rec.get("on", false)):
			n += 1
	return n


func toggle_skill(id: String, index: int) -> String:
	var list: Array = learned_of(id)
	if index < 0 or index >= list.size():
		return ""
	var rec: Dictionary = list[index]
	var sk: Dictionary = _GameData.skill_by_id(str(rec.get("id", "")))
	var skill_name := str(sk.get("name", rec.get("id", "")))
	if not bool(rec.get("on", false)) and active_skill_count(id) >= _GameData.skill_limit():
		return "出战技能已满 4 个。"
	rec.on = not bool(rec.get("on", false))
	list[index] = rec
	learned[id] = list
	return ("%s已设为出战。" if rec.on else "%s已卸下。") % skill_name


func knows_skill(member_id: String, skill_id: String) -> bool:
	for rec in learned_of(member_id):
		if typeof(rec) == TYPE_DICTIONARY and str(rec.get("id", "")) == skill_id:
			return true
	return false


func learn_skill(member_id: String, skill_id: String) -> bool:
	if knows_skill(member_id, skill_id):
		return false
	var sk: Dictionary = _GameData.skill_by_id(skill_id)
	if sk.is_empty():
		return false
	var list: Array = learned_of(member_id)
	list.append({"id": skill_id, "on": false})
	learned[member_id] = list
	return true


func gear_pieces(id: String) -> Array:
	var set: Dictionary = gear_sets.get(id, _GameData.empty_gear_set())
	var out: Array = []
	for slot in set.keys():
		var gid := str(set[slot])
		if gid.is_empty():
			continue
		var piece: Dictionary = _GameData.gear_by_id(gid)
		if not piece.is_empty():
			out.append(piece)
	return out


func gear_bonus_of(id: String) -> Dictionary:
	return _Logic.gear_totals(gear_pieces(id))


func combat_sheet(id: String) -> Dictionary:
	var pool: Dictionary = member(id)
	if pool.is_empty():
		return {}
	var row: Dictionary = _Logic.level_row(_GameData.level_rows_of(id), int(pool.get("level", 1)))
	var bonus: Dictionary = gear_bonus_of(id)
	var growth: Dictionary = _GameData.trait_by_name(str(pool.get("trait", "")))
	var base_hp := int(row.hp) if not row.is_empty() else int(pool.get("max_hp", 0))
	var base_mp := int(row.mp) if not row.is_empty() else int(pool.get("max_mp", 0))
	var base_atk := int(row.atk) if not row.is_empty() else int(pool.get("atk", 0))
	var base_def := int(row.def) if not row.is_empty() else int(pool.get("def", 0))
	var base_spd := int(row.spd) if not row.is_empty() else int(pool.get("spd", 0))
	# Panel max uses growth trait on (level base + gear). Stored max_hp is level base without gear.
	return {
		"pool": pool,
		"atk": _Logic.trait_scale(base_atk + int(bonus.atk), growth.get("atk", 1.0)),
		"def": _Logic.trait_scale(base_def + int(bonus.def), growth.get("def", 1.0)),
		"spd": base_spd + int(bonus.spd),
		"max_hp": _Logic.trait_scale(base_hp + int(bonus.hp), growth.get("hp", 1.0)),
		"max_mp": _Logic.trait_scale(base_mp + int(bonus.mp), growth.get("mp", 1.0)),
		"crit": _Logic.trait_scale(int(bonus.crit), growth.get("crit", 1.0)),
		"tough": _Logic.trait_scale(int(bonus.tough), growth.get("tough", 1.0)),
		"hit": int(bonus.hit),
		"dodge": int(bonus.dodge),
		"hp": int(pool.get("hp", 0)),
		"mp": int(pool.get("mp", 0)),
		"level": int(pool.get("level", 1)),
		"exp": int(pool.get("exp", 0)),
		"name": str(pool.get("name", "")),
		"element": str(pool.get("element", "")),
		"race": str(pool.get("race", "")),
		"trait": str(pool.get("trait", "")),
		"title": str(pool.get("title", "")),
		"id": id,
	}


func sync_base_stats(id: String) -> void:
	## Copy the current level-table row into the stored pool base stats.
	var pool: Dictionary = member(id)
	if pool.is_empty():
		return
	var row: Dictionary = _Logic.level_row(_GameData.level_rows_of(id), int(pool.get("level", 1)))
	if row.is_empty():
		return
	pool.max_hp = int(row.hp)
	pool.max_mp = int(row.mp)
	pool.atk = int(row.atk)
	pool.def = int(row.def)
	pool.spd = int(row.spd)
	party[id] = pool


func sync_all_base_stats() -> void:
	for id in roster_ids():
		sync_base_stats(str(id))


func give_exp(id: String, amount: int) -> Dictionary:
	## Add exp, level up against the member's table, retune HP/MP on growth.
	var pool: Dictionary = member(id)
	if pool.is_empty():
		return {"exp": 0, "level": 1, "gained": 0}
	var rows: Array = _GameData.level_rows_of(id)
	var before: Dictionary = combat_sheet(id)
	var next: Dictionary = _Logic.grant_exp(
		int(pool.get("exp", 0)) + amount,
		int(pool.get("level", 1)),
		rows,
		_GameData.max_level()
	)
	pool.exp = int(next.exp)
	if int(next.gained) <= 0:
		party[id] = pool
		return next
	pool.level = int(next.level)
	party[id] = pool
	sync_base_stats(id)
	var after: Dictionary = combat_sheet(id)
	pool = member(id)
	pool.hp = _Logic.retune_max(int(pool.hp), int(before.max_hp), int(after.max_hp))
	pool.mp = _Logic.retune_max(int(pool.mp), int(before.max_mp), int(after.max_mp))
	party[id] = pool
	party_changed.emit()
	return next


func exp_to_next(id: String) -> Dictionary:
	## {maxed, need, have, left} for HUD / party “距离升级”.
	var pool: Dictionary = member(id)
	if pool.is_empty():
		return {"maxed": true, "need": 0, "have": 0, "left": 0}
	var rows: Array = _GameData.level_rows_of(id)
	var cap := _GameData.max_level()
	var level := int(pool.get("level", 1))
	var have := int(pool.get("exp", 0))
	if level >= cap:
		return {"maxed": true, "need": 0, "have": have, "left": 0}
	var row: Dictionary = _Logic.level_row(rows, level)
	var need := int(row.exp) if not row.is_empty() else _GameData.exp_need_for_level(id, level)
	return {"maxed": false, "need": need, "have": have, "left": maxi(0, need - have)}


func _with_gear_change(id: String, mutate: Callable) -> void:
	var before: Dictionary = gear_bonus_of(id)
	mutate.call()
	var after: Dictionary = gear_bonus_of(id)
	var pool: Dictionary = member(id)
	if pool.is_empty():
		return
	pool.hp = _Logic.retune_vital(int(pool.hp), int(pool.max_hp), int(before.hp), int(after.hp))
	pool.mp = _Logic.retune_vital(int(pool.mp), int(pool.max_mp), int(before.mp), int(after.mp))
	party[id] = pool


func wear_gear(who: String, gear_id: String) -> String:
	var gear_def: Dictionary = _GameData.gear_by_id(gear_id)
	if gear_def.is_empty() or item_count(gear_id) <= 0:
		return ""
	if not gear_sets.has(who):
		gear_sets[who] = _GameData.empty_gear_set()
	var slot := str(gear_def.slot)
	_with_gear_change(who, func():
		var set: Dictionary = gear_sets[who]
		var old := str(set.get(slot, ""))
		if not old.is_empty():
			add_item(old, 1)
			set[slot] = ""
		if item_count(gear_id) <= 0:
			gear_sets[who] = set
			return
		add_item(gear_id, -1)
		set[slot] = gear_id
		gear_sets[who] = set
	)
	return "穿上了%s。" % str(gear_def.name)


func take_off_gear(who: String, slot: String) -> String:
	if not gear_sets.has(who):
		return ""
	var set: Dictionary = gear_sets[who]
	var gid := str(set.get(slot, ""))
	var gear_def: Dictionary = _GameData.gear_by_id(gid)
	if gear_def.is_empty():
		return ""
	_with_gear_change(who, func():
		var s: Dictionary = gear_sets[who]
		add_item(gid, 1)
		s[slot] = ""
		gear_sets[who] = s
	)
	return "卸下了%s。" % str(gear_def.name)


func use_consumable(item_id: String, target_id: String) -> Dictionary:
	var item_def: Dictionary = _GameData.item_by_id(item_id)
	if item_def.is_empty() or str(item_def.get("cat", "")) != "use":
		return {"ok": false, "msg": "现在还用不上。"}
	if item_count(item_id) <= 0:
		return {"ok": false, "msg": "没有这个道具。"}
	var pool: Dictionary = member(target_id)
	if pool.is_empty():
		return {"ok": false, "msg": "没有这个伙伴。"}
	if int(pool.get("hp", 0)) <= 0:
		return {"ok": false, "msg": "角色已死亡。"}
	# Chocolate kills dogs.
	if item_id == "qiaokeli" and str(pool.get("race", "")) == "犬":
		add_item(item_id, -1)
		pool.hp = 0
		party[target_id] = pool
		deployed[target_id] = false
		if deployed_count() <= 0:
			for id in roster_ids():
				if is_alive(id):
					deployed[id] = true
					break
		party_changed.emit()
		return {"ok": true, "msg": "糟糕，狗不能吃巧克力", "death": true}
	var sheet: Dictionary = combat_sheet(target_id)
	var max_hp := int(sheet.max_hp)
	var max_mp := int(sheet.max_mp)
	var heal_hp := int(item_def.get("heal", 0))
	var heal_mp := int(item_def.get("mp_heal", 0))
	var before_hp := int(pool.hp)
	var before_mp := int(pool.mp)
	pool.hp = _Logic.heal(before_hp, max_hp, heal_hp)
	pool.mp = _Logic.heal(before_mp, max_mp, heal_mp)
	party[target_id] = pool
	add_item(item_id, -1)
	var gained_hp := int(pool.hp) - before_hp
	var gained_mp := int(pool.mp) - before_mp
	var bits: PackedStringArray = []
	if gained_hp > 0:
		bits.append("回复了 %d 点生命" % gained_hp)
	if gained_mp > 0:
		bits.append("回复了 %d 点魔力" % gained_mp)
	var msg := "没有效果。" if bits.is_empty() else ("%s。" % "，".join(bits))
	return {"ok": true, "msg": msg, "gained_hp": gained_hp, "gained_mp": gained_mp}


func bag_entries_for(cat: String) -> Array:
	var out: Array = []
	for id in _GameData.items().keys():
		var def: Dictionary = _GameData.items()[id]
		if str(def.get("cat", "")) != cat:
			continue
		var n := item_count(id)
		if n > 0:
			out.append({"key": id, "def": def, "count": n})
	if cat == "gear":
		for g in _GameData.gear():
			var n := item_count(str(g.id))
			if n > 0:
				out.append({"key": g.id, "def": g, "count": n})
	return out


func sell_catalog() -> Array:
	## Items/gear that can be sold (not skill books in legacy catalog; books not sold).
	var out: Array = []
	for id in _GameData.items().keys():
		var def: Dictionary = _GameData.items()[id]
		var n := item_count(id)
		if n > 0:
			out.append({"key": id, "def": def, "count": n})
	for g in _GameData.gear():
		var n2 := item_count(str(g.id))
		if n2 > 0:
			out.append({"key": g.id, "def": g, "count": n2})
	return out


func buy_item(item_id: String) -> String:
	var def: Dictionary = _GameData.item_by_id(item_id)
	if def.is_empty():
		return "没有这种商品。"
	var price := int(def.get("price", 0))
	if gold < price:
		return "金币不够。"
	gold -= price
	add_item(item_id, 1)
	return "买下了%s。" % str(def.get("name", item_id))


func sell_item(item_id: String) -> String:
	var def: Dictionary = _GameData.item_by_id(item_id)
	if def.is_empty() or item_count(item_id) <= 0:
		return "背包里没有能卖的东西。"
	var price := _GameData.sell_price(int(def.get("price", 0)))
	add_item(item_id, -1)
	gold += price
	return "卖出了%s，获得 %d 金币。" % [str(def.get("name", item_id)), price]


func revive_member(id: String) -> String:
	var pastor: Dictionary = _GameData.pastor()
	var cost := int(pastor.get("revive_gold", 100))
	var pool: Dictionary = member(id)
	if pool.is_empty():
		return "没有这个伙伴。"
	if int(pool.get("hp", 0)) > 0:
		return "他还活着。"
	if gold < cost:
		return "金币不够。"
	gold -= cost
	var sheet: Dictionary = combat_sheet(id)
	pool.hp = int(sheet.max_hp)
	pool.mp = int(sheet.max_mp)
	party[id] = pool
	return "%s复活了。" % str(pool.get("name", id))


func open_menu_screen(kind: String) -> void:
	menu_open = true
	menu_screen_open.emit(kind)


func close_menu_screen() -> void:
	menu_screen_closed.emit()


func goto_map(id: String, spawn: Vector2i, facing: String = "down") -> void:
	if transitioning or in_battle:
		return
	_goto_map_async(id, spawn, facing)


func _goto_map_async(id: String, spawn: Vector2i, facing: String) -> void:
	transitioning = true
	await _fade(1.0)
	map_id = id
	pending_spawn = spawn
	pending_facing = facing
	map_reload_requested.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	await _fade(0.0)
	transitioning = false


func _fade(alpha: float) -> void:
	var fade := get_tree().get_first_node_in_group("screen_fade")
	if fade and fade.has_method("fade_to"):
		await fade.fade_to(alpha)
	else:
		await get_tree().process_frame


func enter_room(room_id: String, door_cell: Vector2i) -> void:
	return_spot = Vector2i(door_cell.x, door_cell.y + 1)
	var room: Dictionary = _RoomData.build(room_id)
	goto_map(room_id, room.spawn, "up")


func leave_room() -> void:
	goto_map("town", return_spot, "down")


func show_dialog(text: String) -> void:
	dialog_open = true
	dialog_requested.emit(text)


func close_dialog() -> void:
	if not dialog_open:
		return
	dialog_open = false
	dialog_closed.emit()


func start_battle(wild: bool = false) -> void:
	if in_battle or transitioning:
		return
	battle_line.clear()
	for id in deployed_ids():
		if is_alive(id):
			battle_line.append(id)
	if battle_line.is_empty():
		return
	battle_deploy_snap = deployed.duplicate(true)
	_start_battle_async(wild)


func _start_battle_async(wild: bool) -> void:
	transitioning = true
	var fx := get_tree().get_first_node_in_group("battle_transition")
	if fx and fx.has_method("play_enter"):
		await fx.play_enter(func():
			in_battle = true
			battle_started.emit(wild)
		, wild)
	else:
		in_battle = true
		battle_started.emit(wild)
	transitioning = false


func end_battle() -> void:
	if not in_battle:
		return
	in_battle = false
	battle_line.clear()
	battle_deploy_snap.clear()
	battle_ended.emit()


func end_battle_with_transition(on_covered: Callable = Callable()) -> void:
	## Cover battle UI, run on_covered (hide UI etc.), clear battle, open back to the field.
	if not in_battle and not transitioning:
		return
	transitioning = true
	var fx := get_tree().get_first_node_in_group("battle_transition")
	if fx and fx.has_method("play_exit"):
		await fx.play_exit(func():
			if on_covered.is_valid():
				on_covered.call()
			end_battle()
		)
	else:
		if on_covered.is_valid():
			on_covered.call()
		end_battle()
	transitioning = false


func clear_minotaur() -> void:
	minotaur_alive = false
	minotaur_cleared.emit()


func battle_living_ids() -> Array:
	var out: Array = []
	for id in battle_line:
		if is_alive(str(id)):
			out.append(str(id))
	return out


func mark_battle_ko(id: String) -> void:
	## Drop a fallen member from the field deploy list; keep them in battle_line for art.
	if bool(deployed.get(id, false)):
		deployed[id] = false
		party_changed.emit()


func revive_at_town_gate() -> void:
	## Full party vitals; restore the deploy list from the fight that was lost.
	var snap: Dictionary = battle_deploy_snap.duplicate(true)
	in_battle = false
	for id in roster_ids():
		_fill_vitals(id)
	if not snap.is_empty():
		deployed = snap
	else:
		deployed = {"zoro": true, "ray": false, "shadow": false}
	for id in roster_ids():
		if not is_alive(id):
			deployed[id] = false
	party_changed.emit()
	goto_map("town", Vector2i(35, 42), "down")


func build_map(id: String) -> Dictionary:
	match id:
		"town":
			return _TownData.build()
		"east":
			return _EastData.build()
		"shop", "equip", "church", "castle", "house1", "house2", "house3":
			return _RoomData.build(id)
		_:
			return _TownData.build()

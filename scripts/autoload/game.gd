extends Node
## Global game state, map transitions, party, and battle entry.

const TILE := 32
const STEP_SEC := 0.24
const WALK_FRAME_SEC := 0.14

const _TownData = preload("res://scripts/maps/town_data.gd")
const _EastData = preload("res://scripts/maps/east_data.gd")
const _RoomData = preload("res://scripts/maps/room_data.gd")
const _GameData = preload("res://scripts/data/game_data.gd")
const _Craft = preload("res://scripts/craft/craft_rules.gd")
const _Logic = preload("res://scripts/combat/combat_logic.gd")
const _STORY_PATH := "res://scripts/story/story_state.gd"
const _QUEST_PATH := "res://scripts/story/quest_runtime.gd"
const _EVENT_PATH := "res://scripts/story/event_runtime.gd"
const _DIALOG_PATH := "res://scripts/story/dialog_runtime.gd"

var map_id: String = "town"
var gold: int = 2000
var horns: int = 0
var pending_spawn: Vector2i = Vector2i(34, 44)
var pending_facing: String = "down"
var return_spot: Vector2i = Vector2i(34, 44)
var dialog_open: bool = false
## Who is talking. expr 0 is the default face.
## A conversation with both the protagonist and an NPC keeps the protagonist on
## the left and every NPC on the right. Protagonist-only or NPC-only talks
## alternate when the speaker changes. One speaker stays on the left.
var dialog_speaker: String = ""
var dialog_expr: int = 0
var dialog_face_left: bool = true
var dialog_last_speaker: String = ""
var _dialog_seen_hero: bool = false
var _dialog_seen_npc: bool = false
var _dialog_seen_speakers: Array = []
## True after prepare_dialog_cast, until the first line of that conversation.
var _dialog_cast_ready: bool = false
## Empty map means a wipe still returns to town (34, 33). A church imprint fills these.
var respawn_map: String = ""
var respawn_cell: Vector2i = Vector2i(-1, -1)
var transitioning: bool = false
var in_battle: bool = false
var menu_open: bool = false
var title_open: bool = true
var quest_ui_open: bool = false ## Full quest screen; blocks field like menu_open.
var quest_offer_open: bool = false ## Accept-confirm popup; blocks field input.
var quest_claim_open: bool = false ## Finished-quest claim. Rewards wait for this button.
var item_gain_open: bool = false ## "You received an item" notice.
## True while a cutscene owns the field. Cleared when the cutscene ends or is cancelled.
var cutscene_open: bool = false
var cutscene_token: int = 0
var opening_house_pending: bool = false
var opening_gate_pending: bool = false
var opening_loss_pending: bool = false
var opening_king_pending: bool = false
var house_shadow_pending: bool = false
var block_interact_hold: bool = false ## Confirm used this Z. Ignore it until the key is released.
var pending_quest_offer_id: String = ""
var pending_quest_offer_dialog: String = ""
var pending_quest_claim_id: String = ""
var pending_item_gain_id: String = ""
var pending_item_gains: Array = [] # {id, count}
var minotaur_alive: bool = true ## Legacy save flag for east 50,59; prefer cleared_fixed.
var cleared_fixed: Dictionary = {} ## "map:x,y" -> true
var party: Dictionary = {}
var deployed: Dictionary = {"zoro": true}
## Manual captain. Empty means "whoever is first among the deployed, in roster order".
var leader_id: String = ""
var learned: Dictionary = {}
var inventory: Dictionary = {} # item_id -> count
var gear_bag: Dictionary = {} # gear_id -> count
var gear_sets: Dictionary = {} # member_id -> slot -> gear_id
var battle_line: Array = [] # member ids frozen at battle start
var battle_deploy_snap: Dictionary = {}
## Captain at battle start. A wipe restores this; a survived KO does not.
var battle_leader_snap: String = ""
var battle_monster_id: String = "" ## First foe id (compat / quest hooks)
var battle_enemies: Array = [] ## [{uid,id,name,hp,max_hp,slot, atk,def,...}]
var battle_fixed_map: String = ""
var battle_fixed_cell: Vector2i = Vector2i(-1, -1)
## Story / quest runtime (Excel-driven; see docs/TECH_SPEC.md §8).
var story_flags: Dictionary = {} ## flag_id -> int
var fired_events: Dictionary = {} ## event_id -> true (once only)
var quest_log: Dictionary = {} ## quest_id -> {status, objs}
var tracked_quests: Array = [] ## up to 2 active quest ids for guide bar
var active_dialog_id: String = "" ## Story dialog node id while open; plain chats leave empty.
var dialog_choice_cursor: int = 0 ## Index into visible story choices.
## Choice nodes show the line first. Z sets this, then the options appear.
var dialog_choices_shown: bool = false
## Set when a counter NPC opens the shop. 对话 uses these, then the counter returns.
var shop_face: String = ""
var shop_line: String = ""
var suppress_story_triggers: bool = false ## True while applying a save snap.
var story_event_depth: int = 0

signal map_reload_requested
signal dialog_requested(text: String)
signal dialog_choices_changed(choices: Array)
signal dialog_node_changed(dialog_id: String)
signal dialog_closed
signal battle_started(wild: bool)
signal battle_ended
signal minotaur_cleared
signal menu_screen_open(kind: String)
signal menu_screen_closed
signal party_changed
signal title_opened
signal title_closed
signal quest_changed
signal story_flags_changed
signal quest_ui_opened
signal quest_ui_closed
signal quest_offer_requested(quest_id: String, quest_name: String)
signal quest_offer_closed
signal quest_claim_requested(quest_id: String, body: String)
signal quest_claim_closed
signal item_gain_requested(item_id: String, item_name: String)
signal item_gain_closed


func _story_script():
	return load(_STORY_PATH)


func _quest_script():
	return load(_QUEST_PATH)


func _event_script():
	return load(_EVENT_PATH)


func _dialog_script():
	return load(_DIALOG_PATH)


func _ready() -> void:
	gold = _GameData.start_gold()
	_reset_party()
	_story_script().clear_all()
	_quest_script().clear_all()


func _reset_party() -> void:
	## New game: only the protagonist. ray and shadow join through join_party.
	party = {
		"zoro": _pack_member(_GameData.hero()),
	}
	deployed = {"zoro": true}
	leader_id = ""
	learned = {"zoro": []}
	var start_learn: Dictionary = _GameData.starting_learned()
	if start_learn.has("zoro"):
		learned["zoro"] = start_learn["zoro"]
	inventory = {"potion": 3}
	gear_bag = {"sword": 1}
	gear_sets = {
		"zoro": _GameData.empty_gear_set(),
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


func block_interact_until_release() -> void:
	## The press that confirms or cancels the offer must not also talk to an NPC.
	block_interact_hold = true


func input_blocked() -> bool:
	return (
		dialog_open
		or transitioning
		or in_battle
		or menu_open
		or title_open
		or quest_ui_open
		or quest_offer_open
		or quest_claim_open
		or item_gain_open
		or cutscene_open
	)


func leave_title() -> void:
	title_open = false
	title_closed.emit()


func return_to_title() -> void:
	## Soft return: keep save data on disk, reset runtime to a clean town start under the title.
	if in_battle:
		end_battle()
	menu_open = false
	quest_ui_open = false
	_clear_quest_offer_state()
	dialog_open = false
	transitioning = false
	reset_new_game()
	title_open = true
	title_opened.emit()
	goto_map("town", Vector2i(34, 44), "down")


## New game only. The town door of this house is cell (14, 35).
## Leaving stands one cell south of that door, the same spot enter_room uses.
## Death still returns through revive_at_town_gate.
const OPENING_ROOM := "house2"
const OPENING_CELL := Vector2i(6, 5)
const OPENING_EXIT := Vector2i(14, 36)


func start_opening() -> void:
	return_spot = OPENING_EXIT
	if transitioning or in_battle:
		return
	## New game only. The matching flag lives in opening_gate.gd.
	if get_flag("opening_house_talk") == 0:
		opening_house_pending = true
		cutscene_open = true
	goto_map(OPENING_ROOM, OPENING_CELL, "down")


func _cancel_cutscene() -> void:
	cutscene_token += 1
	cutscene_open = false
	opening_house_pending = false
	opening_gate_pending = false
	opening_loss_pending = false
	opening_king_pending = false
	house_shadow_pending = false
	if not is_inside_tree():
		return
	var mgr := get_tree().get_first_node_in_group("cutscene_manager")
	if mgr != null and mgr.has_method("abort"):
		mgr.abort()


func reset_new_game() -> void:
	_cancel_cutscene()
	gold = _GameData.start_gold()
	horns = 0
	minotaur_alive = true
	cleared_fixed.clear()
	battle_monster_id = ""
	battle_fixed_map = ""
	battle_fixed_cell = Vector2i(-1, -1)
	respawn_map = ""
	respawn_cell = Vector2i(-1, -1)
	_reset_dialog_sides()
	active_dialog_id = ""
	dialog_choice_cursor = 0
	if quest_claim_open:
		quest_claim_open = false
		pending_quest_claim_id = ""
		quest_claim_closed.emit()
	if item_gain_open:
		item_gain_open = false
		pending_item_gain_id = ""
		pending_item_gains.clear()
		item_gain_closed.emit()
	story_event_depth = 0
	suppress_story_triggers = false
	_clear_quest_offer_state()
	_reset_party()
	_story_script().clear_all()
	_quest_script().clear_all()
	party_changed.emit()
	quest_changed.emit()
	story_flags_changed.emit()


func get_flag(id: String) -> int:
	return _story_script().get_flag(id)


func set_flag(id: String, value: int) -> void:
	_story_script().set_flag(id, value)


func has_fired_event(event_id: String) -> bool:
	return _story_script().has_fired_event(event_id)


func mark_event_fired(event_id: String) -> void:
	_story_script().mark_event_fired(event_id)


func start_quest(quest_id: String) -> bool:
	return _quest_script().start_quest(quest_id)


func offer_quest(quest_id: String, followup_dialog: String = "") -> void:
	## Show confirm UI; on yes → start_quest + optional dialog.
	if quest_offer_open or quest_id == "":
		return
	var offer_st: String = _quest_script().quest_status(quest_id)
	if offer_st == "active" or offer_st == "claimable" or offer_st == "completed":
		return
	var def: Dictionary = _GameData.quest_by_id(quest_id)
	if def.is_empty():
		push_warning("offer_quest unknown id: %s" % quest_id)
		return
	var qname := _GameData.quest_text(str(def.get("name_key", "")))
	if qname == "":
		qname = quest_id
	pending_quest_offer_id = quest_id
	pending_quest_offer_dialog = followup_dialog
	quest_offer_open = true
	quest_offer_requested.emit(quest_id, qname)


func confirm_quest_offer() -> void:
	if not quest_offer_open:
		return
	block_interact_until_release()
	var qid := pending_quest_offer_id
	var dlg := pending_quest_offer_dialog
	_clear_quest_offer_state()
	if qid != "":
		start_quest(qid)
		if dlg != "":
			begin_story_dialog(dlg)


func present_quest_claim(quest_id: String) -> void:
	## Every finished quest stops here. Rewards are granted only in claim_quest_reward.
	if quest_claim_open or quest_id == "":
		return
	if _quest_script().quest_status(quest_id) != "claimable":
		return
	var def: Dictionary = _GameData.quest_by_id(quest_id)
	var qname := _GameData.quest_text(str(def.get("name_key", "")))
	if qname == "":
		qname = quest_id
	var rewards: Dictionary = _GameData.quest_rewards(quest_id)
	var lines := PackedStringArray()
	lines.append("【%s】" % qname)
	var gold_n: int = int(rewards.get("gold", 0))
	var exp_n: int = int(rewards.get("exp", 0))
	if gold_n > 0:
		lines.append("金币×%d" % gold_n)
	if exp_n > 0:
		lines.append("经验×%d" % exp_n)
	var any_item := false
	for it in rewards.get("items", []):
		if typeof(it) != TYPE_DICTIONARY:
			continue
		var iid := str(it.get("id", ""))
		var cnt: int = int(it.get("count", 1))
		if iid == "" or cnt <= 0:
			continue
		any_item = true
		var iname := str(_GameData.item_by_id(iid).get("name", iid))
		lines.append("%s×%d" % [iname, cnt])
	if gold_n <= 0 and exp_n <= 0 and not any_item:
		lines.append("没有奖励")
	pending_quest_claim_id = quest_id
	quest_claim_open = true
	quest_claim_requested.emit(quest_id, "\n".join(lines))


func claim_quest_reward() -> void:
	if not quest_claim_open:
		return
	block_interact_until_release()
	var qid := pending_quest_claim_id
	pending_quest_claim_id = ""
	quest_claim_open = false
	quest_claim_closed.emit()
	if qid != "":
		_quest_script().claim_quest(qid)


func show_item_gain(item_id: String, count: int = 1) -> void:
	if item_id == "" or count <= 0:
		return
	show_item_gains([{"id": item_id, "count": count}])


func show_item_gains(entries: Array) -> void:
	var clean: Array = []
	for entry in entries:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var iid := str(entry.get("id", ""))
		var n := int(entry.get("count", 0))
		if iid == "" or n <= 0:
			continue
		clean.append({"id": iid, "count": n})
	if clean.is_empty():
		return
	pending_item_gains = clean
	pending_item_gain_id = str(clean[0].get("id", ""))
	var iname := str(_GameData.item_by_id(pending_item_gain_id).get("name", pending_item_gain_id))
	item_gain_open = true
	item_gain_requested.emit(pending_item_gain_id, iname)


func close_item_gain() -> void:
	if not item_gain_open:
		return
	block_interact_until_release()
	pending_item_gain_id = ""
	pending_item_gains.clear()
	item_gain_open = false
	item_gain_closed.emit()


func church_story_dialog() -> String:
	## Church menu 「对话」. Empty means the old one-line chat.
	## "__claim__" means the finished quest is still waiting for its reward button.
	var sudden: String = _quest_script().quest_status("q_sudden_mission")
	if sudden == "active":
		return "king_church_01"
	if sudden == "claimable":
		return "__claim__"
	if sudden == "completed" and _quest_script().quest_status("q_border_survey") == "none":
		return "king_bishop_01"
	var border: String = _quest_script().quest_status("q_border_survey")
	if border == "active" and item_count("canpodejiyi") >= 1:
		return "border_return_01"
	if border == "claimable":
		return "__claim__"
	if border == "completed" and _quest_script().quest_status("q_depart_prep") == "none":
		return "border_seer_01"
	return ""


func church_claim_quest_id() -> String:
	## Which claim popup the church 「对话」 button should reopen.
	if _quest_script().quest_status("q_sudden_mission") == "claimable":
		return "q_sudden_mission"
	if _quest_script().quest_status("q_border_survey") == "claimable":
		return "q_border_survey"
	return ""


func cancel_quest_offer() -> void:
	if not quest_offer_open:
		return
	block_interact_until_release()
	_clear_quest_offer_state()


func _clear_quest_offer_state() -> void:
	pending_quest_offer_id = ""
	pending_quest_offer_dialog = ""
	quest_offer_open = false
	quest_offer_closed.emit()


func abandon_quest(quest_id: String) -> bool:
	return _quest_script().abandon_quest(quest_id)


func complete_quest_obj(obj_id: String) -> bool:
	return _quest_script().complete_obj(obj_id)


func track_quest(quest_id: String) -> bool:
	return _quest_script().track_quest(quest_id)


func untrack_quest(quest_id: String) -> void:
	_quest_script().untrack_quest(quest_id)


func open_quest_screen() -> void:
	if quest_ui_open or title_open or in_battle or transitioning:
		return
	quest_ui_open = true
	quest_ui_opened.emit()


func close_quest_screen() -> void:
	if not quest_ui_open:
		return
	quest_ui_open = false
	quest_ui_closed.emit()


func member(id: String) -> Dictionary:
	return party.get(id, {})


func roster_ids() -> Array:
	## Current party, in card order. Absent heroes are not on this list.
	var out: Array = []
	for id in ["zoro", "ray", "shadow"]:
		if party.has(id):
			out.append(id)
	return out


func join_party(id: String) -> bool:
	## Add a hero to the party menu. They stay off the field until deployed.
	if party.has(id):
		return false
	var src: Dictionary = _GameData.character_by_id(id)
	if src.is_empty() or str(src.get("id", "")) == "":
		push_warning("join_party unknown id: %s" % id)
		return false
	party[id] = _pack_member(src)
	deployed[id] = false
	var start_learn: Dictionary = _GameData.starting_learned()
	learned[id] = start_learn.get(id, [])
	gear_sets[id] = _GameData.empty_gear_set()
	sync_base_stats(id)
	_fill_vitals(id)
	party_changed.emit()
	_dismiss_joined_npc(id)
	return true


func _dismiss_joined_npc(id: String) -> void:
	## A hero who was standing in the room leaves the map. Followers have no npc_id.
	if not is_inside_tree():
		return
	var field := get_tree().get_first_node_in_group("field_world")
	if field != null and field.has_method("dismiss_npc"):
		field.dismiss_npc(id)


func item_count(id: String) -> int:
	if id == "horn":
		return horns
	if _GameData.gear_by_id(id):
		return int(gear_bag.get(id, 0))
	return int(inventory.get(id, 0))


func craft_owned() -> Dictionary:
	var owned := {}
	for key in inventory.keys():
		owned[str(key)] = item_count(str(key))
	owned["horn"] = item_count("horn")
	return owned


## Consume one selected public recipe `count` times, then roll each fitting hidden recipe per copy.
## Returns {ok, reason, got, extra}. got/extra map item id -> amount actually received.
func perform_craft(recipe_id: String, count: int) -> Dictionary:
	var plan: Dictionary = _Craft.plan(_GameData.craft_recipes(), recipe_id, craft_owned())
	if not bool(plan.get("ok", false)):
		return {"ok": false, "reason": str(plan.get("reason", "不能合成。")), "got": {}, "extra": {}}
	var batch := int(plan.get("max_batch", 0))
	if count < 1 or count > batch:
		return {"ok": false, "reason": "材料不够。", "got": {}, "extra": {}}
	for mat in plan.get("materials", []):
		if typeof(mat) != TYPE_DICTIONARY:
			continue
		add_item(str(mat.get("id", "")), -int(mat.get("count", 1)) * count)
	var got := {}
	var extra := {}
	var chance := int(plan.get("chance", 0))
	var output := str(plan.get("output", ""))
	var hidden: Array = plan.get("hidden", [])
	for _i in count:
		if output != "" and _Craft.roll_success(chance, randi_range(1, 100)):
			add_item(output, 1)
			got[output] = int(got.get(output, 0)) + 1
		for row in hidden:
			if typeof(row) != TYPE_DICTIONARY:
				continue
			if not _Craft.roll_success(int(row.get("chance", 0)), randi_range(1, 100)):
				continue
			var eid := str(row.get("output", ""))
			if eid == "":
				continue
			add_item(eid, 1)
			extra[eid] = int(extra.get(eid, 0)) + 1
	return {"ok": true, "reason": "", "got": got, "extra": extra}


func add_item(id: String, delta: int) -> void:
	if id == "horn":
		horns = maxi(0, horns + delta)
		if delta > 0:
			_event_script().on_item_gained(id, delta)
		if not tracked_quests.is_empty():
			quest_changed.emit()
		return
	if _GameData.gear_by_id(id):
		gear_bag[id] = maxi(0, int(gear_bag.get(id, 0)) + delta)
		if delta > 0:
			_event_script().on_item_gained(id, delta)
		if not tracked_quests.is_empty():
			quest_changed.emit()
		return
	inventory[id] = maxi(0, int(inventory.get(id, 0)) + delta)
	if delta > 0:
		_event_script().on_item_gained(id, delta)
	if not tracked_quests.is_empty():
		quest_changed.emit()


func deployed_count() -> int:
	var n := 0
	for id in roster_ids():
		if bool(deployed.get(id, false)):
			n += 1
	return n


func deployed_ids() -> Array:
	## Roster order, with the effective leader moved to the front.
	## Map lead, followers, party dialog face, and the field HUD all read this.
	var out: Array = []
	for id in roster_ids():
		if bool(deployed.get(id, false)):
			out.append(id)
	var lead := effective_leader()
	if lead != "" and out.has(lead):
		out.erase(lead)
		out.push_front(lead)
	return out


func effective_leader() -> String:
	## Manual pick when that person is still deployed and alive.
	## Otherwise the first deployed living member in roster-card order.
	if leader_id != "" and bool(deployed.get(leader_id, false)) and is_alive(leader_id):
		return leader_id
	for id in roster_ids():
		var who := str(id)
		if bool(deployed.get(who, false)) and is_alive(who):
			return who
	return ""


func set_leader(id: String) -> Dictionary:
	## Party menu "设为队长". popup=true only when the deploy cap blocks it.
	if not is_alive(id):
		return {"ok": false, "msg": "角色已死亡。", "popup": false}
	if bool(deployed.get(id, false)):
		leader_id = id
		party_changed.emit()
		return {"ok": true, "msg": "已设为队长。", "popup": false}
	if deployed_count() >= _GameData.party_limit():
		return {"ok": false, "msg": "出战队员已达上限。", "popup": true}
	deployed[id] = true
	leader_id = id
	party_changed.emit()
	return {"ok": true, "msg": "已设为队长，并出战。", "popup": false}


func _clear_leader_if(id: String) -> void:
	if leader_id == id:
		leader_id = ""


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
		_clear_leader_if(id)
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
	## If learned count is still under the battle skill limit (4), new skills auto-equip (出战).
	## At/above 4 learned skills, new ones stay off until toggled manually.
	if knows_skill(member_id, skill_id):
		return false
	var sk: Dictionary = _GameData.skill_by_id(skill_id)
	if sk.is_empty():
		return false
	var list: Array = learned_of(member_id)
	var auto_on := list.size() < _GameData.skill_limit()
	list.append({"id": skill_id, "on": auto_on})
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
	var need_lv := int(gear_def.get("wear_level", 0))
	if need_lv > 0 and int(member(who).get("level", 1)) < need_lv:
		return "%s需要 %d 级才能穿戴。" % [str(gear_def.name), need_lv]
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
	var race_rule: Dictionary = _GameData.race_item_rule(item_id, str(pool.get("race", "")))
	if not race_rule.is_empty() and str(race_rule.get("effect", "")) == "death":
		add_item(item_id, -1)
		pool.hp = 0
		party[target_id] = pool
		deployed[target_id] = false
		_clear_leader_if(target_id)
		if deployed_count() <= 0:
			for id in roster_ids():
				if is_alive(id):
					deployed[id] = true
					break
		party_changed.emit()
		var death_msg := str(race_rule.get("message", "没有效果。"))
		return {"ok": true, "msg": death_msg, "death": true}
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


func buy_item(item_id: String, count: int = 1) -> String:
	var def: Dictionary = _GameData.item_by_id(item_id)
	if def.is_empty():
		return "没有这种商品。"
	var n := maxi(1, count)
	var price := int(def.get("price", 0))
	var total := price * n
	if gold < total:
		return "金币不够。"
	gold -= total
	add_item(item_id, n)
	var name := str(def.get("name", item_id))
	if n == 1:
		return "买下了%s。" % name
	return "买下了%d个%s。" % [n, name]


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
	party_changed.emit()
	return "%s复活了。" % str(pool.get("name", id))


## Church rest: 100 gold, full HP/MP for living deployed members.
func church_rest() -> String:
	var pastor: Dictionary = _GameData.pastor()
	var cost := int(pastor.get("rest_gold", 100))
	if gold < cost:
		return "金币不够。"
	var healed := 0
	for id in deployed_ids():
		if not is_alive(id):
			continue
		var pool: Dictionary = member(id)
		var sheet: Dictionary = combat_sheet(id)
		pool.hp = int(sheet.max_hp)
		pool.mp = int(sheet.max_mp)
		party[id] = pool
		healed += 1
	if healed <= 0:
		return "没有可休息的出战伙伴。"
	gold -= cost
	if get_flag("house_sore") == 1:
		set_flag("house_sore", 0)
		var field := get_tree().get_first_node_in_group("field_world") if is_inside_tree() else null
		if field != null and field.has_method("clear_sore_prints"):
			field.clear_sore_prints()
	party_changed.emit()
	return "出战伙伴已恢复体力与魔力。"


func open_menu_screen(kind: String, extra: Dictionary = {}) -> void:
	shop_face = str(extra.get("visual", ""))
	shop_line = str(extra.get("line", extra.get("text", "")))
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
	if opening_gate_pending:
		_cutscene_call("prepare_gate_camera")
	await _fade(0.0)
	transitioning = false
	if opening_gate_pending:
		opening_gate_pending = false
		_cutscene_call("play_gate_walk")
	elif opening_house_pending:
		opening_house_pending = false
		_cutscene_call("play_house_intro")
	elif opening_loss_pending:
		opening_loss_pending = false
		_cutscene_call("play_loss_talk")
	if opening_king_pending:
		maybe_play_king_entrance()
	_after_map_enter()


func _fade(alpha: float) -> void:
	var fade := get_tree().get_first_node_in_group("screen_fade")
	if fade and fade.has_method("fade_to"):
		await fade.fade_to(alpha)
	else:
		await get_tree().process_frame


func enter_room(room_id: String, door_cell: Vector2i) -> void:
	return_spot = Vector2i(door_cell.x, door_cell.y + 1)
	var room: Dictionary = _RoomData.build(room_id)
	if room_id == "house1" and house_shadow_due():
		house_shadow_pending = true
		cutscene_open = true
	goto_map(room_id, room.spawn, "up")


func house_shadow_due() -> bool:
	## After 踏上旅途1/4 is claimed. Shadow must still be the room NPC.
	if party.has("shadow"):
		return false
	if get_flag("house_shadow_done") != 0:
		return false
	return _quest_script().quest_status("q_journey_1") == "completed"


func note_house_limp_step() -> void:
	## Town steps after the house scene. The line starts once the count exceeds 20.
	if map_id != "town" or get_flag("house_sore") != 1 or get_flag("house_limp_said") != 0:
		return
	var n := get_flag("house_town_steps") + 1
	set_flag("house_town_steps", n)
	if n <= 20:
		return
	set_flag("house_limp_said", 1)
	begin_story_dialog("house_limp_01")


func _after_map_enter() -> void:
	var locked := house_shadow_pending
	house_shadow_pending = false
	if not suppress_story_triggers:
		_event_script().on_enter_map(map_id)
	if not locked:
		return
	var mgr := get_tree().get_first_node_in_group("cutscene_manager")
	var playing := mgr != null and mgr.has_method("is_playing") and bool(mgr.is_playing())
	if not playing:
		cutscene_open = false


func leave_room() -> void:
	if transitioning or in_battle:
		return
	## First exit after the new-game house lines. Later visits keep the normal door.
	if map_id == OPENING_ROOM and get_flag("opening_house_talk") == 1 and get_flag("opening_gate_scene") == 0:
		opening_gate_pending = true
		cutscene_open = true
	goto_map("town", return_spot, "down")


func maybe_play_king_entrance() -> void:
	## After the town gate snake falls. The battle screen calls this once the field is back.
	if not opening_king_pending:
		return
	if in_battle or transitioning or map_id != "town" or cutscene_open:
		return
	opening_king_pending = false
	_cutscene_call("play_king_entrance")


func town_east_locked() -> bool:
	## After the king asks for the player, the east gate stays shut until the main quest is accepted.
	## It shuts again once 踏上旅途 can be claimed, and stays shut after that reward.
	if get_flag("opening_king_scene") == 1:
		var st: String = _quest_script().quest_status("q_sudden_mission")
		if st != "active" and st != "claimable" and st != "completed":
			return true
	return journey_south_locked()


func journey_south_locked() -> bool:
	var st: String = _quest_script().quest_status("q_journey_1")
	return st == "claimable" or st == "completed"


func castle_farewell_due() -> bool:
	## One king line on the castle exit, the first time 踏上旅途 is underway.
	if map_id != "castle" or get_flag("journey_castle_bye") == 1:
		return false
	return _quest_script().quest_status("q_journey_1") == "active"


func journey_gate_due() -> bool:
	return _quest_script().quest_status("q_journey_1") == "active"


func field_warp_hold(dest: String) -> String:
	## Empty means the warp may run. Other values are story beats on that tile.
	if dest == "__leave__" and castle_farewell_due():
		return "castle_bye"
	if dest != "east":
		return ""
	if town_east_locked():
		return "east_lock"
	if journey_gate_due():
		return "journey_gate"
	return ""


func east_lock_dialog_id() -> String:
	if journey_south_locked():
		return "journey_hold_01"
	return "king_east_01"


func _cutscene_call(method: String) -> void:
	var mgr := get_tree().get_first_node_in_group("cutscene_manager")
	if mgr != null and mgr.has_method(method):
		mgr.call(method)
		return
	if method.begins_with("play_"):
		cutscene_open = false
		push_warning("Cutscene manager missing for %s" % method)


func _is_protagonist_speaker(speaker: String) -> bool:
	## "party" is the deployed leader. Named roster ids sit on the same side.
	return speaker == "party" or speaker in roster_ids()


func _reset_dialog_sides() -> void:
	dialog_last_speaker = ""
	dialog_face_left = true
	_dialog_seen_hero = false
	_dialog_seen_npc = false
	_dialog_seen_speakers.clear()
	_dialog_cast_ready = false


func prepare_dialog_cast(speakers: Array) -> void:
	## Call before the first line when the lines are not linked by「下一节点」.
	## Story chains do this themselves from the dialog tree.
	_reset_dialog_sides()
	for raw in speakers:
		_remember_dialog_speaker(str(raw))
	_dialog_seen_speakers.clear()
	_dialog_cast_ready = true


func _remember_dialog_speaker(speaker: String) -> void:
	if speaker == "":
		return
	if _is_protagonist_speaker(speaker):
		_dialog_seen_hero = true
	else:
		_dialog_seen_npc = true
	if not _dialog_seen_speakers.has(speaker):
		_dialog_seen_speakers.append(speaker)


func note_dialog_speaker(speaker: String) -> void:
	## A closed box outside a cutscene is a new conversation.
	## prepare_dialog_cast already classified that conversation, so keep it.
	var continuing := dialog_open or cutscene_open
	if not continuing and not _dialog_cast_ready:
		_reset_dialog_sides()
	_dialog_cast_ready = false
	_remember_dialog_speaker(speaker)
	if _dialog_seen_hero and _dialog_seen_npc:
		dialog_face_left = _is_protagonist_speaker(speaker)
		dialog_last_speaker = speaker
		return
	## One speaker for the whole conversation stays on the left.
	if _dialog_seen_speakers.size() <= 1 or dialog_last_speaker == "":
		dialog_face_left = true
		dialog_last_speaker = speaker
		return
	if speaker != dialog_last_speaker:
		dialog_face_left = not dialog_face_left
	dialog_last_speaker = speaker


func show_dialog(text: String, speaker: String = "", expr: int = 0) -> void:
	## Plain one-shot field chat (no story dialog id). expr 0 is the default face.
	active_dialog_id = ""
	note_dialog_speaker(speaker)
	dialog_speaker = speaker
	dialog_expr = expr
	dialog_choices_shown = false
	dialog_open = true
	dialog_requested.emit(text)
	dialog_choices_changed.emit([])


func begin_story_dialog(dialog_id: String) -> void:
	_dialog_script().start(dialog_id)


func dialog_advance() -> void:
	## Field Z while a dialog is open.
	if not dialog_open:
		return
	if active_dialog_id == "":
		close_dialog()
		return
	var choices: Array = _dialog_script().visible_choices()
	if not choices.is_empty() and not dialog_choices_shown:
		dialog_choices_shown = true
		dialog_choices_changed.emit(choices)
		return
	if not choices.is_empty():
		_dialog_script().select_choice(dialog_choice_cursor)
		return
	_dialog_script().advance()


func select_dialog_choice(index: int) -> void:
	if not dialog_open or active_dialog_id == "":
		return
	dialog_choice_cursor = index
	_dialog_script().select_choice(index)


func close_dialog() -> void:
	if not dialog_open:
		return
	var ended_id := active_dialog_id
	dialog_open = false
	active_dialog_id = ""
	dialog_speaker = ""
	dialog_expr = 0
	dialog_choices_shown = false
	dialog_choices_changed.emit([])
	dialog_closed.emit()
	if ended_id != "":
		_event_script().on_dialog_end(ended_id)
		## Optional node.end_event: run that event row by id (once-safe inside runtime).
		var end_ev := str(_GameData.dialog_by_id(ended_id).get("end_event", ""))
		if end_ev != "":
			_event_script().run_event_by_id(end_ev, {"dialog": ended_id})
	## The castle goodbye is one line on the exit tile. Leave only after it closes.
	if ended_id == "journey_bye_01" and map_id == "castle":
		leave_room()


func notify_battle_won(monster_id: String = "") -> void:
	var mid := monster_id if monster_id != "" else battle_monster_id
	_event_script().on_battle_won(mid)


func notify_battle_lost(monster_id: String = "") -> void:
	var mid := monster_id if monster_id != "" else battle_monster_id
	_event_script().on_battle_lost(mid)


func notify_interact(npc_id: String) -> void:
	_event_script().on_interact(npc_id)


func start_battle(wild: bool = false, monster_id: String = "", fixed_cell: Vector2i = Vector2i(-1, -1)) -> void:
	if in_battle or transitioning:
		return
	battle_line.clear()
	for id in deployed_ids():
		if is_alive(id):
			battle_line.append(id)
	if battle_line.is_empty():
		return
	if monster_id.is_empty():
		monster_id = "minotaur"
	battle_monster_id = monster_id
	if fixed_cell.x >= 0 and fixed_cell.y >= 0:
		battle_fixed_map = map_id
		battle_fixed_cell = fixed_cell
	else:
		battle_fixed_map = ""
		battle_fixed_cell = Vector2i(-1, -1)
	battle_deploy_snap = deployed.duplicate(true)
	battle_leader_snap = leader_id
	var _BattleStatus = load("res://scripts/combat/battle_status.gd")
	_BattleStatus.clear_all()
	_build_battle_enemies(wild, monster_id)
	_start_battle_async(wild)


func _build_battle_enemies(wild: bool, trigger_id: String) -> void:
	## Wild: 1～4 from map encounter pool (may mix). Fixed / non-wild: single foe for now.
	battle_enemies.clear()
	var ids: Array = []
	if wild:
		var pool: Array = _GameData.monsters_for_map_encounter_pool(map_id)
		var pool_ids: Array = []
		for m in pool:
			pool_ids.append(str(m.get("id", "")))
		if pool_ids.is_empty():
			pool_ids.append(trigger_id)
		var count := randi_range(1, 4)
		ids.append(trigger_id)
		while ids.size() < count:
			ids.append(str(pool_ids[randi() % pool_ids.size()]))
	else:
		ids.append(trigger_id)
	var uid := 0
	for i in ids.size():
		var mid := str(ids[i])
		var mon: Dictionary = _GameData.monster_by_id(mid)
		if mon.is_empty():
			mon = _GameData.monster_by_id("minotaur")
			mid = "minotaur"
		uid += 1
		var max_hp := int(mon.get("max_hp", 1))
		var skill_ids: Array = _GameData.parse_monster_skill_ids(mon.get("skills", []))
		var skill_cd: Dictionary = {}
		for sid in skill_ids:
			skill_cd[str(sid)] = 0
		battle_enemies.append({
			"uid": "e%d" % uid,
			"id": mid,
			"name": str(mon.get("name", mid)),
			"hp": max_hp,
			"max_hp": max_hp,
			"slot": i + 1,
			"level": int(mon.get("level", 1)),
			"atk": int(mon.get("atk", 1)),
			"def": int(mon.get("def", 0)),
			"crit": int(mon.get("crit", 0)),
			"tough": int(mon.get("tough", 0)),
			"hit": int(mon.get("hit", 0)),
			"dodge": int(mon.get("dodge", 0)),
			"element": str(mon.get("element", "")),
			"gold": int(mon.get("gold", 0)),
			"exp": int(mon.get("exp", 0)),
			"drop_item": str(mon.get("drop_item", "")),
			"drop_rate": int(mon.get("drop_rate", 0)),
			"drop_count": int(mon.get("drop_count", 1)),
			"rank": int(mon.get("rank", 1)),
			"acts": maxi(1, int(mon.get("acts", 1))),
			"skills": skill_ids,
			"cd_divisor": int(mon.get("cd_divisor", 0)),
			"skill_cd": skill_cd,
			"ai": _GameData.normalize_monster_ai(str(mon.get("ai", "aggressive"))),
			"ai_noise": int(mon.get("ai_noise", 0)),
			"last_skill_id": "",
		})
	if battle_enemies.size() > 0:
		battle_monster_id = str(battle_enemies[0].get("id", trigger_id))


func living_battle_enemies() -> Array:
	var out: Array = []
	for e in battle_enemies:
		if int(e.get("hp", 0)) > 0:
			out.append(e)
	return out


func battle_enemy_by_uid(uid: String) -> Dictionary:
	for e in battle_enemies:
		if str(e.get("uid", "")) == uid:
			return e
	return {}


func set_battle_enemy_hp(uid: String, hp: int) -> void:
	for i in battle_enemies.size():
		var e: Dictionary = battle_enemies[i]
		if str(e.get("uid", "")) == uid:
			e.hp = maxi(0, hp)
			battle_enemies[i] = e
			return


func update_battle_enemy(uid: String, patch: Dictionary) -> void:
	for i in battle_enemies.size():
		var e: Dictionary = battle_enemies[i]
		if str(e.get("uid", "")) != uid:
			continue
		for k in patch.keys():
			e[k] = patch[k]
		battle_enemies[i] = e
		return


## Tick skill cooldowns at the start of this foe's turn package.
func tick_enemy_skill_cooldowns(uid: String) -> void:
	var e: Dictionary = battle_enemy_by_uid(uid)
	if e.is_empty():
		return
	var cds: Dictionary = e.get("skill_cd", {})
	if typeof(cds) != TYPE_DICTIONARY:
		cds = {}
	var next_cd: Dictionary = {}
	for sid in cds.keys():
		next_cd[str(sid)] = maxi(0, int(cds[sid]) - 1)
	e.skill_cd = next_cd
	update_battle_enemy(uid, {"skill_cd": next_cd})


func enemy_ready_skills(uid: String) -> Array:
	var e: Dictionary = battle_enemy_by_uid(uid)
	if e.is_empty():
		return []
	var cds: Dictionary = e.get("skill_cd", {})
	var out: Array = []
	for sid in e.get("skills", []):
		var id := str(sid)
		if _GameData.skill_by_id(id).is_empty():
			continue
		if int(cds.get(id, 0)) > 0:
			continue
		out.append(id)
	return out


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
	battle_enemies.clear()
	## Keep the deploy/leader snaps. Victory discards them; a wipe restores them.
	var _BattleStatus = load("res://scripts/combat/battle_status.gd")
	_BattleStatus.clear_all()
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


func fixed_key(map: String, cell: Vector2i) -> String:
	return "%s:%d,%d" % [map, cell.x, cell.y]


func is_fixed_cleared(map: String, cell: Vector2i) -> bool:
	if bool(cleared_fixed.get(fixed_key(map, cell), false)):
		return true
	# Legacy single flag for the original east minotaur cell.
	if map == "east" and cell == Vector2i(50, 59) and not minotaur_alive:
		return true
	return false


func clear_fixed_encounter(map: String, cell: Vector2i) -> void:
	cleared_fixed[fixed_key(map, cell)] = true
	if map == "east" and cell == Vector2i(50, 59):
		minotaur_alive = false
	minotaur_cleared.emit()


func clear_minotaur() -> void:
	## Kept for older call sites; clears the current fixed battle cell when set.
	if battle_fixed_map != "" and battle_fixed_cell.x >= 0:
		clear_fixed_encounter(battle_fixed_map, battle_fixed_cell)
	else:
		clear_fixed_encounter("east", Vector2i(50, 59))


func battle_living_ids() -> Array:
	var out: Array = []
	for id in battle_line:
		if is_alive(str(id)):
			out.append(str(id))
	return out


func mark_battle_ko(id: String) -> void:
	## Drop a fallen member from the field deploy list; keep them in battle_line for art.
	## A fallen captain loses the manual pick. A full wipe restores it with the snap.
	if bool(deployed.get(id, false)):
		deployed[id] = false
		_clear_leader_if(id)
		party_changed.emit()


func revive_at_town_gate() -> void:
	## Full party vitals; restore the deploy list and captain from the fight that was lost.
	var snap: Dictionary = battle_deploy_snap.duplicate(true)
	var lead := battle_leader_snap
	battle_deploy_snap.clear()
	battle_leader_snap = ""
	in_battle = false
	for id in roster_ids():
		_fill_vitals(id)
	if not snap.is_empty():
		deployed = snap
	else:
		deployed = {"zoro": true}
	leader_id = lead
	for id in roster_ids():
		if not is_alive(id):
			deployed[id] = false
	if leader_id != "" and not (bool(deployed.get(leader_id, false)) and is_alive(leader_id)):
		leader_id = ""
	party_changed.emit()
	var dest_map := respawn_map if respawn_map != "" else "town"
	var dest_cell := respawn_cell if respawn_map != "" else Vector2i(34, 33)
	## First loss to the town-gate snake only. The lines play after this fade, at the revive cell.
	if battle_monster_id == "tuyanjumang" and battle_fixed_map == "town" and get_flag("opening_snake_loss") == 0:
		if not transitioning and not in_battle:
			opening_loss_pending = true
			cutscene_open = true
	goto_map(dest_map, dest_cell, "down")


func church_town_id() -> String:
	## A church room binds its parent town. A field church would bind that map.
	var row: Dictionary = _GameData.map_by_id(map_id)
	var parent := str(row.get("parent", ""))
	if parent != "":
		return parent
	return map_id


func church_town_name() -> String:
	var id := church_town_id()
	var name := str(_GameData.map_by_id(id).get("name", ""))
	return name if name != "" else id


func imprint_respawn() -> String:
	## Remember the town. Town's wipe cell is the north gate road (34, 33).
	## Other towns, once they have a church, use that map's registered spawn.
	var id := church_town_id()
	respawn_map = id
	if id == "town":
		respawn_cell = Vector2i(34, 33)
	else:
		var row: Dictionary = _GameData.map_by_id(id)
		respawn_cell = Vector2i(int(row.get("spawn_x", 0)), int(row.get("spawn_y", 0)))
	return church_town_name()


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

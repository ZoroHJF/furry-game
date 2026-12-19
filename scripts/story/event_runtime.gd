extends RefCounted
## Table-driven story events: match trigger → condition → actions → once ledger.


const _GameData = preload("res://scripts/data/game_data.gd")
const _STORY_PATH := "res://scripts/story/story_state.gd"
const _QUEST_PATH := "res://scripts/story/quest_runtime.gd"

const MAX_DEPTH := 8


static func _game() -> Node:
	return Engine.get_main_loop().root.get_node("Game")


static func _story():
	return load(_STORY_PATH)


static func _quest():
	return load(_QUEST_PATH)


static func on_dialog_end(dialog_id: String) -> void:
	_dispatch("dialog_end", {"dialog": dialog_id})


static func on_battle_won(monster_id: String) -> void:
	_dispatch("battle_won", {"monster": monster_id})


static func on_battle_lost(monster_id: String) -> void:
	_dispatch("battle_lost", {"monster": monster_id})


static func on_item_gained(item_id: String, amount: int = 1) -> void:
	if amount <= 0:
		return
	_dispatch("item_gained", {"item": item_id, "amount": amount})


static func on_quest_status(quest_id: String, to_status: String) -> void:
	_dispatch("quest_status", {"quest": quest_id, "to": to_status})


static func on_interact(npc_id: String) -> void:
	_dispatch("interact", {"npc": npc_id})


static func on_enter_map(map_id: String) -> void:
	## Call only for player-driven map entry; SaveSystem must not call during apply_snap.
	var g := _game()
	if bool(g.get("suppress_story_triggers")):
		return
	_dispatch("enter_map", {"map": map_id})


static func run_event_by_id(event_id: String, ctx: Dictionary = {}) -> void:
	## Direct run of one table row (e.g. dialog node end_event). Still once-safe.
	var g := _game()
	if bool(g.get("suppress_story_triggers")):
		return
	var row: Dictionary = _GameData.event_by_id(event_id)
	if row.is_empty():
		return
	var depth := int(g.get("story_event_depth"))
	if depth >= MAX_DEPTH:
		return
	g.story_event_depth = depth + 1
	_try_run(row, ctx)
	g.story_event_depth = depth


static func _dispatch(trigger: String, ctx: Dictionary) -> void:
	var g := _game()
	if bool(g.get("suppress_story_triggers")):
		return
	var depth := int(g.get("story_event_depth"))
	if depth >= MAX_DEPTH:
		push_warning("EventRuntime depth limit on %s" % trigger)
		return
	g.story_event_depth = depth + 1
	for row in _GameData.events_for_trigger(trigger):
		if typeof(row) != TYPE_DICTIONARY:
			continue
		_try_run(row, ctx)
	g.story_event_depth = depth


static func _try_run(row: Dictionary, ctx: Dictionary) -> void:
	var eid := str(row.get("id", ""))
	if eid == "":
		return
	var mode := str(row.get("mode", "once"))
	if mode == "once" and _story().has_fired_event(eid):
		return
	if not _trigger_arg_matches(str(row.get("trigger_arg", "")), ctx):
		return
	if not _story().eval_condition(str(row.get("condition", ""))):
		return
	## Mark once before actions to block re-entrant repeats of the same event.
	if mode == "once":
		_story().mark_event_fired(eid)
	_run_actions(str(row.get("actions", "")), ctx)


static func _trigger_arg_matches(arg: String, ctx: Dictionary) -> bool:
	var raw := arg.strip_edges()
	if raw == "":
		return true
	var want: Dictionary = _parse_arg_map(raw)
	if want.is_empty():
		## Bare token fallback: compare to first ctx value.
		for k in ctx.keys():
			return str(ctx[k]) == raw
		return false
	for k in want.keys():
		if not ctx.has(k):
			return false
		if str(ctx[k]) != str(want[k]):
			return false
	return true


static func _parse_arg_map(raw: String) -> Dictionary:
	var out := {}
	var normalized := raw.replace("；", ";")
	for part in normalized.split(";", false):
		var p := part.strip_edges()
		if p == "":
			continue
		if p.contains(":"):
			var bits := p.split(":", false, 1)
			if bits.size() >= 2:
				out[bits[0].strip_edges()] = bits[1].strip_edges()
		else:
			out["id"] = p
	return out


static func _run_actions(actions: String, ctx: Dictionary) -> void:
	var raw := actions.strip_edges()
	if raw == "":
		return
	var normalized := raw.replace("；", ";")
	for part in normalized.split(";", false):
		_run_action(part.strip_edges(), ctx)


static func _run_action(action: String, _ctx: Dictionary) -> void:
	if action == "":
		return
	var g := _game()
	if action.begins_with("set_flag:"):
		var body := action.substr(9)
		var bits := body.split("=", false)
		var fid := bits[0].strip_edges()
		var val := int(bits[1].strip_edges()) if bits.size() > 1 else 1
		_story().set_flag(fid, val)
		return
	if action.begins_with("clear_flag:"):
		_story().set_flag(action.substr(11).strip_edges(), 0)
		return
	if action.begins_with("start_quest:"):
		_quest().start_quest(action.substr(12).strip_edges())
		return
	if action.begins_with("offer_quest:"):
		## offer_quest:quest_id|optional_dialog_id — confirm UI then start.
		var body := action.substr(12).strip_edges()
		var qid := body
		var dlg := ""
		if body.contains("|"):
			var bits := body.split("|", false, 1)
			qid = bits[0].strip_edges()
			if bits.size() >= 2:
				dlg = bits[1].strip_edges()
		g.offer_quest(qid, dlg)
		return
	if action.begins_with("complete_obj:"):
		_quest().complete_obj(action.substr(13).strip_edges())
		return
	if action.begins_with("complete_quest:"):
		_quest().complete_quest(action.substr(15).strip_edges())
		return
	if action.begins_with("fail_quest:"):
		_quest().fail_quest(action.substr(11).strip_edges())
		return
	if action.begins_with("track_quest:"):
		_quest().track_quest(action.substr(12).strip_edges())
		return
	if action.begins_with("join_party:"):
		g.join_party(action.substr(11).strip_edges())
		return
	if action.begins_with("give_item:"):
		var body2 := action.substr(10)
		var id := body2
		var n := 1
		if body2.contains(","):
			var b := body2.split(",", false)
			id = b[0].strip_edges()
			n = int(b[1].strip_edges()) if b.size() > 1 else 1
		g.add_item(id, n)
		if n > 0:
			g.show_item_gain(id)
		return
	if action.begins_with("start_dialog:"):
		g.begin_story_dialog(action.substr(13).strip_edges())
		return
	if action.begins_with("play_cutscene:"):
		g._cutscene_call("play_" + action.substr(14).strip_edges())
		return
	if action.begins_with("open_shop:"):
		g.open_menu_screen(action.substr(10).strip_edges())
		return
	push_warning("EventRuntime unknown action: %s" % action)

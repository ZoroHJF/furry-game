extends RefCounted
## Table-driven story dialog trees: nodes, filtered choices, linear next.


const _GameData = preload("res://scripts/data/game_data.gd")
const _STORY_PATH := "res://scripts/story/story_state.gd"
const _EVENT_PATH := "res://scripts/story/event_runtime.gd"


static func _game() -> Node:
	return Engine.get_main_loop().root.get_node("Game")


static func _story():
	return load(_STORY_PATH)


static func _events():
	return load(_EVENT_PATH)


static func is_active() -> bool:
	return _game().active_dialog_id != ""


static func start(dialog_id: String) -> bool:
	var node: Dictionary = _GameData.dialog_by_id(dialog_id)
	if node.is_empty():
		push_warning("DialogRuntime.start unknown id: %s" % dialog_id)
		return false
	_game().prepare_dialog_cast(_cast_speakers(dialog_id))
	_show_node(dialog_id)
	return true


static func visible_choices(dialog_id: String = "") -> Array:
	var g := _game()
	var id := dialog_id if dialog_id != "" else str(g.active_dialog_id)
	if id == "":
		return []
	var out: Array = []
	for row in _GameData.choices_of_dialog(id):
		if typeof(row) != TYPE_DICTIONARY:
			continue
		var cond := str(row.get("condition", ""))
		if not _story().eval_condition(cond):
			continue
		var key := str(row.get("text_key", ""))
		var text := _GameData.story_dialog_text(key)
		if text == "":
			text = key if key != "" else str(row.get("id", ""))
		out.append({
			"id": str(row.get("id", "")),
			"text": text,
			"jump": str(row.get("jump", "")),
			"after_event": str(row.get("after_event", "")),
		})
	return out


static func advance() -> void:
	## Z with no choices: follow next, or end conversation.
	var g := _game()
	if g.active_dialog_id == "":
		g.close_dialog()
		return
	if not visible_choices().is_empty():
		## Waiting for a choice; Z alone does not skip.
		return
	var node: Dictionary = _GameData.dialog_by_id(g.active_dialog_id)
	var next_id := str(node.get("next", ""))
	if next_id != "":
		_show_node(next_id)
		return
	finish()


static func select_choice(index: int) -> void:
	var choices: Array = visible_choices()
	if index < 0 or index >= choices.size():
		return
	var choice: Dictionary = choices[index]
	var after := str(choice.get("after_event", ""))
	if after != "":
		_events().run_event_by_id(after, {"dialog": _game().active_dialog_id, "choice": str(choice.get("id", ""))})
	var jump := str(choice.get("jump", ""))
	if jump == "":
		finish()
		return
	_show_node(jump)


static func finish() -> void:
	## Close current story dialog and fire end hooks for the leaf node.
	_game().close_dialog()


static func _cast_speakers(root_id: String) -> Array:
	## Every speaker this conversation can reach, including choice jumps.
	var out: Array = []
	var seen: Dictionary = {}
	var stack: Array = [root_id]
	var guard := 0
	while not stack.is_empty() and guard < 200:
		guard += 1
		var id := str(stack.pop_back())
		if id == "" or seen.has(id):
			continue
		seen[id] = true
		var node: Dictionary = _GameData.dialog_by_id(id)
		if node.is_empty():
			continue
		var speaker := str(node.get("speaker", ""))
		if speaker != "" and not out.has(speaker):
			out.append(speaker)
		var nxt := str(node.get("next", ""))
		if nxt != "":
			stack.append(nxt)
		for row in _GameData.choices_of_dialog(id):
			if typeof(row) != TYPE_DICTIONARY:
				continue
			var jump := str(row.get("jump", ""))
			if jump != "":
				stack.append(jump)
	return out


static func _show_node(dialog_id: String) -> void:
	var g := _game()
	var node: Dictionary = _GameData.dialog_by_id(dialog_id)
	if node.is_empty():
		push_warning("DialogRuntime missing node: %s" % dialog_id)
		return
	var key := str(node.get("text_key", dialog_id))
	var line := _GameData.story_dialog_text(key)
	if line == "":
		line = key
	g.active_dialog_id = dialog_id
	g.dialog_choice_cursor = 0
	g.note_dialog_speaker(str(node.get("speaker", "")))
	g.dialog_speaker = str(node.get("speaker", ""))
	g.dialog_expr = int(node.get("expr", 0))
	g.dialog_choices_shown = false
	g.dialog_open = true
	g.dialog_requested.emit(line)
	## Line first. Options appear on the next Z (see Game.dialog_advance).
	g.dialog_choices_changed.emit([])
	g.dialog_node_changed.emit(dialog_id)

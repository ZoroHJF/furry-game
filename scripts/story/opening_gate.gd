extends RefCounted
## Opening beats. House lines play on a new game. The gate scene plays once,
## the first time the player leaves that house, and finishes before the
## camera returns to the player.


const _GameData = preload("res://scripts/data/game_data.gd")

const GATE_CELL := Vector2i(34, 44)
const MONSTER_CELL := Vector2i(35, 44)
## Inclusive foot cells. 34,42 through 36,44 is the snake's 3×3 wall.
const WALL_X0 := 34
const WALL_X1 := 36
const WALL_Y0 := 42
const WALL_Y1 := 44
const HOLD_AFTER_EXIT := 2.0
const MONSTER_ID := "tuyanjumang"
const MONSTER_SCALE := 96.0
## 2.0 duration = half walking speed. Only the dragon uses it.
const DRAGON_STEP_SCALE := 2.0
## Tiled homes. Bear object (992, 1344), dragon (1216, 1344).
const DRAGON_HOME := Vector2i(38, 42)
const BEAR_HOME := Vector2i(31, 42)
const FLAG_HOUSE := "opening_house_talk"
const FLAG_GATE := "opening_gate_scene"
const NPC_DRAGON := "town_dragon"
const NPC_BEAR := "town_bear"
## Document-table story_dialogs keys. The sentences live in 文档表「对话文案」.
const LINE_HOUSE_1 := "opening_house_01"
const LINE_HOUSE_2 := "opening_house_02"
const LINE_GATE_1 := "opening_gate_01"
const LINE_GATE_2 := "opening_gate_02"
const LINE_GATE_3 := "opening_gate_03"

var host: Node


func play_house() -> void:
	if not host.begin():
		return
	if not await _say("party", LINE_HOUSE_1, 2):
		host.finish(false, "")
		return
	if not await _say("party", LINE_HOUSE_2, 2):
		host.finish(false, "")
		return
	host.finish(true, FLAG_HOUSE)


func play_gate() -> void:
	if not host.begin():
		return
	var ok := false
	if host.world() != null:
		host.pin_cell(GATE_CELL)
		ok = await host.walk_beside(NPC_DRAGON, NPC_BEAR, DRAGON_STEP_SCALE)
		if ok and host.alive():
			ok = await _say_node(LINE_GATE_1)
		if ok and host.alive():
			ok = await _say_node(LINE_GATE_2)
		if ok and host.alive():
			ok = host.spawn_gate_monster()
		if ok and host.alive():
			ok = await host.play_surprise([NPC_DRAGON, NPC_BEAR])
		if ok and host.alive():
			ok = await _say_node(LINE_GATE_3)
		if ok and host.alive():
			ok = await host.flee_north([
				[NPC_DRAGON, DRAGON_STEP_SCALE],
				[NPC_BEAR, 1.0],
			])
		if ok and host.alive():
			host.hide_gate_npcs()
		if ok and host.alive():
			ok = await host.hold(HOLD_AFTER_EXIT)
		if host.alive():
			await host.tween_camera_to_player()
		host.release_camera()
	host.finish(ok, FLAG_GATE)


func gate_cells() -> Array:
	var out: Array = []
	for y in range(WALL_Y0, WALL_Y1 + 1):
		for x in range(WALL_X0, WALL_X1 + 1):
			out.append(Vector2i(x, y))
	return out


func _say_node(dialog_id: String) -> bool:
	## Speaker lives on the 数值表「对话」row. Next stays empty so the cutscene keeps the beat.
	var node: Dictionary = _GameData.dialog_by_id(dialog_id)
	var speaker := str(node.get("speaker", ""))
	var key := str(node.get("text_key", ""))
	if key == "":
		key = dialog_id
	if node.is_empty() or speaker == "":
		push_warning("Opening dialog missing speaker: %s" % dialog_id)
		return false
	return await _say(speaker, key)


func _say(speaker: String, key: String, expr: int = 0) -> bool:
	var text := str(_GameData.story_dialog_text(key))
	if text == "":
		push_warning("Opening line missing: %s" % key)
		return false
	return await host.say_npc(speaker, text, expr)

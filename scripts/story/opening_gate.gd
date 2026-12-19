extends RefCounted
## Opening beats. House lines play on a new game. The gate scene plays once,
## the first time the player leaves that house. After the camera returns to
## the player, two more lines play, then the scene unlocks.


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
## 2.0 duration = half walking speed. The dragon and the king both use it.
const DRAGON_STEP_SCALE := 2.0
const LION_STEP_SCALE := 2.0
## After the king leaves the lens, the player stays locked this long.
const HOLD_AFTER_KING := 2.0
## Tiled homes. Bear object (992, 1344), dragon (1216, 1344).
const DRAGON_HOME := Vector2i(38, 42)
const BEAR_HOME := Vector2i(31, 42)
const FLAG_HOUSE := "opening_house_talk"
const FLAG_GATE := "opening_gate_scene"
## First wipe by the town gate snake. Later deaths do not replay the lines.
const FLAG_LOSS := "opening_snake_loss"
## Played once, after the town gate snake is defeated.
const FLAG_KING := "opening_king_scene"
const NPC_LION := "town_lion"
const NPC_DRAGON := "town_dragon"
const NPC_BEAR := "town_bear"
## Document-table story_dialogs keys. The sentences live in 文档表「对话文案」.
const LINE_HOUSE_1 := "opening_house_01"
const LINE_HOUSE_2 := "opening_house_02"
const LINE_GATE_1 := "opening_gate_01"
const LINE_GATE_2 := "opening_gate_02"
const LINE_GATE_3 := "opening_gate_03"
## After the gate camera pans back. Own cast, so the guard portraits stay put.
const LINE_RETURN_1 := "opening_gate_04"
const LINE_RETURN_2 := "opening_gate_05"
const LINE_LOSS_1 := "opening_loss_01"
const LINE_LOSS_2 := "opening_loss_02"
const LINE_LOSS_3 := "opening_loss_03"
const LINE_KING := [
	"king_gate_01", "king_gate_02", "king_gate_03", "king_gate_04", "king_gate_05",
]
const LINE_EAST := "king_east_01"
const QUEST_MAIN := "q_sudden_mission"

var host: Node


func _prepare_lines(ids: Array) -> void:
	## These beats play one row at a time, with「下一节点」left empty.
	## The portrait side needs every speaker before the first line.
	var speakers: Array = []
	for id in ids:
		var speaker := str(_GameData.dialog_by_id(str(id)).get("speaker", ""))
		if speaker != "" and not speakers.has(speaker):
			speakers.append(speaker)
	Game.prepare_dialog_cast(speakers)


func play_house() -> void:
	if not host.begin():
		return
	_prepare_lines([LINE_HOUSE_1, LINE_HOUSE_2])
	if not await _say_node(LINE_HOUSE_1):
		host.finish(false, "")
		return
	if not await _say_node(LINE_HOUSE_2):
		host.finish(false, "")
		return
	host.finish(true, FLAG_HOUSE)


func play_loss() -> void:
	## Self-talk after reviving from the town gate snake. The caller already moved the player.
	if not host.begin():
		return
	_prepare_lines([LINE_LOSS_1, LINE_LOSS_2, LINE_LOSS_3])
	if not await _say_node(LINE_LOSS_1):
		host.finish(false, "")
		return
	if not await _say_node(LINE_LOSS_2):
		host.finish(false, "")
		return
	if not await _say_node(LINE_LOSS_3):
		host.finish(false, "")
		return
	host.finish(true, FLAG_LOSS)


func play_king() -> void:
	## Lion walks in from above the lens, the player reacts, then the lion leaves upward.
	## The castle copy is the Tiled NPC. This town actor is removed when he leaves the lens.
	if not host.begin():
		return
	_prepare_lines(LINE_KING)
	var ok := false
	if host.world() != null:
		ok = host.spawn_lion_offscreen()
		if ok and host.alive():
			ok = await host.walk_beside_player(NPC_LION, LION_STEP_SCALE)
		if ok and host.alive():
			ok = host.face_player_up()
		if ok and host.alive():
			ok = await host.play_surprise(["player"])
		for line in LINE_KING:
			if ok and host.alive():
				ok = await _say_node(str(line))
		if ok and host.alive():
			ok = await host.flee_north([[NPC_LION, LION_STEP_SCALE]])
		host.dismiss_lion()
		if ok and host.alive():
			ok = await host.hold(HOLD_AFTER_KING)
	host.finish(ok, FLAG_KING)


func play_gate() -> void:
	if not host.begin():
		return
	_prepare_lines([LINE_GATE_1, LINE_GATE_2, LINE_GATE_3])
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
		if ok and host.alive():
			_prepare_lines([LINE_RETURN_1, LINE_RETURN_2])
			ok = await _say_node(LINE_RETURN_1)
		if ok and host.alive():
			ok = await _say_node(LINE_RETURN_2)
		host.release_camera()
	host.finish(ok, FLAG_GATE)


func gate_cells() -> Array:
	var out: Array = []
	for y in range(WALL_Y0, WALL_Y1 + 1):
		for x in range(WALL_X0, WALL_X1 + 1):
			out.append(Vector2i(x, y))
	return out


func _say_node(dialog_id: String) -> bool:
	## Speaker and expr live on the 数值表「对话」row. Next stays empty so the cutscene keeps the beat.
	var node: Dictionary = _GameData.dialog_by_id(dialog_id)
	var speaker := str(node.get("speaker", ""))
	var key := str(node.get("text_key", ""))
	if key == "":
		key = dialog_id
	if node.is_empty() or speaker == "":
		push_warning("Opening dialog missing speaker: %s" % dialog_id)
		return false
	return await _say(speaker, key, int(node.get("expr", 0)))


func _say(speaker: String, key: String, expr: int = 0) -> bool:
	var text := str(_GameData.story_dialog_text(key))
	if text == "":
		push_warning("Opening line missing: %s" % key)
		return false
	return await host.say_npc(speaker, text, expr)

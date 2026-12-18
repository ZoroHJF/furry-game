extends Node
## Plays one cutscene at a time. The player body is never moved.
## A second Camera2D takes the view, then gives it back to the player camera.


const _Opening = preload("res://scripts/story/opening_gate.gd")
const _Art = preload("res://scripts/presentation/art_catalog.gd")
const CAMERA_RETURN_SEC := 0.9
## The six surprise frames play once across this whole span.
const SURPRISE_SEC := 2.0
const EMOTE_DIR := "res://assets/ui/emotes/"

var _opening = null
var _camera: Camera2D
var _tweens: Array = []
var _playing := false
var _token := 0
var _flee_left := 0
var _flee_blocked := false
var last_emote_sec := 0.0


func _ready() -> void:
	add_to_group("cutscene_manager")
	_opening = _Opening.new()
	_opening.host = self
	_camera = Camera2D.new()
	_camera.name = "CutsceneCamera"
	_camera.enabled = false
	_camera.position_smoothing_enabled = false
	add_child(_camera)


func play_house_intro() -> void:
	await _opening.play_house()


func play_loss_talk() -> void:
	await _opening.play_loss()


func play_king_entrance() -> void:
	if _playing:
		return
	if int(Game.get_flag(_Opening.FLAG_KING)) == 1:
		Game.opening_king_pending = false
		return
	await _opening.play_king()


func prepare_gate_camera() -> void:
	## Called while the screen is still black, so the fade reveals the gate.
	if world() == null:
		return
	pin_cell(_Opening.GATE_CELL)


func play_gate_walk() -> void:
	await _opening.play_gate()


func abort() -> void:
	for tw in _tweens:
		if tw != null and is_instance_valid(tw):
			tw.kill()
	_tweens.clear()
	release_camera()
	_playing = false


func restore_persisted() -> void:
	## After the gate scene the snake stays, and the two NPCs stay gone,
	## until that fixed fight is won. A later town load brings the NPCs
	## back from Tiled, so this runs again on every reload.
	if str(Game.map_id) != "town":
		return
	if int(Game.get_flag(_Opening.FLAG_GATE)) != 1:
		return
	var field := world()
	if field == null:
		return
	if Game.is_fixed_cleared("town", _Opening.MONSTER_CELL):
		_clear_gate_monster()
		show_gate_npcs()
		_queue_king_if_needed()
		return
	hide_gate_npcs()
	spawn_gate_monster()
	_queue_king_if_needed()


func begin() -> bool:
	if _playing:
		return false
	_playing = true
	_token = int(Game.cutscene_token)
	Game.cutscene_open = true
	## Each cutscene starts a new conversation. The first face is on the left
	## until a later line shows this beat has both sides, or more than one speaker.
	Game._reset_dialog_sides()
	return true


func alive() -> bool:
	return _playing and _token == int(Game.cutscene_token)


func finish(success: bool, flag_name: String) -> void:
	## A cancelled cutscene must not unlock a newer one, and must not mark itself done.
	if not alive():
		_playing = false
		return
	if success and flag_name != "":
		Game.set_flag(flag_name, 1)
	Game.cutscene_open = false
	_playing = false


func world() -> Node:
	var field := get_parent()
	if field != null and field.has_method("npc_by_id"):
		return field
	return get_tree().get_first_node_in_group("field_world")


func say_npc(speaker: String, text: String, expr: int = 0) -> bool:
	if not alive():
		return false
	Game.show_dialog(text, speaker, expr)
	while Game.dialog_open and alive():
		await get_tree().process_frame
	if not alive():
		return false
	## Let the dialog box finish hiding before the next line opens it again.
	await get_tree().process_frame
	return alive()


func pin_cell(cell: Vector2i) -> void:
	var field := world()
	if field == null or _camera == null:
		return
	var follow := _player_camera(field)
	_camera.zoom = follow.zoom if follow != null else Vector2(1.5, 1.5)
	_camera.global_position = Game.cell_to_world(cell)
	_camera.enabled = true
	_camera.make_current()


func tween_camera_to_player() -> bool:
	var field := world()
	var player := _player(field)
	if field == null or player == null or _camera == null or not _camera.enabled:
		return alive()
	return await _slide(_camera, player.global_position, CAMERA_RETURN_SEC)


func release_camera() -> void:
	if _camera != null:
		_camera.enabled = false
	var follow := _player_camera(world())
	if follow != null:
		follow.make_current()


func walk_beside(mover_id: String, target_id: String, step_scale: float = 1.0) -> bool:
	var field := world()
	if field == null:
		return false
	var mover: Node2D = field.npc_by_id(mover_id)
	var target: Node2D = field.npc_by_id(target_id)
	if mover == null or target == null:
		push_warning("Cutscene: missing %s or %s" % [mover_id, target_id])
		return false
	var start: Vector2i = mover.get_meta("map_cell")
	var target_cell: Vector2i = target.get_meta("map_cell")
	var dest := _best_neighbor(field, start, target_cell)
	field.set_npc_facing(mover, _facing_of(start if dest == start else dest, target_cell))
	if dest == start:
		return true
	var path: Array = _route(field, start, dest)
	if path.is_empty():
		push_warning("Cutscene: %s cannot reach a cell beside %s" % [mover_id, target_id])
		return false
	field.set_npc_hold_still(mover, true)
	for step in path:
		if not alive() or not is_instance_valid(mover):
			if is_instance_valid(mover):
				field.set_npc_hold_still(mover, false)
			return false
		var step_cell: Vector2i = step
		field.set_npc_facing(mover, _facing_of(mover.get_meta("map_cell"), step_cell))
		field.move_npc_cell(mover, step_cell)
		if not await _slide(mover, field.npc_foot(step_cell), _step_sec(step_scale)):
			if is_instance_valid(mover):
				field.set_npc_hold_still(mover, false)
			return false
		if is_instance_valid(mover) and mover.position.distance_to(field.npc_foot(step_cell)) > 1.0:
			mover.position = field.npc_foot(step_cell)
	if is_instance_valid(mover):
		field.set_npc_hold_still(mover, false)
		field.set_npc_facing(mover, _facing_of(mover.get_meta("map_cell"), target_cell))
	return alive()


func hold(seconds: float) -> bool:
	## Keep the current camera. Used after the NPCs leave the lens.
	var waited := 0.0
	while waited < seconds:
		if not alive():
			return false
		await get_tree().process_frame
		waited += get_process_delta_time()
	return alive()


func spawn_gate_monster() -> bool:
	## Seal the 3×3 before the actor marks its own cell, so the snapshot
	## remembers which of those cells were already walls.
	var field := world()
	if field == null or not field.has_method("seal_cells"):
		return false
	var cells: Array = _opening.gate_cells()
	field.seal_cells(cells, _Opening.MONSTER_ID, _Opening.MONSTER_CELL)
	if not spawn_monster(_Opening.MONSTER_ID, _Opening.MONSTER_CELL, _Opening.MONSTER_SCALE):
		field.unseal_cells(cells)
		return false
	return true


func spawn_monster(monster_id: String, cell: Vector2i, scale_h: float) -> bool:
	var field := world()
	if field == null:
		return false
	if field.npc_by_id(monster_id) != null:
		if field.has_method("register_fixed_battle"):
			field.register_fixed_battle(cell, monster_id)
		return true
	var actor: Node2D = field.spawn_field_actor({
		"x": cell.x,
		"y": cell.y,
		"monster_id": monster_id,
		"npc_id": monster_id,
		"scale_h": scale_h,
	})
	if actor == null:
		push_warning("Cutscene: missing monster art %s" % monster_id)
		return false
	if field.has_method("register_fixed_battle"):
		field.register_fixed_battle(cell, monster_id)
	return true


func play_surprise(ids: Array) -> bool:
	var field := world()
	var frames: Array = []
	for i in 6:
		var tex: Texture2D = _Art.load_texture("%ssurprise-%02d.png" % [EMOTE_DIR, i])
		if tex != null:
			frames.append(tex)
	if frames.is_empty() or field == null:
		push_warning("Cutscene: surprise emote frames missing")
		return false
	var bubbles: Array = []
	for id in ids:
		var anchor: Node2D = _player(field) if str(id) == "player" else field.npc_by_id(str(id))
		if anchor == null:
			continue
		var bubble := Sprite2D.new()
		bubble.name = "Emote"
		bubble.centered = true
		bubble.texture = frames[0]
		bubble.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bubble.position = Vector2(0, -70)
		bubble.z_index = 5
		anchor.add_child(bubble)
		bubbles.append(bubble)
	if bubbles.is_empty():
		return false
	var elapsed := 0.0
	var frame_sec := SURPRISE_SEC / float(frames.size())
	while elapsed < SURPRISE_SEC and alive():
		var idx := mini(int(elapsed / frame_sec), frames.size() - 1)
		for bubble in bubbles:
			if is_instance_valid(bubble):
				bubble.texture = frames[idx]
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	last_emote_sec = elapsed
	for bubble in bubbles:
		if is_instance_valid(bubble):
			bubble.queue_free()
	return alive()


func flee_north(moves: Array) -> bool:
	var field := world()
	if field == null:
		return false
	_flee_left = 0
	_flee_blocked = false
	var reserved := {}
	var plans: Array = []
	for item in moves:
		var id := str(item[0])
		var anchor: Node2D = field.npc_by_id(id)
		if anchor == null:
			push_warning("Cutscene: missing %s" % id)
			return false
		var path: Array = _route_off_camera(field, anchor, reserved)
		if path.is_empty() and _actor_on_camera(anchor):
			_flee_blocked = true
		for cell in path:
			reserved[cell] = true
		plans.append({"anchor": anchor, "path": path, "step": _step_sec(float(item[1]))})
		_flee_left += 1
	for plan in plans:
		_flee_one(plan.anchor, plan.path, float(plan.step))
	while _flee_left > 0:
		if not alive():
			return false
		await get_tree().process_frame
	return alive() and not _flee_blocked


func spawn_lion_offscreen() -> bool:
	var field := world()
	var player := _player(field)
	if field == null or player == null or not field.has_method("spawn_field_actor"):
		return false
	if field.npc_by_id(_Opening.NPC_LION) != null:
		field.dismiss_npc(_Opening.NPC_LION)
	var spot := _open_cell_off_north(field, player.cell)
	if spot.x < 0:
		push_warning("Cutscene: no open cell north of the player for town_lion")
		return false
	var actor: Node2D = field.spawn_field_actor({
		"x": spot.x,
		"y": spot.y,
		"npc_id": _Opening.NPC_LION,
		"visual": _Opening.NPC_LION,
		"visual_kind": "npc",
		"scale_h": 56.0,
	})
	return actor != null


func dismiss_lion() -> void:
	var field := world()
	if field != null and field.has_method("dismiss_npc"):
		field.dismiss_npc(_Opening.NPC_LION)


func face_player_up() -> bool:
	## Back to the camera: the up-cycle stride, held until the player walks again.
	var player := _player(world())
	if player == null or not player.has_method("show_up_walk"):
		return false
	player.show_up_walk()
	return alive()


func walk_beside_player(mover_id: String, step_scale: float = 1.0) -> bool:
	var field := world()
	var player := _player(field)
	if field == null or player == null:
		return false
	var mover: Node2D = field.npc_by_id(mover_id)
	if mover == null:
		push_warning("Cutscene: missing %s" % mover_id)
		return false
	var start: Vector2i = mover.get_meta("map_cell")
	var target_cell: Vector2i = player.cell
	var dest := _best_neighbor(field, start, target_cell)
	field.set_npc_facing(mover, _facing_of(start if dest == start else dest, target_cell))
	if dest == start:
		return true
	var path: Array = _route(field, start, dest)
	if path.is_empty():
		push_warning("Cutscene: %s cannot reach a cell beside the player" % mover_id)
		return false
	field.set_npc_hold_still(mover, true)
	for step in path:
		if not alive() or not is_instance_valid(mover):
			if is_instance_valid(mover):
				field.set_npc_hold_still(mover, false)
			return false
		var step_cell: Vector2i = step
		field.set_npc_facing(mover, _facing_of(mover.get_meta("map_cell"), step_cell))
		field.move_npc_cell(mover, step_cell)
		if not await _slide(mover, field.npc_foot(step_cell), _step_sec(step_scale)):
			if is_instance_valid(mover):
				field.set_npc_hold_still(mover, false)
			return false
		if is_instance_valid(mover) and mover.position.distance_to(field.npc_foot(step_cell)) > 1.0:
			mover.position = field.npc_foot(step_cell)
	if is_instance_valid(mover):
		field.set_npc_hold_still(mover, false)
		field.set_npc_facing(mover, _facing_of(mover.get_meta("map_cell"), target_cell))
	return alive()


func hide_gate_npcs() -> void:
	var field := world()
	if field == null or not field.has_method("dismiss_npc"):
		return
	field.dismiss_npc(_Opening.NPC_DRAGON)
	field.dismiss_npc(_Opening.NPC_BEAR)


func show_gate_npcs() -> void:
	var field := world()
	if field == null or str(Game.map_id) != "town" or not field.has_method("ensure_field_npc"):
		return
	field.ensure_field_npc(_Opening.NPC_DRAGON, _Opening.DRAGON_HOME, _Opening.NPC_DRAGON)
	field.ensure_field_npc(_Opening.NPC_BEAR, _Opening.BEAR_HOME, _Opening.NPC_BEAR)


func on_fixed_cleared(map_id: String, cell: Vector2i) -> void:
	if map_id != "town" or not _opening.gate_cells().has(cell):
		return
	_clear_gate_monster()
	show_gate_npcs()
	_queue_king_if_needed()


func _queue_king_if_needed() -> void:
	if str(Game.map_id) != "town":
		return
	if int(Game.get_flag(_Opening.FLAG_KING)) == 1:
		return
	if not Game.is_fixed_cleared("town", _Opening.MONSTER_CELL):
		return
	Game.opening_king_pending = true
	if not Game.in_battle and not Game.transitioning and not _playing:
		Game.maybe_play_king_entrance()


func _clear_gate_monster() -> void:
	var field := world()
	if field == null:
		return
	if field.has_method("remove_actor_at"):
		field.remove_actor_at(_Opening.MONSTER_CELL)
	elif field.has_method("dismiss_npc"):
		field.dismiss_npc(_Opening.MONSTER_ID)
	if field.has_method("unseal_cells"):
		field.unseal_cells(_opening.gate_cells())


func _flee_one(anchor: Node2D, path: Array, step_sec: float) -> void:
	var field := world()
	if field != null and is_instance_valid(anchor):
		field.set_npc_hold_still(anchor, true)
	for step in path:
		if not alive() or field == null or not is_instance_valid(anchor):
			break
		var step_cell: Vector2i = step
		var here: Vector2i = anchor.get_meta("map_cell")
		if field.is_solid(step_cell):
			_flee_blocked = true
			break
		field.set_npc_facing(anchor, _facing_of(here, step_cell))
		field.move_npc_cell(anchor, step_cell)
		if not await _slide(anchor, field.npc_foot(step_cell), step_sec):
			break
		if is_instance_valid(anchor) and anchor.position.distance_to(field.npc_foot(step_cell)) > 1.0:
			anchor.position = field.npc_foot(step_cell)
	if is_instance_valid(anchor) and _actor_on_camera(anchor):
		_flee_blocked = true
	if field != null and is_instance_valid(anchor):
		field.set_npc_hold_still(anchor, false)
	_flee_left -= 1


func _route_off_camera(field: Node, anchor: Node2D, reserved: Dictionary) -> Array:
	var start: Vector2i = anchor.get_meta("map_cell")
	if not _cell_on_camera(anchor, start):
		return []
	var queue: Array[Vector2i] = [start]
	var prev := {start: start}
	var guard := 0
	while not queue.is_empty() and guard < 500:
		guard += 1
		var cur: Vector2i = queue.pop_front()
		for dir in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]:
			var nxt: Vector2i = cur + dir
			if prev.has(nxt) or reserved.has(nxt):
				continue
			if field.is_solid(nxt):
				continue
			prev[nxt] = cur
			if not _cell_on_camera(anchor, nxt):
				var path: Array[Vector2i] = []
				var walk := nxt
				while walk != start:
					path.push_front(walk)
					walk = prev[walk]
				return path
			queue.append(nxt)
	return []


func _step_sec(step_scale: float) -> float:
	return Game.STEP_SEC * maxf(step_scale, 0.05)


func _actor_on_camera(anchor: Node2D) -> bool:
	if anchor == null or not anchor.has_meta("map_cell"):
		return false
	return _cell_on_camera(anchor, anchor.get_meta("map_cell"))


func _view_camera(field: Node) -> Camera2D:
	if _camera != null and _camera.enabled:
		return _camera
	return _player_camera(field)


func _open_cell_off_north(field: Node, origin: Vector2i) -> Vector2i:
	## Nearest walkable cell above the player whose body is outside the lens.
	## North is searched first so the lion comes down from the top of the picture.
	var queue: Array[Vector2i] = [origin]
	var seen := {origin: true}
	var guard := 0
	while not queue.is_empty() and guard < 800:
		guard += 1
		var cur: Vector2i = queue.pop_front()
		for dir in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
			var nxt: Vector2i = cur + dir
			if seen.has(nxt) or nxt.x < 1 or nxt.y < 1:
				continue
			if field.is_solid(nxt):
				continue
			seen[nxt] = true
			if nxt.y < origin.y and not _body_on_camera(field, nxt, 40.0, 56.0):
				return nxt
			queue.append(nxt)
	return Vector2i(-1, -1)


func _cell_on_camera(anchor: Node2D, cell: Vector2i) -> bool:
	## 16px past the lens edge, so the whole body is gone and not clipped.
	var field := world()
	if anchor == null or field == null:
		return false
	var spr := anchor.get_node_or_null("Sprite") as Sprite2D
	var height := 56.0
	var width := 40.0
	if spr != null and spr.texture != null:
		height = float(spr.texture.get_height()) * absf(spr.scale.y)
		width = float(spr.texture.get_width()) * absf(spr.scale.x)
	return _body_on_camera(field, cell, width, height)


func _body_on_camera(field: Node, cell: Vector2i, width: float, height: float) -> bool:
	var cam := _view_camera(field)
	if cam == null:
		return false
	var foot: Vector2 = field.npc_foot(cell)
	var body := Rect2(foot.x - width * 0.5, foot.y - height, width, height)
	var view_size := get_viewport().get_visible_rect().size
	if view_size.x < 100.0 or view_size.y < 100.0:
		view_size = Vector2(1280, 720)
	var half := Vector2(view_size.x / cam.zoom.x, view_size.y / cam.zoom.y) * 0.5
	var view := Rect2(cam.global_position - half, half * 2.0)
	view = view.grow(16.0)
	return body.intersects(view)


func _player(field: Node) -> Node2D:
	if field == null:
		return null
	return field.get_node_or_null("Entities/Player") as Node2D


func _player_camera(field: Node) -> Camera2D:
	var player := _player(field)
	if player == null:
		return null
	return player.get_node_or_null("Camera2D") as Camera2D


func _slide(node: Node2D, to_pos: Vector2, duration: float) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	var tw := create_tween()
	_tweens.append(tw)
	tw.tween_property(node, "position" if node != _camera else "global_position", to_pos, duration)
	var waited := 0.0
	while is_instance_valid(tw) and tw.is_running():
		if not alive() or not is_instance_valid(node):
			tw.kill()
			_tweens.erase(tw)
			return false
		await get_tree().process_frame
		waited += get_process_delta_time()
		if waited > duration + 0.5:
			if node == _camera:
				node.global_position = to_pos
			else:
				node.position = to_pos
			tw.kill()
			break
	_tweens.erase(tw)
	return alive() and is_instance_valid(node)


func _best_neighbor(field: Node, start: Vector2i, target: Vector2i) -> Vector2i:
	var best := start
	var best_len := 999999
	for dir in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		var cell: Vector2i = target + dir
		if cell == start:
			return start
		if field.is_solid(cell):
			continue
		var path := _route(field, start, cell)
		if path.is_empty():
			continue
		if path.size() < best_len:
			best = cell
			best_len = path.size()
	return best


func _route(field: Node, start: Vector2i, goal: Vector2i) -> Array:
	if start == goal:
		return []
	var queue: Array[Vector2i] = [start]
	var prev := {start: start}
	var guard := 0
	while not queue.is_empty() and guard < 600:
		guard += 1
		var cur: Vector2i = queue.pop_front()
		for dir in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var nxt: Vector2i = cur + dir
			if prev.has(nxt):
				continue
			if nxt != goal and field.is_solid(nxt):
				continue
			if nxt == goal and field.is_solid(goal):
				continue
			prev[nxt] = cur
			if nxt == goal:
				var path: Array[Vector2i] = []
				var walk := goal
				while walk != start:
					path.push_front(walk)
					walk = prev[walk]
				return path
			queue.append(nxt)
	return []


func _facing_of(from_cell: Vector2i, to_cell: Vector2i) -> String:
	var d := to_cell - from_cell
	if absi(d.x) > absi(d.y):
		return "left" if d.x < 0 else "right"
	if d.y < 0:
		return "up"
	if d.y > 0:
		return "down"
	return "down"

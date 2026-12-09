extends CanvasLayer
## Battle transitions:
## - wild: white flash x3 + spiral black cells (legacy encounter)
## - fixed: white flash + alternating blinds


func _ready() -> void:
	layer = 40
	add_to_group("battle_transition")
	visible = false


func play_enter(on_covered: Callable = Callable(), wild: bool = false) -> void:
	if wild:
		await _enter_wild(on_covered)
	else:
		await _cover(true)
		if on_covered.is_valid():
			on_covered.call()
			await get_tree().process_frame
			await get_tree().process_frame
		await _reveal_fade()


func play_exit(on_covered: Callable = Callable()) -> void:
	await _cover(false)
	if on_covered.is_valid():
		on_covered.call()
		await get_tree().process_frame
		await get_tree().process_frame
	await _reveal_blinds()


func _enter_wild(on_covered: Callable) -> void:
	visible = true
	_clear_fx()
	var root := _fx_root()
	var flash := ColorRect.new()
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(1, 1, 1, 0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash)
	## Three white flashes over ~420ms.
	for _i in 3:
		flash.color.a = 1.0
		await get_tree().create_timer(0.07).timeout
		flash.color.a = 0.0
		await get_tree().create_timer(0.07).timeout
	var spiral := _spiral_order(16, 9) # 1280/80 x 720/80
	var cells: Array = []
	for cell in spiral:
		var r := ColorRect.new()
		r.color = Color(0, 0, 0, 1)
		r.position = Vector2(cell.x * 80, cell.y * 80)
		r.size = Vector2(80, 80)
		r.visible = false
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(r)
		cells.append(r)
	## Cover ~780ms
	var cover_ms := 780.0
	var t0 := Time.get_ticks_msec()
	var shown := 0
	while shown < cells.size():
		var elapsed := float(Time.get_ticks_msec() - t0)
		var n := int(ceil((elapsed / cover_ms) * float(cells.size())))
		n = clampi(n, 1, cells.size())
		while shown < n:
			cells[shown].visible = true
			shown += 1
		await get_tree().process_frame
	if on_covered.is_valid():
		on_covered.call()
		await get_tree().process_frame
		await get_tree().process_frame
	## Reveal ~560ms from center outward (remove from end of spiral = peel outer first... legacy removes from covered end)
	var reveal_ms := 560.0
	var t1 := Time.get_ticks_msec()
	var gone := 0
	while gone < cells.size():
		var elapsed2 := float(Time.get_ticks_msec() - t1)
		var n2 := int(floor((elapsed2 / reveal_ms) * float(cells.size())))
		n2 = clampi(n2, 0, cells.size())
		while gone < n2:
			## Peel from the last covered cells (outer ring first visually via reverse order)
			var idx := cells.size() - 1 - gone
			cells[idx].visible = false
			gone += 1
		await get_tree().process_frame
	_clear_fx()
	visible = false


func _spiral_order(cols: int, rows: int) -> Array:
	## Outside-in spiral of cell coords, same idea as legacy encounterSpiral.
	var order: Array = []
	var left := 0
	var right := cols - 1
	var top := 0
	var bottom := rows - 1
	while left <= right and top <= bottom:
		for x in range(left, right + 1):
			order.append(Vector2i(x, top))
		top += 1
		for y in range(top, bottom + 1):
			order.append(Vector2i(right, y))
		right -= 1
		if top <= bottom:
			for x in range(right, left - 1, -1):
				order.append(Vector2i(x, bottom))
			bottom -= 1
		if left <= right:
			for y in range(bottom, top - 1, -1):
				order.append(Vector2i(left, y))
			left += 1
	return order


func _cover(with_flash: bool = true) -> void:
	visible = true
	_clear_fx()
	var root := _fx_root()
	if with_flash:
		var flash := ColorRect.new()
		flash.set_anchors_preset(Control.PRESET_FULL_RECT)
		flash.color = Color(1, 1, 1, 0)
		flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(flash)
		var tw := create_tween()
		tw.tween_property(flash, "color:a", 0.95, 0.07)
		tw.tween_property(flash, "color:a", 0.15, 0.1)
		await tw.finished

	var strips := _make_strips(root, true)
	var slam := create_tween()
	slam.set_parallel(true)
	for i in strips.size():
		var s: ColorRect = strips[i]
		slam.tween_property(s, "position:x", 0.0, 0.26).set_delay(float(i) * 0.016).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await slam.finished

	var hold := ColorRect.new()
	hold.name = "Hold"
	hold.set_anchors_preset(Control.PRESET_FULL_RECT)
	hold.color = Color(0.02, 0.02, 0.03, 1)
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hold)
	await get_tree().create_timer(0.1).timeout


func _reveal_fade() -> void:
	var root := get_node_or_null("Fx")
	if root == null:
		visible = false
		return
	var hold: ColorRect = root.get_node_or_null("Hold")
	if hold:
		var tw := create_tween()
		tw.tween_property(hold, "color:a", 0.0, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		await tw.finished
	_clear_fx()
	visible = false


func _reveal_blinds() -> void:
	var root := get_node_or_null("Fx")
	if root == null:
		visible = false
		return
	var hold: ColorRect = root.get_node_or_null("Hold")
	if hold:
		hold.color.a = 0.0
	for child in root.get_children():
		if child != hold:
			child.queue_free()
	await get_tree().process_frame
	var strips := _make_strips(root, false)
	var open := create_tween()
	open.set_parallel(true)
	for i in strips.size():
		var s: ColorRect = strips[i]
		var target_x := -1280.0 if i % 2 == 0 else 1280.0
		open.tween_property(s, "position:x", target_x, 0.3).set_delay(float(i) * 0.014).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await open.finished
	_clear_fx()
	visible = false


func _fx_root() -> Control:
	var root := Control.new()
	root.name = "Fx"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	return root


func _clear_fx() -> void:
	var root := get_node_or_null("Fx")
	if root:
		root.queue_free()


func _make_strips(parent: Control, start_offscreen: bool) -> Array:
	var strip_count := 12
	var strips: Array = []
	var h := 720.0 / float(strip_count)
	for i in strip_count:
		var s := ColorRect.new()
		s.color = Color(0.02, 0.02, 0.03, 1)
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if start_offscreen:
			s.position = Vector2(-1280.0 if i % 2 == 0 else 1280.0, float(i) * h)
		else:
			s.position = Vector2(0, float(i) * h)
		s.size = Vector2(1280, h + 1.0)
		parent.add_child(s)
		strips.append(s)
	return strips

extends RefCounted
## Shared list cursor for field UIs. Uses move_* / interact like the field menu.
class_name UiNav

const _Ui = preload("res://scripts/ui/ui_style.gd")

var cursor: int = 0
var items: Array = [] # {control: Control, act: Callable, data: Variant}
var wrap: bool = true
var on_change: Callable = Callable()


func clear() -> void:
	items.clear()
	cursor = 0
	on_change = Callable()


func size() -> int:
	return items.size()


func add(control: Control, act: Callable, data: Variant = null) -> int:
	var idx: int = items.size()
	items.append({"control": control, "act": act, "data": data})
	if control is BaseButton:
		var b: BaseButton = control
		b.mouse_entered.connect(func(): set_cursor(idx))
	return idx


func data_at(i: int = -1) -> Variant:
	var idx := cursor if i < 0 else i
	if idx < 0 or idx >= items.size():
		return null
	return items[idx].get("data", null)


func set_cursor(i: int) -> void:
	if items.is_empty():
		cursor = 0
		return
	if wrap:
		cursor = posmod(i, items.size())
	else:
		cursor = clampi(i, 0, items.size() - 1)
	paint()
	_ensure_visible()
	if on_change.is_valid():
		on_change.call(cursor)


func _ensure_visible() -> void:
	if items.is_empty():
		return
	var c: Control = items[cursor].control
	if c == null or not is_instance_valid(c):
		return
	var p: Node = c.get_parent()
	while p != null:
		if p is ScrollContainer:
			var scroll: ScrollContainer = p
			scroll.call_deferred("ensure_control_visible", c)
			return
		p = p.get_parent()


func paint() -> void:
	for i in items.size():
		var c: Control = items[i].control
		if c == null or not is_instance_valid(c):
			continue
		if c is Button:
			var on := i == cursor
			## Optional texture plates (title buttons) via meta style_off / style_on.
			if c.has_meta("style_off") and c.has_meta("style_on"):
				var off: StyleBox = c.get_meta("style_off")
				var lit: StyleBox = c.get_meta("style_on")
				c.add_theme_stylebox_override("normal", lit if on else off)
				c.add_theme_stylebox_override("hover", lit)
				c.add_theme_stylebox_override("pressed", lit)
			else:
				c.add_theme_stylebox_override("normal", _Ui.button_style(on))
				c.add_theme_stylebox_override("hover", _Ui.button_style(true))
				c.add_theme_stylebox_override("pressed", _Ui.button_style(true))
		elif c is Panel:
			c.add_theme_stylebox_override("panel", _Ui.button_style(i == cursor))


func activate() -> void:
	if items.is_empty():
		return
	set_cursor(cursor)
	var act: Callable = items[cursor].act
	if act.is_valid():
		act.call()


static func pressed_up(event: InputEvent) -> bool:
	return event.is_action_pressed("move_up") or event.is_action_pressed("ui_up")


static func pressed_down(event: InputEvent) -> bool:
	return event.is_action_pressed("move_down") or event.is_action_pressed("ui_down")


static func pressed_left(event: InputEvent) -> bool:
	return event.is_action_pressed("move_left") or event.is_action_pressed("ui_left")


static func pressed_right(event: InputEvent) -> bool:
	return event.is_action_pressed("move_right") or event.is_action_pressed("ui_right")


static func pressed_accept(event: InputEvent) -> bool:
	return event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")


static func pressed_back(event: InputEvent) -> bool:
	return event.is_action_pressed("open_menu") or event.is_action_pressed("ui_cancel")


func handle_vertical(event: InputEvent) -> bool:
	if items.is_empty():
		return false
	if pressed_up(event):
		set_cursor(cursor - 1)
		return true
	if pressed_down(event):
		set_cursor(cursor + 1)
		return true
	if pressed_accept(event):
		activate()
		return true
	return false


func handle_horizontal(event: InputEvent) -> bool:
	if items.is_empty():
		return false
	if pressed_left(event):
		set_cursor(cursor - 1)
		return true
	if pressed_right(event):
		set_cursor(cursor + 1)
		return true
	if pressed_accept(event):
		activate()
		return true
	return false


func handle_grid(event: InputEvent, cols: int) -> bool:
	if items.is_empty() or cols <= 0:
		return false
	var n := items.size()
	var rows := int(ceil(float(n) / float(cols)))
	var row := int(cursor / cols)
	var col := cursor % cols
	if pressed_left(event):
		col = posmod(col - 1, cols)
		var idx := mini(row * cols + col, n - 1)
		set_cursor(idx)
		return true
	if pressed_right(event):
		col = posmod(col + 1, cols)
		var idx2 := row * cols + col
		if idx2 >= n:
			idx2 = mini(row * cols + cols - 1, n - 1)
		set_cursor(idx2)
		return true
	if pressed_up(event):
		row = posmod(row - 1, rows)
		var idx3 := row * cols + col
		if idx3 >= n:
			idx3 = n - 1
		set_cursor(idx3)
		return true
	if pressed_down(event):
		row = posmod(row + 1, rows)
		var idx4 := row * cols + col
		if idx4 >= n:
			idx4 = n - 1
		set_cursor(idx4)
		return true
	if pressed_accept(event):
		activate()
		return true
	return false

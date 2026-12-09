extends CanvasLayer
## Field menu matching legacy: list + 关闭; save/load open a second screen
## with 自动存档 + 档案1/2/3 and a confirm dialog.

const _Ui = preload("res://scripts/ui/ui_style.gd")
const _Save = preload("res://scripts/ui/save_system.gd")
const _Nav = preload("res://scripts/ui/ui_nav.gd")

enum View { MAIN, ARCHIVE, CONFIRM }

var _view: int = View.MAIN
var _loading: bool = false
var _ask_index: int = -1
var _note: String = ""
var _main_cursor: int = 0
var _archive_cursor: int = 0
var _confirm_cursor: int = 0 # 0=yes 1=no

var _root: Control
var _main_panel: Panel
var _main_note: Label
var _main_buttons: Array = [] # Button
var _main_actions: Array = [] # Callable
var _archive: Control
var _archive_title: Label
var _archive_hint: Label
var _archive_back: Button
var _cards: Array = [] # {panel, title, line0, line1, foot, index}
var _confirm: Control
var _confirm_ask: Label
var _confirm_sub: Label
var _confirm_yes: Button
var _confirm_no: Button


signal title_load_finished
signal title_load_cancelled

var _from_title: bool = false


func _ready() -> void:
	layer = 30
	add_to_group("field_menu")
	_build()
	visible = false
	_root.visible = false
	Game.menu_screen_closed.connect(_on_menu_screen_closed)


func _build() -> void:
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.focus_mode = Control.FOCUS_NONE
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_main()
	_build_archive()
	_build_confirm()


func _build_main() -> void:
	_main_panel = Panel.new()
	_main_panel.position = Vector2(800, 36)
	_main_panel.size = Vector2(444, 648)
	_main_panel.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.16, 0.11, 0.07, 0.96), Color("e6c36a")))
	_root.add_child(_main_panel)

	var title := Label.new()
	title.position = Vector2(36, 28)
	title.size = Vector2(372, 40)
	title.text = "菜单"
	_Ui.apply_label(title, 30)
	_main_panel.add_child(title)

	var box := VBoxContainer.new()
	box.position = Vector2(36, 84)
	box.size = Vector2(372, 460)
	box.add_theme_constant_override("separation", 10)
	_main_panel.add_child(box)

	_main_buttons.clear()
	_main_actions.clear()
	var entries := [
		["背包", func(): _launch_screen("bag")],
		["小队", func(): _launch_screen("party")],
		["装备", func(): _launch_screen("gear")],
		["锻造", func(): _set_note("锻造稍后接入。")],
		["技能", func(): _launch_screen("skills")],
		["保存存档", func(): _open_archive(false)],
		["读取存档", func(): _open_archive(true)],
	]
	for i in entries.size():
		var e: Array = entries[i]
		var btn := Button.new()
		btn.text = e[0]
		btn.custom_minimum_size = Vector2(372, 52)
		btn.focus_mode = Control.FOCUS_NONE
		_Ui.apply_button(btn)
		var idx: int = i
		btn.pressed.connect(func(): _activate_main(idx))
		btn.mouse_entered.connect(func(): _set_main_cursor(idx))
		box.add_child(btn)
		_main_buttons.append(btn)
		_main_actions.append(e[1])

	_main_note = Label.new()
	_main_note.position = Vector2(36, 520)
	_main_note.size = Vector2(372, 40)
	_Ui.apply_label(_main_note, 20, Color("e6c36a"))
	_main_panel.add_child(_main_note)

	var close_btn := Button.new()
	close_btn.text = "关闭"
	close_btn.position = Vector2(36, 576)
	close_btn.size = Vector2(372, 52)
	close_btn.focus_mode = Control.FOCUS_NONE
	_Ui.apply_button(close_btn)
	var close_i: int = _main_buttons.size()
	close_btn.pressed.connect(func(): _activate_main(close_i))
	close_btn.mouse_entered.connect(func(): _set_main_cursor(close_i))
	_main_panel.add_child(close_btn)
	_main_buttons.append(close_btn)
	_main_actions.append(close_menu)
	_paint_main_cursor()


func _build_archive() -> void:
	_archive = Control.new()
	_archive.set_anchors_preset(Control.PRESET_FULL_RECT)
	_archive.visible = false
	_root.add_child(_archive)

	var bg := Panel.new()
	bg.position = Vector2(32, 16)
	bg.size = Vector2(1216, 688)
	bg.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.16, 0.11, 0.07, 0.92), Color("e6c36a")))
	_archive.add_child(bg)

	_archive_title = Label.new()
	_archive_title.position = Vector2(64, 36)
	_archive_title.size = Vector2(400, 40)
	_Ui.apply_label(_archive_title, 30)
	_archive.add_child(_archive_title)

	_cards.clear()
	_cards.append(_make_card(64, 88, 1080, 156, 0))
	for i in 3:
		_cards.append(_make_card(64, 260 + i * 116, 1080, 108, i + 1))

	_archive_hint = Label.new()
	_archive_hint.position = Vector2(64, 640)
	_archive_hint.size = Vector2(700, 30)
	_Ui.apply_label(_archive_hint, 18, Color("c4a882"))
	_archive.add_child(_archive_hint)

	_archive_back = Button.new()
	_archive_back.text = "返回"
	_archive_back.position = Vector2(976, 628)
	_archive_back.size = Vector2(168, 52)
	_Ui.apply_button(_archive_back)
	_archive_back.pressed.connect(_back_to_main)
	_archive_back.mouse_entered.connect(func(): _set_archive_cursor(4))
	_archive.add_child(_archive_back)


func _make_card(x: float, y: float, w: float, h: float, index: int) -> Dictionary:
	var panel := Panel.new()
	panel.position = Vector2(x, y)
	panel.size = Vector2(w, h)
	panel.clip_contents = true
	panel.add_theme_stylebox_override("panel", _Ui.button_style(false))
	_archive.add_child(panel)

	# Leave right side for portraits (slightly larger than before).
	var face_reserve := 320.0 if h >= 140.0 else 270.0
	var text_w := w - 44.0 - face_reserve

	var title := Label.new()
	title.position = Vector2(22, 8)
	title.size = Vector2(text_w, 28)
	title.clip_text = true
	_Ui.apply_label(title, 24)
	panel.add_child(title)

	var foot := Label.new()
	foot.position = Vector2(22 + text_w - 160.0, 10)
	foot.size = Vector2(160, 26)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	foot.clip_text = true
	_Ui.apply_label(foot, 18, Color("c4a882"))
	panel.add_child(foot)

	# Description block sits higher so it is not glued to the card bottom.
	var line0 := Label.new()
	line0.position = Vector2(22, 36)
	line0.size = Vector2(text_w, 26)
	line0.clip_text = true
	_Ui.apply_label(line0, 20, Color("e6c36a"))
	panel.add_child(line0)

	var line1 := Label.new()
	line1.position = Vector2(22, 58)
	line1.size = Vector2(text_w, 26)
	line1.clip_text = true
	_Ui.apply_label(line1, 20, Color("e6c36a"))
	panel.add_child(line1)

	var faces := Control.new()
	faces.position = Vector2(w - face_reserve - 8.0, 0)
	faces.size = Vector2(face_reserve, h)
	faces.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(faces)

	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.position = Vector2.ZERO
	btn.size = Vector2(w, h)
	var card_i: int = index
	btn.pressed.connect(func(): _activate_archive(card_i))
	btn.mouse_entered.connect(func(): _set_archive_cursor(card_i))
	panel.add_child(btn)

	return {
		"panel": panel,
		"title": title,
		"foot": foot,
		"line0": line0,
		"line1": line1,
		"faces": faces,
		"face_reserve": face_reserve,
		"card_h": h,
		"card_w": w,
		"index": index,
	}


func _build_confirm() -> void:
	_confirm = Control.new()
	_confirm.visible = false
	_confirm.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_confirm)
	## Anchors after enter-tree so the dimmer fills the real viewport.
	_confirm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.015, 0.62)
	dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			_cancel_ask()
	)
	_confirm.add_child(dim)

	## Match legacy: panel(300,200,680,300); 确认(360,390); 取消(620,390).
	var panel := Panel.new()
	panel.position = Vector2(300, 200)
	panel.size = Vector2(680, 300)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.16, 0.11, 0.07, 0.96), Color("e6c36a")))
	_confirm.add_child(panel)

	_confirm_ask = Label.new()
	_confirm_ask.position = Vector2(40, 40)
	_confirm_ask.size = Vector2(600, 40)
	_Ui.apply_label(_confirm_ask, 28)
	panel.add_child(_confirm_ask)

	_confirm_sub = Label.new()
	_confirm_sub.position = Vector2(40, 92)
	_confirm_sub.size = Vector2(600, 40)
	_Ui.apply_label(_confirm_sub, 20, Color("c4a882"))
	panel.add_child(_confirm_sub)

	_confirm_yes = Button.new()
	_confirm_yes.text = "确认"
	_confirm_yes.focus_mode = Control.FOCUS_NONE
	_confirm_yes.position = Vector2(60, 190)
	_confirm_yes.size = Vector2(180, 52)
	_confirm_yes.custom_minimum_size = Vector2(180, 52)
	_Ui.apply_button(_confirm_yes)
	_confirm_yes.pressed.connect(_confirm_ask_yes)
	_confirm_yes.mouse_entered.connect(func(): _set_confirm_cursor(0))
	panel.add_child(_confirm_yes)

	_confirm_no = Button.new()
	_confirm_no.text = "取消"
	_confirm_no.focus_mode = Control.FOCUS_NONE
	_confirm_no.position = Vector2(320, 190)
	_confirm_no.size = Vector2(180, 52)
	_confirm_no.custom_minimum_size = Vector2(180, 52)
	_Ui.apply_button(_confirm_no)
	_confirm_no.pressed.connect(_cancel_ask)
	_confirm_no.mouse_entered.connect(func(): _set_confirm_cursor(1))
	panel.add_child(_confirm_no)


func _unhandled_input(event: InputEvent) -> void:
	if Game.in_battle or Game.transitioning or Game.dialog_open:
		return
	if Game.title_open and not _from_title:
		return
	if visible:
		if _handle_menu_nav(event):
			get_viewport().set_input_as_handled()
			return
	if not event.is_action_pressed("open_menu"):
		return
	if Game.title_open and _from_title:
		## X on title-load archive returns to cover.
		if _view == View.CONFIRM:
			_cancel_ask()
		else:
			_cancel_title_load()
		get_viewport().set_input_as_handled()
		return
	if visible and _view != View.MAIN:
		if _view == View.CONFIRM:
			_cancel_ask()
		else:
			_back_to_main()
		get_viewport().set_input_as_handled()
		return
	if visible:
		close_menu()
	else:
		open_menu()
	get_viewport().set_input_as_handled()


func _handle_menu_nav(event: InputEvent) -> bool:
	if _view == View.MAIN and _main_panel.visible:
		if _Nav.pressed_up(event):
			_set_main_cursor(_main_cursor - 1)
			return true
		if _Nav.pressed_down(event):
			_set_main_cursor(_main_cursor + 1)
			return true
		if _Nav.pressed_accept(event):
			_activate_main(_main_cursor)
			return true
		return false
	if _view == View.ARCHIVE and _archive.visible and not _confirm.visible:
		if _Nav.pressed_up(event):
			_set_archive_cursor(_archive_cursor - 1)
			return true
		if _Nav.pressed_down(event):
			_set_archive_cursor(_archive_cursor + 1)
			return true
		if _Nav.pressed_accept(event):
			_activate_archive(_archive_cursor)
			return true
		return false
	if _view == View.CONFIRM and _confirm.visible:
		if _Nav.pressed_left(event) or _Nav.pressed_up(event):
			_set_confirm_cursor(0)
			return true
		if _Nav.pressed_right(event) or _Nav.pressed_down(event):
			_set_confirm_cursor(1)
			return true
		if _Nav.pressed_accept(event):
			if _confirm_cursor == 0:
				_confirm_ask_yes()
			else:
				_cancel_ask()
			return true
	return false


func _set_main_cursor(i: int) -> void:
	if _main_buttons.is_empty():
		return
	_main_cursor = posmod(i, _main_buttons.size())
	_paint_main_cursor()


func _paint_main_cursor() -> void:
	for i in _main_buttons.size():
		var btn: Button = _main_buttons[i]
		btn.add_theme_stylebox_override("normal", _Ui.button_style(i == _main_cursor))
		btn.add_theme_stylebox_override("hover", _Ui.button_style(true))
		btn.add_theme_stylebox_override("pressed", _Ui.button_style(true))


func _activate_main(i: int) -> void:
	_set_main_cursor(i)
	if i < 0 or i >= _main_actions.size():
		return
	var act: Callable = _main_actions[i]
	act.call()


func _set_archive_cursor(i: int) -> void:
	# 0..3 cards, 4 = back
	_archive_cursor = clampi(i, 0, 4)
	_paint_archive_cursor()


func _paint_archive_cursor() -> void:
	for i in _cards.size():
		var card: Dictionary = _cards[i]
		var on := i == _archive_cursor
		card.panel.add_theme_stylebox_override("panel", _Ui.button_style(on))
	if _archive_back:
		_archive_back.add_theme_stylebox_override("normal", _Ui.button_style(_archive_cursor == 4))


func _activate_archive(i: int) -> void:
	_set_archive_cursor(i)
	if i >= 4:
		_back_to_main()
		return
	_ask_archive(i)


func _set_confirm_cursor(i: int) -> void:
	_confirm_cursor = clampi(i, 0, 1)
	_confirm_yes.add_theme_stylebox_override("normal", _Ui.button_style(_confirm_cursor == 0))
	_confirm_no.add_theme_stylebox_override("normal", _Ui.button_style(_confirm_cursor == 1))


func open_menu() -> void:
	Game.menu_open = true
	_view = View.MAIN
	_note = ""
	_main_note.text = ""
	_main_cursor = 0
	visible = true
	_root.visible = true
	_main_panel.visible = true
	_archive.visible = false
	_confirm.visible = false
	_paint_main_cursor()
	_main_panel.position = Vector2(1280, 36)
	var tween := create_tween()
	tween.tween_property(_main_panel, "position", Vector2(800, 36), 0.18)


func close_menu() -> void:
	if not visible:
		return
	Game.menu_open = false
	_view = View.MAIN
	_confirm.visible = false
	_archive.visible = false
	var tween := create_tween()
	tween.tween_property(_main_panel, "position", Vector2(1280, 36), 0.15)
	await tween.finished
	if not Game.menu_open:
		visible = false
		_root.visible = false


func _set_note(text: String) -> void:
	_note = text
	_main_note.text = text


func _launch_screen(kind: String) -> void:
	_main_panel.visible = false
	_archive.visible = false
	_confirm.visible = false
	_root.visible = false
	visible = false
	Game.open_menu_screen(kind)


func _on_menu_screen_closed() -> void:
	## Shop/church opened from the field clears menu_open before closing.
	if Game.menu_open:
		open_menu()


func open_load_from_title() -> void:
	_from_title = true
	Game.menu_open = true
	visible = true
	_root.visible = true
	_main_panel.visible = false
	_open_archive(true)


func _cancel_title_load() -> void:
	_from_title = false
	_view = View.MAIN
	_ask_index = -1
	_confirm.visible = false
	_archive.visible = false
	_main_panel.visible = false
	Game.menu_open = false
	visible = false
	_root.visible = false
	title_load_cancelled.emit()


func _open_archive(loading: bool) -> void:
	_loading = loading
	_view = View.ARCHIVE
	_ask_index = -1
	_archive_cursor = 0 if loading else 1
	_main_panel.visible = false
	_archive.visible = true
	_confirm.visible = false
	_archive_title.text = "读取存档" if loading else "保存存档"
	_refresh_cards()
	_paint_archive_cursor()
	_archive_hint.text = (
		"点一个档案，确认后才会读取。"
		if loading
		else "点下面的档案，确认后才会保存。自动存档只能查看。"
	)


func _back_to_main() -> void:
	if _from_title:
		_cancel_title_load()
		return
	_view = View.MAIN
	_ask_index = -1
	_confirm.visible = false
	_archive.visible = false
	_main_panel.visible = true
	_main_panel.position = Vector2(800, 36)
	_paint_main_cursor()


func _refresh_cards() -> void:
	var book: Dictionary = _Save.read_book()
	var auto_lines: PackedStringArray
	if book.auto != null:
		auto_lines = _Save.lines(book.auto)
	elif _loading:
		auto_lines = PackedStringArray(["空存档"])
	else:
		auto_lines = PackedStringArray(["还没有记录。", "战斗结束后会自动写在这里。"])
	_fill_card(_cards[0], "自动存档", auto_lines, "" if _loading else "只能查看", _Save.faces(book.auto))

	for i in 3:
		var snap = book.manual[i]
		_fill_card(_cards[i + 1], "档案 %d" % (i + 1), _Save.lines(snap), "", _Save.faces(snap))


func _fill_card(card: Dictionary, title: String, lines: PackedStringArray, foot: String, face_ids: PackedStringArray) -> void:
	card.title.text = title
	card.foot.text = foot
	card.line0.text = lines[0] if lines.size() > 0 else ""
	card.line1.text = lines[1] if lines.size() > 1 else ""
	_paint_faces(card, face_ids)
	# Keep "只能查看" just left of portraits when faces exist.
	var face_w := _face_row_width(face_ids, float(card.card_h))
	if foot != "" and face_w > 0.0:
		card.foot.position.x = float(card.card_w) - 18.0 - face_w - 16.0 - card.foot.size.x
	elif foot != "":
		card.foot.position.x = float(card.card_w) - 22.0 - card.foot.size.x
	else:
		card.foot.position.x = float(card.card_w) - 22.0 - card.foot.size.x


func _face_row_width(ids: PackedStringArray, card_h: float) -> float:
	var n := mini(4, ids.size())
	if n <= 0:
		return 0.0
	var size := 92.0 if card_h >= 140.0 else 78.0
	var gap := 8.0
	return float(n) * size + float(n - 1) * gap


func _bust_atlas(path: String) -> AtlasTexture:
	## Match legacy portrait crop: top-centered square from bust art.
	var src: Texture2D = load(path)
	var atlas := AtlasTexture.new()
	atlas.atlas = src
	if src == null:
		return atlas
	var side := int(round(float(src.get_width()) * 0.78))
	if side > src.get_height():
		side = src.get_height()
	var sx := maxi(0, int(round((src.get_width() - side) / 2.0)))
	atlas.region = Rect2(sx, 0, side, side)
	return atlas


func _paint_faces(card: Dictionary, ids: PackedStringArray) -> void:
	var host: Control = card.faces
	for child in host.get_children():
		child.queue_free()
	var n := mini(4, ids.size())
	if n <= 0:
		return
	var size := 92.0 if float(card.card_h) >= 140.0 else 78.0
	var gap := 8.0
	var total := float(n) * size + float(n - 1) * gap
	var left := host.size.x - 10.0 - total
	var top := (float(card.card_h) - size) * 0.5
	for i in n:
		var id := ids[i]
		var frame := ColorRect.new()
		frame.color = Color("e6c36a")
		frame.position = Vector2(left + float(i) * (size + gap), top)
		frame.size = Vector2(size, size)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.add_child(frame)

		var inner := ColorRect.new()
		inner.color = Color("2a1c10")
		inner.position = Vector2(2, 2)
		inner.size = Vector2(size - 4, size - 4)
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(inner)

		var tex := TextureRect.new()
		tex.texture = _bust_atlas(_Save.bust_path(id))
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_SCALE
		tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tex.position = Vector2(3, 3)
		tex.size = Vector2(size - 6, size - 6)
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(tex)


func _ask_archive(card_index: int) -> void:
	## Cards: 0=auto, 1..3=manual. Save mode ignores auto (view only).
	if not _loading and card_index == 0:
		_archive_hint.text = "自动存档只能查看。"
		return
	var book: Dictionary = _Save.read_book()
	if _loading:
		var snap = _Save.snap_at(book, card_index, true)
		if snap == null:
			_archive_hint.text = "还没有自动存档。" if card_index == 0 else "这个档案是空的。"
			return
		_ask_index = card_index
		_view = View.CONFIRM
		_confirm.visible = true
		_set_confirm_cursor(0)
		if card_index == 0:
			_confirm_ask.text = "要读取自动存档吗？"
		else:
			_confirm_ask.text = "要读取档案 %d 吗？" % card_index
		_confirm_sub.text = "确认后会换成这份进度。"
		return

	var manual_i := card_index - 1
	var snap = book.manual[manual_i]
	_ask_index = manual_i
	_view = View.CONFIRM
	_confirm.visible = true
	_set_confirm_cursor(0)
	_confirm_ask.text = (
		"要覆盖档案 %d 吗？" % card_index
		if snap != null
		else "要保存到档案 %d 吗？" % card_index
	)
	_confirm_sub.text = "确认后才会写入现在的进度。"


func _cancel_ask() -> void:
	_ask_index = -1
	_view = View.ARCHIVE
	_confirm.visible = false
	_paint_archive_cursor()


func _confirm_ask_yes() -> void:
	var field := get_tree().get_first_node_in_group("field_world")
	if _loading:
		var book: Dictionary = _Save.read_book()
		var snap = _Save.snap_at(book, _ask_index, true)
		if snap == null:
			_cancel_ask()
			_archive_hint.text = "还没有自动存档。" if _ask_index == 0 else "这个档案是空的。"
			return
		_confirm.visible = false
		Game.menu_open = false
		visible = false
		_root.visible = false
		_Save.apply_snap(snap)
		if _from_title:
			_from_title = false
			title_load_finished.emit()
		return

	# Save manual 0..2
	if not _Save.write_manual(_ask_index, field):
		_archive_hint.text = "存档失败。"
	else:
		_archive_hint.text = "已保存到档案 %d。" % (_ask_index + 1)
		_refresh_cards()
	_cancel_ask()

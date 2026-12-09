extends CanvasLayer
## Title / cover: new game, load, settings, about. Layout matches legacy canvas.

const _Ui = preload("res://scripts/ui/ui_style.gd")
const _Nav = preload("res://scripts/ui/ui_nav.gd")

const VIEW_W := 1280.0
const VIEW_H := 720.0
## Legacy drawTitleScene: logo (40,36) width 520; buttons (948,396) 292×68 gap 14.
const LOGO_X := 40.0
const LOGO_Y := 36.0
const LOGO_W := 520.0
const BTN_X := 948.0
const BTN_Y := 396.0
const BTN_W := 292.0
const BTN_H := 68.0
const BTN_GAP := 14.0

var _root: Control
var _cover: TextureRect
var _logo: TextureRect
var _btn_box: Control
var _pop: Panel
var _pop_title: Label
var _pop_body: Label
var _nav = _Nav.new()
var _cloud_layer: Control
var _leaf_layer: Control
var _from_title_load: bool = false
var _style_btn_off: StyleBoxTexture
var _style_btn_on: StyleBoxTexture


func _ready() -> void:
	layer = 50
	_build()
	Game.title_opened.connect(_on_title_opened)
	Game.title_closed.connect(_on_title_closed)
	var field_menu := get_tree().get_first_node_in_group("field_menu")
	if field_menu == null:
		call_deferred("_bind_field_menu")
	else:
		_bind_field_menu()
	if Game.title_open:
		_show_title()
	else:
		_hide_title()


func _bind_field_menu() -> void:
	var field_menu := get_tree().get_first_node_in_group("field_menu")
	if field_menu and field_menu.has_signal("title_load_finished"):
		if not field_menu.title_load_finished.is_connected(_on_title_load_finished):
			field_menu.title_load_finished.connect(_on_title_load_finished)
	if field_menu and field_menu.has_signal("title_load_cancelled"):
		if not field_menu.title_load_cancelled.is_connected(_on_title_load_cancelled):
			field_menu.title_load_cancelled.connect(_on_title_load_cancelled)


func _build() -> void:
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.focus_mode = Control.FOCUS_NONE
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_cover = TextureRect.new()
	_cover.texture = load("res://assets/ui/cover.png")
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cover.stretch_mode = TextureRect.STRETCH_SCALE
	_cover.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_cover)

	_cloud_layer = Control.new()
	_cloud_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cloud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_cloud_layer)
	_spawn_clouds()

	_leaf_layer = Control.new()
	_leaf_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_leaf_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_leaf_layer)
	_spawn_leaves()

	_logo = TextureRect.new()
	_logo.texture = load("res://assets/ui/title-logo.png")
	_logo.position = Vector2(LOGO_X, LOGO_Y)
	var logo_tex: Texture2D = _logo.texture
	var logo_h := LOGO_W
	if logo_tex != null and logo_tex.get_width() > 0:
		logo_h = LOGO_W * float(logo_tex.get_height()) / float(logo_tex.get_width())
	_logo.size = Vector2(LOGO_W, logo_h)
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_logo)

	_style_btn_off = _make_btn_style("res://assets/ui/title-btn.png")
	_style_btn_on = _make_btn_style("res://assets/ui/title-btn-on.png")

	_btn_box = Control.new()
	_btn_box.position = Vector2(BTN_X, BTN_Y)
	_btn_box.size = Vector2(BTN_W, BTN_H * 4.0 + BTN_GAP * 3.0)
	_btn_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_btn_box)

	var entries := [
		{"label": "新的冒险", "act": _start_new},
		{"label": "读取存档", "act": _open_load},
		{"label": "游戏设置", "act": _open_settings},
		{"label": "关于我们", "act": _open_about},
	]
	_nav.clear()
	for i in entries.size():
		var e: Dictionary = entries[i]
		var b := _make_title_btn(str(e.label))
		b.position = Vector2(0, float(i) * (BTN_H + BTN_GAP))
		var act: Callable = e.act
		b.pressed.connect(act)
		_btn_box.add_child(b)
		_nav.add(b, act)

	## Legacy title pop: panel(340,190,600,300); return button (530,390) → relative (190,200).
	_pop = Panel.new()
	_pop.visible = false
	_pop.position = Vector2(340, 190)
	_pop.size = Vector2(600, 300)
	_pop.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.16, 0.11, 0.07, 0.96), Color("e6c36a")))
	_root.add_child(_pop)
	_pop_title = Label.new()
	_pop_title.position = Vector2(40, 30)
	_pop_title.size = Vector2(520, 40)
	_pop_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_Ui.apply_label(_pop_title, 30, Color("f6e7c1"))
	_pop.add_child(_pop_title)
	_pop_body = Label.new()
	_pop_body.position = Vector2(40, 100)
	_pop_body.size = Vector2(520, 80)
	_pop_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pop_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_Ui.apply_label(_pop_body, 24, Color("e6c36a"))
	_pop.add_child(_pop_body)
	var close_btn := Button.new()
	close_btn.text = "返回"
	close_btn.position = Vector2(190, 200)
	close_btn.size = Vector2(220, 52)
	close_btn.focus_mode = Control.FOCUS_NONE
	_Ui.apply_button(close_btn)
	close_btn.pressed.connect(_close_pop)
	_pop.add_child(close_btn)

	_nav.set_cursor(0)


func _make_btn_style(path: String) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = load(path)
	s.texture_margin_left = 24
	s.texture_margin_right = 24
	s.texture_margin_top = 12
	s.texture_margin_bottom = 12
	return s


func _make_title_btn(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(BTN_W, BTN_H)
	b.size = Vector2(BTN_W, BTN_H)
	b.focus_mode = Control.FOCUS_NONE
	b.set_meta("style_off", _style_btn_off)
	b.set_meta("style_on", _style_btn_on)
	b.add_theme_stylebox_override("normal", _style_btn_off)
	b.add_theme_stylebox_override("hover", _style_btn_on)
	b.add_theme_stylebox_override("pressed", _style_btn_on)
	b.add_theme_color_override("font_color", Color("f6e7c1"))
	b.add_theme_color_override("font_hover_color", Color("fff4d2"))
	b.add_theme_color_override("font_pressed_color", Color("fff4d2"))
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_constant_override("outline_size", 5)
	b.add_theme_color_override("font_outline_color", Color("2a140c"))
	return b


func _spawn_clouds() -> void:
	var paths := [
		"res://assets/ui/title-cloud1.png",
		"res://assets/ui/title-cloud2.png",
		"res://assets/ui/title-cloud3.png",
		"res://assets/ui/title-cloud4.png",
	]
	## Legacy sizes roughly 210 / 150 / 110 / 180 at y 18/8/42/14.
	var sizes := [Vector2(210, 100), Vector2(150, 70), Vector2(110, 55), Vector2(180, 85)]
	var starts := [Vector2(40, 18), Vector2(380, 8), Vector2(720, 42), Vector2(980, 14)]
	var speeds := [7.0, 11.0, 5.0, 9.0]
	for i in paths.size():
		var spr := TextureRect.new()
		spr.texture = load(paths[i])
		spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spr.size = sizes[i]
		spr.position = starts[i]
		spr.set_meta("speed", speeds[i])
		_cloud_layer.add_child(spr)


func _spawn_leaves() -> void:
	var paths := [
		"res://assets/ui/title-leaf1.png",
		"res://assets/ui/title-leaf2.png",
		"res://assets/ui/title-leaf3.png",
	]
	for i in 9:
		var spr := TextureRect.new()
		spr.texture = load(paths[i % paths.size()])
		spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spr.size = Vector2(28, 28)
		spr.position = Vector2(fmod(float(i) * 137.0, VIEW_W), fmod(float(i) * 89.0, 400.0) + 80.0)
		spr.set_meta("vx", 18.0 + float(i % 3) * 6.0)
		spr.set_meta("vy", 28.0 + float(i % 4) * 5.0)
		spr.modulate.a = 0.85
		_leaf_layer.add_child(spr)


func _process(delta: float) -> void:
	if not visible:
		return
	for c in _cloud_layer.get_children():
		var speed: float = float(c.get_meta("speed", 16.0))
		c.position.x += speed * delta
		if c.position.x > VIEW_W + 40.0:
			c.position.x = -240.0
	for leaf in _leaf_layer.get_children():
		leaf.position.x += float(leaf.get_meta("vx", 20.0)) * delta
		leaf.position.y += float(leaf.get_meta("vy", 30.0)) * delta
		leaf.rotation += delta * 0.8
		if leaf.position.y > 520.0 or leaf.position.x > VIEW_W + 40.0:
			leaf.position = Vector2(randf() * -80.0, randf() * 200.0 + 40.0)


func _input(event: InputEvent) -> void:
	if not visible or not Game.title_open:
		return
	if _pop.visible:
		if _Nav.pressed_back(event) or _Nav.pressed_accept(event):
			_close_pop()
			get_viewport().set_input_as_handled()
		return
	if _nav.handle_vertical(event):
		get_viewport().set_input_as_handled()


func _show_title() -> void:
	visible = true
	_root.visible = true
	_pop.visible = false
	_btn_box.visible = true
	Game.title_open = true
	_nav.set_cursor(0)
	get_viewport().gui_release_focus()


func _hide_title() -> void:
	visible = false
	_root.visible = false
	_pop.visible = false


func _on_title_opened() -> void:
	_show_title()


func _on_title_closed() -> void:
	_hide_title()


func _start_new() -> void:
	Game.reset_new_game()
	Game.leave_title()
	_hide_title()
	Game.goto_map("town", Vector2i(35, 18), "down")


func _open_load() -> void:
	var field_menu := get_tree().get_first_node_in_group("field_menu")
	if field_menu == null or not field_menu.has_method("open_load_from_title"):
		return
	_from_title_load = true
	_hide_title()
	## Keep title_open true so field stays locked until load succeeds or cancel.
	field_menu.open_load_from_title()


func _on_title_load_finished() -> void:
	_from_title_load = false
	Game.leave_title()
	_hide_title()


func _on_title_load_cancelled() -> void:
	_from_title_load = false
	_show_title()


func _open_settings() -> void:
	_pop_title.text = "游戏设置"
	_pop_body.text = "设定以后再做。"
	_pop_body.add_theme_color_override("font_color", Color("c4a882"))
	_pop.visible = true
	_btn_box.visible = false


func _open_about() -> void:
	_pop_title.text = "关于我们"
	_pop_body.text = "广告招商中"
	_pop_body.add_theme_color_override("font_color", Color("e6c36a"))
	_pop.visible = true
	_btn_box.visible = false


func _close_pop() -> void:
	_pop.visible = false
	_btn_box.visible = true
	_nav.set_cursor(_nav.cursor)

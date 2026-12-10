class_name UiStyle
extends RefCounted
## Shared wood-panel look from the legacy canvas UI.


static func panel_style(fill: Color = Color("1a120ccc"), border: Color = Color("e6c36a")) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(4)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


static func button_style(on: bool = false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("5c4630") if on else Color("3e2c1c")
	s.border_color = Color("e6c36a") if on else Color("c4a882")
	s.set_border_width_all(2)
	s.set_corner_radius_all(4)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


static func apply_button(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", button_style(false))
	btn.add_theme_stylebox_override("hover", button_style(true))
	btn.add_theme_stylebox_override("pressed", button_style(true))
	btn.add_theme_stylebox_override("disabled", button_style(false))
	btn.add_theme_color_override("font_color", Color("f6e7c1"))
	btn.add_theme_color_override("font_hover_color", Color("fff4d4"))
	btn.add_theme_color_override("font_pressed_color", Color("fff4d4"))
	btn.add_theme_color_override("font_disabled_color", Color("8a7a68"))
	btn.add_theme_font_size_override("font_size", 22)


## Square top-right × used to dismiss menu panels / popups (same act as old 关闭/返回).
static func add_close_x(parent: Control, on_press: Callable, btn_size: float = 48.0, margin: float = 12.0) -> Button:
	var b := Button.new()
	b.name = "CloseX"
	b.text = "×"
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.position = Vector2(parent.size.x - margin - btn_size, margin)
	b.size = Vector2(btn_size, btn_size)
	b.custom_minimum_size = Vector2(btn_size, btn_size)
	var off := button_style(false)
	off.set_content_margin_all(0)
	var on := button_style(true)
	on.set_content_margin_all(0)
	b.add_theme_stylebox_override("normal", off)
	b.add_theme_stylebox_override("hover", on)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("disabled", off)
	b.add_theme_color_override("font_color", Color("f6e7c1"))
	b.add_theme_color_override("font_hover_color", Color("fff4d4"))
	b.add_theme_color_override("font_pressed_color", Color("fff4d4"))
	b.add_theme_font_size_override("font_size", 30)
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


static func apply_label(label: Label, size: int = 20, color: Color = Color("f6e7c1")) -> void:
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)


static func hp_fill() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("c43a3a")
	s.set_corner_radius_all(2)
	return s


static func mp_fill() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("3a7ec4")
	s.set_corner_radius_all(2)
	return s


static func hp_bg() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("2a1c14")
	s.border_color = Color("8a6a40")
	s.set_border_width_all(1)
	s.set_corner_radius_all(2)
	return s

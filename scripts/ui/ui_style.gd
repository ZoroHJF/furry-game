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

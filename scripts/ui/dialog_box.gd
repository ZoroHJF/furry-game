extends Control
## Bottom dialog panel. Plain chat: Z closes. Story: choices or Z to advance.


const _Ui = preload("res://scripts/ui/ui_style.gd")
const _Nav = preload("res://scripts/ui/ui_nav.gd")

@onready var panel: Panel = $Panel
@onready var label: Label = $Panel/Label

var _choice_box: VBoxContainer
var _nav := _Nav.new()
var _has_choices: bool = false


func _ready() -> void:
	visible = false
	panel.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.16, 0.11, 0.07, 0.94), Color("e6c36a")))
	_Ui.apply_label(label, 22)
	_choice_box = VBoxContainer.new()
	_choice_box.name = "Choices"
	_choice_box.position = Vector2(24, -8)
	_choice_box.size = Vector2(panel.size.x - 48, 1)
	_choice_box.add_theme_constant_override("separation", 6)
	panel.add_child(_choice_box)
	## Place choice list just above the panel body text area.
	_choice_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_choice_box.offset_left = 24
	_choice_box.offset_right = -24
	_choice_box.offset_top = -120
	_choice_box.offset_bottom = -8
	Game.dialog_requested.connect(_on_dialog)
	Game.dialog_choices_changed.connect(_on_choices)
	Game.dialog_closed.connect(_on_closed)


func _unhandled_input(event: InputEvent) -> void:
	## Only move the choice cursor here. Z / accept is handled by field → dialog_advance.
	if not visible or not Game.dialog_open or not _has_choices:
		return
	if _Nav.pressed_up(event):
		_nav.set_cursor(_nav.cursor - 1)
		Game.dialog_choice_cursor = _nav.cursor
		get_viewport().set_input_as_handled()
	elif _Nav.pressed_down(event):
		_nav.set_cursor(_nav.cursor + 1)
		Game.dialog_choice_cursor = _nav.cursor
		get_viewport().set_input_as_handled()


func _on_dialog(text: String) -> void:
	label.text = text
	visible = true


func _on_choices(choices: Array) -> void:
	_clear_choices()
	_has_choices = choices.size() > 0
	if not _has_choices:
		label.offset_top = 20
		return
	_nav.clear()
	_nav.on_change = func(i: int): Game.dialog_choice_cursor = i
	for i in choices.size():
		var row: Dictionary = choices[i]
		var btn := Button.new()
		btn.text = str(row.get("text", ""))
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(0, 36)
		_Ui.apply_button(btn)
		var idx := i
		btn.pressed.connect(func(): Game.select_dialog_choice(idx))
		_choice_box.add_child(btn)
		_nav.add(btn, func(): Game.select_dialog_choice(idx), idx)
	_nav.set_cursor(0)
	Game.dialog_choice_cursor = 0
	_relayout_choices()


func _relayout_choices() -> void:
	## Options sit in the upper part of the dialog panel.
	var n := _choice_box.get_child_count()
	if n <= 0:
		return
	var block_h := n * 42
	_choice_box.offset_top = 12
	_choice_box.offset_bottom = 12 + block_h
	label.offset_top = 20 + block_h
	label.offset_bottom = panel.size.y - 16


func _clear_choices() -> void:
	_nav.clear()
	for c in _choice_box.get_children():
		c.queue_free()
	_has_choices = false


func _on_closed() -> void:
	_clear_choices()
	label.offset_top = 20
	visible = false

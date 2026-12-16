extends Control
## Bottom dialog panel. Party lines put the face on the left; NPC lines put it on the right.
## Plain chat: Z closes. Story: choices or Z to advance.


const _Ui = preload("res://scripts/ui/ui_style.gd")
const _Nav = preload("res://scripts/ui/ui_nav.gd")
const _Art = preload("res://scripts/presentation/art_catalog.gd")
const _ActorVisual = preload("res://scripts/presentation/actor_visual.gd")
const _GameData = preload("res://scripts/data/game_data.gd")

## Square face. Half of it sits above the bar, matching the layout sketch.
const PORTRAIT_PX := 128.0
const NAME_H := 36.0
const PAD := 16.0
const HANG := 64.0

@onready var panel: Panel = $Panel
@onready var label: Label = $Panel/Label

var _choice_box: VBoxContainer
var _nav := _Nav.new()
var _has_choices: bool = false
var _portrait_frame: Panel
var _portrait: TextureRect
var _name_frame: Panel
var _name_label: Label
var _text_left := 24.0
var _text_right := 1096.0


func _ready() -> void:
	visible = false
	panel.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.16, 0.11, 0.07, 0.94), Color("e6c36a")))
	_Ui.apply_label(label, 22)
	_build_portrait()
	_choice_box = VBoxContainer.new()
	_choice_box.name = "Choices"
	_choice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_choice_box.add_theme_constant_override("separation", 6)
	panel.add_child(_choice_box)
	_choice_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_choice_box.offset_left = 24
	_choice_box.offset_right = -24
	_choice_box.offset_top = -120
	_choice_box.offset_bottom = -8
	Game.dialog_requested.connect(_on_dialog)
	Game.dialog_choices_changed.connect(_on_choices)
	Game.dialog_closed.connect(_on_closed)
	_apply_portrait()


func _build_portrait() -> void:
	var frame_style := _Ui.panel_style(Color(0.16, 0.11, 0.07, 0.94), Color("e6c36a"))
	_portrait_frame = Panel.new()
	_portrait_frame.name = "PortraitFrame"
	_portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_frame.add_theme_stylebox_override("panel", frame_style)
	_portrait_frame.z_index = 2
	add_child(_portrait_frame)
	_portrait = TextureRect.new()
	_portrait.name = "Portrait"
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_portrait.set_anchors_preset(Control.PRESET_FULL_RECT)
	_portrait.offset_left = 4
	_portrait.offset_top = 4
	_portrait.offset_right = -4
	_portrait.offset_bottom = -4
	_portrait_frame.add_child(_portrait)
	_name_frame = Panel.new()
	_name_frame.name = "NameFrame"
	_name_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_frame.add_theme_stylebox_override("panel", frame_style)
	panel.add_child(_name_frame)
	_name_label = Label.new()
	_name_label.name = "SpeakerName"
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_label.clip_text = true
	_name_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_Ui.apply_label(_name_label, 18)
	_name_frame.add_child(_name_label)


func _panel_size() -> Vector2:
	return Vector2(panel.offset_right - panel.offset_left, panel.offset_bottom - panel.offset_top)


func _apply_portrait() -> void:
	var speaker := Game.dialog_speaker
	var party := speaker == "party"
	var face_id := ""
	var shown_name := ""
	if party:
		var ids: Array = Game.deployed_ids()
		face_id = str(ids[0]) if not ids.is_empty() else "zoro"
		var row: Dictionary = _GameData.character_by_id(face_id)
		shown_name = str(row.get("name", face_id))
	else:
		face_id = speaker
	var pw := _panel_size().x
	var column_x := PAD if party else pw - PAD - PORTRAIT_PX
	_portrait_frame.position = Vector2(panel.offset_left + column_x, panel.offset_top - HANG)
	_portrait_frame.size = Vector2(PORTRAIT_PX, PORTRAIT_PX)
	_name_frame.position = Vector2(column_x, PORTRAIT_PX - HANG + 6.0)
	_name_frame.size = Vector2(PORTRAIT_PX, NAME_H)
	_name_label.text = shown_name
	var path := _Art.dialog_portrait_file(face_id, Game.dialog_expr)
	var tex: Texture2D = _Art.load_texture(path)
	if tex == null and face_id in Game.roster_ids():
		tex = _ActorVisual.bust_atlas_for(face_id)
	_portrait.texture = tex
	if party:
		_text_left = PAD + PORTRAIT_PX + PAD
		_text_right = pw - PAD
	else:
		_text_left = PAD
		_text_right = pw - PAD - PORTRAIT_PX - PAD
	_place_text(label.offset_top if _has_choices else PAD)


func _place_text(top: float) -> void:
	label.offset_left = _text_left
	label.offset_right = _text_right
	label.offset_top = top
	label.offset_bottom = _panel_size().y - PAD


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
	_apply_portrait()


func _on_choices(choices: Array) -> void:
	_clear_choices()
	_has_choices = choices.size() > 0
	if not _has_choices:
		_place_text(PAD)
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
	## Options sit in the text column, above the body line.
	var n := _choice_box.get_child_count()
	if n <= 0:
		return
	var block_h := n * 42
	var pw := _panel_size().x
	_choice_box.offset_left = _text_left
	_choice_box.offset_right = -max(PAD, pw - _text_right)
	_choice_box.offset_top = 12
	_choice_box.offset_bottom = 12 + block_h
	_place_text(20 + block_h)


func _clear_choices() -> void:
	_nav.clear()
	for c in _choice_box.get_children():
		c.queue_free()
	_has_choices = false


func _on_closed() -> void:
	_clear_choices()
	_place_text(PAD)
	visible = false

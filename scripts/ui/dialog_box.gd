extends Control
## Bottom dialog panel.
## Protagonist and NPC together: protagonist on the left, NPC on the right.
## Only protagonists, or only NPCs: the side flips when the speaker changes.
## One speaker for the whole conversation stays on the left.
## Plain chat: Z closes. Story: choices or Z to advance.


const _Ui = preload("res://scripts/ui/ui_style.gd")
const _Nav = preload("res://scripts/ui/ui_nav.gd")
const _Art = preload("res://scripts/presentation/art_catalog.gd")
const _ActorVisual = preload("res://scripts/presentation/actor_visual.gd")
const _GameData = preload("res://scripts/data/game_data.gd")

## Square face, 276. Bottom edge stays 60px above the panel bottom (the name
## sits in that gap). The outer edge sits 40px outside the panel.
## NPC grows toward the left; party is the left-right mirror.
const PORTRAIT_PX := 276.0
const PORTRAIT_OUT := 40.0
const NAME_GAP := 60.0
const PAD := 16.0

@onready var panel: Panel = $Panel
@onready var label: Label = $Panel/Label

var _choice_box: VBoxContainer
var _nav := _Nav.new()
var _has_choices: bool = false
var _portrait_frame: Control
var _portrait: TextureRect
var _name_label: Label
var _text_left := 24.0
var _text_right := 1096.0
var _panel_home_top := 520.0
var _panel_home_bottom := 700.0


func _ready() -> void:
	add_to_group("dialog_box")
	visible = false
	panel.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.16, 0.11, 0.07, 0.94), Color("e6c36a")))
	_Ui.apply_label(label, 20)
	_panel_home_top = panel.offset_top
	_panel_home_bottom = panel.offset_bottom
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
	## No border and no fill. The picture keeps the same 276 box and the 4px inset.
	_portrait_frame = Control.new()
	_portrait_frame.name = "PortraitFrame"
	_portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	_name_label = Label.new()
	_name_label.name = "SpeakerName"
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_label.clip_text = true
	_Ui.apply_label(_name_label, 18)
	panel.add_child(_name_label)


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
		shown_name = _GameData.npc_name(face_id)
	_name_label.text = shown_name
	_name_label.visible = shown_name != ""
	if not _has_choices:
		_restore_panel()
	_place_face_frame()
	var path := _Art.dialog_portrait_file(face_id, Game.dialog_expr)
	var tex: Texture2D = _Art.load_texture(path)
	var from_dialog := path != "" and tex != null
	var pixel := from_dialog
	if tex == null and face_id in Game.roster_ids():
		tex = _ActorVisual.bust_atlas_for(face_id)
		pixel = false
	if tex == null:
		tex = _Art.load_texture(_Art.npc_sprite_path(face_id))
		pixel = tex != null
	_portrait.texture = tex
	_portrait.flip_h = from_dialog and _Art.portrait_should_flip(face_id, Game.dialog_expr, Game.dialog_face_left)
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if pixel else CanvasItem.TEXTURE_FILTER_LINEAR
	if _has_choices:
		_relayout_choices()
	else:
		_place_text(PAD)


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
		_restore_panel()
		_place_face_frame()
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
		btn.custom_minimum_size = Vector2(0, 32)
		_Ui.apply_button(btn)
		btn.add_theme_font_size_override("font_size", 18)
		btn.add_theme_stylebox_override("normal", _choice_style(false))
		btn.add_theme_stylebox_override("hover", _choice_style(true))
		btn.add_theme_stylebox_override("pressed", _choice_style(true))
		btn.add_theme_stylebox_override("disabled", _choice_style(false))
		var idx := i
		btn.pressed.connect(func(): Game.select_dialog_choice(idx))
		_choice_box.add_child(btn)
		_nav.add(btn, func(): Game.select_dialog_choice(idx), idx)
	_nav.set_cursor(0)
	Game.dialog_choice_cursor = 0
	_relayout_choices()


func _choice_style(on: bool) -> StyleBoxFlat:
	var s := _Ui.button_style(on)
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	s.content_margin_left = 8
	s.content_margin_right = 8
	return s


func _restore_panel() -> void:
	panel.offset_top = _panel_home_top
	panel.offset_bottom = _panel_home_bottom


func _place_face_frame() -> void:
	var on_left := Game.dialog_face_left
	var pw := _panel_size().x
	var ph := _panel_size().y
	var local_x := -PORTRAIT_OUT if on_left else pw + PORTRAIT_OUT - PORTRAIT_PX
	var local_y := ph - NAME_GAP - PORTRAIT_PX
	_portrait_frame.position = Vector2(panel.offset_left + local_x, panel.offset_top + local_y)
	_portrait_frame.size = Vector2(PORTRAIT_PX, PORTRAIT_PX)
	_name_label.position = Vector2(local_x, ph - NAME_GAP)
	_name_label.size = Vector2(PORTRAIT_PX, NAME_GAP)
	if on_left:
		_text_left = local_x + PORTRAIT_PX + PAD
		_text_right = pw - PAD
	else:
		_text_left = PAD
		_text_right = local_x - PAD


func _relayout_choices() -> void:
	## Sentence on top, options underneath. Grow the bar upward if both do not fit.
	var n := _choice_box.get_child_count()
	if n <= 0:
		_restore_panel()
		_place_face_frame()
		_place_text(PAD)
		return
	_restore_panel()
	_place_face_frame()
	_place_text(PAD)
	var text_h := maxf(label.get_minimum_size().y, 28.0)
	var block := 0.0
	for c in _choice_box.get_children():
		block += c.get_combined_minimum_size().y
	if n > 1:
		block += 6.0 * float(n - 1)
	var gap := 10.0
	var need := PAD + text_h + gap + block + PAD
	var home_h := _panel_home_bottom - _panel_home_top
	if need > home_h:
		panel.offset_top = _panel_home_bottom - need
		_place_face_frame()
		_place_text(PAD)
		text_h = maxf(label.get_minimum_size().y, text_h)
		need = PAD + text_h + gap + block + PAD
		if need > home_h:
			panel.offset_top = _panel_home_bottom - need
			_place_face_frame()
	var top := PAD + text_h + gap
	var pw := _panel_size().x
	_choice_box.offset_left = _text_left
	_choice_box.offset_right = -maxf(PAD, pw - _text_right)
	_choice_box.offset_top = top
	_choice_box.offset_bottom = top + block
	_place_face_frame()
	_place_text(PAD)


func _clear_choices() -> void:
	_nav.clear()
	for c in _choice_box.get_children():
		c.queue_free()
	_has_choices = false


func _on_closed() -> void:
	_clear_choices()
	_place_text(PAD)
	visible = false

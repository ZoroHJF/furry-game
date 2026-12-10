extends CanvasLayer
## Top-left field HUD: gold strip + one row per deployed member.

const _Ui = preload("res://scripts/ui/ui_style.gd")
const _Save = preload("res://scripts/ui/save_system.gd")

const VIEW_W := 1280.0
const VIEW_H := 720.0
## Member card was VIEW_H/8; reduced by 1/3 → VIEW_H/12.
const CARD_W := VIEW_W / 8.0 # 160
const CARD_H := VIEW_H / 12.0 # 60
const CARD_GAP := 4.0
## Gold / status strip above party cards.
const STATUS_W := VIEW_W / 3.0 # ~426.7
const STATUS_H := VIEW_H / 24.0 # 30
const MARGIN := 10.0
const STATUS_TO_PARTY := 6.0

var _root: Control
var _gold_label: Label
var _rows: Array = [] # {id, panel, face, hp_bar, mp_bar, exp_bar, lv_label}


func _ready() -> void:
	layer = 5
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	Game.party_changed.connect(_rebuild)
	Game.battle_ended.connect(_on_field_resume)
	Game.battle_started.connect(_on_battle)
	Game.menu_screen_open.connect(func(_k): _update_visibility())
	Game.menu_screen_closed.connect(_on_field_resume)
	Game.dialog_requested.connect(func(_t): _update_visibility())
	Game.dialog_closed.connect(_on_field_resume)
	Game.quest_ui_opened.connect(_update_visibility)
	Game.quest_ui_closed.connect(_on_field_resume)
	_rebuild()
	_update_visibility()


func _process(_delta: float) -> void:
	_update_visibility()
	if not visible:
		return
	_refresh_values()


func _on_battle(_wild: bool = false) -> void:
	_update_visibility()


func _on_field_resume(_a = null) -> void:
	_rebuild()
	_update_visibility()


func _update_visibility() -> void:
	var show := (
		not Game.in_battle
		and not Game.menu_open
		and not Game.dialog_open
		and not Game.transitioning
		and not Game.title_open
		and not Game.quest_ui_open
		and not Game.quest_offer_open
	)
	visible = show
	_root.visible = show


func _bust_atlas(path: String) -> AtlasTexture:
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


func _make_bar(parent: Control, x: float, y: float, w: float, h: float, fill_color: Color) -> Dictionary:
	var bg := ColorRect.new()
	bg.position = Vector2(x, y)
	bg.size = Vector2(w, h)
	bg.color = Color("2a1c14")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)
	var border := ColorRect.new()
	border.position = Vector2(x, y)
	border.size = Vector2(w, h)
	border.color = Color("8a6a40")
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(border)
	var inset := ColorRect.new()
	inset.position = Vector2(x + 1, y + 1)
	inset.size = Vector2(w - 2, h - 2)
	inset.color = Color("2a1c14")
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(inset)
	var fill := ColorRect.new()
	fill.position = Vector2(x + 1, y + 1)
	fill.size = Vector2(0, h - 2)
	fill.color = fill_color
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(fill)
	return {"fill": fill, "inner_w": w - 2.0}


func _set_bar(bar: Dictionary, value: float, max_value: float) -> void:
	var mx := maxf(1.0, max_value)
	var fill: ColorRect = bar.fill
	fill.size.x = bar.inner_w * clampf(value / mx, 0.0, 1.0)


func _party_origin_y() -> float:
	return MARGIN + STATUS_H + STATUS_TO_PARTY


func _rebuild() -> void:
	for child in _root.get_children():
		child.queue_free()
	_rows.clear()
	_gold_label = null
	_build_status_strip()
	var ids: Array = Game.deployed_ids()
	for i in ids.size():
		var id := str(ids[i])
		_rows.append(_build_row(id, i))
	_refresh_values()


func _build_status_strip() -> void:
	## Wide short strip above party cards. Gold on the left; rest reserved.
	var panel := Panel.new()
	panel.position = Vector2(MARGIN, MARGIN)
	panel.size = Vector2(STATUS_W, STATUS_H)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.14, 0.1, 0.07, 0.82), Color("c4a882")))
	_root.add_child(panel)
	_gold_label = Label.new()
	_gold_label.position = Vector2(12, 0)
	_gold_label.size = Vector2(STATUS_W * 0.45, STATUS_H)
	_gold_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_gold_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_Ui.apply_label(_gold_label, 16, Color("e6c36a"))
	panel.add_child(_gold_label)


func _build_row(id: String, index: int) -> Dictionary:
	var panel := Panel.new()
	panel.position = Vector2(MARGIN, _party_origin_y() + float(index) * (CARD_H + CARD_GAP))
	panel.size = Vector2(CARD_W, CARD_H)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.14, 0.1, 0.07, 0.82), Color("c4a882")))
	_root.add_child(panel)

	var face_side := CARD_H - 10.0 # ~50
	var face_frame := ColorRect.new()
	face_frame.color = Color("e6c36a")
	face_frame.position = Vector2(5, (CARD_H - face_side) * 0.5)
	face_frame.size = Vector2(face_side, face_side)
	face_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(face_frame)
	var face_bg := ColorRect.new()
	face_bg.color = Color("2a1c10")
	face_bg.position = Vector2(1, 1)
	face_bg.size = Vector2(face_side - 2, face_side - 2)
	face_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face_frame.add_child(face_bg)
	var face := TextureRect.new()
	face.texture = _bust_atlas(_Save.bust_path(id))
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_SCALE
	face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	face.position = Vector2(2, 2)
	face.size = Vector2(face_side - 4, face_side - 4)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face_frame.add_child(face)

	var bars_x := 5.0 + face_side + 6.0
	var bars_w := CARD_W - bars_x - 6.0
	var bar_h := 6.0
	var block := 14.0
	var y0 := 6.0
	var hp_bar: Dictionary = _make_bar(panel, bars_x, y0, bars_w, bar_h, Color("c43a3a"))
	var mp_bar: Dictionary = _make_bar(panel, bars_x, y0 + block, bars_w, bar_h, Color("3a7ec4"))
	var exp_bar: Dictionary = _make_bar(panel, bars_x, y0 + block * 2.0, bars_w, bar_h, Color("e6c36a"))

	var lv := Label.new()
	lv.position = Vector2(bars_x, y0 + block * 2.0 + bar_h + 1.0)
	lv.size = Vector2(bars_w, 14)
	lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_Ui.apply_label(lv, 11, Color("c4a882"))
	panel.add_child(lv)

	return {
		"id": id,
		"panel": panel,
		"face": face,
		"hp_bar": hp_bar,
		"mp_bar": mp_bar,
		"exp_bar": exp_bar,
		"lv_label": lv,
	}


func _refresh_values() -> void:
	if _gold_label != null and is_instance_valid(_gold_label):
		_gold_label.text = "金币 %d" % Game.gold
	for row in _rows:
		var id := str(row.id)
		var sheet: Dictionary = Game.combat_sheet(id)
		var pool: Dictionary = Game.member(id)
		if sheet.is_empty() or pool.is_empty():
			continue
		_set_bar(row.hp_bar, float(pool.get("hp", 0)), float(sheet.get("max_hp", 1)))
		_set_bar(row.mp_bar, float(pool.get("mp", 0)), float(sheet.get("max_mp", 1)))
		var level := int(pool.get("level", sheet.get("level", 1)))
		var gap: Dictionary = Game.exp_to_next(id)
		var need := int(gap.get("need", 0))
		var expv := int(gap.get("have", 0))
		if bool(gap.get("maxed", false)):
			_set_bar(row.exp_bar, 1.0, 1.0)
			row.lv_label.text = "Lv %d  已满级" % level
		else:
			_set_bar(row.exp_bar, float(expv), float(maxi(1, need)))
			row.lv_label.text = "Lv %d  %d/%d" % [level, expv, need]

extends CanvasLayer
## Field quest icon + pinned guide bar (right side). Click icon opens quest screen.
## Also hosts quest-accept confirm popup.


const _Ui = preload("res://scripts/ui/ui_style.gd")
const _Quest = preload("res://scripts/story/quest_runtime.gd")
const _Nav = preload("res://scripts/ui/ui_nav.gd")
const _Art = preload("res://scripts/presentation/art_catalog.gd")
const _GameData = preload("res://scripts/data/game_data.gd")

const VIEW_W := 1280.0
const VIEW_H := 720.0
const ICON := 56.0
const MARGIN := 14.0
const GUIDE_W := VIEW_W / 6.0 ## ~213
const GUIDE_MAX_BOTTOM := VIEW_H * 2.0 / 3.0 ## must not enter lower 1/3
const EMPTY_TEXT := "暂无目标任务，可前往任务界面设置"

var _root: Control
var _icon_btn: Button
var _menu_btn: Button
var _guide: Panel
var _guide_label: Label
var _offer_layer: Control
var _offer_body: Label
var _offer_nav := _Nav.new()
var _claim_layer: Control
var _claim_body: Label
var _claim_nav := _Nav.new()
var _gain_canvas: CanvasLayer
var _gain_layer: Control
var _gain_box: Panel
var _gain_icons: Control
var _gain_body: Label
var _gain_detail: Control
var _gain_nav := _Nav.new()


func _ready() -> void:
	layer = 6
	_root = Control.new()
	_root.name = "QuestHudRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build()
	_build_offer()
	_build_claim()
	_build_gain()
	Game.quest_changed.connect(_refresh_guide)
	Game.quest_ui_opened.connect(_update_visibility)
	Game.quest_ui_closed.connect(_update_visibility)
	Game.battle_started.connect(func(_w): _update_visibility())
	Game.battle_ended.connect(func(): _update_visibility())
	Game.menu_screen_open.connect(func(_k): _update_visibility())
	Game.menu_screen_closed.connect(func(): _update_visibility())
	Game.dialog_requested.connect(func(_t): _update_visibility())
	Game.dialog_closed.connect(func(): _update_visibility())
	Game.title_opened.connect(func(): _update_visibility())
	Game.title_closed.connect(func(): _update_visibility())
	Game.quest_offer_requested.connect(_on_offer_requested)
	Game.quest_offer_closed.connect(_on_offer_closed)
	Game.quest_claim_requested.connect(_on_claim_requested)
	Game.quest_claim_closed.connect(_on_claim_closed)
	Game.item_gain_requested.connect(_on_gain_requested)
	Game.item_gain_closed.connect(_on_gain_closed)
	_refresh_guide()
	_update_visibility()


func _process(_delta: float) -> void:
	_update_visibility()


func _unhandled_input(event: InputEvent) -> void:
	if Game.item_gain_open:
		if _gain_detail != null and _gain_detail.visible:
			if _Nav.pressed_accept(event) or _Nav.pressed_back(event):
				_hide_gain_detail()
				get_viewport().set_input_as_handled()
			return
		if _Nav.pressed_accept(event) or _Nav.pressed_back(event):
			Game.close_item_gain()
			get_viewport().set_input_as_handled()
		return
	if Game.quest_claim_open:
		if _Nav.pressed_accept(event):
			_claim_nav.activate()
			get_viewport().set_input_as_handled()
		elif _Nav.pressed_back(event):
			get_viewport().set_input_as_handled()
		return
	if not Game.quest_offer_open:
		return
	if _Nav.pressed_back(event):
		Game.cancel_quest_offer()
		get_viewport().set_input_as_handled()
		return
	if _Nav.pressed_left(event):
		_offer_nav.set_cursor(_offer_nav.cursor - 1)
		get_viewport().set_input_as_handled()
		return
	if _Nav.pressed_right(event):
		_offer_nav.set_cursor(_offer_nav.cursor + 1)
		get_viewport().set_input_as_handled()
		return
	if _Nav.pressed_accept(event):
		_offer_nav.activate()
		get_viewport().set_input_as_handled()


func _build() -> void:
	var icon_x := VIEW_W - MARGIN - ICON
	var icon_y := VIEW_H / 3.0 - ICON * 0.5

	_menu_btn = _make_icon_button("MenuIcon", Vector2(icon_x, icon_y - ICON - 8.0))
	var paw := _load_ui_tex("menu")
	if paw != null:
		_menu_btn.icon = paw
	else:
		_menu_btn.text = "菜单"
		_menu_btn.add_theme_font_size_override("font_size", 16)
		_menu_btn.add_theme_color_override("font_color", Color("e6c36a"))
	_menu_btn.pressed.connect(_on_menu_pressed)
	_root.add_child(_menu_btn)

	_icon_btn = _make_icon_button("QuestIcon", Vector2(icon_x, icon_y))
	var book := _load_ui_tex("quest-book")
	if book != null:
		_icon_btn.icon = book
	else:
		_icon_btn.text = "书"
		_icon_btn.add_theme_font_size_override("font_size", 28)
		_icon_btn.add_theme_color_override("font_color", Color("e6c36a"))
	_icon_btn.pressed.connect(func(): Game.open_quest_screen())
	_root.add_child(_icon_btn)

	_guide = Panel.new()
	_guide.name = "QuestGuide"
	_guide.position = Vector2(VIEW_W - MARGIN - GUIDE_W, icon_y + ICON + 8.0)
	_guide.size = Vector2(GUIDE_W, 72.0)
	_guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guide.clip_contents = true
	_guide.add_theme_stylebox_override(
		"panel",
		_Ui.panel_style(Color(0.12, 0.08, 0.05, 0.72), Color(0.78, 0.62, 0.38, 0.85))
	)
	_root.add_child(_guide)

	_guide_label = Label.new()
	_guide_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_guide_label.offset_left = 10
	_guide_label.offset_top = 8
	_guide_label.offset_right = -10
	_guide_label.offset_bottom = -8
	_guide_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guide_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_Ui.apply_label(_guide_label, 16, Color(0.95, 0.90, 0.78, 0.95))
	_guide.add_child(_guide_label)


func _build_offer() -> void:
	_offer_layer = Control.new()
	_offer_layer.name = "QuestOffer"
	_offer_layer.visible = false
	_offer_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_offer_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_offer_layer)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.015, 0.55)
	_offer_layer.add_child(dim)

	var box := Panel.new()
	box.position = Vector2(400, 240)
	box.size = Vector2(480, 220)
	## Match bag panel transparency (alpha 0.68).
	box.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.16, 0.11, 0.07, 0.68), Color("e6c36a")))
	_offer_layer.add_child(box)

	var title := Label.new()
	title.text = "接取任务"
	title.position = Vector2(24, 20)
	_Ui.apply_label(title, 22, Color("e6c36a"))
	box.add_child(title)

	_offer_body = Label.new()
	_offer_body.position = Vector2(24, 64)
	_offer_body.size = Vector2(432, 80)
	_offer_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_Ui.apply_label(_offer_body, 18, Color(0.92, 0.86, 0.72))
	box.add_child(_offer_body)

	var no := Button.new()
	no.text = "取消"
	no.position = Vector2(24, 156)
	no.size = Vector2(180, 44)
	no.focus_mode = Control.FOCUS_NONE
	_Ui.apply_button(no)
	no.pressed.connect(func(): Game.cancel_quest_offer())
	box.add_child(no)

	var yes := Button.new()
	yes.text = "确认接取"
	yes.position = Vector2(260, 156)
	yes.size = Vector2(180, 44)
	yes.focus_mode = Control.FOCUS_NONE
	_Ui.apply_button(yes)
	yes.pressed.connect(func(): Game.confirm_quest_offer())
	box.add_child(yes)

	_offer_nav.wrap = true
	_offer_nav.add(no, func(): Game.cancel_quest_offer())
	_offer_nav.add(yes, func(): Game.confirm_quest_offer())


func _build_claim() -> void:
	_claim_layer = Control.new()
	_claim_layer.name = "QuestClaim"
	_claim_layer.visible = false
	_claim_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_claim_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_claim_layer)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.015, 0.55)
	_claim_layer.add_child(dim)

	var box := Panel.new()
	box.position = Vector2(400, 210)
	box.size = Vector2(480, 280)
	box.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.16, 0.11, 0.07, 0.68), Color("e6c36a")))
	_claim_layer.add_child(box)

	var title := Label.new()
	title.text = "任务完成"
	title.position = Vector2(24, 20)
	_Ui.apply_label(title, 22, Color("e6c36a"))
	box.add_child(title)

	_claim_body = Label.new()
	_claim_body.position = Vector2(24, 64)
	_claim_body.size = Vector2(432, 130)
	_claim_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_Ui.apply_label(_claim_body, 18, Color(0.92, 0.86, 0.72))
	box.add_child(_claim_body)

	var take := Button.new()
	take.text = "领取奖励"
	take.position = Vector2(150, 210)
	take.size = Vector2(180, 44)
	take.focus_mode = Control.FOCUS_NONE
	_Ui.apply_button(take)
	take.pressed.connect(func(): Game.claim_quest_reward())
	box.add_child(take)
	_claim_nav.wrap = false
	_claim_nav.add(take, func(): Game.claim_quest_reward())


func _build_gain() -> void:
	## Above menus and the produce desk, so the same notice works in the field and while crafting.
	_gain_canvas = CanvasLayer.new()
	_gain_canvas.layer = 40
	add_child(_gain_canvas)

	_gain_layer = Control.new()
	_gain_layer.name = "ItemGain"
	_gain_layer.visible = false
	_gain_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gain_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_gain_canvas.add_child(_gain_layer)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.015, 0.55)
	_gain_layer.add_child(dim)

	_gain_box = Panel.new()
	_gain_box.position = Vector2(400, 220)
	_gain_box.size = Vector2(480, 240)
	_gain_box.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.16, 0.11, 0.07, 0.68), Color("e6c36a")))
	_gain_layer.add_child(_gain_box)

	_gain_icons = Control.new()
	_gain_icons.position = Vector2(0, 16)
	_gain_icons.size = Vector2(480, 108)
	_gain_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gain_box.add_child(_gain_icons)

	_gain_body = Label.new()
	_gain_body.position = Vector2(24, 124)
	_gain_body.size = Vector2(432, 40)
	_gain_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gain_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_Ui.apply_label(_gain_body, 20, Color(0.92, 0.86, 0.72))
	_gain_box.add_child(_gain_body)

	var ok := Button.new()
	ok.text = "确认"
	ok.position = Vector2(150, 172)
	ok.size = Vector2(180, 44)
	ok.focus_mode = Control.FOCUS_NONE
	_Ui.apply_button(ok)
	ok.pressed.connect(func(): Game.close_item_gain())
	_gain_box.add_child(ok)
	_gain_nav.wrap = false
	_gain_nav.add(ok, func(): Game.close_item_gain())
	_build_gain_detail()


func _on_offer_requested(_quest_id: String, quest_name: String) -> void:
	_offer_body.text = "是否接取任务【%s】" % quest_name
	_offer_layer.visible = true
	## Cursor starts on 确认接取. Left / right moves between the two buttons.
	_offer_nav.set_cursor(1)
	## Force HUD visible while confirm is up.
	visible = true
	_root.visible = true


func _on_offer_closed() -> void:
	_offer_layer.visible = false
	_update_visibility()


func _on_claim_requested(_quest_id: String, body: String) -> void:
	_claim_body.text = body
	_claim_layer.visible = true
	_claim_nav.set_cursor(0)
	visible = true
	_root.visible = true


func _on_claim_closed() -> void:
	_claim_layer.visible = false
	_update_visibility()


func _on_gain_requested(item_id: String, item_name: String) -> void:
	_hide_gain_detail()
	var entries: Array = Game.pending_item_gains
	if entries.is_empty() and item_id != "":
		entries = [{"id": item_id, "count": 1}]
	_fill_gain_icons(entries)
	if entries.size() == 1:
		_gain_body.text = "获得道具：%s" % item_name
	else:
		_gain_body.text = "获得道具"
	_gain_layer.visible = true
	_gain_nav.set_cursor(0)
	visible = true
	_root.visible = true


func _fill_gain_icons(entries: Array) -> void:
	for c in _gain_icons.get_children():
		_gain_icons.remove_child(c)
		c.free()
	var n := entries.size()
	if n <= 0:
		return
	var slot_w := 88.0
	var total := slot_w * float(n)
	var x0 := (480.0 - total) * 0.5
	for i in n:
		var entry: Dictionary = entries[i]
		var iid := str(entry.get("id", ""))
		var count := int(entry.get("count", 1))
		var slot := Control.new()
		slot.position = Vector2(x0 + slot_w * float(i), 0)
		slot.size = Vector2(slot_w, 104)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_gain_icons.add_child(slot)
		var btn := Button.new()
		btn.position = Vector2(12, 0)
		btn.size = Vector2(64, 64)
		btn.custom_minimum_size = Vector2(64, 64)
		btn.focus_mode = Control.FOCUS_NONE
		btn.clip_contents = true
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var empty := StyleBoxEmpty.new()
		btn.add_theme_stylebox_override("normal", empty)
		btn.add_theme_stylebox_override("hover", empty)
		btn.add_theme_stylebox_override("pressed", empty)
		btn.add_theme_stylebox_override("focus", empty)
		btn.add_theme_constant_override("icon_max_width", 64)
		var path := _GameData.icon_path(iid)
		if path != "":
			btn.icon = _Art.load_texture(path)
		var picked := iid
		btn.pressed.connect(func(): _show_gain_detail(picked))
		slot.add_child(btn)
		var count_lab := Label.new()
		count_lab.name = "GainCount"
		count_lab.text = "×%d" % count
		count_lab.position = Vector2(0, 66)
		count_lab.size = Vector2(slot_w, 24)
		count_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count_lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_Ui.apply_label(count_lab, 18, Color("e6c36a"))
		slot.add_child(count_lab)


func _build_gain_detail() -> void:
	_gain_detail = Control.new()
	_gain_detail.name = "ItemDetail"
	_gain_detail.visible = false
	_gain_detail.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gain_detail.mouse_filter = Control.MOUSE_FILTER_STOP
	_gain_canvas.add_child(_gain_detail)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.5)
	_gain_detail.add_child(dim)
	var box := Panel.new()
	box.position = Vector2(400, 200)
	box.size = Vector2(480, 260)
	box.add_theme_stylebox_override("panel", _Ui.panel_style(Color("2a1c10"), Color("e6c36a")))
	_gain_detail.add_child(box)
	var title := Label.new()
	title.name = "ItemTitle"
	title.position = Vector2(24, 18)
	title.size = Vector2(432, 32)
	_Ui.apply_label(title, 22, Color("e6c36a"))
	box.add_child(title)
	var icon := TextureRect.new()
	icon.name = "ItemIcon"
	icon.position = Vector2(24, 60)
	icon.size = Vector2(64, 64)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.add_child(icon)
	var body := Label.new()
	body.name = "ItemBody"
	body.position = Vector2(104, 60)
	body.size = Vector2(350, 120)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_Ui.apply_label(body, 15, Color(0.85, 0.78, 0.65))
	box.add_child(body)
	var close := Button.new()
	close.text = "关闭"
	close.position = Vector2(24, 200)
	close.size = Vector2(432, 40)
	close.focus_mode = Control.FOCUS_NONE
	_Ui.apply_button(close)
	close.pressed.connect(_hide_gain_detail)
	box.add_child(close)


func _show_gain_detail(item_id: String) -> void:
	var def: Dictionary = _GameData.item_by_id(item_id)
	var title: Label = _gain_detail.find_child("ItemTitle", true, false) as Label
	var body: Label = _gain_detail.find_child("ItemBody", true, false) as Label
	var icon: TextureRect = _gain_detail.find_child("ItemIcon", true, false) as TextureRect
	if title:
		title.text = str(def.get("name", item_id))
	var desc := _GameData.text_join("items", item_id)
	if desc == "":
		var desc_bits = def.get("desc", [])
		if typeof(desc_bits) == TYPE_ARRAY:
			for line in desc_bits:
				if desc != "":
					desc += "\n"
				desc += str(line)
		elif typeof(desc_bits) == TYPE_STRING:
			desc = str(desc_bits)
	if body:
		body.text = desc if desc != "" else "（暂无说明）"
		body.text += "\n\n售价 %d 金币" % int(def.get("price", 0))
	if icon:
		icon.texture = null
		var path := _GameData.icon_path(item_id)
		if path != "":
			icon.texture = _Art.load_texture(path)
	_gain_detail.visible = true


func _hide_gain_detail() -> void:
	if _gain_detail:
		_gain_detail.visible = false


func _on_gain_closed() -> void:
	_hide_gain_detail()
	_gain_layer.visible = false
	_update_visibility()


func _refresh_guide() -> void:
	if _guide_label == null:
		return
	var lines: PackedStringArray = _Quest.tracker_lines()
	if lines.is_empty():
		_guide_label.text = EMPTY_TEXT
	else:
		_guide_label.text = "\n\n".join(lines)
	await get_tree().process_frame
	if _guide == null or _guide_label == null:
		return
	var line_h := float(_guide_label.get_line_height())
	var lines_n := maxi(1, _guide_label.get_line_count())
	var text_h := maxf(48.0, lines_n * (line_h + 4.0) + 20.0)
	var top := _guide.position.y
	var max_h := maxf(40.0, GUIDE_MAX_BOTTOM - top)
	_guide.size = Vector2(GUIDE_W, minf(text_h, max_h))


func _make_icon_button(node_name: String, pos: Vector2) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.position = pos
	btn.size = Vector2(ICON, ICON)
	btn.custom_minimum_size = Vector2(ICON, ICON)
	btn.clip_contents = true
	btn.text = ""
	btn.expand_icon = true
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var empty := StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("hover", empty)
	btn.add_theme_stylebox_override("pressed", empty)
	btn.add_theme_stylebox_override("focus", empty)
	btn.add_theme_stylebox_override("disabled", empty)
	btn.add_theme_constant_override("icon_max_width", int(ICON))
	return btn


func _on_menu_pressed() -> void:
	if Game.input_blocked():
		return
	var menu := get_tree().get_first_node_in_group("field_menu")
	if menu != null and menu.has_method("open_menu"):
		menu.call("open_menu")


func _load_ui_tex(ui_key: String) -> Texture2D:
	var path := _Art.ui_path(ui_key)
	var tex: Texture2D = _Art.load_texture(path)
	if tex != null:
		return tex
	## Fallback: load via absolute path (some imports need ImageTexture).
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path) or FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	push_warning("QuestHud: missing or unreadable %s (%s)" % [ui_key, path])
	return null


func _update_visibility() -> void:
	if Game.item_gain_open or Game.quest_claim_open or Game.quest_offer_open:
		visible = true
		_root.visible = true
		_offer_layer.visible = Game.quest_offer_open
		_claim_layer.visible = Game.quest_claim_open
		_gain_layer.visible = Game.item_gain_open
		_icon_btn.visible = false
		_menu_btn.visible = false
		_guide.visible = false
		return
	var show := (
		not Game.in_battle
		and not Game.menu_open
		and not Game.dialog_open
		and not Game.transitioning
		and not Game.title_open
		and not Game.quest_ui_open
	)
	visible = show
	_root.visible = show
	_icon_btn.visible = show
	_menu_btn.visible = show
	_guide.visible = show
	_offer_layer.visible = false
	_claim_layer.visible = false
	_gain_layer.visible = false

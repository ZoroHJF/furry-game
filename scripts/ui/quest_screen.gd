extends CanvasLayer
## Full quest journal UI (independent of menu_screens.gd).
## Layout v3: left list+stars / right detail+rewards; close via × only; abandon bottom-right with confirm.


const _Ui = preload("res://scripts/ui/ui_style.gd")
const _Nav = preload("res://scripts/ui/ui_nav.gd")
const _Quest = preload("res://scripts/story/quest_runtime.gd")
const _GameData = preload("res://scripts/data/game_data.gd")

const VIEW_W := 1280.0
const VIEW_H := 720.0

enum Tab { ACTIVE, DONE }

var _root: Control
var _panel: Panel
var _tab: int = Tab.ACTIVE
var _selected: String = ""
var _list_box: VBoxContainer
var _detail_box: VBoxContainer
var _detail_scroll: ScrollContainer
var _btn_abandon: Button
var _btn_tab_active: Button
var _btn_tab_done: Button
var _list_nav := _Nav.new()
var _confirm_layer: Control
var _item_popup: Control


func _ready() -> void:
	layer = 32
	visible = false
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_build()
	Game.quest_ui_opened.connect(_on_opened)
	Game.quest_ui_closed.connect(_on_closed)
	Game.quest_changed.connect(_on_quest_changed)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not Game.quest_ui_open:
		return
	if _confirm_layer != null and _confirm_layer.visible:
		if _Nav.pressed_back(event):
			_hide_confirm()
			get_viewport().set_input_as_handled()
		return
	if _item_popup != null and _item_popup.visible:
		if _Nav.pressed_back(event):
			_hide_item_popup()
			get_viewport().set_input_as_handled()
		return
	if _Nav.pressed_back(event):
		Game.close_quest_screen()
		get_viewport().set_input_as_handled()
		return
	if _list_nav.size() > 0 and _list_nav.handle_vertical(event):
		get_viewport().set_input_as_handled()


func _on_opened() -> void:
	visible = true
	_root.visible = true
	_tab = Tab.ACTIVE
	_selected = ""
	_hide_confirm()
	_hide_item_popup()
	_rebuild_all()


func _on_closed() -> void:
	visible = false
	_root.visible = false
	_list_nav.clear()
	_hide_confirm()
	_hide_item_popup()


func _on_quest_changed() -> void:
	if visible:
		_rebuild_all()


func _build() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	## Match bag / menu_screens dim.
	dim.color = Color(0.03, 0.02, 0.015, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)

	_panel = Panel.new()
	_panel.position = Vector2(60, 40)
	_panel.size = Vector2(VIEW_W - 120, VIEW_H - 80)
	## Match bag host panel alpha 0.68 (see menu_screens._panel / _open_bag).
	_panel.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.16, 0.11, 0.07, 0.68), Color("e6c36a")))
	_root.add_child(_panel)

	var title := Label.new()
	title.text = "任务"
	title.position = Vector2(24, 16)
	_Ui.apply_label(title, 28)
	_panel.add_child(title)

	_Ui.add_close_x(_panel, func(): Game.close_quest_screen(), 44.0, 12.0)

	_btn_tab_active = _make_tab_btn("已接取", Vector2(24, 60))
	_btn_tab_done = _make_tab_btn("已完成", Vector2(140, 60))
	_btn_tab_active.pressed.connect(func(): _set_tab(Tab.ACTIVE))
	_btn_tab_done.pressed.connect(func(): _set_tab(Tab.DONE))
	_panel.add_child(_btn_tab_active)
	_panel.add_child(_btn_tab_done)

	## Left list
	var left := Panel.new()
	left.position = Vector2(24, 110)
	left.size = Vector2(360, 440)
	left.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.165, 0.11, 0.063, 0.72), Color("e6c36a")))
	_panel.add_child(left)
	var left_scroll := ScrollContainer.new()
	left_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	left_scroll.offset_left = 8
	left_scroll.offset_top = 8
	left_scroll.offset_right = -8
	left_scroll.offset_bottom = -8
	left.add_child(left_scroll)
	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 6)
	left_scroll.add_child(_list_box)

	## Right detail
	var mid := Panel.new()
	mid.position = Vector2(400, 110)
	mid.size = Vector2(696, 440)
	mid.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.165, 0.11, 0.063, 0.72), Color("e6c36a")))
	_panel.add_child(mid)
	_detail_scroll = ScrollContainer.new()
	_detail_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_detail_scroll.offset_left = 12
	_detail_scroll.offset_top = 10
	_detail_scroll.offset_right = -12
	_detail_scroll.offset_bottom = -10
	mid.add_child(_detail_scroll)
	_detail_box = VBoxContainer.new()
	_detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_box.add_theme_constant_override("separation", 8)
	_detail_scroll.add_child(_detail_box)

	## Abandon only — bottom right (close is × only)
	_btn_abandon = Button.new()
	_btn_abandon.text = "放弃任务"
	_btn_abandon.position = Vector2(_panel.size.x - 24.0 - 160.0, 560)
	_btn_abandon.size = Vector2(160, 44)
	_btn_abandon.focus_mode = Control.FOCUS_NONE
	_Ui.apply_button(_btn_abandon)
	_btn_abandon.pressed.connect(_on_abandon_pressed)
	_panel.add_child(_btn_abandon)

	_build_confirm()
	_build_item_popup()


func _make_tab_btn(text: String, pos: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = Vector2(100, 36)
	b.focus_mode = Control.FOCUS_NONE
	_Ui.apply_button(b)
	return b


func _set_tab(tab: int) -> void:
	_tab = tab
	_selected = ""
	_rebuild_all()


func _rebuild_all() -> void:
	_paint_tabs()
	_rebuild_list()
	_rebuild_detail()
	_refresh_abandon()


func _paint_tabs() -> void:
	_btn_tab_active.add_theme_stylebox_override("normal", _Ui.button_style(_tab == Tab.ACTIVE))
	_btn_tab_done.add_theme_stylebox_override("normal", _Ui.button_style(_tab == Tab.DONE))


func _quest_ids_for_tab() -> Array:
	if _tab == Tab.DONE:
		return _Quest.completed_quest_ids()
	return _Quest.active_quest_ids()


func _type_label(t: String) -> String:
	match t:
		"main":
			return "主线"
		"side":
			return "支线"
		"errand":
			return "委托"
		_:
			return t


func _rebuild_list() -> void:
	for c in _list_box.get_children():
		c.queue_free()
	_list_nav.clear()
	var ids: Array = _quest_ids_for_tab()
	if ids.is_empty():
		var empty := Label.new()
		empty.text = "暂无任务" if _tab == Tab.ACTIVE else "还没有完成的任务"
		_Ui.apply_label(empty, 18, Color(0.7, 0.62, 0.5))
		_list_box.add_child(empty)
		_selected = ""
		return
	if _selected == "" or not ids.has(_selected):
		_selected = str(ids[0])
	for qid in ids:
		var def: Dictionary = _GameData.quest_by_id(str(qid))
		var name := _GameData.quest_text(str(def.get("name_key", "")))
		if name == "":
			name = str(qid)
		var type_s := _type_label(str(def.get("type", "side")))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.custom_minimum_size = Vector2(0, 44)

		var btn := Button.new()
		btn.text = "[%s] %s" % [type_s, name]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 44)
		_Ui.apply_button(btn)
		if str(qid) == _selected:
			btn.add_theme_stylebox_override("normal", _Ui.button_style(true))
		var captured := str(qid)
		btn.pressed.connect(func(): _select_quest(captured))
		row.add_child(btn)

		## Track star (active tab only)
		var star := Button.new()
		star.focus_mode = Control.FOCUS_NONE
		star.custom_minimum_size = Vector2(44, 44)
		star.clip_contents = true
		_Ui.apply_button(star)
		var tracked := Game.tracked_quests.has(captured)
		var can_track := _tab == Tab.ACTIVE and _Quest.quest_status(captured) == _Quest.STATUS_ACTIVE
		if can_track:
			star.text = "★" if tracked else "☆"
			star.disabled = false
			star.pressed.connect(func(): _toggle_track(captured))
			if tracked:
				star.add_theme_stylebox_override("normal", _Ui.button_style(true))
		else:
			star.text = "·"
			star.disabled = true
		row.add_child(star)

		_list_box.add_child(row)
		_list_nav.add(btn, func(): _select_quest(captured), captured)
	for i in _list_nav.items.size():
		if str(_list_nav.items[i].get("data", "")) == _selected:
			_list_nav.set_cursor(i)
			break


func _toggle_track(qid: String) -> void:
	if Game.tracked_quests.has(qid):
		Game.untrack_quest(qid)
	else:
		if Game.tracked_quests.size() >= _Quest.MAX_TRACKED:
			## Soft fail: already at 2 — keep UI as-is (star stays empty).
			return
		Game.track_quest(qid)
	## quest_changed will rebuild


func _select_quest(qid: String) -> void:
	_selected = qid
	_rebuild_list()
	_rebuild_detail()
	_refresh_abandon()


func _rebuild_detail() -> void:
	for c in _detail_box.get_children():
		c.queue_free()
	if _selected == "":
		var tip := Label.new()
		tip.text = "选择左侧任务查看详情。"
		_Ui.apply_label(tip, 18, Color(0.7, 0.62, 0.5))
		_detail_box.add_child(tip)
		return

	var def: Dictionary = _GameData.quest_by_id(_selected)
	var name := _GameData.quest_text(str(def.get("name_key", "")))
	var desc := _GameData.quest_text(str(def.get("desc_key", "")))
	if name == "":
		name = _selected
	var type_s := _type_label(str(def.get("type", "side")))

	var head := Label.new()
	head.text = name
	_Ui.apply_label(head, 24)
	_detail_box.add_child(head)

	var typ := Label.new()
	typ.text = type_s
	_Ui.apply_label(typ, 14, Color("c4a882"))
	_detail_box.add_child(typ)

	var desc_l := Label.new()
	desc_l.text = desc
	desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_Ui.apply_label(desc_l, 16, Color(0.8, 0.72, 0.58))
	_detail_box.add_child(desc_l)

	var obj_title := Label.new()
	obj_title.text = "任务目标"
	_Ui.apply_label(obj_title, 18, Color("e6c36a"))
	_detail_box.add_child(obj_title)

	for obj in _GameData.objectives_of_quest(_selected):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var mark := Label.new()
		var oid := str(obj.get("id", ""))
		var done := _Quest.is_objective_done(_selected, oid)
		mark.text = "✓" if done else "□"
		mark.custom_minimum_size = Vector2(22, 0)
		_Ui.apply_label(mark, 18, Color("e6c36a"))
		row.add_child(mark)
		var line := Label.new()
		line.text = _Quest.objective_line(obj, false)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_Ui.apply_label(line, 16)
		row.add_child(line)
		_detail_box.add_child(row)

	var rew_title := Label.new()
	rew_title.text = "任务奖励"
	_Ui.apply_label(rew_title, 18, Color("e6c36a"))
	_detail_box.add_child(rew_title)

	var rewards: Dictionary = _GameData.quest_rewards(_selected)
	var gold: int = int(rewards.get("gold", 0))
	var exp_amt: int = int(rewards.get("exp", 0))
	var items: Array = rewards.get("items", [])

	var money := HBoxContainer.new()
	money.add_theme_constant_override("separation", 12)
	if gold > 0:
		money.add_child(_reward_chip("金币 %d" % gold))
	if exp_amt > 0:
		money.add_child(_reward_chip("经验 %d" % exp_amt))
	if gold <= 0 and exp_amt <= 0 and items.is_empty():
		var none := Label.new()
		none.text = "无"
		_Ui.apply_label(none, 16, Color(0.7, 0.62, 0.5))
		money.add_child(none)
	_detail_box.add_child(money)

	if not items.is_empty():
		var item_row := HBoxContainer.new()
		item_row.add_theme_constant_override("separation", 10)
		for it in items:
			if typeof(it) != TYPE_DICTIONARY:
				continue
			var iid := str(it.get("id", ""))
			var cnt: int = int(it.get("count", 1))
			item_row.add_child(_make_item_icon(iid, cnt))
		_detail_box.add_child(item_row)


func _reward_chip(text: String) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(120, 36)
	p.add_theme_stylebox_override("panel", _Ui.panel_style(Color("3a2a1a"), Color("6a5438")))
	var lab := Label.new()
	lab.text = text
	lab.set_anchors_preset(Control.PRESET_FULL_RECT)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_Ui.apply_label(lab, 15, Color("e6c36a"))
	p.add_child(lab)
	return p


func _make_item_icon(item_id: String, count: int) -> Control:
	var slot := Button.new()
	slot.focus_mode = Control.FOCUS_NONE
	slot.custom_minimum_size = Vector2(56, 56)
	slot.clip_contents = true
	slot.text = ""
	var empty := StyleBoxEmpty.new()
	## Use a flat panel look behind the icon.
	var sb := _Ui.panel_style(Color("1a120c"), Color("e6c36a"))
	sb.set_content_margin_all(4)
	slot.add_theme_stylebox_override("normal", sb)
	slot.add_theme_stylebox_override("hover", sb)
	slot.add_theme_stylebox_override("pressed", sb)
	slot.add_theme_stylebox_override("focus", empty)

	var path := _GameData.icon_path(item_id)
	var tex: Texture2D = null
	if path != "":
		if FileAccess.file_exists(path):
			var img := Image.load_from_file(ProjectSettings.globalize_path(path))
			if img:
				tex = ImageTexture.create_from_image(img)
		if tex == null and ResourceLoader.exists(path):
			var loaded = load(path)
			if loaded is Texture2D:
				tex = loaded
	if tex != null:
		slot.icon = tex
		slot.expand_icon = true
		slot.add_theme_constant_override("icon_max_width", 40)
	else:
		slot.text = "?"

	var qty := Label.new()
	qty.text = str(count)
	qty.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	qty.offset_left = -30
	qty.offset_top = -22
	qty.offset_right = -2
	qty.offset_bottom = 0
	qty.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	qty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## Larger badge; may overlap icon art (intended).
	_Ui.apply_label(qty, 18, Color("fff4d4"))
	slot.add_child(qty)

	var captured := item_id
	slot.pressed.connect(func(): _show_item_popup(captured))
	## Quality tint
	var qcol: Color = _GameData.quality_frame(item_id)
	if qcol.a > 0.0:
		var tint := StyleBoxFlat.new()
		tint.bg_color = qcol
		tint.border_color = Color("e6c36a")
		tint.set_border_width_all(2)
		tint.set_corner_radius_all(4)
		tint.set_content_margin_all(4)
		slot.add_theme_stylebox_override("normal", tint)
		slot.add_theme_stylebox_override("hover", tint)
		slot.add_theme_stylebox_override("pressed", tint)
	return slot


func _refresh_abandon() -> void:
	var can := false
	if _selected != "":
		var def: Dictionary = _GameData.quest_by_id(_selected)
		can = (
			_Quest.quest_status(_selected) == _Quest.STATUS_ACTIVE
			and bool(def.get("abandonable", false))
		)
	_btn_abandon.disabled = not can
	_btn_abandon.visible = _tab == Tab.ACTIVE


func _on_abandon_pressed() -> void:
	if _selected == "":
		return
	_show_confirm()


func _build_confirm() -> void:
	_confirm_layer = Control.new()
	_confirm_layer.visible = false
	_confirm_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_confirm_layer)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.5)
	_confirm_layer.add_child(dim)
	var box := Panel.new()
	box.position = Vector2(400, 240)
	box.size = Vector2(480, 220)
	box.add_theme_stylebox_override("panel", _Ui.panel_style(Color("2a1c10"), Color("e6c36a")))
	_confirm_layer.add_child(box)
	var title := Label.new()
	title.name = "ConfirmTitle"
	title.text = "确认放弃？"
	title.position = Vector2(24, 20)
	_Ui.apply_label(title, 22, Color("e6c36a"))
	box.add_child(title)
	var body := Label.new()
	body.name = "ConfirmBody"
	body.text = ""
	body.position = Vector2(24, 64)
	body.size = Vector2(432, 80)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_Ui.apply_label(body, 16, Color(0.85, 0.78, 0.65))
	box.add_child(body)
	var cancel := Button.new()
	cancel.text = "取消"
	cancel.position = Vector2(24, 156)
	cancel.size = Vector2(180, 44)
	cancel.focus_mode = Control.FOCUS_NONE
	_Ui.apply_button(cancel)
	cancel.pressed.connect(_hide_confirm)
	box.add_child(cancel)
	var ok := Button.new()
	ok.text = "确认放弃"
	ok.position = Vector2(260, 156)
	ok.size = Vector2(180, 44)
	ok.focus_mode = Control.FOCUS_NONE
	_Ui.apply_button(ok)
	ok.pressed.connect(_confirm_abandon)
	box.add_child(ok)


func _show_confirm() -> void:
	var def: Dictionary = _GameData.quest_by_id(_selected)
	var name := _GameData.quest_text(str(def.get("name_key", "")))
	if name == "":
		name = _selected
	var body: Label = _confirm_layer.find_child("ConfirmBody", true, false) as Label
	if body:
		body.text = "确定要放弃任务「%s」吗？放弃后进度将清除，需要重新接取。" % name
	_confirm_layer.visible = true


func _hide_confirm() -> void:
	if _confirm_layer:
		_confirm_layer.visible = false


func _confirm_abandon() -> void:
	var qid := _selected
	_hide_confirm()
	if qid == "":
		return
	if Game.abandon_quest(qid):
		_selected = ""
		_rebuild_all()


func _build_item_popup() -> void:
	_item_popup = Control.new()
	_item_popup.visible = false
	_item_popup.set_anchors_preset(Control.PRESET_FULL_RECT)
	_item_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_item_popup)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.5)
	_item_popup.add_child(dim)
	var box := Panel.new()
	box.name = "ItemBox"
	box.position = Vector2(400, 200)
	box.size = Vector2(480, 260)
	box.add_theme_stylebox_override("panel", _Ui.panel_style(Color("2a1c10"), Color("e6c36a")))
	_item_popup.add_child(box)
	var title := Label.new()
	title.name = "ItemTitle"
	title.position = Vector2(24, 18)
	_Ui.apply_label(title, 22, Color("e6c36a"))
	box.add_child(title)
	var icon := TextureRect.new()
	icon.name = "ItemIcon"
	icon.position = Vector2(24, 60)
	icon.size = Vector2(64, 64)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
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
	close.pressed.connect(_hide_item_popup)
	box.add_child(close)


func _show_item_popup(item_id: String) -> void:
	var def: Dictionary = _GameData.item_by_id(item_id)
	var title: Label = _item_popup.find_child("ItemTitle", true, false) as Label
	var body: Label = _item_popup.find_child("ItemBody", true, false) as Label
	var icon: TextureRect = _item_popup.find_child("ItemIcon", true, false) as TextureRect
	var name := str(def.get("name", item_id))
	if title:
		title.text = name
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
	var meta := "售价 %d 金币" % int(def.get("price", 0))
	if body:
		body.text = desc if desc != "" else "（暂无说明）"
		body.text += "\n\n" + meta
	if icon:
		icon.texture = null
		var path := _GameData.icon_path(item_id)
		if path != "" and FileAccess.file_exists(path):
			var img := Image.load_from_file(ProjectSettings.globalize_path(path))
			if img:
				icon.texture = ImageTexture.create_from_image(img)
		elif path != "" and ResourceLoader.exists(path):
			var loaded = load(path)
			if loaded is Texture2D:
				icon.texture = loaded
	_item_popup.visible = true


func _hide_item_popup() -> void:
	if _item_popup:
		_item_popup.visible = false

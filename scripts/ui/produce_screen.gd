extends CanvasLayer
## Production desk. Phase 1 is synthesis only. Forge and alchemy tabs stay closed.


const _Ui = preload("res://scripts/ui/ui_style.gd")
const _Nav = preload("res://scripts/ui/ui_nav.gd")
const _GameData = preload("res://scripts/data/game_data.gd")
const _Craft = preload("res://scripts/craft/craft_rules.gd")

const VIEW_W := 1280.0
const VIEW_H := 720.0

enum Page { SYNTH, FORGE, ALCHEMY }

var _root: Control
var _panel: Panel
var _page: int = Page.SYNTH
var _tab_buttons: Array = []
var _synth_root: Control
var _locked_label: Label
var _list_box: VBoxContainer
var _mat_row: HBoxContainer
var _result_box: VBoxContainer
var _qty_label: Label
var _craft_btn: Button
var _minus_btn: Button
var _plus_btn: Button
var _note: Label
var _confirm: Control
var _confirm_body: Label
var _list_nav := _Nav.new()
var _recipe_id: String = ""
var _qty: int = 1
var _plan: Dictionary = {}


func _ready() -> void:
	layer = 33
	visible = false
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_build()
	Game.menu_screen_open.connect(_on_open)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	## The shared item-gain popup sits above this desk and owns confirm / cancel.
	if Game.item_gain_open:
		return
	if _confirm != null and _confirm.visible:
		if _Nav.pressed_back(event):
			_hide_confirm()
			get_viewport().set_input_as_handled()
		elif _Nav.pressed_accept(event):
			_accept_craft()
			get_viewport().set_input_as_handled()
		return
	if _Nav.pressed_back(event):
		_close()
		get_viewport().set_input_as_handled()
		return
	if _page != Page.SYNTH:
		return
	if _list_nav.handle_vertical(event):
		get_viewport().set_input_as_handled()
		return
	if _Nav.pressed_left(event):
		_adjust_qty(-1)
		get_viewport().set_input_as_handled()
	elif _Nav.pressed_right(event):
		_adjust_qty(1)
		get_viewport().set_input_as_handled()
	elif _Nav.pressed_accept(event):
		_ask_craft()
		get_viewport().set_input_as_handled()


func _on_open(kind: String) -> void:
	if kind != "produce":
		visible = false
		_root.visible = false
		_hide_confirm()
		return
	visible = true
	_root.visible = true
	_page = Page.SYNTH
	_recipe_id = ""
	_qty = 1
	_note.text = ""
	_hide_confirm()
	_apply_page()
	_rebuild_list()


func _close() -> void:
	_hide_confirm()
	visible = false
	_root.visible = false
	_list_nav.clear()
	Game.close_menu_screen()


func _build() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.015, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)

	_panel = Panel.new()
	_panel.position = Vector2(28, 20)
	_panel.size = Vector2(VIEW_W - 56, VIEW_H - 40)
	_panel.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.10, 0.07, 0.05, 0.96), Color("e6c36a")))
	_root.add_child(_panel)

	var title := Label.new()
	title.text = "生产"
	title.position = Vector2(16, 12)
	title.size = Vector2(240, 40)
	_Ui.apply_label(title, 30)
	_panel.add_child(title)
	_Ui.add_close_x(_panel, _close, 48.0, 12.0)

	var tab_names := ["合成", "锻造", "炼金"]
	for i in tab_names.size():
		var b := Button.new()
		b.text = tab_names[i]
		b.position = Vector2(16 + i * 150, 60)
		b.size = Vector2(140, 44)
		b.focus_mode = Control.FOCUS_NONE
		_Ui.apply_button(b)
		var page := i
		b.pressed.connect(func(): _set_page(page))
		_panel.add_child(b)
		_tab_buttons.append(b)

	_synth_root = Control.new()
	_synth_root.position = Vector2(16, 116)
	_synth_root.size = Vector2(_panel.size.x - 32, 500)
	_panel.add_child(_synth_root)
	_build_synth(_synth_root)

	_locked_label = Label.new()
	_locked_label.position = Vector2(16, 280)
	_locked_label.size = Vector2(_panel.size.x - 32, 40)
	_locked_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_locked_label.visible = false
	_Ui.apply_label(_locked_label, 22, Color("c4a882"))
	_panel.add_child(_locked_label)

	_note = Label.new()
	_note.position = Vector2(16, _panel.size.y - 40)
	_note.size = Vector2(_panel.size.x - 32, 28)
	_Ui.apply_label(_note, 16, Color("e6c36a"))
	_panel.add_child(_note)
	_build_confirm()


func _build_synth(host: Control) -> void:
	var left := _column(Vector2(0, 0), Vector2(320, 500))
	host.add_child(left)
	var left_title := _heading(left, "配方")
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(10, 44)
	scroll.size = Vector2(300, 446)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 4)
	scroll.add_child(_list_box)
	left_title.visible = true

	var mid := _column(Vector2(332, 0), Vector2(440, 500))
	host.add_child(mid)
	_heading(mid, "消耗材料")
	_mat_row = HBoxContainer.new()
	_mat_row.position = Vector2(10, 52)
	_mat_row.size = Vector2(420, 180)
	_mat_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_mat_row.add_theme_constant_override("separation", 28)
	mid.add_child(_mat_row)

	var qty_name := Label.new()
	qty_name.text = "合成数量"
	qty_name.position = Vector2(10, 250)
	qty_name.size = Vector2(420, 28)
	qty_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_Ui.apply_label(qty_name, 18, Color("e6c36a"))
	mid.add_child(qty_name)

	_minus_btn = _step_button("−", Vector2(154, 284))
	_plus_btn = _step_button("+", Vector2(274, 284))
	mid.add_child(_minus_btn)
	mid.add_child(_plus_btn)
	_minus_btn.pressed.connect(func(): _adjust_qty(-1))
	_plus_btn.pressed.connect(func(): _adjust_qty(1))
	var qty_box := Panel.new()
	qty_box.position = Vector2(206, 284)
	qty_box.size = Vector2(68, 44)
	qty_box.add_theme_stylebox_override("panel", _Ui.panel_style(Color("1a120c"), Color("e6c36a")))
	mid.add_child(qty_box)
	_qty_label = Label.new()
	_qty_label.position = Vector2(206, 284)
	_qty_label.size = Vector2(68, 44)
	_qty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_qty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_Ui.apply_label(_qty_label, 26)
	mid.add_child(_qty_label)

	_craft_btn = Button.new()
	_craft_btn.text = "合成"
	_craft_btn.position = Vector2(110, 372)
	_craft_btn.size = Vector2(220, 52)
	_craft_btn.focus_mode = Control.FOCUS_NONE
	_Ui.apply_button(_craft_btn)
	_craft_btn.pressed.connect(_ask_craft)
	mid.add_child(_craft_btn)

	var right := _column(Vector2(784, 0), Vector2(408, 500))
	host.add_child(right)
	_heading(right, "本次结果")
	_result_box = VBoxContainer.new()
	_result_box.position = Vector2(14, 48)
	_result_box.size = Vector2(380, 430)
	_result_box.add_theme_constant_override("separation", 6)
	right.add_child(_result_box)


func _column(pos: Vector2, size: Vector2) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = size
	p.add_theme_stylebox_override("panel", _Ui.panel_style(Color("2a1c10"), Color("e6c36a")))
	return p


func _heading(parent: Control, text: String) -> Label:
	var lab := Label.new()
	lab.text = text
	lab.position = Vector2(10, 8)
	lab.size = Vector2(parent.size.x - 20, 30)
	_Ui.apply_label(lab, 22, Color("e6c36a"))
	parent.add_child(lab)
	return lab


func _step_button(text: String, pos: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = Vector2(52, 44)
	b.focus_mode = Control.FOCUS_NONE
	_Ui.apply_button(b)
	return b


func _build_confirm() -> void:
	_confirm = Control.new()
	_confirm.visible = false
	_confirm.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_confirm)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.02, 0.015, 0.62)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirm.add_child(shade)
	var box := Panel.new()
	box.position = Vector2(330, 180)
	box.size = Vector2(620, 340)
	box.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.10, 0.07, 0.05, 0.98), Color("e6c36a")))
	_confirm.add_child(box)
	var title := Label.new()
	title.text = "合成无法撤销，确定要合成吗？"
	title.position = Vector2(24, 22)
	title.size = Vector2(572, 64)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_Ui.apply_label(title, 22)
	box.add_child(title)
	_confirm_body = Label.new()
	_confirm_body.position = Vector2(24, 96)
	_confirm_body.size = Vector2(572, 150)
	_confirm_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_Ui.apply_label(_confirm_body, 18, Color("c4a882"))
	box.add_child(_confirm_body)
	var no := Button.new()
	no.text = "放弃"
	no.position = Vector2(70, 260)
	no.size = Vector2(200, 52)
	no.focus_mode = Control.FOCUS_NONE
	_Ui.apply_button(no)
	no.pressed.connect(_hide_confirm)
	box.add_child(no)
	var yes := Button.new()
	yes.text = "确定"
	yes.position = Vector2(350, 260)
	yes.size = Vector2(200, 52)
	yes.focus_mode = Control.FOCUS_NONE
	_Ui.apply_button(yes)
	yes.pressed.connect(_accept_craft)
	box.add_child(yes)


func _set_page(page: int) -> void:
	_page = page
	_hide_confirm()
	_apply_page()
	if _page == Page.SYNTH:
		_rebuild_list()


func _apply_page() -> void:
	for i in _tab_buttons.size():
		var b: Button = _tab_buttons[i]
		var on := i == _page
		b.add_theme_stylebox_override("normal", _Ui.button_style(on))
		b.add_theme_stylebox_override("hover", _Ui.button_style(true))
		b.add_theme_stylebox_override("pressed", _Ui.button_style(true))
	_synth_root.visible = _page == Page.SYNTH
	_locked_label.visible = _page != Page.SYNTH
	if _page == Page.FORGE:
		_locked_label.text = "锻造稍后开放。"
	elif _page == Page.ALCHEMY:
		_locked_label.text = "炼金稍后开放。"


func _public_recipes() -> Array:
	var out: Array = []
	for row in _GameData.craft_recipes():
		if typeof(row) == TYPE_DICTIONARY and not bool(row.get("hidden", false)):
			out.append(row)
	return out


func _rebuild_list() -> void:
	for c in _list_box.get_children():
		_list_box.remove_child(c)
		c.free()
	_list_nav.clear()
	_list_nav.on_change = _on_list_cursor
	var rows := _public_recipes()
	if rows.is_empty():
		var empty := Label.new()
		empty.text = "还没有配方。"
		_Ui.apply_label(empty, 18, Color("c4a882"))
		_list_box.add_child(empty)
		_recipe_id = ""
		_refresh_detail()
		return
	var keep := 0
	for i in rows.size():
		var row: Dictionary = rows[i]
		var rid := str(row.get("id", ""))
		if rid == _recipe_id:
			keep = i
		var btn := Button.new()
		btn.text = _item_name(str(row.get("output", "")))
		btn.custom_minimum_size = Vector2(280, 30)
		btn.focus_mode = Control.FOCUS_NONE
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_Ui.apply_button(btn)
		btn.add_theme_font_size_override("font_size", 18)
		var pick := rid
		btn.pressed.connect(func(): _select_recipe(pick))
		_list_box.add_child(btn)
		_list_nav.add(btn, func(): _select_recipe(pick), pick)
	_list_nav.set_cursor(keep)


func _on_list_cursor(idx: int) -> void:
	_select_recipe(str(_list_nav.data_at(idx)))


func _select_recipe(recipe_id: String) -> void:
	if recipe_id == "":
		return
	if recipe_id != _recipe_id:
		_recipe_id = recipe_id
		_qty = 1
	_refresh_detail()


func _adjust_qty(delta: int) -> void:
	var batch := int(_plan.get("max_batch", 0))
	if batch < 1:
		return
	_qty = clampi(_qty + delta, 1, batch)
	_refresh_detail()


func _refresh_detail() -> void:
	_plan = {}
	if _recipe_id != "":
		_plan = _Craft.plan(_GameData.craft_recipes(), _recipe_id, Game.craft_owned())
	var batch := int(_plan.get("max_batch", 0))
	if batch >= 1:
		_qty = clampi(_qty, 1, batch)
	else:
		_qty = 1
	_fill_materials()
	_fill_result(batch)
	_qty_label.text = str(_qty)
	_minus_btn.disabled = batch < 1 or _qty <= 1
	_plus_btn.disabled = batch < 1 or _qty >= batch
	_craft_btn.disabled = batch < 1


func _fill_materials() -> void:
	for c in _mat_row.get_children():
		_mat_row.remove_child(c)
		c.free()
	var mats: Array = _plan.get("materials", [])
	if mats.is_empty():
		return
	for mat in mats:
		if typeof(mat) != TYPE_DICTIONARY:
			continue
		var iid := str(mat.get("id", ""))
		var need := int(mat.get("count", 1))
		var have := int(mat.get("have", 0))
		var enough := have >= need
		var slot := VBoxContainer.new()
		slot.custom_minimum_size = Vector2(120, 0)
		slot.alignment = BoxContainer.ALIGNMENT_CENTER
		slot.add_theme_constant_override("separation", 6)
		var frame := Panel.new()
		frame.custom_minimum_size = Vector2(96, 96)
		frame.add_theme_stylebox_override("panel", _Ui.panel_style(Color("1a120c"), Color("e6c36a") if enough else Color("6a5a48")))
		slot.add_child(frame)
		var bg := ColorRect.new()
		bg.position = Vector2(6, 6)
		bg.size = Vector2(84, 84)
		bg.color = _GameData.quality_frame(iid)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(bg)
		var icon_path := _GameData.icon_path(iid)
		if icon_path != "":
			var icon := TextureRect.new()
			icon.texture = load(icon_path)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icon.position = Vector2(10, 10)
			icon.size = Vector2(76, 76)
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			frame.add_child(icon)
		if not enough:
			slot.modulate = Color(0.45, 0.45, 0.45)
		var name := Label.new()
		name.text = _item_name(iid)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_Ui.apply_label(name, 16, Color("f6e7c1") if enough else Color("8a7a68"))
		slot.add_child(name)
		_mat_row.add_child(slot)


func _fill_result(batch: int) -> void:
	for c in _result_box.get_children():
		_result_box.remove_child(c)
		c.free()
	if _plan.is_empty() or str(_plan.get("output", "")) == "":
		return
	_add_result("消耗", Color("e6c36a"))
	var times := _qty if batch >= 1 else 1
	for mat in _plan.get("materials", []):
		if typeof(mat) != TYPE_DICTIONARY:
			continue
		var need := int(mat.get("count", 1)) * times
		var line := "%s ×%d" % [_item_name(str(mat.get("id", ""))), need]
		var enough := int(mat.get("have", 0)) >= int(mat.get("count", 1))
		_add_result(line, Color("f6e7c1") if enough else Color("8a7a68"))
	_add_result("获得", Color("e6c36a"))
	var chance := int(_plan.get("chance", 0))
	var out_name := _item_name(str(_plan.get("output", "")))
	if chance >= 100:
		_add_result("%s ×%d" % [out_name, times], Color("f6e7c1"))
	else:
		_add_result("%s，每份 %d%%" % [out_name, chance], Color("f6e7c1"))
	var hidden_chance := int(_plan.get("hidden_chance", 0))
	if hidden_chance > 0 and batch >= 1:
		_add_result("%d%%可获得额外道具" % hidden_chance, Color("f6e7c1"))


func _add_result(text: String, color: Color) -> void:
	var lab := Label.new()
	lab.text = text
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_Ui.apply_label(lab, 18, color)
	_result_box.add_child(lab)


func _ask_craft() -> void:
	if int(_plan.get("max_batch", 0)) < 1 or _recipe_id == "":
		return
	var lines: PackedStringArray = []
	lines.append("消耗")
	for mat in _plan.get("materials", []):
		if typeof(mat) != TYPE_DICTIONARY:
			continue
		var n := int(mat.get("count", 1)) * _qty
		lines.append("%s ×%d" % [_item_name(str(mat.get("id", ""))), n])
	var chance := int(_plan.get("chance", 0))
	var out_name := _item_name(str(_plan.get("output", "")))
	if chance >= 100:
		lines.append("获得 %s ×%d" % [out_name, _qty])
	else:
		lines.append("获得 %s，每份 %d%%" % [out_name, chance])
	var hidden_chance := int(_plan.get("hidden_chance", 0))
	if hidden_chance > 0:
		lines.append("%d%%可获得额外道具" % hidden_chance)
	_confirm_body.text = "\n".join(lines)
	_confirm.visible = true


func _hide_confirm() -> void:
	if _confirm != null:
		_confirm.visible = false


func _accept_craft() -> void:
	_hide_confirm()
	var result: Dictionary = Game.perform_craft(_recipe_id, _qty)
	if not bool(result.get("ok", false)):
		_note.text = str(result.get("reason", "不能合成。"))
		_refresh_detail()
		return
	var entries := _gain_entries(result)
	_note.text = ""
	_qty = 1
	_refresh_detail()
	if entries.is_empty():
		_note.text = "没有获得道具。"
	else:
		Game.show_item_gains(entries)


func _gain_entries(result: Dictionary) -> Array:
	var merged := {}
	for bag_name in ["got", "extra"]:
		var bag = result.get(bag_name, {})
		if typeof(bag) != TYPE_DICTIONARY:
			continue
		for key in bag.keys():
			var n := int(bag[key])
			if n <= 0:
				continue
			merged[str(key)] = int(merged.get(str(key), 0)) + n
	var entries: Array = []
	for key in merged.keys():
		entries.append({"id": str(key), "count": int(merged[key])})
	return entries


func _item_name(item_id: String) -> String:
	var row := _GameData.item_by_id(item_id)
	var name := str(row.get("name", ""))
	return name if name != "" else item_id

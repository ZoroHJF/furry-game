extends CanvasLayer
## Field sub-screens: bag / party / gear / skills / shop. Direction keys + Z globally.

const _Ui = preload("res://scripts/ui/ui_style.gd")
const _Art = preload("res://scripts/presentation/art_catalog.gd")
const _GameData = preload("res://scripts/data/game_data.gd")
const _Nav = preload("res://scripts/ui/ui_nav.gd")
const _ActorVisual = preload("res://scripts/presentation/actor_visual.gd")

enum Kind { NONE, BAG, PARTY, GEAR, SKILLS, SHOP }

var _kind: int = Kind.NONE
var _root: Control
var _note: Label
var _nav = _Nav.new()
var _host: Panel

# Bag
var _bag_tab: int = 1
var _bag_aim: String = ""
var _bag_detail_body: Label
var _bag_detail_title: Label
var _bag_icon: TextureRect
var _bag_icon_bg: ColorRect

# Party
var _party_member: int = 0
var _party_cursor: int = 0
var _party_page: String = "main"
var _party_note: String = ""
var _party_notice: Control

# Gear
var _gear_who: String = "zoro"
var _gear_tab: int = 1
var _gear_note: String = ""
var _gear_pop: Control
var _gear_pop_detail: bool = false ## true = equipment detail (nav buttons); false = skill popup

# Skills
var _skill_aim: String = ""
var _skill_note: String = ""

# Shop
var _shop_kind: String = "shop" # shop | equip | church
var _shop_page: String = "root" # root | buy | sell | revive
var _shop_note: String = ""
var _shop_cursor: int = 0
var _shop_icon: TextureRect
var _shop_icon_bg: ColorRect
var _shop_detail_title: Label
var _shop_detail_body: Label
var _shop_pop: Control
var _shop_pop_mode: String = "" # qty | confirm
var _shop_dialog: bool = false
var _buy_id: String = ""
var _buy_qty: int = 1
var _buy_max: int = 1
var _qty_value_label: Label
var _qty_meta_label: Label


func _ready() -> void:
	layer = 31
	_build()
	visible = false
	_root.visible = false
	Game.menu_screen_open.connect(_on_open)
	Game.dialog_closed.connect(_on_shop_dialog_closed)


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.015, 0.55)
	_root.add_child(dim)
	_note = Label.new()
	_note.position = Vector2(48, 640)
	_note.size = Vector2(900, 28)
	_Ui.apply_label(_note, 18, Color("e6c36a"))
	_root.add_child(_note)


func _on_open(kind: String) -> void:
	match kind:
		"bag":
			_kind = Kind.BAG
			_bag_aim = ""
			_open_bag()
		"party":
			_kind = Kind.PARTY
			_party_page = "main"
			_party_member = 0
			_party_cursor = 0
			_party_note = ""
			_refresh_party()
		"gear":
			_kind = Kind.GEAR
			_open_gear()
		"skills":
			_kind = Kind.SKILLS
			_skill_aim = ""
			_skill_note = ""
			_refresh_skills()
		"shop":
			_kind = Kind.SHOP
			_shop_kind = "shop"
			_shop_page = "root"
			_shop_note = Game.shop_line if Game.shop_line != "" else "欢迎光临。买药和技能书找我。"
			_shop_cursor = 0
			_refresh_shop()
		"equip_shop":
			_kind = Kind.SHOP
			_shop_kind = "equip"
			_shop_page = "root"
			_shop_note = Game.shop_line if Game.shop_line != "" else "要看兵器就跟我说。"
			_shop_cursor = 0
			_refresh_shop()
		"church":
			_kind = Kind.SHOP
			_shop_kind = "church"
			_shop_page = "root"
			_shop_note = Game.shop_line if Game.shop_line != "" else "需要休息或复活同伴的时候来找我。"
			_shop_cursor = 0
			_refresh_shop()
		"produce":
			_kind = Kind.NONE
			visible = false
			if _root != null:
				_root.visible = false
			return
		_:
			_kind = Kind.NONE
			return
	visible = true
	_root.visible = true


func _clear_host() -> void:
	_nav.clear()
	for child in _root.get_children():
		if child == _note:
			continue
		if child is ColorRect:
			continue
		child.queue_free()
	_host = null
	_gear_pop = null
	_gear_pop_detail = false
	_shop_pop = null
	_shop_pop_mode = ""
	_qty_value_label = null
	_qty_meta_label = null
	_shop_icon = null
	_shop_detail_title = null
	_shop_detail_body = null


func _close_to_menu() -> void:
	_kind = Kind.NONE
	_clear_host()
	visible = false
	_root.visible = false
	_note.text = ""
	Game.close_menu_screen()


func _close_field() -> void:
	## Shop/church opened from map: close fully back to field.
	_shop_dialog = false
	_kind = Kind.NONE
	_clear_host()
	visible = false
	_root.visible = false
	_note.text = ""
	Game.menu_open = false
	Game.close_menu_screen()


func _from_field_shop() -> bool:
	return _kind == Kind.SHOP


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if Game.dialog_open:
		if _Nav.pressed_accept(event):
			Game.dialog_advance()
			get_viewport().set_input_as_handled()
		return
	if _party_notice != null and is_instance_valid(_party_notice):
		if _Nav.pressed_accept(event) or _Nav.pressed_back(event):
			_close_party_notice()
			get_viewport().set_input_as_handled()
		return
	if _Nav.pressed_back(event):
		_on_back()
		get_viewport().set_input_as_handled()
		return
	if _shop_pop != null and is_instance_valid(_shop_pop):
		if _shop_pop_mode == "qty":
			if _Nav.pressed_left(event):
				_adjust_buy_qty(-1)
				get_viewport().set_input_as_handled()
				return
			if _Nav.pressed_right(event):
				_adjust_buy_qty(1)
				get_viewport().set_input_as_handled()
				return
			if _nav.handle_vertical(event):
				get_viewport().set_input_as_handled()
			return
		# confirm: side-by-side 确认/取消
		if _nav.handle_horizontal(event):
			get_viewport().set_input_as_handled()
		return
	if _gear_pop != null and is_instance_valid(_gear_pop):
		if _gear_pop_detail:
			if _nav.handle_vertical(event):
				get_viewport().set_input_as_handled()
			return
		if _Nav.pressed_accept(event):
			_on_back()
			get_viewport().set_input_as_handled()
		return
	if _kind == Kind.BAG and _bag_aim == "":
		if _Nav.pressed_left(event):
			_bag_tab = posmod(_bag_tab - 1, _GameData.bag_tabs().size())
			_open_bag()
			get_viewport().set_input_as_handled()
			return
		if _Nav.pressed_right(event):
			_bag_tab = posmod(_bag_tab + 1, _GameData.bag_tabs().size())
			_open_bag()
			get_viewport().set_input_as_handled()
			return
	if _kind == Kind.GEAR:
		if _Nav.pressed_left(event) or _Nav.pressed_right(event):
			var tabs: Array = _GameData.gear_tabs()
			_gear_tab = posmod(_gear_tab + (1 if _Nav.pressed_right(event) else -1), tabs.size())
			_refresh_gear()
			get_viewport().set_input_as_handled()
			return
	if _nav.handle_vertical(event):
		get_viewport().set_input_as_handled()


func _on_back() -> void:
	if _shop_pop != null and is_instance_valid(_shop_pop):
		_close_shop_pop()
		return
	if _gear_pop != null and is_instance_valid(_gear_pop):
		_close_gear_pop(_gear_pop_detail and _kind == Kind.GEAR)
		return
	if _kind == Kind.BAG and _bag_aim != "":
		_bag_aim = ""
		_note.text = ""
		_open_bag()
		return
	if _kind == Kind.PARTY and _party_page == "skills":
		_party_page = "main"
		_party_note = ""
		_refresh_party()
		return
	if _kind == Kind.SKILLS and _skill_aim != "":
		_skill_aim = ""
		_refresh_skills()
		return
	if _kind == Kind.SHOP and _shop_page != "root":
		_shop_page = "root"
		_shop_note = ""
		_shop_cursor = 0
		_refresh_shop()
		return
	if _kind == Kind.SHOP:
		_close_field()
		return
	_close_to_menu()


func _panel(x: float, y: float, w: float, h: float, alpha: float = 0.92) -> Panel:
	var p := Panel.new()
	p.position = Vector2(x, y)
	p.size = Vector2(w, h)
	p.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.16, 0.11, 0.07, alpha), Color("e6c36a")))
	_root.add_child(p)
	_host = p
	return p


func _btn(parent: Control, text: String, x: float, y: float, w: float, h: float, act: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = Vector2(x, y)
	b.size = Vector2(w, h)
	b.focus_mode = Control.FOCUS_ALL
	_Ui.apply_button(b)
	b.pressed.connect(act)
	parent.add_child(b)
	_nav.add(b, act)
	return b


## Panel top-right ×; default act matches keyboard X (`_on_back`).
func _add_close_x(parent: Control, on_press: Callable = Callable()) -> Button:
	var act: Callable = on_press if on_press.is_valid() else _on_back
	return _Ui.add_close_x(parent, act)


func _label(parent: Control, text: String, x: float, y: float, w: float, h: float, size: int = 20, color: Color = Color("f6e7c1")) -> Label:
	var l := Label.new()
	l.text = text
	l.position = Vector2(x, y)
	l.size = Vector2(w, h)
	l.clip_text = true
	_Ui.apply_label(l, size, color)
	parent.add_child(l)
	return l


func _quality_icon_bg(parent: Control, x: float, y: float, w: float, h: float, key: String = "") -> ColorRect:
	## Color frame behind item/gear icons. Quality 2–5 tint; 1 uses dark brown.
	var bg := ColorRect.new()
	bg.position = Vector2(x, y)
	bg.size = Vector2(w, h)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.color = _GameData.quality_frame(key) if key != "" else Color(26.0 / 255.0, 18.0 / 255.0, 12.0 / 255.0, 0.55)
	parent.add_child(bg)
	return bg


func _set_quality_icon_bg(bg: ColorRect, key: String) -> void:
	if bg == null or not is_instance_valid(bg):
		return
	bg.color = _GameData.quality_frame(key) if key != "" else Color(26.0 / 255.0, 18.0 / 255.0, 12.0 / 255.0, 0.55)


func _add_portrait(parent: Control, id: String, x: float, y: float, size: float, card_face: bool = false) -> void:
	var frame := ColorRect.new()
	frame.color = Color("e6c36a")
	frame.position = Vector2(x, y)
	frame.size = Vector2(size, size)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(frame)
	var inner := ColorRect.new()
	inner.color = Color("2a1c10")
	inner.position = Vector2(2, 2)
	inner.size = Vector2(size - 4, size - 4)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(inner)
	var tex := TextureRect.new()
	var card_path := _Art.card_avatar_path(id) if card_face else ""
	if card_path != "":
		tex.texture = _Art.load_texture(card_path)
		tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	else:
		tex.texture = _ActorVisual.bust_atlas_for(id)
		tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_SCALE
	tex.position = Vector2(3, 3)
	tex.size = Vector2(size - 6, size - 6)
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(tex)


func _dash(v: String) -> String:
	return "—" if v.is_empty() else v


# ---------- Bag ----------

func _open_bag() -> void:
	_clear_host()
	var bg := _panel(40, 24, 1200, 672, 0.68)
	var tabs: Array = _GameData.bag_tabs()
	var left_x := 28.0
	var left_w := 700.0
	var tw := floorf(left_w / float(tabs.size()))
	for i in tabs.size():
		var t: Dictionary = tabs[i]
		var b := Button.new()
		b.text = str(t.label)
		b.position = Vector2(left_x + float(i) * tw, 28)
		b.size = Vector2(tw - 6.0, 40)
		_Ui.apply_button(b)
		if i == _bag_tab:
			b.add_theme_stylebox_override("normal", _Ui.button_style(true))
		var idx: int = i
		b.pressed.connect(func():
			if _bag_aim != "":
				return
			_bag_tab = idx
			_open_bag()
		)
		bg.add_child(b)

	var sep := ColorRect.new()
	sep.color = Color("e6c36a")
	sep.position = Vector2(744, 28)
	sep.size = Vector2(3, 600)
	bg.add_child(sep)

	_bag_icon_bg = _quality_icon_bg(bg, 784, 56, 96, 96)
	_bag_icon = TextureRect.new()
	_bag_icon.position = Vector2(784, 56)
	_bag_icon.size = Vector2(96, 96)
	_bag_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bag_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_bag_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.add_child(_bag_icon)
	_bag_detail_title = _label(bg, "", 900, 64, 280, 36, 24, Color("e6c36a"))
	_bag_detail_body = _label(bg, "选择一个道具查看详情。", 784, 180, 380, 400, 20, Color("c4a882"))
	_bag_detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var list := VBoxContainer.new()
	list.position = Vector2(left_x, 88)
	list.size = Vector2(left_w - 16, 480)
	list.add_theme_constant_override("separation", 6)
	bg.add_child(list)

	if _bag_aim != "":
		var aim_def: Dictionary = _GameData.item_by_id(_bag_aim)
		_label(bg, "把%s用在谁身上？" % str(aim_def.get("name", "道具")), left_x, 72, left_w, 28, 20, Color("e6c36a"))
		list.position.y = 108
		for id in Game.roster_ids():
			var m: Dictionary = Game.member(id)
			var sheet: Dictionary = Game.combat_sheet(id)
			var dead: bool = int(m.get("hp", 0)) <= 0
			var row := Button.new()
			row.text = ("%s  已死亡" % m.name) if dead else ("%s  HP %d/%d" % [m.name, m.hp, sheet.max_hp])
			row.custom_minimum_size = Vector2(left_w - 16, 52)
			_Ui.apply_button(row)
			var tid: String = str(id)
			var act := func(): _use_bag_on(tid)
			row.pressed.connect(act)
			list.add_child(row)
			_nav.add(row, act)
		_show_bag_detail(_bag_aim)
	else:
		var cat := str(tabs[_bag_tab].id)
		var rows: Array = Game.bag_entries_for(cat)
		if rows.is_empty():
			_label(bg, "没有这类道具。", left_x + 12, 120, 400, 28, 22, Color("c4a882"))
		for row_data in rows:
			var key := str(row_data.key)
			var row_def: Dictionary = row_data.def
			var count := int(row_data.count)
			var b2 := Button.new()
			var label_name := str(row_def.name)
			if count > 1:
				label_name += " x%d" % count
			## Empty button text; name left / price right via child labels.
			b2.text = ""
			b2.custom_minimum_size = Vector2(left_w - 16, 46)
			_Ui.apply_button(b2)
			var name_l := Label.new()
			name_l.text = label_name
			name_l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			name_l.offset_left = 14
			name_l.offset_right = -110
			name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			name_l.clip_text = true
			name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_Ui.apply_label(name_l, 20)
			b2.add_child(name_l)
			var price_l := Label.new()
			price_l.text = "%d金币" % int(row_def.get("price", 0))
			price_l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			price_l.offset_left = 14
			price_l.offset_right = -14
			price_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			price_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			price_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_Ui.apply_label(price_l, 20)
			b2.add_child(price_l)
			var k: String = key
			var act2 := func(): _on_bag_item(k)
			b2.pressed.connect(act2)
			list.add_child(b2)
			_nav.add(b2, act2, {"key": k})
		_nav.on_change = func(i: int):
			var data = _nav.data_at(i)
			if typeof(data) == TYPE_DICTIONARY and str(data.get("key", "")) != "":
				_show_bag_detail(str(data.key))
	_add_close_x(bg)
	_nav.set_cursor(0)
	if _bag_aim == "" and _nav.size() > 0:
		var first = _nav.data_at(0)
		if typeof(first) == TYPE_DICTIONARY and str(first.get("key", "")) != "":
			_show_bag_detail(str(first.key))
	_note.text = "左右切换分类，上下选择，Z 确定；右上角 × 或键盘 X 关闭。"


func _show_bag_detail(key: String) -> void:
	if _bag_icon == null or _bag_detail_title == null or _bag_detail_body == null:
		return
	var item_def: Dictionary = _GameData.item_by_id(key)
	if item_def.is_empty():
		return
	var path: String = _GameData.icon_path(key)
	_bag_icon.texture = load(path) if path != "" else null
	_set_quality_icon_bg(_bag_icon_bg, key)
	_bag_detail_title.text = str(item_def.get("name", key))
	var gear_def: Dictionary = _GameData.gear_by_id(key)
	if not gear_def.is_empty():
		_bag_detail_body.text = _format_gear_info_text(gear_def)
	else:
		var lines: PackedStringArray = []
		lines.append("售价：%d 金币" % int(item_def.get("price", 0)))
		lines.append("")
		var desc = item_def.get("desc", [])
		if typeof(desc) == TYPE_ARRAY:
			for d in desc:
				lines.append(str(d))
		elif str(desc) != "":
			lines.append(str(desc))
		_bag_detail_body.text = "\n".join(lines)
	_bag_detail_body.add_theme_color_override("font_color", Color("f6e7c1"))


func _on_bag_item(key: String) -> void:
	var item_def: Dictionary = _GameData.item_by_id(key)
	_show_bag_detail(key)
	if str(item_def.get("cat", "")) == "use":
		if Game.item_count(key) <= 0:
			_note.text = "没有这个道具。"
			return
		_bag_aim = key
		_note.text = "选择要使用的伙伴。"
		_open_bag()
		return
	if not _GameData.gear_by_id(key).is_empty():
		_note.text = "背包里只能查看装备，请到装备界面穿戴。"
		return
	_note.text = "现在还用不上。"


func _use_bag_on(target_id: String) -> void:
	var result: Dictionary = Game.use_consumable(_bag_aim, target_id)
	_note.text = str(result.get("msg", ""))
	if bool(result.get("ok", false)):
		_bag_aim = ""
		_open_bag()


# ---------- Party ----------

func _refresh_party() -> void:
	var keep := _party_cursor
	_clear_host()
	var bg := _panel(28, 16, 1224, 688, 0.68)
	if _party_page == "skills":
		_draw_party_skills(bg)
		_nav.on_change = func(i: int):
			_party_cursor = i
	else:
		_draw_party_main(bg)
		var member_count := mini(3, Game.roster_ids().size())
		_nav.on_change = func(i: int):
			_party_cursor = i
			## Cursor on a roster card switches the detail pane immediately.
			if i >= 0 and i < member_count and _party_member != i:
				_party_member = i
				_refresh_party()
	_add_close_x(bg)
	_nav.set_cursor(clampi(keep, 0, maxi(0, _nav.size() - 1)))
	_note.text = _party_note if _party_note != "" else "方向键移动，Z 确定；右上角 × 或键盘 X 关闭。"


func _draw_party_main(bg: Panel) -> void:
	var ids: Array = Game.roster_ids()
	if _party_member >= ids.size():
		_party_member = 0
	var selected_id := str(ids[_party_member])
	var selected: Dictionary = Game.combat_sheet(selected_id)

	for i in mini(3, ids.size()):
		var id := str(ids[i])
		var m: Dictionary = Game.member(id)
		var y := 24.0 + float(i) * 168.0
		var card := Panel.new()
		card.position = Vector2(20, y)
		card.size = Vector2(360, 156)
		card.add_theme_stylebox_override("panel", _Ui.button_style(i == _party_member))
		bg.add_child(card)
		_add_portrait(card, id, 14, 22, 112, true)
		_label(card, "角色：%s" % _dash(str(m.name)), 140, 20, 200, 24, 18)
		_label(card, "属性：%s" % _dash(str(m.element)), 140, 50, 200, 24, 18)
		_label(card, "等级：%d" % int(m.level), 140, 80, 200, 24, 18)
		_label(card, "特性：%s" % _dash(str(m.trait)), 140, 110, 200, 24, 18)
		if int(m.hp) <= 0:
			_label(card, "已死亡", 250, 120, 100, 24, 18, Color("e23b3b"))
		elif bool(Game.deployed.get(id, false)):
			_label(card, "★", 320, 120, 30, 24, 22, Color("e6c36a"))
		var pick := Button.new()
		pick.flat = true
		pick.position = Vector2.ZERO
		pick.size = card.size
		var idx: int = i
		var act := func():
			_party_member = idx
			_party_cursor = idx
			_refresh_party()
		pick.pressed.connect(act)
		card.add_child(pick)
		if id == Game.effective_leader():
			_add_leader_flag(card)
		_nav.add(card, act, {"member": idx})

	var fig := Panel.new()
	fig.position = Vector2(400, 24)
	fig.size = Vector2(268, 468)
	fig.clip_contents = true
	fig.add_theme_stylebox_override("panel", _Ui.button_style(false))
	bg.add_child(fig)
	# Front portrait: full *-figure.png. Not battle back-view, not face crop.
	var fig_tex := TextureRect.new()
	fig_tex.texture = _ActorVisual.bust_texture_for(selected_id)
	fig_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fig_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	fig_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	fig_tex.position = Vector2(10, 10)
	fig_tex.size = Vector2(248, 448)
	fig.add_child(fig_tex)

	var deploy_label := "已死亡" if int(selected.hp) <= 0 else ("卸下" if bool(Game.deployed.get(selected_id, false)) else "出战")
	var deploy_idx := _nav.size()
	_btn(bg, deploy_label, 444, 504, 180, 52, func():
		_party_note = Game.toggle_deploy(selected_id)
		_party_cursor = deploy_idx
		_refresh_party()
	)
	var leader_idx := _nav.size()
	_btn(bg, "设为队长", 444, 564, 180, 52, func():
		var result: Dictionary = Game.set_leader(selected_id)
		_party_cursor = leader_idx
		if bool(result.get("popup", false)):
			_party_note = ""
			_refresh_party()
			_show_party_notice(str(result.get("msg", "")))
		else:
			_party_note = str(result.get("msg", ""))
			_refresh_party()
	)

	var rx := 692.0
	_label(bg, "详细信息", rx, 28, 400, 32, 26, Color("e6c36a"))
	_label(bg, "种族：%s" % _dash(str(selected.race)), rx, 76, 160, 24, 18)
	_label(bg, "属性：%s" % _dash(str(selected.element)), rx + 168, 76, 160, 24, 18)
	_label(bg, "速度：%d" % int(selected.spd), rx + 336, 76, 160, 24, 18)
	_label(bg, "攻击：%d" % int(selected.atk), rx, 106, 160, 24, 18)
	_label(bg, "防御：%d" % int(selected.def), rx + 168, 106, 160, 24, 18)
	_label(bg, "暴击：%d" % int(selected.crit), rx + 336, 106, 160, 24, 18)
	_label(bg, "韧性：%d" % int(selected.tough), rx, 136, 160, 24, 18)
	_label(bg, "命中：%d" % int(selected.hit), rx + 168, 136, 160, 24, 18)
	_label(bg, "闪避：%d" % int(selected.dodge), rx + 336, 136, 160, 24, 18)
	_label(bg, "HP  %d / %d" % [int(selected.hp), int(selected.max_hp)], rx, 178, 400, 24, 18, Color("e6c36a"))
	_label(bg, "MP  %d / %d" % [int(selected.mp), int(selected.max_mp)], rx, 208, 400, 24, 18, Color("e6c36a"))
	var gap: Dictionary = Game.exp_to_next(selected_id)
	if bool(gap.get("maxed", false)):
		_label(bg, "Lv %d    已满级" % int(selected.level), rx, 248, 400, 24, 20)
	else:
		_label(bg, "Lv %d    经验 %d" % [int(selected.level), int(selected.exp)], rx, 248, 220, 24, 20)
		_label(bg, "距离升级：%d" % int(gap.get("left", 0)), rx + 220, 248, 280, 24, 20, Color("e6c36a"))
	_label(bg, "技能", rx, 300, 200, 28, 24, Color("e6c36a"))
	var skills: Array = Game.learned_of(selected_id)
	var sy := 340.0
	if skills.is_empty():
		_label(bg, "还没有学会的技能。", rx, sy, 400, 24, 18, Color("c4a882"))
	else:
		for si in skills.size():
			var rec: Dictionary = skills[si]
			var sk: Dictionary = _GameData.skill_by_id(str(rec.get("id", "")))
			var on: bool = bool(rec.get("on", false))
			var row := Button.new()
			row.text = "%s%s" % ["★ " if on else "☆ ", str(sk.get("name", rec.get("id", "")))]
			row.position = Vector2(rx, sy + float(si) * 48.0)
			row.size = Vector2(470, 42)
			row.alignment = HORIZONTAL_ALIGNMENT_LEFT
			_Ui.apply_button(row)
			var sidx: int = si
			var skill_nav_i := _nav.size()
			var act3 := func():
				_party_note = Game.toggle_skill(selected_id, sidx)
				_party_cursor = skill_nav_i
				_refresh_party()
			row.pressed.connect(act3)
			bg.add_child(row)
			_nav.add(row, act3)
	_btn(bg, "调整技能", rx, 520, 470, 48, func():
		_party_page = "skills"
		_party_note = ""
		_party_cursor = 0
		_refresh_party()
	)


func _add_leader_flag(card: Control) -> void:
	## File is 84×64. Ignore that minimum size, or Godot keeps the full picture.
	var mark := TextureRect.new()
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mark.custom_minimum_size = Vector2.ZERO
	mark.texture = _Art.ui_texture("leader-flag")
	## 10px inside the card border. The PNG has empty margin, so this is the visible flag.
	mark.position = Vector2(314, 8)
	mark.size = Vector2(42, 32)
	mark.z_index = 2
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(mark)
	mark.size = Vector2(42, 32)


func _show_party_notice(text: String) -> void:
	_close_party_notice()
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(overlay)
	_party_notice = overlay
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.015, 0.62)
	overlay.add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(340, 250)
	panel.size = Vector2(600, 220)
	panel.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.16, 0.11, 0.07, 0.96), Color("e6c36a")))
	overlay.add_child(panel)
	var body := _label(panel, text, 40, 48, 520, 80, 26)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ok := Button.new()
	ok.text = "确定"
	ok.position = Vector2(210, 140)
	ok.size = Vector2(180, 52)
	_Ui.apply_button(ok)
	ok.pressed.connect(_close_party_notice)
	panel.add_child(ok)


func _close_party_notice() -> void:
	if _party_notice != null and is_instance_valid(_party_notice):
		_party_notice.queue_free()
	_party_notice = null


func _draw_party_skills(bg: Panel) -> void:
	var ids: Array = Game.roster_ids()
	var selected_id := str(ids[_party_member])
	var m: Dictionary = Game.member(selected_id)
	_label(bg, "调整技能", 36, 28, 400, 36, 30)
	_add_portrait(bg, selected_id, 36, 84, 96, true)
	_label(bg, str(m.name), 152, 96, 300, 32, 28)
	_label(bg, "%s    Lv %d" % [_dash(str(m.race)), int(m.level)], 152, 140, 300, 28, 20, Color("e6c36a"))
	_label(bg, "亮起的星星会进入战斗。出战技能最多 4 个。", 36, 200, 800, 28, 20, Color("c4a882"))
	var skills: Array = Game.learned_of(selected_id)
	_label(bg, "技能", 52, 250, 200, 24, 18, Color("e6c36a"))
	_label(bg, "类别", 320, 250, 120, 24, 18, Color("e6c36a"))
	_label(bg, "mp", 520, 250, 80, 24, 18, Color("e6c36a"))
	_label(bg, "使用", 680, 250, 80, 24, 18, Color("e6c36a"))
	if skills.is_empty():
		_label(bg, "还没有学会的技能。", 52, 290, 400, 24, 18, Color("c4a882"))
	for i in skills.size():
		var rec: Dictionary = skills[i]
		var sk: Dictionary = _GameData.skill_by_id(str(rec.get("id", "")))
		var y := 290.0 + float(i) * 62.0
		var row := Panel.new()
		row.position = Vector2(36, y)
		row.size = Vector2(900, 52)
		row.add_theme_stylebox_override("panel", _Ui.button_style(false))
		bg.add_child(row)
		_label(row, str(sk.get("name", "")), 16, 12, 260, 28, 20)
		_label(row, _dash(str(sk.get("kind", ""))), 284, 12, 120, 28, 20)
		_label(row, str(int(sk.get("mp", 0))), 484, 12, 80, 28, 20)
		_label(row, "★" if bool(rec.get("on", false)) else "☆", 644, 10, 40, 28, 22, Color("e6c36a"))
		var sidx: int = i
		var skill_nav_i := _nav.size()
		var act := func():
			_party_note = Game.toggle_skill(selected_id, sidx)
			_party_cursor = skill_nav_i
			_refresh_party()
		var toggle := Button.new()
		toggle.flat = true
		toggle.position = Vector2.ZERO
		toggle.size = Vector2(820, 52)
		toggle.pressed.connect(act)
		row.add_child(toggle)
		_nav.add(row, act)
		_btn(bg, "详情", 960, y, 88, 52, func(): _show_skill_popup(sk))


func _close_gear_pop(refresh_gear: bool = false) -> void:
	if _gear_pop != null and is_instance_valid(_gear_pop):
		_gear_pop.queue_free()
	_gear_pop = null
	_gear_pop_detail = false
	if refresh_gear and _kind == Kind.GEAR:
		_refresh_gear()


func _show_skill_popup(sk: Dictionary) -> void:
	if _gear_pop:
		_gear_pop.queue_free()
	_gear_pop_detail = false
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(overlay)
	_gear_pop = overlay
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.015, 0.62)
	dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			_close_gear_pop(false)
	)
	overlay.add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(300, 168)
	panel.size = Vector2(680, 384)
	panel.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.16, 0.11, 0.07, 0.96), Color("e6c36a")))
	overlay.add_child(panel)
	_label(panel, str(sk.get("name", "")), 40, 32, 600, 36, 30)
	_label(panel, "类别：%s" % _dash(str(sk.get("kind", ""))), 40, 84, 280, 28, 22, Color("e6c36a"))
	_label(panel, "魔力：%d" % int(sk.get("mp", 0)), 320, 84, 280, 28, 22, Color("e6c36a"))
	var body := _label(panel, str(sk.get("effect_text", "效果还没写。")), 40, 144, 600, 160, 22)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_add_close_x(panel, func(): _close_gear_pop(false))


# ---------- Gear ----------

func _open_gear() -> void:
	_gear_note = ""
	_gear_tab = 1
	var line: Array = Game.deployed_ids()
	_gear_who = "zoro" if bool(Game.deployed.get("zoro", false)) else (str(line[0]) if line.size() > 0 else "zoro")
	_refresh_gear()


func _refresh_gear() -> void:
	_clear_host()
	var bg := _panel(24, 16, 1232, 688, 0.68)
	_label(bg, "装备", 28, 12, 200, 40, 32)
	if _gear_note != "":
		_label(bg, _gear_note, 140, 20, 600, 28, 22, Color("e6c36a"))

	var left_x := 20.0
	var left_y := 70.0
	var left_w := 512.0
	var left_h := 598.0
	var left := Panel.new()
	left.position = Vector2(left_x, left_y)
	left.size = Vector2(left_w, left_h)
	left.clip_contents = true
	left.add_theme_stylebox_override("panel", _Ui.panel_style(Color("2a1c10"), Color("e6c36a")))
	bg.add_child(left)

	var face_band := 118.0
	var doll_h := left_h - face_band
	## Front full-body: same *-figure.png as the party figure (not face-crop atlas).
	var bust := TextureRect.new()
	bust.texture = _ActorVisual.bust_texture_for(_gear_who)
	bust.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bust.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bust.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bust.position = Vector2(124, 8)
	bust.size = Vector2(left_w - 248, doll_h - 16)
	left.add_child(bust)

	var set: Dictionary = Game.gear_sets.get(_gear_who, _GameData.empty_gear_set())
	var slot_w := 104.0
	var slot_h := 108.0
	var slot_step := floorf((doll_h - 16.0 - slot_h) / 2.0)
	for slot in _GameData.doll_slots():
		var sx := 12.0 if int(slot.col) == 0 else left_w - 12.0 - slot_w
		var sy := 8.0 + float(slot.row) * slot_step
		var cell := Panel.new()
		cell.position = Vector2(sx, sy)
		cell.size = Vector2(slot_w, slot_h)
		cell.add_theme_stylebox_override("panel", _Ui.button_style(false))
		left.add_child(cell)
		var gid := str(set.get(slot.id, ""))
		var gear_def: Dictionary = _GameData.gear_by_id(gid)
		if gear_def.is_empty():
			_label(cell, str(slot.label), 8, 40, slot_w - 16, 28, 18, Color("c4a882"))
		else:
			_quality_icon_bg(cell, 20, 8, 64, 64, gid)
			var icon := TextureRect.new()
			icon.texture = load(_GameData.icon_path(gid))
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icon.position = Vector2(20, 8)
			icon.size = Vector2(64, 64)
			cell.add_child(icon)
			_label(cell, str(gear_def.name), 4, 74, slot_w - 8, 28, 16)
		var sid := str(slot.id)
		var act := func(): _on_doll_slot(sid)
		var hit := Button.new()
		hit.flat = true
		hit.position = Vector2.ZERO
		hit.size = cell.size
		hit.pressed.connect(act)
		cell.add_child(hit)
		_nav.add(cell, act)

	var band_y := doll_h
	var faces: Array = []
	for id in Game.roster_ids():
		if bool(Game.deployed.get(id, false)):
			faces.append(id)
	var pitch := floorf(left_w / 4.0)
	for fi in mini(4, faces.size()):
		var id := str(faces[fi])
		var fx := float(fi) * pitch + (pitch - 64.0) * 0.5
		var fy := band_y + 10.0
		_add_portrait(left, id, fx, fy, 64, true)
		var name_l := _label(left, str(Game.member(id).name), fx - 10, fy + 68, 84, 22, 16, Color("e6c36a") if id == _gear_who else Color("f6e7c1"))
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var mid: String = id
		var face_act := func():
			_gear_who = mid
			_gear_note = ""
			_refresh_gear()
		var pick := Button.new()
		pick.flat = true
		pick.position = Vector2(fx - 6, fy - 6)
		pick.size = Vector2(76, 96)
		pick.pressed.connect(face_act)
		left.add_child(pick)
		_nav.add(pick, face_act)

	var right_x := left_x + left_w + 14.0
	var right_w := 1232.0 - 24.0 - right_x
	var stats_h := 268.0
	var stats := Panel.new()
	stats.position = Vector2(right_x, left_y)
	stats.size = Vector2(right_w, stats_h)
	stats.add_theme_stylebox_override("panel", _Ui.panel_style(Color("2a1c10"), Color("e6c36a")))
	bg.add_child(stats)
	_label(stats, "装备加成", 16, 12, 300, 32, 28, Color("e6c36a"))
	var bonus: Dictionary = Game.gear_bonus_of(_gear_who)
	var names := [
		["攻击", "atk"], ["防御", "def"], ["速度", "spd"],
		["暴击", "crit"], ["韧性", "tough"], ["命中", "hit"],
		["闪避", "dodge"], ["HP", "hp"], ["MP", "mp"],
	]
	var col_w := floorf((right_w - 32.0) / 3.0)
	for i in names.size():
		var tx := 16.0 + float(i % 3) * col_w
		var ty := 50.0 + float(int(i / 3)) * 28.0
		_label(stats, str(names[i][0]), tx, ty, 60, 24, 20, Color("e6c36a"))
		_label(stats, "+%d" % int(bonus.get(names[i][1], 0)), tx + 58, ty, 80, 24, 20)
	_label(stats, "特殊属性", 16, 150, 200, 24, 20, Color("e6c36a"))
	_label(stats, "套装属性", 16 + col_w * 1.5, 150, 200, 24, 20, Color("e6c36a"))

	var bag_y := left_y + stats_h + 10.0
	var bag_h := left_h - stats_h - 10.0
	var bag := Panel.new()
	bag.position = Vector2(right_x, bag_y)
	bag.size = Vector2(right_w, bag_h)
	bag.add_theme_stylebox_override("panel", _Ui.panel_style(Color("2a1c10"), Color("e6c36a")))
	bg.add_child(bag)
	_label(bag, "装备背包", 16, 10, 300, 32, 28, Color("e6c36a"))
	var gtabs: Array = _GameData.gear_tabs()
	var gtw := floorf((right_w - 28.0) / float(gtabs.size()))
	for i in gtabs.size():
		var t: Dictionary = gtabs[i]
		var b := Button.new()
		b.text = str(t.label)
		b.position = Vector2(14 + float(i) * gtw, 48)
		b.size = Vector2(gtw - 4, 36)
		_Ui.apply_button(b)
		if i == _gear_tab:
			b.add_theme_stylebox_override("normal", _Ui.button_style(true))
		var ti: int = i
		b.pressed.connect(func():
			_gear_tab = ti
			_refresh_gear()
		)
		bag.add_child(b)

	var slot_id := str(gtabs[_gear_tab].id)
	var grid := GridContainer.new()
	grid.columns = 8
	grid.position = Vector2(14, 96)
	grid.size = Vector2(right_w - 40, bag_h - 110)
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	bag.add_child(grid)
	var list: Array = []
	for g in _GameData.gear():
		if str(g.slot) != slot_id:
			continue
		var n: int = Game.item_count(str(g.id))
		for _i in n:
			list.append(str(g.id))
	var cell := 64.0
	if list.is_empty():
		_label(bag, "这一页没有装备。", 20, 110, 300, 28, 18, Color("c4a882"))
	for gid in list:
		var cell_btn := Button.new()
		cell_btn.custom_minimum_size = Vector2(cell, cell)
		_Ui.apply_button(cell_btn)
		_quality_icon_bg(cell_btn, 4, 4, cell - 8, cell - 8, str(gid))
		var icon2 := TextureRect.new()
		icon2.texture = load(_GameData.icon_path(gid))
		icon2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon2.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon2.position = Vector2(4, 4)
		icon2.size = Vector2(cell - 8, cell - 8)
		icon2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell_btn.add_child(icon2)
		var item: String = str(gid)
		var open_act := func(): _show_gear_popup(item)
		cell_btn.pressed.connect(open_act)
		grid.add_child(cell_btn)
		_nav.add(cell_btn, open_act)
	_add_close_x(bg)
	_nav.set_cursor(0)
	_note.text = _gear_note if _gear_note != "" else "左右切装备页，Z 查看介绍；右上角 × 或键盘 X 关闭。"


func _on_doll_slot(slot: String) -> void:
	var set: Dictionary = Game.gear_sets.get(_gear_who, {})
	var gid := str(set.get(slot, ""))
	if gid.is_empty():
		_gear_note = "这里还空着。"
		_refresh_gear()
		return
	_show_gear_popup(gid)


func _is_wearing_gear(who: String, gear_id: String) -> bool:
	var gear_def: Dictionary = _GameData.gear_by_id(gear_id)
	if gear_def.is_empty():
		return false
	var set: Dictionary = Game.gear_sets.get(who, {})
	return str(set.get(str(gear_def.get("slot", "")), "")) == gear_id


func _gear_desc_text(gear_def: Dictionary) -> String:
	var desc = gear_def.get("desc", [])
	if typeof(desc) == TYPE_ARRAY and desc.size() > 0:
		var lines := PackedStringArray()
		for d in desc:
			lines.append(str(d))
		return "\n".join(lines)
	var one := str(gear_def.get("effect_text", ""))
	if one != "":
		return one
	return "还没有说明。"


func _gear_wear_level(gear_def: Dictionary) -> int:
	return maxi(0, int(gear_def.get("wear_level", 0)))


func _gear_level_ok(who: String, gear_def: Dictionary) -> bool:
	var need := _gear_wear_level(gear_def)
	if need <= 0 or who == "":
		return true
	return int(Game.member(who).get("level", 1)) >= need


func _format_gear_info_text(gear_def: Dictionary, include_wear: bool = true) -> String:
	## Shared copy for bag preview and gear popup body.
	var lines := PackedStringArray()
	lines.append("售价：%d 金币" % int(gear_def.get("price", 0)))
	if include_wear:
		lines.append("穿戴等级：%d" % _gear_wear_level(gear_def))
	lines.append("")
	lines.append("属性加成")
	var stats: PackedStringArray = _GameData.gear_stat_lines(gear_def)
	if stats.is_empty():
		lines.append("没有属性加成。")
	else:
		for s in stats:
			lines.append(str(s))
	var specials = gear_def.get("specials", gear_def.get("special", null))
	var special_lines := PackedStringArray()
	if typeof(specials) == TYPE_ARRAY:
		for s2 in specials:
			if str(s2) != "":
				special_lines.append(str(s2))
	elif typeof(specials) == TYPE_STRING and str(specials) != "":
		special_lines.append(str(specials))
	if special_lines.size() > 0:
		lines.append("")
		lines.append("特殊属性")
		for s3 in special_lines:
			lines.append(str(s3))
	var set_bonus := str(gear_def.get("set_bonus", gear_def.get("set", "")))
	if set_bonus != "":
		lines.append("")
		lines.append("套装效果")
		lines.append(set_bonus)
	lines.append("")
	lines.append("简介")
	lines.append(_gear_desc_text(gear_def))
	return "\n".join(lines)


func _show_gear_popup(gear_id: String) -> void:
	var gear_def: Dictionary = _GameData.gear_by_id(gear_id)
	if gear_def.is_empty():
		_gear_note = "没有这件装备。"
		_refresh_gear()
		return
	if _gear_pop:
		_gear_pop.queue_free()
	_gear_pop_detail = true
	_nav.clear()

	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(overlay)
	_gear_pop = overlay

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.015, 0.62)
	dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			_close_gear_pop(true)
	)
	overlay.add_child(dim)

	var panel_w := 520.0
	var panel_h := 560.0
	var panel := Panel.new()
	panel.position = Vector2((1280.0 - panel_w) * 0.5, (720.0 - panel_h) * 0.5)
	panel.size = Vector2(panel_w, panel_h)
	panel.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.16, 0.11, 0.07, 0.96), Color("e6c36a")))
	overlay.add_child(panel)

	var content_w := panel_w - 64.0
	_quality_icon_bg(panel, 32, 24, 64, 64, gear_id)
	var icon := TextureRect.new()
	icon.texture = load(_GameData.icon_path(gear_id))
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.position = Vector2(32, 24)
	icon.size = Vector2(64, 64)
	panel.add_child(icon)
	_label(panel, str(gear_def.get("name", gear_id)), 112, 28, content_w - 80.0, 36, 28)

	var who := _gear_who
	var wear_row := HBoxContainer.new()
	wear_row.position = Vector2(112, 68)
	wear_row.size = Vector2(content_w - 80.0, 24)
	wear_row.add_theme_constant_override("separation", 0)
	panel.add_child(wear_row)
	var wear_pre := Label.new()
	wear_pre.text = "穿戴等级："
	_Ui.apply_label(wear_pre, 18, Color("c4a882"))
	wear_row.add_child(wear_pre)
	var wear_num := Label.new()
	wear_num.text = str(_gear_wear_level(gear_def))
	_Ui.apply_label(wear_num, 18, Color("f6e7c1") if _gear_level_ok(who, gear_def) else Color("e04848"))
	wear_row.add_child(wear_num)

	var body := _label(panel, _format_gear_info_text(gear_def, false), 32, 104, content_w, 340, 20)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var gid := gear_id
	var wearing := _is_wearing_gear(who, gid)
	var action_btn := Button.new()
	action_btn.text = "卸下" if wearing else "穿戴"
	action_btn.position = Vector2(48, 470)
	action_btn.size = Vector2(200, 52)
	var can_act := wearing or Game.item_count(gid) > 0
	action_btn.disabled = not can_act
	_Ui.apply_button(action_btn)
	var action_act := func():
		if _is_wearing_gear(who, gid):
			_gear_note = Game.take_off_gear(who, str(gear_def.get("slot", "")))
			_close_gear_pop(true)
			return
		if Game.item_count(gid) <= 0:
			_gear_note = "背包里没有这件装备。"
			_close_gear_pop(true)
			return
		_gear_note = Game.wear_gear(who, gid)
		_close_gear_pop(true)
	action_btn.pressed.connect(action_act)
	panel.add_child(action_btn)
	_add_close_x(panel, func(): _close_gear_pop(true))

	if can_act:
		_nav.add(action_btn, action_act)
	_nav.set_cursor(0)


# ---------- Skills ----------

func _refresh_skills() -> void:
	_clear_host()
	var bg := _panel(40, 24, 1200, 672, 0.68)
	_label(bg, "技能书", 40, 28, 300, 36, 28)
	var list := VBoxContainer.new()
	list.position = Vector2(40, 88)
	list.size = Vector2(700, 480)
	list.add_theme_constant_override("separation", 6)
	bg.add_child(list)
	var sep := ColorRect.new()
	sep.color = Color("e6c36a")
	sep.position = Vector2(760, 28)
	sep.size = Vector2(3, 600)
	bg.add_child(sep)
	var book_icon_bg := _quality_icon_bg(bg, 800, 56, 96, 96)
	var book_icon := TextureRect.new()
	book_icon.position = Vector2(800, 56)
	book_icon.size = Vector2(96, 96)
	book_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	book_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	book_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.add_child(book_icon)
	var detail := _label(bg, "选择一本技能书。", 800, 170, 360, 360, 20, Color("c4a882"))
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	if _skill_aim != "":
		var book: Dictionary = _GameData.skill_book_by_id(_skill_aim)
		_label(bg, "把%s用在谁身上？" % str(book.get("name", "技能书")), 40, 72, 700, 28, 20, Color("e6c36a"))
		list.position.y = 108
		for id in Game.roster_ids():
			var m: Dictionary = Game.member(id)
			var known: bool = Game.knows_skill(id, str(book.get("skill", "")))
			var row := Button.new()
			row.text = "%s%s" % [m.name, "  已学会" if known else ""]
			row.custom_minimum_size = Vector2(680, 52)
			_Ui.apply_button(row)
			if known:
				row.disabled = true
			else:
				var tid: String = str(id)
				var act := func(): _learn_book_on(tid)
				row.pressed.connect(act)
				_nav.add(row, act)
			list.add_child(row)
		var aim_path: String = _GameData.icon_path(str(book.id))
		book_icon.texture = load(aim_path) if aim_path != "" else null
		_set_quality_icon_bg(book_icon_bg, str(book.id))
		detail.text = "级别 %d\n\n%s" % [int(book.get("grade", 1)), "\n".join(PackedStringArray(book.get("desc", ["效果还没写。"])))]
		detail.add_theme_color_override("font_color", Color("f6e7c1"))
	else:
		var any: bool = false
		for book2 in _GameData.skill_books():
			var n: int = Game.item_count(str(book2.id))
			if n <= 0:
				continue
			any = true
			var row2 := Button.new()
			row2.text = "%s%s" % [book2.name, " x%d" % n if n > 1 else ""]
			row2.custom_minimum_size = Vector2(680, 46)
			row2.alignment = HORIZONTAL_ALIGNMENT_LEFT
			_Ui.apply_button(row2)
			var bid: String = str(book2.id)
			var bdesc: Array = book2.get("desc", [])
			var bgrade: int = int(book2.get("grade", 1))
			var act2 := func():
				_skill_aim = bid
				_skill_note = "选择要学习的伙伴。"
				_refresh_skills()
			row2.pressed.connect(act2)
			list.add_child(row2)
			_nav.add(row2, act2, {"book": bid, "grade": bgrade, "desc": bdesc})
		if not any:
			_label(bg, "还没有技能书。", 52, 120, 400, 28, 22, Color("c4a882"))
		_nav.on_change = func(i: int):
			var data = _nav.data_at(i)
			if typeof(data) != TYPE_DICTIONARY or str(data.get("book", "")) == "":
				return
			var bid2 := str(data.book)
			var ip: String = _GameData.icon_path(bid2)
			book_icon.texture = load(ip) if ip != "" else null
			_set_quality_icon_bg(book_icon_bg, bid2)
			detail.text = "级别 %d\n\n%s" % [int(data.get("grade", 1)), "\n".join(PackedStringArray(data.get("desc", [])))]
			detail.add_theme_color_override("font_color", Color("f6e7c1"))
		if _nav.size() > 0:
			_nav.on_change.call(0)
	_add_close_x(bg)
	_nav.set_cursor(0)
	_note.text = _skill_note if _skill_note != "" else "上下选择，Z 确定；右上角 × 或键盘 X 关闭。"


func _learn_book_on(target_id: String) -> void:
	var book: Dictionary = _GameData.skill_book_by_id(_skill_aim)
	if book.is_empty():
		return
	var skill_id := str(book.skill)
	if Game.knows_skill(target_id, skill_id):
		_skill_note = "已经学会了。"
		_refresh_skills()
		return
	if Game.item_count(_skill_aim) <= 0:
		_skill_note = "没有这本技能书。"
		_refresh_skills()
		return
	## Count before learn: <4 → new skill auto 出战; >=4 → stays off for manual toggle.
	var before_n := Game.learned_of(target_id).size()
	if Game.learn_skill(target_id, skill_id):
		Game.add_item(_skill_aim, -1)
		var sk: Dictionary = _GameData.skill_by_id(skill_id)
		var sk_name := str(sk.get("name", skill_id))
		var who := str(Game.member(target_id).name)
		if before_n < _GameData.skill_limit():
			_skill_note = "%s学会了%s，并设为出战。" % [who, sk_name]
		else:
			_skill_note = "%s学会了%s。出战技能已满，请到小队里手动调整。" % [who, sk_name]
		_skill_aim = ""
	else:
		_skill_note = "学习失败。"
	_refresh_skills()


# ---------- Shop / Equip shop / Church ----------

func _refresh_shop() -> void:
	var keep_cursor := _shop_cursor
	_clear_host()
	var bg := _panel(40, 24, 1200, 672, 0.68)
	var title := "药店"
	if _shop_kind == "equip":
		title = "装备店"
	elif _shop_kind == "church":
		title = "教堂"

	var left_x := 28.0
	var left_w := 700.0
	_label(bg, title, left_x, 16, 280, 36, 32)
	_label(bg, "金币 %d" % Game.gold, left_x + 300, 22, 280, 28, 22, Color("e6c36a"))
	_label(bg, _shop_note, left_x, 56, left_w - 16, 28, 20, Color("e6c36a"))

	var sep := ColorRect.new()
	sep.color = Color("e6c36a")
	sep.position = Vector2(744, 28)
	sep.size = Vector2(3, 600)
	bg.add_child(sep)

	_shop_icon_bg = _quality_icon_bg(bg, 784, 56, 96, 96)
	_shop_icon = TextureRect.new()
	_shop_icon.position = Vector2(784, 56)
	_shop_icon.size = Vector2(96, 96)
	_shop_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shop_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_shop_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.add_child(_shop_icon)
	_shop_detail_title = _label(bg, "", 900, 64, 280, 36, 24, Color("e6c36a"))
	_shop_detail_body = _label(bg, "选择一项查看详情。", 784, 180, 380, 400, 20, Color("c4a882"))
	_shop_detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(left_x, 96)
	scroll.size = Vector2(left_w - 16, 490)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	bg.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)

	var entries: Array = _shop_entries()
	var row_w := left_w - 36.0
	for e in entries:
		var row := Button.new()
		row.custom_minimum_size = Vector2(row_w, 46)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_Ui.apply_button(row)
		var right_txt := str(e.get("right", ""))
		if right_txt != "":
			## Name left / price right (same pattern as bag rows).
			row.text = ""
			var name_l := Label.new()
			name_l.text = str(e.get("label", ""))
			name_l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			name_l.offset_left = 14
			name_l.offset_right = -110
			name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			name_l.clip_text = true
			name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_Ui.apply_label(name_l, 20)
			row.add_child(name_l)
			var price_l := Label.new()
			price_l.text = right_txt
			price_l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			price_l.offset_left = 14
			price_l.offset_right = -14
			price_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			price_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			price_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_Ui.apply_label(price_l, 20)
			row.add_child(price_l)
		else:
			row.text = str(e.label)
		var act: Callable = e.act
		row.pressed.connect(act)
		list.add_child(row)
		_nav.add(row, act, e.get("preview", null))

	_nav.on_change = func(i: int):
		_shop_cursor = i
		_show_shop_preview(_nav.data_at(i))
	_add_close_x(bg)
	var start := clampi(keep_cursor, 0, maxi(0, _nav.size() - 1))
	_nav.set_cursor(start)
	if _nav.size() == 0:
		_show_shop_preview(null)

	_label(bg, "上下选择，列表可滚动。Z 确定；右上角 × 或键盘 X 关闭。", left_x, 600, left_w - 16, 28, 18, Color("c4a882"))
	var hint := "选择购买、出售或对话。Z 确定；× 离开。"
	if _shop_kind == "church":
		hint = "选择复活、休息、刻印或对话。Z 确定；× 离开。" if _shop_page == "root" else "点选要复活的伙伴。Z 确定；× 返回柜台。"
	elif _shop_page == "buy":
		hint = "上下翻动列表，Z 购买；× 返回柜台。"
	elif _shop_page == "sell":
		hint = "卖价是标价的一半。上下翻动，Z 出售；× 返回柜台。"
	_note.text = hint


func _show_shop_preview(preview) -> void:
	if _shop_icon == null or _shop_detail_title == null or _shop_detail_body == null:
		return
	if typeof(preview) != TYPE_DICTIONARY or preview.is_empty():
		_shop_icon.texture = null
		_set_quality_icon_bg(_shop_icon_bg, "")
		_shop_detail_title.text = _shop_title()
		_shop_detail_body.text = _shop_preview_fallback()
		_shop_detail_body.add_theme_color_override("font_color", Color("c4a882"))
		return
	var kind := str(preview.get("kind", "item"))
	if kind == "member":
		var mid := str(preview.get("id", ""))
		var m: Dictionary = Game.member(mid)
		_shop_icon.texture = _ActorVisual.bust_atlas_for(mid)
		_set_quality_icon_bg(_shop_icon_bg, "")
		_shop_detail_title.text = str(m.get("name", mid))
		var sheet: Dictionary = Game.combat_sheet(mid)
		var lines: PackedStringArray = []
		lines.append("复活费用：%d金币" % int(_GameData.pastor().revive_gold))
		lines.append("")
		lines.append("HP  %d / %d" % [int(m.get("hp", 0)), int(sheet.get("max_hp", 0))])
		lines.append("MP  %d / %d" % [int(m.get("mp", 0)), int(sheet.get("max_mp", 0))])
		_shop_detail_body.text = "\n".join(lines)
		_shop_detail_body.add_theme_color_override("font_color", Color("f6e7c1"))
		return
	if kind == "action":
		_shop_icon.texture = null
		_set_quality_icon_bg(_shop_icon_bg, "")
		_shop_detail_title.text = str(preview.get("title", _shop_title()))
		_shop_detail_body.text = str(preview.get("body", _shop_preview_fallback()))
		_shop_detail_body.add_theme_color_override("font_color", Color("c4a882"))
		return
	# item / gear / book
	var key := str(preview.get("id", ""))
	var item_def: Dictionary = _GameData.item_by_id(key)
	if item_def.is_empty():
		_shop_icon.texture = null
		_set_quality_icon_bg(_shop_icon_bg, "")
		_shop_detail_title.text = _shop_title()
		_shop_detail_body.text = _shop_preview_fallback()
		return
	var path: String = _GameData.icon_path(key)
	_shop_icon.texture = load(path) if path != "" else null
	_set_quality_icon_bg(_shop_icon_bg, key)
	_shop_detail_title.text = str(item_def.get("name", key))
	var lines2: PackedStringArray = []
	var price := int(item_def.get("price", 0))
	if _shop_page == "sell":
		lines2.append("售价：%d金币" % _GameData.sell_price(price))
		lines2.append("标价：%d金币" % price)
		var owned := Game.item_count(key)
		if owned > 0:
			lines2.append("持有：%d" % owned)
	else:
		lines2.append("价格：%d金币" % price)
		var owned2 := Game.item_count(key)
		if owned2 > 0:
			lines2.append("已有：%d" % owned2)
	lines2.append("")
	var desc = item_def.get("desc", [])
	if typeof(desc) == TYPE_ARRAY:
		for d in desc:
			lines2.append(str(d))
	if str(item_def.get("cat", "")) == "gear" or not _GameData.gear_by_id(key).is_empty():
		lines2.append("穿戴等级：%d" % _gear_wear_level(item_def))
		if lines2.size() <= 2:
			lines2.append(_GameData.gear_note())
		for s in _GameData.gear_stat_lines(item_def):
			lines2.append(s)
	_shop_detail_body.text = "\n".join(lines2)
	_shop_detail_body.add_theme_color_override("font_color", Color("f6e7c1"))


func _shop_title() -> String:
	if _shop_kind == "equip":
		return "装备店"
	if _shop_kind == "church":
		return "教堂"
	return "药店"


func _shop_preview_fallback() -> String:
	if _shop_note != "":
		return _shop_note
	if _shop_kind == "church":
		return "选择复活、休息、刻印，或听听牧师的话。"
	if _shop_page == "buy":
		return "选择商品查看详情。"
	if _shop_page == "sell":
		return "选择要卖掉的道具。"
	return "选择购买、出售或对话。"


func _shop_entries() -> Array:
	var out: Array = []
	if _shop_kind == "church":
		return _church_entries()
	if _shop_page == "root":
		_shop_cursor = 0
		out.append({
			"label": "购买",
			"preview": {"kind": "action", "title": "购买", "body": "要看装备吗？" if _shop_kind == "equip" else "药水、零食和技能书都在这里。"},
			"act": func():
				_shop_page = "buy"
				_shop_note = "要看装备吗？" if _shop_kind == "equip" else "要买点什么？"
				_shop_cursor = 0
				_refresh_shop()
		})
		out.append({
			"label": "出售",
			"preview": {"kind": "action", "title": "出售", "body": "卖价是标价的一半。技能书不能卖。"},
			"act": func():
				_shop_page = "sell"
				_shop_note = "要卖掉什么？"
				_shop_cursor = 0
				_refresh_shop()
		})
		out.append({
			"label": "对话",
			"preview": {"kind": "action", "title": "对话", "body": "听听店主最近在说什么。"},
			"act": func(): _shop_talk()
		})
		return out
	if _shop_page == "sell":
		var catalog: Array = Game.sell_catalog()
		for row in catalog:
			var key := str(row.key)
			var def: Dictionary = row.def
			var price := _GameData.sell_price(int(def.get("price", 0)))
			var k: String = key
			var count := int(row.get("count", 1))
			var label_name := str(def.name)
			if count > 1:
				label_name += " x%d" % count
			out.append({
				"label": "%s    %d金币" % [label_name, price],
				"preview": {"kind": "item", "id": k},
				"act": func():
					_shop_note = Game.sell_item(k)
					_shop_cursor = _nav.cursor
					_refresh_shop()
			})
		if out.is_empty():
			out.append({
				"label": "没有可出售的道具",
				"preview": {"kind": "action", "title": "出售", "body": "背包里没有能卖的东西。"},
				"act": func():
					_shop_note = "背包里没有能卖的东西。"
					_refresh_shop()
			})
		return out
	# buy
	var stock: Array = _GameData.shop_stock(_shop_kind, Game.map_id)
	for id in stock:
		var def2: Dictionary = _GameData.item_by_id(str(id))
		if def2.is_empty():
			continue
		var buy_id: String = str(id)
		out.append({
			"label": "%s    %d金币" % [def2.name, int(def2.get("price", 0))],
			"preview": {"kind": "item", "id": buy_id},
			"act": func():
				_shop_cursor = _nav.cursor
				_begin_buy(buy_id)
		})
	return out


func _church_entries() -> Array:
	var out: Array = []
	if _shop_page == "root":
		_shop_cursor = 0
		var rest_cost := int(_GameData.pastor().get("rest_gold", 100))
		out.append({
			"label": "复活伙伴",
			"preview": {"kind": "action", "title": "复活", "body": "花费 %d 金币复活倒下的伙伴。" % int(_GameData.pastor().revive_gold)},
			"act": func():
				_shop_page = "revive"
				_shop_note = ""
				_shop_cursor = 0
				_refresh_shop()
		})
		out.append({
			"label": "休息",
			"right": "%d金币" % rest_cost,
			"preview": {
				"kind": "action",
				"title": "休息",
				"body": "花费 %d 金币，回复出战小队成员的全部 HP 与 MP。" % rest_cost,
			},
			"act": func():
				_shop_cursor = _nav.cursor
				_begin_church_rest()
		})
		out.append({
			"label": "刻印",
			"preview": {
				"kind": "action",
				"title": "刻印",
				"body": "把小队团灭后的复活点设在这座城镇。",
			},
			"act": func():
				_shop_cursor = _nav.cursor
				_show_imprint_confirm_popup()
		})
		out.append({
			"label": "对话",
			"preview": {"kind": "action", "title": "对话", "body": str(_GameData.pastor().talk)},
			"act": func(): _shop_talk()
		})
		return out
	var any := false
	for id in Game.roster_ids():
		var m: Dictionary = Game.member(id)
		if int(m.get("hp", 0)) > 0:
			continue
		any = true
		var tid: String = str(id)
		out.append({
			"label": "%s    %d金币" % [m.name, int(_GameData.pastor().revive_gold)],
			"preview": {"kind": "member", "id": tid},
			"act": func():
				_shop_note = Game.revive_member(tid)
				_shop_cursor = _nav.cursor
				_refresh_shop()
		})
	if not any:
		out.append({
			"label": "没有需要复活的伙伴",
			"preview": {"kind": "action", "title": "复活", "body": "小队里没有死亡的伙伴。"},
			"act": func():
				_shop_note = "小队里没有死亡的伙伴。"
				_refresh_shop()
		})

	return out


func _shop_talk() -> void:
	if _shop_kind == "church":
		var story := Game.church_story_dialog()
		if story == "__claim__":
			_close_field()
			Game.present_quest_claim(Game.church_claim_quest_id())
			return
		if story != "":
			_close_field()
			Game.begin_story_dialog(story)
			return
	var line := Game.shop_line
	var face := Game.shop_face
	if line == "":
		if _shop_kind == "equip":
			line = "要看兵器就跟我说。"
		elif _shop_kind == "church":
			line = str(_GameData.pastor().talk)
		else:
			line = "药水都是新鲜的，出门前带一瓶稳当。"
	if face == "":
		if _shop_kind == "equip":
			face = "town_bull"
		elif _shop_kind == "church":
			face = "town_baicai"
		else:
			face = "town_tiger"
	_shop_dialog = true
	_root.visible = false
	Game.show_dialog(line, face)


func _on_shop_dialog_closed() -> void:
	if not _shop_dialog:
		return
	_shop_dialog = false
	if _kind == Kind.SHOP:
		_root.visible = true


func _show_imprint_confirm_popup() -> void:
	_close_shop_pop_only()
	var town_name := Game.church_town_name()
	_shop_pop_mode = "confirm"
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(overlay)
	_shop_pop = overlay
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.015, 0.62)
	dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			_close_shop_pop()
	)
	overlay.add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(300, 200)
	panel.size = Vector2(680, 280)
	panel.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.16, 0.11, 0.07, 0.96), Color("e6c36a")))
	overlay.add_child(panel)
	_label(panel, "是否将复活点设置在%s？" % town_name, 40, 56, 600, 80, 26).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_nav.clear()
	var yes := Button.new()
	yes.text = "确认"
	yes.focus_mode = Control.FOCUS_NONE
	yes.position = Vector2(60, 170)
	yes.size = Vector2(180, 52)
	_Ui.apply_button(yes)
	var do_set := func():
		var placed := Game.imprint_respawn()
		_shop_note = "复活点已设在%s。" % placed
		_close_shop_pop_only()
		_refresh_shop()
	yes.pressed.connect(do_set)
	panel.add_child(yes)
	_nav.add(yes, do_set)

	var no := Button.new()
	no.text = "取消"
	no.focus_mode = Control.FOCUS_NONE
	no.position = Vector2(320, 170)
	no.size = Vector2(180, 52)
	_Ui.apply_button(no)
	no.pressed.connect(_close_shop_pop)
	panel.add_child(no)
	_nav.add(no, _close_shop_pop)
	_nav.set_cursor(0)
	_note.text = "确认刻印？左右选择，Z 确定；× 关闭弹窗。"


func _begin_church_rest() -> void:
	var cost := int(_GameData.pastor().get("rest_gold", 100))
	if Game.gold < cost:
		_shop_note = "金币不够。"
		_refresh_shop()
		return
	var living := 0
	for id in Game.deployed_ids():
		if Game.is_alive(id):
			living += 1
	if living <= 0:
		_shop_note = "没有可休息的出战伙伴。"
		_refresh_shop()
		return
	_show_rest_confirm_popup()


func _show_rest_confirm_popup() -> void:
	_close_shop_pop_only()
	var cost := int(_GameData.pastor().get("rest_gold", 100))
	_shop_pop_mode = "confirm"
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(overlay)
	_shop_pop = overlay
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.015, 0.62)
	dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			_close_shop_pop()
	)
	overlay.add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(300, 200)
	panel.size = Vector2(680, 300)
	panel.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.16, 0.11, 0.07, 0.96), Color("e6c36a")))
	overlay.add_child(panel)
	_label(panel, "休息恢复出战伙伴的全部 HP 与 MP，花费 %d 金币？" % cost, 40, 48, 600, 80, 26).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(panel, "当前金币 %d" % Game.gold, 40, 130, 600, 28, 20, Color("c4a882"))

	_nav.clear()
	var yes := Button.new()
	yes.text = "确认"
	yes.focus_mode = Control.FOCUS_NONE
	yes.position = Vector2(60, 190)
	yes.size = Vector2(180, 52)
	_Ui.apply_button(yes)
	var do_rest := func():
		_shop_note = Game.church_rest()
		_close_shop_pop_only()
		_refresh_shop()
	yes.pressed.connect(do_rest)
	panel.add_child(yes)
	_nav.add(yes, do_rest)

	var no := Button.new()
	no.text = "取消"
	no.focus_mode = Control.FOCUS_NONE
	no.position = Vector2(320, 190)
	no.size = Vector2(180, 52)
	_Ui.apply_button(no)
	no.pressed.connect(_close_shop_pop)
	panel.add_child(no)
	_nav.add(no, _close_shop_pop)
	_nav.set_cursor(0)
	_note.text = "确认休息？左右选择，Z 确定；× 关闭弹窗。"


func _begin_buy(item_id: String) -> void:
	var def: Dictionary = _GameData.item_by_id(item_id)
	if def.is_empty():
		_shop_note = "没有这种商品。"
		_refresh_shop()
		return
	var price := int(def.get("price", 0))
	if price <= 0:
		_shop_note = "这件商品无法购买。"
		_refresh_shop()
		return
	if Game.gold < price:
		_shop_note = "金币不够。"
		_refresh_shop()
		return
	_buy_id = item_id
	_buy_max = maxi(1, int(floor(float(Game.gold) / float(price))))
	_buy_qty = 1
	# Consumables pick quantity first; gear/books go straight to confirm ×1.
	if str(def.get("cat", "")) == "use":
		_show_buy_qty_popup()
	else:
		_show_buy_confirm_popup()


func _close_shop_pop() -> void:
	if _shop_pop != null and is_instance_valid(_shop_pop):
		_shop_pop.queue_free()
	_shop_pop = null
	_shop_pop_mode = ""
	_qty_value_label = null
	_qty_meta_label = null
	# Restore list navigation under the popup.
	_refresh_shop()


func _adjust_buy_qty(delta: int) -> void:
	_buy_qty = clampi(_buy_qty + delta, 1, _buy_max)
	_refresh_qty_popup_labels()


func _refresh_qty_popup_labels() -> void:
	var def: Dictionary = _GameData.item_by_id(_buy_id)
	var price := int(def.get("price", 0))
	if _qty_value_label != null and is_instance_valid(_qty_value_label):
		_qty_value_label.text = str(_buy_qty)
	if _qty_meta_label != null and is_instance_valid(_qty_meta_label):
		_qty_meta_label.text = "单价 %d 金币 · 持有 %d · 小计 %d" % [
			price, Game.gold, price * _buy_qty
		]


func _show_buy_qty_popup() -> void:
	_close_shop_pop_only()
	var def: Dictionary = _GameData.item_by_id(_buy_id)
	var price := int(def.get("price", 0))
	_shop_pop_mode = "qty"
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(overlay)
	_shop_pop = overlay
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.015, 0.62)
	dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			_close_shop_pop()
	)
	overlay.add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(430, 180)
	panel.size = Vector2(420, 340)
	panel.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.16, 0.11, 0.07, 0.96), Color("e6c36a")))
	overlay.add_child(panel)
	_label(panel, "购买数量", 24, 18, 372, 36, 26, Color("e6c36a")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(panel, str(def.get("name", _buy_id)), 24, 58, 372, 28, 20).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_qty_meta_label = _label(panel, "", 24, 90, 372, 28, 16, Color("c4a882"))
	_qty_meta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var minus := Button.new()
	minus.text = "◀"
	minus.focus_mode = Control.FOCUS_NONE
	minus.position = Vector2(56, 140)
	minus.size = Vector2(56, 56)
	_Ui.apply_button(minus)
	minus.pressed.connect(func(): _adjust_buy_qty(-1))
	panel.add_child(minus)

	var qty_box := Panel.new()
	qty_box.position = Vector2(140, 140)
	qty_box.size = Vector2(140, 56)
	qty_box.add_theme_stylebox_override("panel", _Ui.panel_style(Color("2a1c10"), Color("e6c36a")))
	panel.add_child(qty_box)
	_qty_value_label = _label(qty_box, "1", 0, 8, 140, 40, 28)
	_qty_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var plus := Button.new()
	plus.text = "▶"
	plus.focus_mode = Control.FOCUS_NONE
	plus.position = Vector2(308, 140)
	plus.size = Vector2(56, 56)
	_Ui.apply_button(plus)
	plus.pressed.connect(func(): _adjust_buy_qty(1))
	panel.add_child(plus)

	_nav.clear()
	var cancel := Button.new()
	cancel.text = "取消"
	cancel.focus_mode = Control.FOCUS_NONE
	cancel.position = Vector2(36, 240)
	cancel.size = Vector2(160, 52)
	_Ui.apply_button(cancel)
	cancel.pressed.connect(_close_shop_pop)
	panel.add_child(cancel)
	_nav.add(cancel, _close_shop_pop)

	var ok := Button.new()
	ok.text = "确认"
	ok.focus_mode = Control.FOCUS_NONE
	ok.position = Vector2(224, 240)
	ok.size = Vector2(160, 52)
	_Ui.apply_button(ok)
	var to_confirm := func():
		_show_buy_confirm_popup()
	ok.pressed.connect(to_confirm)
	panel.add_child(ok)
	_nav.add(ok, to_confirm)
	_nav.set_cursor(1)
	_refresh_qty_popup_labels()
	_note.text = "左右调节数量，上下选择确认/取消。Z 确定；× 关闭弹窗。"


func _show_buy_confirm_popup() -> void:
	_close_shop_pop_only()
	var def: Dictionary = _GameData.item_by_id(_buy_id)
	var price := int(def.get("price", 0))
	var total := price * _buy_qty
	var name := str(def.get("name", _buy_id))
	_shop_pop_mode = "confirm"
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(overlay)
	_shop_pop = overlay
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.015, 0.62)
	dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			_close_shop_pop()
	)
	overlay.add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(300, 200)
	panel.size = Vector2(680, 300)
	panel.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.16, 0.11, 0.07, 0.96), Color("e6c36a")))
	overlay.add_child(panel)
	var ask := "购买 %d 个%s，花费 %d 金币？" % [_buy_qty, name, total]
	if _buy_qty == 1:
		ask = "购买 %s，花费 %d 金币？" % [name, total]
	_label(panel, ask, 40, 48, 600, 80, 26).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(panel, "当前金币 %d" % Game.gold, 40, 130, 600, 28, 20, Color("c4a882"))

	_nav.clear()
	var yes := Button.new()
	yes.text = "确认"
	yes.focus_mode = Control.FOCUS_NONE
	yes.position = Vector2(60, 190)
	yes.size = Vector2(180, 52)
	_Ui.apply_button(yes)
	var do_buy := func():
		_shop_note = Game.buy_item(_buy_id, _buy_qty)
		_close_shop_pop_only()
		_refresh_shop()
	yes.pressed.connect(do_buy)
	panel.add_child(yes)
	_nav.add(yes, do_buy)

	var no := Button.new()
	no.text = "取消"
	no.focus_mode = Control.FOCUS_NONE
	no.position = Vector2(320, 190)
	no.size = Vector2(180, 52)
	_Ui.apply_button(no)
	no.pressed.connect(_close_shop_pop)
	panel.add_child(no)
	_nav.add(no, _close_shop_pop)
	_nav.set_cursor(0)
	_note.text = "确认购买？左右选择，Z 确定；× 关闭弹窗。"


func _close_shop_pop_only() -> void:
	if _shop_pop != null and is_instance_valid(_shop_pop):
		_shop_pop.queue_free()
	_shop_pop = null
	_shop_pop_mode = ""
	_qty_value_label = null
	_qty_meta_label = null

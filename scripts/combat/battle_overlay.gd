extends CanvasLayer
## Battle UI: multi party cards, commands, skills, items, flee.

const _GameData = preload("res://scripts/data/game_data.gd")
const _Logic = preload("res://scripts/combat/combat_logic.gd")
const _Ui = preload("res://scripts/ui/ui_style.gd")
const _Save = preload("res://scripts/ui/save_system.gd")
const _Nav = preload("res://scripts/ui/ui_nav.gd")
const _BattleFx = preload("res://scripts/combat/battle_fx.gd")
const _Art = preload("res://scripts/presentation/art_catalog.gd")
const _ActorVisual = preload("res://scripts/presentation/actor_visual.gd")
const _Formation = preload("res://scripts/combat/battle_formation.gd")
const _MonsterAI = preload("res://scripts/combat/monster_ai.gd")
const _BattleAiContext = preload("res://scripts/combat/battle_ai_context.gd")
const _BattleStatus = preload("res://scripts/combat/battle_status.gd")

const SCENE_H := 500
const LOG_HOLD := 1.0
const CARD_AREA_W := 760.0
const CARD_SLOTS := 4
const CARD_GAP := 8.0
const ENEMY_HP_PANEL_W := 300.0

enum Mode { COMMAND, SKILL, ITEM, AIM, BUSY, RESULT }

var _root: Control
var _dim: ColorRect
var _log_panel: Panel
var _log_label: Label
var _enemy_panel: Panel
var _enemy_hp_box: VBoxContainer
var _bottom: Panel
var _cards_host: Control
var _cmd_grid: GridContainer
var _btn_attack: Button
var _btn_item: Button
var _btn_skill: Button
var _btn_flee: Button
var _list_scroll: ScrollContainer
var _list_box: VBoxContainer
var _acted_label: Label
var _stage: Node2D
var _hero_sprites: Dictionary = {} # id -> Sprite2D
var _enemy_sprites: Dictionary = {} # uid -> Sprite2D
var _hit_label: Label
var _nav = _Nav.new()
var _fx: Node

var _mode: int = Mode.COMMAND
var _wild: bool = false
var _busy: bool = false
var _active: String = ""
var _acted: Dictionary = {} # id -> bool
var _aim_item: String = ""
var _aim_skill_id: String = ""
var _party_slots: Dictionary = {} # slot -> member_id
var _card_ui: Dictionary = {} # id -> {panel, name, hp_bar, mp_bar, hp_text, mp_text}
var _enemy_hp_rows: Dictionary = {} # uid -> {name, fill, enum, inner_w}
var _ai_ctx = _BattleAiContext.new()


func _ready() -> void:
	layer = 20
	_build_ui()
	visible = false
	_root.visible = false
	Game.battle_started.connect(_on_battle_started)


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.focus_mode = Control.FOCUS_NONE
	add_child(_root)

	_dim = ColorRect.new()
	_dim.color = Color(0.03, 0.024, 0.016, 0.82)
	_dim.position = Vector2.ZERO
	_dim.size = Vector2(1280, 720)
	_root.add_child(_dim)

	_stage = Node2D.new()
	_stage.name = "Stage"
	_root.add_child(_stage)
	_fx = _BattleFx.new()
	_stage.add_child(_fx)
	_fx.setup(_stage)

	_hit_label = Label.new()
	_hit_label.visible = false
	_Ui.apply_label(_hit_label, 28, Color("e33a3a"))
	_stage.add_child(_hit_label)

	_log_panel = Panel.new()
	_log_panel.position = Vector2(24, 446)
	_log_panel.size = Vector2(720, 40)
	_log_panel.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.1, 0.07, 0.05, 0.78)))
	_root.add_child(_log_panel)
	_log_label = Label.new()
	_log_label.position = Vector2(16, 8)
	_log_label.size = Vector2(688, 28)
	_Ui.apply_label(_log_label, 20)
	_log_panel.add_child(_log_label)

	## Compact enemy HP stack (mockup ~268px), bottom-right of stage.
	_enemy_panel = Panel.new()
	_enemy_panel.position = Vector2(1280.0 - ENEMY_HP_PANEL_W - 28.0, SCENE_H - 118.0)
	_enemy_panel.size = Vector2(ENEMY_HP_PANEL_W, 104)
	_enemy_panel.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.1, 0.07, 0.05, 0.82)))
	_root.add_child(_enemy_panel)
	_enemy_hp_box = VBoxContainer.new()
	_enemy_hp_box.position = Vector2(10, 8)
	_enemy_hp_box.size = Vector2(ENEMY_HP_PANEL_W - 20.0, 88)
	_enemy_hp_box.add_theme_constant_override("separation", 5)
	_enemy_panel.add_child(_enemy_hp_box)

	_bottom = Panel.new()
	_bottom.position = Vector2(16, SCENE_H + 8)
	_bottom.size = Vector2(1248, 720 - SCENE_H - 20)
	_bottom.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.16, 0.11, 0.07, 0.94), Color("e6c36a")))
	_root.add_child(_bottom)

	_cards_host = Control.new()
	_cards_host.position = Vector2(16, 12)
	_cards_host.size = Vector2(CARD_AREA_W, 164)
	_bottom.add_child(_cards_host)

	var divider := ColorRect.new()
	divider.color = Color("e6c36a")
	divider.position = Vector2(794, 12)
	divider.size = Vector2(2, 164)
	_bottom.add_child(divider)

	_cmd_grid = GridContainer.new()
	_cmd_grid.columns = 2
	_cmd_grid.position = Vector2(820, 28)
	_cmd_grid.size = Vector2(400, 160)
	_cmd_grid.add_theme_constant_override("h_separation", 12)
	_cmd_grid.add_theme_constant_override("v_separation", 12)
	_bottom.add_child(_cmd_grid)

	_btn_attack = _make_cmd("攻击", _on_attack)
	_btn_item = _make_cmd("道具", _on_item)
	_btn_skill = _make_cmd("技能", _on_skill_menu)
	_btn_flee = _make_cmd("逃跑", _on_flee)
	_cmd_grid.add_child(_btn_attack)
	_cmd_grid.add_child(_btn_item)
	_cmd_grid.add_child(_btn_skill)
	_cmd_grid.add_child(_btn_flee)

	_list_scroll = ScrollContainer.new()
	_list_scroll.position = Vector2(820, 12)
	_list_scroll.size = Vector2(400, 176)
	_list_scroll.visible = false
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_list_scroll.focus_mode = Control.FOCUS_NONE
	_bottom.add_child(_list_scroll)
	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 6)
	_list_scroll.add_child(_list_box)

	_acted_label = Label.new()
	_acted_label.position = Vector2(820, 70)
	_acted_label.size = Vector2(400, 40)
	_acted_label.visible = false
	_Ui.apply_label(_acted_label, 22, Color("c4a882"))
	_acted_label.text = "本回合已行动"
	_bottom.add_child(_acted_label)


func _make_cmd(text: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(186, 72)
	## Focus would steal ui_* arrows from battle nav; mouse still works via pressed.
	btn.focus_mode = Control.FOCUS_NONE
	_Ui.apply_button(btn)
	btn.pressed.connect(cb)
	return btn


func _foe_primary() -> Dictionary:
	var living: Array = Game.living_battle_enemies()
	if living.size() > 0:
		return living[0]
	if Game.battle_enemies.size() > 0:
		return Game.battle_enemies[0]
	return _GameData.monster_by_id(Game.battle_monster_id)


func _encounter_lead_name() -> String:
	## Log opener: one name, or「们」when more than one foe.
	var labels: Array = _Formation.display_names_for_enemies(Game.battle_enemies)
	if labels.is_empty():
		return "敌人"
	if labels.size() == 1:
		return str(labels[0])
	var base := str(Game.battle_enemies[0].get("name", labels[0]))
	return "%s们" % base


func _on_battle_started(wild: bool) -> void:
	_wild = wild
	_mode = Mode.COMMAND
	_busy = false
	_acted.clear()
	_aim_item = ""
	_aim_skill_id = ""
	_party_slots = _Formation.assign_party_slots(Game.battle_line)
	_active = str(Game.battle_line[0]) if Game.battle_line.size() > 0 else "zoro"
	## Prefer slot-1 occupant as default active when present.
	var slot1 := str(_party_slots.get(1, ""))
	if slot1 != "" and Game.is_alive(slot1):
		_active = slot1
	visible = true
	_root.visible = true
	_set_commands_enabled(true)
	_list_scroll.visible = false
	_acted_label.visible = false
	_cmd_grid.visible = true
	_nav.clear()
	get_viewport().gui_release_focus()
	call_deferred("_release_focus_again")
	_rebuild_cards()
	_setup_art()
	_rebuild_enemy_hp_rows()
	_show_command_or_acted()
	_refresh()
	if wild:
		_log_label.text = "遇上了%s！" % _encounter_lead_name()
	else:
		_log_label.text = "%s挡住了去路！" % _encounter_lead_name()


func _release_focus_again() -> void:
	if visible:
		get_viewport().gui_release_focus()
		_set_commands_enabled(true)


func _card_width() -> float:
	return floorf((CARD_AREA_W - CARD_GAP * float(CARD_SLOTS - 1)) / float(CARD_SLOTS))


func _make_stat_bar(parent: Control, x: float, y: float, w: float, h: float, fill_color: Color) -> Dictionary:
	## Exact-height bar (ColorRect). ProgressBar theme height was overlapping labels.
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
	return {"fill": fill, "inner_w": w - 2.0, "max": 1.0, "value": 0.0}


func _set_stat_bar(bar: Dictionary, value: float, max_value: float) -> void:
	bar.max = maxf(1.0, max_value)
	bar.value = clampf(value, 0.0, bar.max)
	var fill: ColorRect = bar.fill
	fill.size.x = bar.inner_w * (bar.value / bar.max)


func _card_ids_ordered() -> Array:
	## Left→right = slots 4,2,3,1; skip empty / dead (pack left).
	var out: Array = []
	for s in _Formation.CARD_SLOT_ORDER:
		var id := str(_party_slots.get(int(s), ""))
		if id != "" and Game.is_alive(id):
			out.append(id)
	return out


func _rebuild_cards() -> void:
	for c in _cards_host.get_children():
		c.queue_free()
	_card_ui.clear()
	var w := _card_width()
	var ordered: Array = _card_ids_ordered()
	for i in ordered.size():
		var id := str(ordered[i])
		var panel := Panel.new()
		panel.position = Vector2(float(i) * (w + CARD_GAP), 0)
		panel.size = Vector2(w, 164)
		panel.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.24, 0.17, 0.11, 0.95), Color("c4a882")))
		_cards_host.add_child(panel)

		## Left square bust; right name + HP/MP stack. No special star mark.
		var face_side := 72.0
		var face_frame := ColorRect.new()
		face_frame.color = Color("e6c36a")
		face_frame.position = Vector2(10, 12)
		face_frame.size = Vector2(face_side, face_side)
		face_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(face_frame)
		var face_bg := ColorRect.new()
		face_bg.color = Color("2a1c10")
		face_bg.position = Vector2(2, 2)
		face_bg.size = Vector2(face_side - 4, face_side - 4)
		face_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face_frame.add_child(face_bg)
		var face := TextureRect.new()
		face.texture = _ActorVisual.bust_atlas_for(id)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_SCALE
		face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		face.position = Vector2(3, 3)
		face.size = Vector2(face_side - 6, face_side - 6)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face_frame.add_child(face)

		var x0 := 10.0 + face_side + 10.0
		var bar_w := w - x0 - 12.0
		var nm := Label.new()
		nm.position = Vector2(x0, 10)
		nm.size = Vector2(bar_w, 26)
		nm.clip_text = true
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_Ui.apply_label(nm, 18)
		panel.add_child(nm)

		const BAR_H := 8.0
		const TEXT_H := 20.0
		const GAP_AFTER_BAR := 2.0
		const GAP_BETWEEN := 6.0
		var y := 40.0
		var hp_bar: Dictionary = _make_stat_bar(panel, x0, y, bar_w, BAR_H, Color("c43a3a"))
		y += BAR_H + GAP_AFTER_BAR
		var hp_text := Label.new()
		hp_text.position = Vector2(x0, y)
		hp_text.size = Vector2(bar_w, TEXT_H)
		hp_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_Ui.apply_label(hp_text, 15, Color("c4a882"))
		panel.add_child(hp_text)
		y += TEXT_H + GAP_BETWEEN
		var mp_bar: Dictionary = _make_stat_bar(panel, x0, y, bar_w, BAR_H, Color("3a7ec4"))
		y += BAR_H + GAP_AFTER_BAR
		var mp_text := Label.new()
		mp_text.position = Vector2(x0, y)
		mp_text.size = Vector2(bar_w, TEXT_H)
		mp_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_Ui.apply_label(mp_text, 15, Color("c4a882"))
		panel.add_child(mp_text)
		y += TEXT_H + GAP_BETWEEN
		## Level / exp bar under HP·MP (legacy battle card).
		var exp_bar: Dictionary = _make_stat_bar(panel, x0, y, bar_w, BAR_H, Color("e6c36a"))
		y += BAR_H + GAP_AFTER_BAR
		var exp_text := Label.new()
		exp_text.position = Vector2(x0, y)
		exp_text.size = Vector2(bar_w, TEXT_H)
		exp_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		exp_text.clip_text = true
		_Ui.apply_label(exp_text, 14, Color("c4a882"))
		panel.add_child(exp_text)

		var hit := Button.new()
		hit.flat = true
		hit.focus_mode = Control.FOCUS_NONE
		hit.position = Vector2.ZERO
		hit.size = panel.size
		var tid: String = id
		hit.pressed.connect(func(): _select_active(tid))
		panel.add_child(hit)
		_card_ui[id] = {
			"panel": panel,
			"name": nm,
			"hp_bar": hp_bar,
			"mp_bar": mp_bar,
			"exp_bar": exp_bar,
			"hp_text": hp_text,
			"mp_text": mp_text,
			"exp_text": exp_text,
		}


func _setup_art() -> void:
	for id in _hero_sprites.keys():
		var old = _hero_sprites[id]
		if is_instance_valid(old):
			old.queue_free()
	_hero_sprites.clear()
	for uid in _enemy_sprites.keys():
		var old_e = _enemy_sprites[uid]
		if is_instance_valid(old_e):
			old_e.queue_free()
	_enemy_sprites.clear()

	## Party: feet at formation slots; larger sprites; z by feet Y.
	var party_list: Array = []
	for s in _party_slots.keys():
		party_list.append({"slot": int(s), "id": str(_party_slots[s])})
	party_list.sort_custom(func(a, b): return _Formation.party_feet(int(a.slot)).y < _Formation.party_feet(int(b.slot)).y)
	for entry in party_list:
		var id := str(entry.id)
		var slot := int(entry.slot)
		var spr := Sprite2D.new()
		spr.centered = true
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.texture = _Art.load_texture(_Art.battle_art_path(id))
		spr.position = _Formation.party_feet(slot)
		spr.z_index = int(spr.position.y)
		if spr.texture:
			var hs := minf(1.0, 200.0 / float(spr.texture.get_height()))
			spr.scale = Vector2(hs, hs)
			spr.offset = Vector2(0, -spr.texture.get_height() * 0.5)
		_stage.add_child(spr)
		_hero_sprites[id] = spr

	## Enemies: face party (negative X scale), formation feet; draw back-to-front by Y.
	var foe_list: Array = Game.battle_enemies.duplicate()
	foe_list.sort_custom(func(a, b): return _Formation.enemy_feet(int(a.get("slot", 1))).y < _Formation.enemy_feet(int(b.get("slot", 1))).y)
	for e in foe_list:
		var uid := str(e.get("uid", ""))
		var slot_e := int(e.get("slot", 1))
		var spr_e := Sprite2D.new()
		spr_e.centered = true
		spr_e.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr_e.texture = _Art.load_texture(_Art.monster_art_path(str(e.get("id", ""))))
		spr_e.position = _Formation.enemy_feet(slot_e)
		spr_e.z_index = int(spr_e.position.y)
		if spr_e.texture:
			var es := minf(1.0, 150.0 / float(spr_e.texture.get_height()))
			spr_e.scale = Vector2(-es, es)
			spr_e.offset = Vector2(0, -spr_e.texture.get_height() * 0.5)
		_stage.add_child(spr_e)
		_enemy_sprites[uid] = spr_e
	_paint_hero_art()
	_paint_enemy_art()


func _paint_hero_art() -> void:
	for id in _hero_sprites.keys():
		var spr: Sprite2D = _hero_sprites[id]
		if not is_instance_valid(spr):
			continue
		var alive := Game.is_alive(id)
		spr.modulate = Color(0.45, 0.45, 0.45, 1.0) if not alive else Color.WHITE
		if id == _active and alive:
			spr.modulate = Color(1.05, 1.02, 0.9, 1.0)


func _paint_enemy_art() -> void:
	for e in Game.battle_enemies:
		var uid := str(e.get("uid", ""))
		if not _enemy_sprites.has(uid):
			continue
		var spr: Sprite2D = _enemy_sprites[uid]
		if not is_instance_valid(spr):
			continue
		spr.visible = int(e.get("hp", 0)) > 0
		spr.modulate = Color.WHITE


func _rebuild_enemy_hp_rows() -> void:
	for c in _enemy_hp_box.get_children():
		c.queue_free()
	_enemy_hp_rows.clear()
	## Top→bottom = slots 1..4 among living (pack up).
	var living: Array = Game.living_battle_enemies()
	living.sort_custom(func(a, b): return int(a.get("slot", 0)) < int(b.get("slot", 0)))
	var labels: Array = _Formation.display_names_for_enemies(living)
	var row_h := 22.0
	var n := living.size()
	_enemy_panel.size.y = maxf(36.0, 16.0 + float(n) * (row_h + 5.0))
	_enemy_panel.position.y = float(SCENE_H) - _enemy_panel.size.y - 12.0
	_enemy_hp_box.size.y = _enemy_panel.size.y - 16.0
	for i in n:
		var e: Dictionary = living[i]
		var uid := str(e.get("uid", ""))
		var row := Control.new()
		row.custom_minimum_size = Vector2(ENEMY_HP_PANEL_W - 20.0, row_h)
		_enemy_hp_box.add_child(row)
		var nm := Label.new()
		nm.position = Vector2(0, 0)
		nm.size = Vector2(108, row_h)
		nm.clip_text = true
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_Ui.apply_label(nm, 13)
		nm.text = str(labels[i]) if i < labels.size() else "Lv%d %s" % [int(e.get("level", 1)), str(e.get("name", "?"))]
		row.add_child(nm)
		var bar_x := 112.0
		var bar_w := ENEMY_HP_PANEL_W - 20.0 - bar_x - 56.0
		var bg := ColorRect.new()
		bg.position = Vector2(bar_x, 6)
		bg.size = Vector2(bar_w, 10)
		bg.color = Color("3a2018")
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(bg)
		var fill := ColorRect.new()
		fill.position = Vector2(bar_x + 1, 7)
		fill.size = Vector2(bar_w - 2, 8)
		fill.color = Color("c43a3a")
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(fill)
		var enum_l := Label.new()
		enum_l.position = Vector2(bar_x + bar_w + 4, 0)
		enum_l.size = Vector2(52, row_h)
		enum_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		enum_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_Ui.apply_label(enum_l, 12)
		row.add_child(enum_l)
		_enemy_hp_rows[uid] = {"name": nm, "fill": fill, "enum": enum_l, "inner_w": bar_w - 2.0}


func _refresh() -> void:
	for id in _card_ui.keys():
		var ui: Dictionary = _card_ui[id]
		var sheet: Dictionary = Game.combat_sheet(id)
		var pool: Dictionary = Game.member(id)
		ui.name.text = str(sheet.name)
		_set_stat_bar(ui.hp_bar, float(pool.hp), float(sheet.max_hp))
		ui.hp_text.text = "HP %d/%d" % [pool.hp, sheet.max_hp]
		_set_stat_bar(ui.mp_bar, float(pool.mp), float(sheet.max_mp))
		ui.mp_text.text = "MP %d/%d" % [pool.mp, sheet.max_mp]
		var level := int(pool.get("level", sheet.get("level", 1)))
		var gap: Dictionary = Game.exp_to_next(id)
		var need := int(gap.get("need", 0))
		var expv := int(gap.get("have", 0))
		if bool(gap.get("maxed", false)):
			_set_stat_bar(ui.exp_bar, 1.0, 1.0)
			ui.exp_text.text = "Lv %d  已满级" % level
		else:
			_set_stat_bar(ui.exp_bar, float(expv), float(maxi(1, need)))
			ui.exp_text.text = "Lv %d  %d/%d" % [level, expv, need]
		var selected: bool = id == _active
		ui.panel.add_theme_stylebox_override(
			"panel",
			_Ui.panel_style(
				Color(0.28, 0.2, 0.12, 0.98) if selected else Color(0.24, 0.17, 0.11, 0.95),
				Color("e6c36a") if selected else Color("c4a882")
			)
		)
	_refresh_enemy_hp_values()
	_paint_hero_art()
	_paint_enemy_art()


func _refresh_enemy_hp_values() -> void:
	## Rebuild row list when living set changes (deaths); else update fills.
	var living: Array = Game.living_battle_enemies()
	var need_rebuild := living.size() != _enemy_hp_rows.size()
	if not need_rebuild:
		for e in living:
			if not _enemy_hp_rows.has(str(e.get("uid", ""))):
				need_rebuild = true
				break
	if need_rebuild:
		_rebuild_enemy_hp_rows()
	for e in Game.battle_enemies:
		var uid := str(e.get("uid", ""))
		if not _enemy_hp_rows.has(uid):
			continue
		var row: Dictionary = _enemy_hp_rows[uid]
		var hp := float(e.get("hp", 0))
		var mx := maxf(1.0, float(e.get("max_hp", 1)))
		var fill: ColorRect = row.fill
		fill.size.x = float(row.inner_w) * clampf(hp / mx, 0.0, 1.0)
		row.enum.text = "%d/%d" % [int(hp), int(mx)]


func _select_active(id: String) -> void:
	if _busy or _mode == Mode.BUSY or _mode == Mode.RESULT:
		return
	if not Game.is_alive(id):
		return
	if id not in Game.battle_line:
		return
	_active = id
	_aim_item = ""
	_show_command_or_acted()
	_refresh()


func _has_acted(id: String) -> bool:
	return bool(_acted.get(id, false))


func _all_living_acted() -> bool:
	for id in Game.battle_living_ids():
		if not _has_acted(id):
			return false
	return true


func _pick_next_unacted() -> String:
	for id in Game.battle_line:
		var sid := str(id)
		if Game.is_alive(sid) and not _has_acted(sid):
			return sid
	var living: Array = Game.battle_living_ids()
	return str(living[0]) if living.size() > 0 else ""


func _run_skip_ally_turn() -> void:
	if not visible or _busy:
		return
	if not _BattleStatus.has_skip(_BattleStatus.ally_key(_active)):
		_show_command_or_acted()
		return
	_busy = true
	_set_commands_enabled(false)
	var sheet: Dictionary = Game.combat_sheet(_active)
	_log_label.text = "%s无法行动！" % str(sheet.get("name", _active))
	await _pause(LOG_HOLD)
	await _finish_player_action()


func _show_command_or_acted() -> void:
	if _BattleStatus.has_skip(_BattleStatus.ally_key(_active)):
		call_deferred("_run_skip_ally_turn")
		return
	_list_scroll.visible = false
	_mode = Mode.COMMAND
	if _has_acted(_active):
		_cmd_grid.visible = false
		_acted_label.visible = true
		_nav.clear()
	else:
		_acted_label.visible = false
		_cmd_grid.visible = true
		_set_commands_enabled(true)
		_rebuild_command_nav()


func _rebuild_command_nav() -> void:
	## Permanent buttons keep their pressed signals; refresh the cursor list only.
	## Always clear first so mouse_entered handlers are not stacked across battles.
	_disconnect_cmd_hovers()
	_nav.clear()
	_nav.add(_btn_attack, _on_attack)
	_nav.add(_btn_item, _on_item)
	_nav.add(_btn_skill, _on_skill_menu)
	_nav.add(_btn_flee, _on_flee)
	_nav.set_cursor(0)
	_set_commands_enabled(true)
	get_viewport().gui_release_focus()


func _disconnect_cmd_hovers() -> void:
	## UiNav.add connects mouse_entered each time; drop old ones before re-adding.
	for b in [_btn_attack, _btn_item, _btn_skill, _btn_flee]:
		if b == null:
			continue
		var conns: Array = b.mouse_entered.get_connections()
		for c in conns:
			var cb: Callable = c.get("callable", Callable())
			if cb.is_valid():
				b.mouse_entered.disconnect(cb)


func _clear_list_box() -> void:
	for c in _list_box.get_children():
		c.queue_free()
	if _list_scroll != null:
		_list_scroll.scroll_vertical = 0


func _show_list_mode(mode: int) -> void:
	_mode = mode
	_cmd_grid.visible = false
	_acted_label.visible = false
	_list_scroll.visible = true
	_clear_list_box()
	_nav.clear()


func _add_list_row(text: String, act: Callable) -> void:
	var b := _make_cmd(text, act)
	b.custom_minimum_size = Vector2(380, 40)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_child(b)
	_nav.add(b, act)


func _show_skill_list() -> void:
	_show_list_mode(Mode.SKILL)
	var any := false
	for rec in Game.learned_of(_active):
		if typeof(rec) != TYPE_DICTIONARY or not bool(rec.get("on", false)):
			continue
		var sk: Dictionary = _GameData.skill_by_id(str(rec.get("id", "")))
		if sk.is_empty():
			continue
		any = true
		var sid := str(sk.id)
		var label := "%s  %dMP" % [sk.name, sk.mp]
		if str(sk.get("weapon", "any")) == "spear":
			label = "%s-枪  %dMP" % [sk.name, sk.mp]
		_add_list_row(label, func(): _on_cast_skill(sid))
	if not any:
		_add_list_row("没有出战技能", _show_command_or_acted)
	_add_list_row("返回", _show_command_or_acted)
	_nav.set_cursor(0)


func _show_item_list() -> void:
	_show_list_mode(Mode.ITEM)
	var rows: Array = Game.bag_entries_for("use")
	if rows.is_empty():
		_add_list_row("没有可使用的道具", _show_command_or_acted)
	else:
		for row in rows:
			var key := str(row.key)
			var def: Dictionary = row.def
			var count := int(row.count)
			var k: String = key
			_add_list_row("%s  x%d" % [def.name, count], func(): _begin_item_aim(k))
	_add_list_row("返回", _show_command_or_acted)
	_nav.set_cursor(0)


func _show_aim_list() -> void:
	_show_list_mode(Mode.AIM)
	_log_label.text = "选择要治疗的伙伴。"
	for id in Game.battle_living_ids():
		var sheet: Dictionary = Game.combat_sheet(id)
		var pool: Dictionary = Game.member(id)
		var tid: String = id
		_add_list_row("%s  HP %d/%d" % [sheet.name, pool.hp, sheet.max_hp], func(): _use_item_on(tid))
	_add_list_row("返回", _show_item_list)
	_nav.set_cursor(0)


func _accepting_nav() -> bool:
	return visible and _root != null and _root.visible and not _busy and _mode != Mode.BUSY and _mode != Mode.RESULT


func _just(action: String) -> bool:
	return Input.is_action_just_pressed(action)


func _just_up() -> bool:
	return _just("move_up") or _just("ui_up")


func _just_down() -> bool:
	return _just("move_down") or _just("ui_down")


func _just_left() -> bool:
	return _just("move_left") or _just("ui_left")


func _just_right() -> bool:
	return _just("move_right") or _just("ui_right")


func _just_accept() -> bool:
	return _just("interact") or _just("ui_accept")


func _just_back() -> bool:
	return _just("open_menu") or _just("ui_cancel")


func _process(_delta: float) -> void:
	## Poll just_pressed so the first battle round is not blocked by leftover GUI focus
	## or another node's _input marking the event handled before this overlay sees it.
	if not _accepting_nav():
		return
	if _mode == Mode.COMMAND and _has_acted(_active):
		if _just_left() or _just_up():
			_cycle_active(-1)
		elif _just_right() or _just_down():
			_cycle_active(1)
		return
	if _mode == Mode.SKILL or _mode == Mode.ITEM or _mode == Mode.AIM:
		if _just_back():
			if _mode == Mode.AIM:
				_show_item_list()
			else:
				_show_command_or_acted()
			return
		if _nav.size() <= 0:
			return
		if _just_up():
			_nav.set_cursor(_nav.cursor - 1)
		elif _just_down():
			_nav.set_cursor(_nav.cursor + 1)
		elif _just_accept():
			_nav.activate()
		return
	if _mode == Mode.COMMAND and not _has_acted(_active):
		if _nav.size() == 0:
			_rebuild_command_nav()
		_nav_command_just_pressed()


func _nav_command_just_pressed() -> void:
	if _nav.size() <= 0:
		return
	var cols: int = 2
	var n: int = _nav.size()
	var rows: int = int(ceil(float(n) / float(cols)))
	var row: int = int(_nav.cursor / cols)
	var col: int = int(_nav.cursor % cols)
	if _just_left():
		col = posmod(col - 1, cols)
		_nav.set_cursor(mini(row * cols + col, n - 1))
	elif _just_right():
		col = posmod(col + 1, cols)
		var idx: int = row * cols + col
		if idx >= n:
			idx = mini(row * cols + cols - 1, n - 1)
		_nav.set_cursor(idx)
	elif _just_up():
		row = posmod(row - 1, rows)
		var idx2: int = row * cols + col
		if idx2 >= n:
			idx2 = n - 1
		_nav.set_cursor(idx2)
	elif _just_down():
		row = posmod(row + 1, rows)
		var idx3: int = row * cols + col
		if idx3 >= n:
			idx3 = n - 1
		_nav.set_cursor(idx3)
	elif _just_accept():
		_nav.activate()


func _cycle_active(delta: int) -> void:
	var living: Array = Game.battle_living_ids()
	if living.is_empty():
		return
	var idx := living.find(_active)
	if idx < 0:
		idx = 0
	idx = posmod(idx + delta, living.size())
	_select_active(str(living[idx]))


func _on_attack() -> void:
	if _busy or _has_acted(_active):
		return
	var living: Array = Game.living_battle_enemies()
	if living.is_empty():
		return
	if living.size() == 1:
		_run_player_strike(100, 100, "", "", str(living[0].get("uid", "")))
		return
	_aim_skill_id = ""
	_show_enemy_aim("选择攻击目标。")


func _on_item() -> void:
	if _busy or _has_acted(_active):
		return
	var rows: Array = Game.bag_entries_for("use")
	if rows.is_empty():
		_log_label.text = "没有可使用的道具。"
		return
	_show_item_list()


func _on_skill_menu() -> void:
	if _busy or _has_acted(_active):
		return
	_show_skill_list()


func _begin_item_aim(item_id: String) -> void:
	if Game.item_count(item_id) <= 0:
		_log_label.text = "没有%s。" % str(_GameData.item_by_id(item_id).get("name", "这个道具"))
		_show_item_list()
		return
	_aim_item = item_id
	_show_aim_list()


func _use_item_on(target_id: String) -> void:
	if _busy or _aim_item == "":
		return
	var item_def: Dictionary = _GameData.item_by_id(_aim_item)
	var sheet: Dictionary = Game.combat_sheet(target_id)
	var pool: Dictionary = Game.member(target_id)
	if int(item_def.get("heal", 0)) > 0 and int(pool.hp) >= int(sheet.max_hp) and int(item_def.get("mp_heal", 0)) <= 0:
		_log_label.text = "生命值是满的。"
		return
	if int(item_def.get("heal", 0)) > 0 and int(item_def.get("mp_heal", 0)) > 0:
		if int(pool.hp) >= int(sheet.max_hp) and int(pool.mp) >= int(sheet.max_mp):
			_log_label.text = "生命值和魔力都是满的。"
			return
	var user_name := str(Game.member(_active).get("name", _active))
	var target_name := str(pool.get("name", target_id))
	var result: Dictionary = Game.use_consumable(_aim_item, target_id)
	if not bool(result.get("ok", false)):
		_log_label.text = str(result.get("msg", "没有效果。"))
		return
	if bool(result.get("death", false)):
		_log_label.text = str(result.msg)
		Game.mark_battle_ko(target_id)
		_rebuild_cards()
		_refresh()
		await _finish_player_action()
		return
	var gained := int(result.get("gained_hp", 0))
	if gained > 0:
		_log_label.text = "%s对%s使用了%s，回复 %d 点生命。" % [user_name, target_name, item_def.name, gained]
	else:
		_log_label.text = "%s对%s使用了%s。%s" % [user_name, target_name, item_def.name, result.get("msg", "")]
	_aim_item = ""
	_rebuild_cards()
	_refresh()
	await _finish_player_action()


func _on_cast_skill(skill_id: String) -> void:
	if _busy or _has_acted(_active):
		return
	var sk: Dictionary = _GameData.skill_by_id(skill_id)
	if sk.is_empty():
		return
	if str(sk.get("weapon", "any")) == "spear":
		var set: Dictionary = Game.gear_sets.get(_active, {})
		var wid := str(set.get("weapon", ""))
		var gdef: Dictionary = _GameData.gear_by_id(wid)
		if str(gdef.get("type", "")) != "spear":
			_log_label.text = "武器不符。"
			return
	var pool: Dictionary = Game.member(_active)
	if int(pool.mp) < int(sk.mp):
		_log_label.text = "魔力不足。"
		return
	if str(sk.get("target", "enemy")) == "self":
		# Self skills: heal percent of max HP on a chosen ally (emergency bandage).
		_show_list_mode(Mode.AIM)
		_log_label.text = "选择要施加的伙伴。"
		for id in Game.battle_living_ids():
			var sheet: Dictionary = Game.combat_sheet(id)
			var m: Dictionary = Game.member(id)
			var tid: String = id
			_add_list_row("%s  HP %d/%d" % [sheet.name, m.hp, sheet.max_hp], func(): _cast_self_skill(skill_id, tid))
		_add_list_row("返回", _show_skill_list)
		_nav.set_cursor(0)
		return
	var foes: Array = Game.living_battle_enemies()
	if foes.is_empty():
		return
	if foes.size() == 1:
		pool.mp = int(pool.mp) - int(sk.mp)
		Game.party[_active] = pool
		_show_command_or_acted()
		_run_player_strike(
			int(sk.get("atk_percent", 100)),
			int(sk.get("hit", 100)),
			"使出了%s！" % str(sk.name),
			str(sk.get("anim", "")),
			str(foes[0].get("uid", "")),
			skill_id
		)
		return
	_aim_skill_id = skill_id
	_show_enemy_aim("选择技能目标。")


func _show_enemy_aim(prompt: String) -> void:
	_show_list_mode(Mode.AIM)
	_log_label.text = prompt
	var living: Array = Game.living_battle_enemies()
	living.sort_custom(func(a, b): return int(a.get("slot", 0)) < int(b.get("slot", 0)))
	var labels: Array = _Formation.display_names_for_enemies(living)
	for i in living.size():
		var e: Dictionary = living[i]
		var uid := str(e.get("uid", ""))
		var label := str(labels[i]) if i < labels.size() else str(e.get("name", "?"))
		var row_txt := "%s  HP %d/%d" % [label, int(e.hp), int(e.max_hp)]
		_add_list_row(row_txt, func(): _on_enemy_aimed(uid))
	_add_list_row("返回", func():
		_aim_skill_id = ""
		_show_command_or_acted()
	)
	_nav.set_cursor(0)


func _on_enemy_aimed(uid: String) -> void:
	if _busy:
		return
	if _aim_skill_id != "":
		var skill_id := _aim_skill_id
		_aim_skill_id = ""
		var sk: Dictionary = _GameData.skill_by_id(skill_id)
		var pool: Dictionary = Game.member(_active)
		if int(pool.mp) < int(sk.mp):
			_log_label.text = "魔力不足。"
			_show_command_or_acted()
			return
		pool.mp = int(pool.mp) - int(sk.mp)
		Game.party[_active] = pool
		_show_command_or_acted()
		_run_player_strike(
			int(sk.get("atk_percent", 100)),
			int(sk.get("hit", 100)),
			"使出了%s！" % str(sk.name),
			str(sk.get("anim", "")),
			uid,
			skill_id
		)
		return
	_show_command_or_acted()
	_run_player_strike(100, 100, "", "", uid, "")


func _cast_self_skill(skill_id: String, target_id: String) -> void:
	if _busy:
		return
	_busy = true
	_set_commands_enabled(false)
	var sk: Dictionary = _GameData.skill_by_id(skill_id)
	var pool: Dictionary = Game.member(_active)
	if int(pool.mp) < int(sk.mp):
		_log_label.text = "魔力不足。"
		_busy = false
		_show_command_or_acted()
		return
	pool.mp = int(pool.mp) - int(sk.mp)
	Game.party[_active] = pool
	_log_label.text = "%s使出了%s！" % [pool.get("name", _active), sk.name]
	_show_command_or_acted()
	var impact := _ally_impact(target_id)
	var tgt_spr: Sprite2D = null
	if _hero_sprites.has(target_id):
		tgt_spr = _hero_sprites[target_id]
	await _fx.play_skill_fx(str(sk.get("anim", "bandage")), {
		"caster": _caster_sprite(),
		"target_pos": impact,
		"target_sprite": tgt_spr,
	})
	var sheet: Dictionary = Game.combat_sheet(target_id)
	var target: Dictionary = Game.member(target_id)
	var ally_k := _BattleStatus.ally_key(target_id)
	var heal_amt := _BattleStatus.heal_amount_from_skill(skill_id, int(sheet.max_hp))
	var parts: PackedStringArray = []
	if heal_amt > 0:
		var before := int(target.hp)
		target.hp = _Logic.heal(before, int(sheet.max_hp), heal_amt)
		Game.party[target_id] = target
		var gained := int(target.hp) - before
		parts.append("回复 %d 点生命" % gained)
	var notes: PackedStringArray = _BattleStatus.apply_skill_effects(skill_id, ally_k)
	for n in notes:
		parts.append(str(n).trim_suffix("。"))
	if parts.is_empty():
		_log_label.text = "%s对%s使出了%s。" % [
			pool.get("name", _active), target.get("name", target_id), sk.name
		]
	else:
		_log_label.text = "%s对%s使出了%s，%s。" % [
			pool.get("name", _active), target.get("name", target_id), sk.name, "，".join(parts)
		]
	_refresh()
	await _finish_player_action()


func _on_flee() -> void:
	if _busy or _has_acted(_active):
		return
	_busy = true
	_set_commands_enabled(false)
	var foe: Dictionary = _foe_primary()
	var actor: Dictionary = Game.member(_active)
	var flee: Dictionary = _Logic.flee_chance(int(foe.get("rank", 1)), int(actor.level), int(foe.get("level", 1)), _GameData.flee_rule())
	var name := str(actor.get("name", _active))
	if flee.blocked:
		_log_label.text = "无法逃跑。"
		await _pause(LOG_HOLD)
		_busy = false
		_set_commands_enabled(true)
		_show_command_or_acted()
		return
	# Flee attempt consumes this member's action whether it works or not.
	_acted[_active] = true
	if randf() * 100.0 >= float(flee.chance):
		_log_label.text = "%s没能逃走。" % name
		await _pause(LOG_HOLD)
		## Same contract as _finish_player_action: spent action → tick statuses once.
		_BattleStatus.tick(_BattleStatus.ally_key(_active))
		if _all_living_acted():
			await _enemy_turn()
		else:
			_active = _pick_next_unacted()
			_busy = false
			_set_commands_enabled(true)
			_show_command_or_acted()
			_refresh()
		return
	_log_label.text = "%s逃走了。" % name
	await _pause(LOG_HOLD)
	_set_commands_enabled(true)
	_close_battle()


func _set_commands_enabled(on: bool) -> void:
	for b in [_btn_attack, _btn_item, _btn_skill, _btn_flee]:
		if b != null:
			b.disabled = not on


func _caster_sprite() -> Sprite2D:
	if _hero_sprites.has(_active) and is_instance_valid(_hero_sprites[_active]):
		return _hero_sprites[_active]
	return null


func _enemy_impact(uid: String) -> Vector2:
	if _enemy_sprites.has(uid) and is_instance_valid(_enemy_sprites[uid]):
		return _enemy_sprites[uid].position + Vector2(0, -110)
	return Vector2(1000, 280)


func _enemy_sprite(uid: String) -> Sprite2D:
	if _enemy_sprites.has(uid) and is_instance_valid(_enemy_sprites[uid]):
		return _enemy_sprites[uid]
	return null


func _ally_impact(id: String) -> Vector2:
	if _hero_sprites.has(id) and is_instance_valid(_hero_sprites[id]):
		return _hero_sprites[id].position + Vector2(0, -140)
	return Vector2(250, SCENE_H - 160)


func _display_name_for_uid(uid: String) -> String:
	var living: Array = Game.living_battle_enemies()
	## Include the targeted foe even if just killed this frame — use full list by slot.
	var ordered: Array = Game.battle_enemies.duplicate()
	ordered.sort_custom(func(a, b): return int(a.get("slot", 0)) < int(b.get("slot", 0)))
	var labels: Array = _Formation.display_names_for_enemies(ordered)
	for i in ordered.size():
		if str(ordered[i].get("uid", "")) == uid:
			return str(labels[i]) if i < labels.size() else str(ordered[i].get("name", "?"))
	return "敌人"


func _run_player_strike(
	atk_percent: int,
	skill_hit: int,
	lead: String,
	skill_anim: String = "",
	target_uid: String = "",
	skill_id: String = ""
) -> void:
	_busy = true
	_set_commands_enabled(false)
	_cmd_grid.visible = true
	_list_scroll.visible = false
	_acted_label.visible = false
	var sheet: Dictionary = Game.combat_sheet(_active)
	var foe: Dictionary = Game.battle_enemy_by_uid(target_uid)
	if foe.is_empty() or int(foe.get("hp", 0)) <= 0:
		var living0: Array = Game.living_battle_enemies()
		if living0.is_empty():
			await _victory()
			return
		foe = living0[0]
		target_uid = str(foe.get("uid", ""))
	var dname := _display_name_for_uid(target_uid)
	if lead == "":
		_log_label.text = "%s攻击了%s！" % [sheet.name, dname]
	else:
		_log_label.text = str(sheet.name) + lead
	var tgt_spr: Sprite2D = _enemy_sprite(target_uid)
	var impact := _enemy_impact(target_uid)
	if skill_anim != "":
		await _fx.play_skill_fx(skill_anim, {
			"caster": _caster_sprite(),
			"target_pos": impact,
			"target_sprite": tgt_spr,
		})
	else:
		## Normal attack: party member lunges forward like skill cast poses.
		await _fx.attack_lunge(_caster_sprite())

	var ally_k := _BattleStatus.ally_key(_active)
	var foe_k := _BattleStatus.foe_key(target_uid)
	var atk_use := _BattleStatus.modified_stat(ally_k, int(sheet.atk), "atk")
	var def_use := _BattleStatus.modified_stat(foe_k, int(foe.def), "def")
	var pct := atk_percent
	var do_damage := skill_id == "" or _BattleStatus.skill_has_damage_effect(skill_id) or pct > 0
	if skill_id != "" and not _BattleStatus.skill_has_damage_effect(skill_id) and pct <= 0:
		do_damage = false
		pct = 100 ## hit check only
	var blow: Dictionary = _Logic.strike(
		atk_use, def_use, int(sheet.crit), int(foe.tough),
		str(sheet.element), str(foe.get("element", "")),
		int(sheet.hit), int(foe.get("dodge", 0)),
		_GameData.crit_rule(), _GameData.hit_rule(), _GameData.element_rule(),
		pct, skill_hit
	)
	if blow.hit:
		if do_damage:
			var new_hp := _Logic.apply_damage(int(foe.hp), int(blow.amount))
			Game.set_battle_enemy_hp(target_uid, new_hp)
			await _fx.hit_react(tgt_spr)
			await _show_hit(int(blow.amount), blow.crit, impact)
			_log_label.text = _damage_line(int(blow.amount), blow.crit)
			if new_hp <= 0:
				_log_label.text = "打倒了%s！" % dname
		else:
			await _fx.hit_react(tgt_spr)
			_log_label.text = "命中了%s！" % dname
		if skill_id != "" and int(Game.battle_enemy_by_uid(target_uid).get("hp", 0)) > 0:
			var notes: PackedStringArray = _BattleStatus.apply_skill_effects(skill_id, foe_k)
			if notes.size() > 0:
				_log_label.text = "%s%s" % [_log_label.text, "".join(notes)]
	else:
		_log_label.text = "没有命中。"
	_refresh()
	await _pause(LOG_HOLD)
	if Game.living_battle_enemies().is_empty():
		await _victory()
		return
	await _finish_player_action()


func _finish_player_action() -> void:
	_BattleStatus.tick(_BattleStatus.ally_key(_active))
	_acted[_active] = true
	_aim_item = ""
	_aim_skill_id = ""
	if Game.living_battle_enemies().is_empty():
		await _victory()
		return
	if Game.battle_living_ids().is_empty():
		await _defeat()
		return
	if _all_living_acted():
		await _enemy_turn()
		return
	_active = _pick_next_unacted()
	_busy = false
	_set_commands_enabled(true)
	_show_command_or_acted()
	_refresh()
	_log_label.text = "请选择行动。"


func _enemy_turn() -> void:
	_busy = true
	_set_commands_enabled(false)
	_ai_ctx.clear()
	var foes: Array = Game.living_battle_enemies()
	foes.sort_custom(func(a, b): return int(a.get("slot", 0)) < int(b.get("slot", 0)))
	var labels: Array = _Formation.display_names_for_enemies(foes)
	for i in foes.size():
		if Game.battle_living_ids().is_empty():
			await _defeat()
			return
		var foe: Dictionary = foes[i]
		## Re-read hp in case prior foe somehow changed list; skip dead.
		var live := Game.battle_enemy_by_uid(str(foe.get("uid", "")))
		if live.is_empty() or int(live.get("hp", 0)) <= 0:
			continue
		foe = live
		var uid := str(foe.get("uid", ""))
		var dname := str(labels[i]) if i < labels.size() else str(foe.get("name", "?"))
		Game.tick_enemy_skill_cooldowns(uid)
		var foe_k := _BattleStatus.foe_key(uid)
		if _BattleStatus.has_skip(foe_k):
			_log_label.text = "%s无法行动！" % dname
			await _pause(LOG_HOLD)
			_BattleStatus.tick(foe_k)
			continue
		var acts := maxi(1, int(foe.get("acts", 1)))
		for _a in acts:
			live = Game.battle_enemy_by_uid(uid)
			if live.is_empty() or int(live.get("hp", 0)) <= 0:
				break
			if Game.battle_living_ids().is_empty():
				await _defeat()
				return
			await _enemy_one_action(live, dname)
			_refresh()
			await _pause(LOG_HOLD)
		## One duration tick per foe turn package (not per multi-act).
		_BattleStatus.tick(foe_k)
	if Game.battle_living_ids().is_empty():
		await _defeat()
		return
	_acted.clear()
	_active = _pick_next_unacted()
	_busy = false
	_set_commands_enabled(true)
	_show_command_or_acted()
	_refresh()
	_log_label.text = "请选择行动。"


## One enemy action: MonsterAI decides; this layer only executes.
func _enemy_one_action(foe: Dictionary, dname: String) -> void:
	var uid := str(foe.get("uid", ""))
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var plan: Dictionary = _MonsterAI.decide(foe, rng, _ai_ctx)
	var action := str(plan.get("action", "attack"))
	var skill_id := str(plan.get("skill_id", ""))
	var target_id := str(plan.get("target_id", ""))
	var reason := str(plan.get("reason", ""))
	## Light teamwork: first damaging pick sets pack focus; heals reserve the ally.
	if reason == "heal" or reason == "heal_ally":
		_ai_ctx.reserve_heal(target_id)
	elif target_id != "" and Game.battle_living_ids().has(target_id):
		var ai_type := _MonsterAI.normalize_ai(str(foe.get("ai", "aggressive")))
		if ai_type == "aggressive" or ai_type == "tactical" or ai_type == "defensive" or ai_type == "boss":
			_ai_ctx.reserve_focus(target_id)
	if action == "skill" and skill_id != "":
		await _enemy_use_skill(foe, dname, skill_id, target_id)
		Game.update_battle_enemy(uid, {"last_skill_id": skill_id})
	else:
		await _enemy_basic_attack(foe, dname, target_id)
		Game.update_battle_enemy(uid, {"last_skill_id": ""})


func _enemy_basic_attack(foe: Dictionary, dname: String, target_id: String = "") -> void:
	var allies: Array = Game.battle_living_ids()
	if allies.is_empty():
		return
	if target_id == "" or not allies.has(target_id):
		target_id = str(allies[randi() % allies.size()])
	var sheet: Dictionary = Game.combat_sheet(target_id)
	var pool: Dictionary = Game.member(target_id)
	_log_label.text = "%s发动了攻击！" % dname
	await _pause(LOG_HOLD)
	var caster: Sprite2D = _enemy_sprite(str(foe.get("uid", "")))
	await _fx.attack_lunge(caster)
	var foe_k := _BattleStatus.foe_key(str(foe.get("uid", "")))
	var ally_k := _BattleStatus.ally_key(target_id)
	var blow: Dictionary = _Logic.strike(
		_BattleStatus.modified_stat(foe_k, int(foe.atk), "atk"),
		_BattleStatus.modified_stat(ally_k, int(sheet.def), "def"),
		int(foe.get("crit", 0)), int(sheet.tough),
		str(foe.get("element", "")), str(sheet.element),
		int(foe.get("hit", 0)), int(sheet.dodge),
		_GameData.crit_rule(), _GameData.hit_rule(), _GameData.element_rule()
	)
	await _apply_enemy_blow_to_ally(target_id, pool, blow)


func _enemy_use_skill(foe: Dictionary, dname: String, skill_id: String, target_id: String = "") -> void:
	var sk: Dictionary = _GameData.skill_by_id(skill_id)
	if sk.is_empty():
		await _enemy_basic_attack(foe, dname, target_id)
		return
	var uid := str(foe.get("uid", ""))
	var cd_turns := _GameData.monster_skill_cooldown_turns(int(sk.get("mp", 0)), int(foe.get("cd_divisor", 0)))
	## Start CD immediately so multi-act same turn cannot reuse this skill.
	var cds: Dictionary = foe.get("skill_cd", {}).duplicate(true)
	cds[skill_id] = cd_turns
	Game.update_battle_enemy(uid, {"skill_cd": cds})

	var target_mode := str(sk.get("target", "enemy"))
	var kind := str(sk.get("kind", ""))
	var anim := str(sk.get("anim", ""))
	var caster: Sprite2D = _enemy_sprite(uid)

	# Self / heal / ally-support: no MP spend; apply heal + any status on the foe key.
	var is_support := (
		target_mode == "self"
		or kind.find("治疗") >= 0
		or kind.find("回复") >= 0
		or kind.find("heal") >= 0
		or _BattleStatus.skill_has_heal_effect(skill_id)
	)
	if is_support:
		var heal_uid := target_id if target_id != "" else uid
		var heal_foe: Dictionary = Game.battle_enemy_by_uid(heal_uid)
		if heal_foe.is_empty() or int(heal_foe.get("hp", 0)) <= 0:
			heal_uid = uid
			heal_foe = foe
		var heal_name := str(heal_foe.get("name", heal_uid))
		_log_label.text = "%s使出了%s！" % [dname, str(sk.get("name", skill_id))]
		await _pause(LOG_HOLD)
		var impact := _enemy_impact(heal_uid)
		var heal_spr: Sprite2D = _enemy_sprite(heal_uid)
		await _fx.play_skill_fx(anim if anim != "" else "bandage", {
			"caster": caster,
			"target_pos": impact,
			"target_sprite": heal_spr,
		})
		var max_hp := int(heal_foe.get("max_hp", 1))
		var before := int(heal_foe.get("hp", 0))
		var heal_amt := _BattleStatus.heal_amount_from_skill(skill_id, max_hp)
		var parts: PackedStringArray = []
		if heal_amt > 0:
			var new_hp := _Logic.heal(before, max_hp, heal_amt)
			Game.set_battle_enemy_hp(heal_uid, new_hp)
			var gained := new_hp - before
			if heal_uid == uid:
				parts.append("回复了 %d 点生命" % gained)
			else:
				parts.append("为%s回复了 %d 点生命" % [heal_name, gained])
		var foe_notes: PackedStringArray = _BattleStatus.apply_skill_effects(
			skill_id, _BattleStatus.foe_key(heal_uid)
		)
		for n in foe_notes:
			parts.append(str(n).trim_suffix("。"))
		if parts.is_empty():
			_log_label.text = "%s使出了%s。" % [dname, str(sk.get("name", skill_id))]
		else:
			_log_label.text = "%s%s。" % [dname, "，".join(parts)]
		return

	# Offensive / status aimed at party.
	var allies: Array = Game.battle_living_ids()
	if allies.is_empty():
		return
	if target_id == "" or not allies.has(target_id):
		target_id = str(allies[randi() % allies.size()])
	var sheet: Dictionary = Game.combat_sheet(target_id)
	var pool: Dictionary = Game.member(target_id)
	_log_label.text = "%s使出了%s！" % [dname, str(sk.get("name", skill_id))]
	await _pause(LOG_HOLD)
	var hit_at := _ally_impact(target_id)
	var ally_spr: Sprite2D = _hero_sprites[target_id] if _hero_sprites.has(target_id) else null
	if anim != "":
		await _fx.play_skill_fx(anim, {
			"caster": caster,
			"target_pos": hit_at,
			"target_sprite": ally_spr,
		})
	else:
		await _fx.attack_lunge(caster)
	var atk_percent := int(sk.get("atk_percent", 100))
	var do_damage := _BattleStatus.skill_has_damage_effect(skill_id) or atk_percent > 0
	if not _BattleStatus.skill_has_damage_effect(skill_id) and atk_percent <= 0:
		do_damage = false
		atk_percent = 100
	elif atk_percent <= 0:
		atk_percent = 100
	var foe_k := _BattleStatus.foe_key(uid)
	var ally_k := _BattleStatus.ally_key(target_id)
	var blow: Dictionary = _Logic.strike(
		_BattleStatus.modified_stat(foe_k, int(foe.atk), "atk"),
		_BattleStatus.modified_stat(ally_k, int(sheet.def), "def"),
		int(foe.get("crit", 0)), int(sheet.tough),
		str(foe.get("element", "")), str(sheet.element),
		int(foe.get("hit", 0)), int(sheet.dodge),
		_GameData.crit_rule(), _GameData.hit_rule(), _GameData.element_rule(),
		atk_percent, int(sk.get("hit", 100))
	)
	if blow.hit:
		if do_damage:
			await _apply_enemy_blow_to_ally(target_id, pool, blow)
		else:
			_log_label.text = "命中了%s！" % str(pool.get("name", target_id))
		if Game.is_alive(target_id):
			var notes: PackedStringArray = _BattleStatus.apply_skill_effects(skill_id, ally_k)
			if notes.size() > 0:
				_log_label.text = "%s%s" % [_log_label.text, "".join(notes)]
	else:
		_log_label.text = "没有命中。"


func _apply_enemy_blow_to_ally(target_id: String, pool: Dictionary, blow: Dictionary) -> void:
	var hit_at := _ally_impact(target_id)
	var ally_spr: Sprite2D = null
	if _hero_sprites.has(target_id):
		ally_spr = _hero_sprites[target_id]
	if blow.hit:
		pool.hp = _Logic.apply_damage(int(pool.hp), int(blow.amount))
		Game.party[target_id] = pool
		await _fx.hit_react(ally_spr)
		await _show_hit(int(blow.amount), blow.crit, hit_at)
		_log_label.text = _damage_line(int(blow.amount), blow.crit)
		if int(pool.hp) <= 0:
			Game.mark_battle_ko(target_id)
			_log_label.text = "%s倒下了。" % str(pool.get("name", target_id))
			_rebuild_cards()
	else:
		_log_label.text = "没有命中。"


func _victory() -> void:
	_mode = Mode.RESULT
	var total_gold := 0
	var total_exp := 0
	var drop_notes: Array = []
	for e in Game.battle_enemies:
		total_gold += int(e.get("gold", 0))
		total_exp += int(e.get("exp", 0))
		var drop_id := str(e.get("drop_item", ""))
		if drop_id != "" and (randi() % 100) < int(e.get("drop_rate", 100)):
			var n := int(e.get("drop_count", 1))
			Game.add_item(drop_id, n)
			var idef: Dictionary = _GameData.item_by_id(drop_id)
			drop_notes.append(str(idef.get("name", drop_id)))
	Game.gold += total_gold
	for id in Game.battle_line:
		if Game.is_alive(str(id)):
			Game.give_exp(str(id), total_exp)
	if not _wild:
		Game.clear_minotaur()
	Game.notify_battle_won(str(Game.battle_monster_id))
	_log_label.text = "击败了%s！" % _encounter_lead_name()
	await _pause(LOG_HOLD)
	var drop_note := "、".join(PackedStringArray(drop_notes)) if drop_notes.size() > 0 else ""
	if drop_note != "":
		_log_label.text = "获得 %d 金币、%d 点经验和%s。" % [total_gold, total_exp, drop_note]
	else:
		_log_label.text = "获得 %d 金币、%d 点经验。" % [total_gold, total_exp]
	await _pause(1.1)
	_close_battle()


func _defeat() -> void:
	_mode = Mode.RESULT
	var before := Game.gold
	Game.gold = _Logic.gold_after_defeat(Game.gold)
	var lost := before - Game.gold
	Game.notify_battle_lost(str(Game.battle_monster_id))
	_log_label.text = "你被%s击倒了。" % _encounter_lead_name()
	await _pause(LOG_HOLD)
	_log_label.text = "金币失去一半（-%d）。你在南城门内醒来。" % lost
	await _pause(1.0)
	_busy = false
	await Game.end_battle_with_transition(func():
		visible = false
		_root.visible = false
	)
	Game.revive_at_town_gate()
	await get_tree().create_timer(0.5).timeout
	var field := get_tree().get_first_node_in_group("field_world")
	_Save.write_auto(field)


func _close_battle() -> void:
	_busy = false
	_set_commands_enabled(true)
	_mode = Mode.COMMAND
	_nav.clear()
	await Game.end_battle_with_transition(func():
		visible = false
		_root.visible = false
	)
	## Victory keeps the KOs. Drop the pre-battle snap so a later wipe cannot rewind them.
	Game.battle_deploy_snap.clear()
	Game.battle_leader_snap = ""
	Game.maybe_play_king_entrance()
	var field := get_tree().get_first_node_in_group("field_world")
	_Save.write_auto(field)


func _damage_line(amount: int, crit: bool) -> String:
	if crit:
		return "造成了 %d 点伤害。暴击！" % amount
	return "造成了 %d 点伤害。" % amount


func _show_hit(amount: int, crit: bool, at: Vector2) -> void:
	## Miss must not call this. Crit uses bold gold #f0d78c.
	_hit_label.visible = true
	_hit_label.text = str(amount)
	_hit_label.modulate = Color("f0d78c") if crit else Color("e33a3a")
	_Ui.apply_label(_hit_label, 36 if crit else 28, _hit_label.modulate)
	_hit_label.position = at + Vector2(-20, 0)
	_hit_label.scale = Vector2(1.35, 1.35) if crit else Vector2.ONE
	_hit_label.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_property(_hit_label, "position", at + Vector2(-20, -48), 0.5)
	tween.parallel().tween_property(_hit_label, "modulate:a", 0.0, 0.5)
	await tween.finished
	_hit_label.visible = false
	_hit_label.modulate.a = 1.0
	_hit_label.scale = Vector2.ONE


func _pause(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

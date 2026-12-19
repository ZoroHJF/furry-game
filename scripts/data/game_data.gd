class_name GameData
extends RefCounted
## Runtime data loaded from res://data/export/*.json (Excel → export_tables.ps1).
## Art path helpers forward to ArtCatalog so asset naming stays out of table logic.


const EXPORT_DIR := "res://data/export/"
const _Art = preload("res://scripts/presentation/art_catalog.gd")

static var _ready: bool = false
static var _rules: Dictionary = {}
static var _characters: Dictionary = {} # id -> dict
static var _levels: Dictionary = {}
static var _monsters: Dictionary = {}
static var _skills: Array = []
static var _skill_effects: Array = []
static var _gear_types: Dictionary = {}
static var _gear: Array = []
static var _items: Dictionary = {}
static var _skill_books: Array = []
static var _shops: Array = []
static var _traits: Array = []
static var _races: Array = []
static var _race_name_to_id: Dictionary = {}
static var _race_items: Array = []
static var _learn: Array = []
static var _maps: Dictionary = {} # id -> dict
static var _texts: Dictionary = {}
static var _story_flags: Dictionary = {} # id -> dict
static var _quests: Dictionary = {} # id -> dict
static var _quest_objectives: Array = []
static var _dialogs: Dictionary = {} # id -> dict
static var _dialog_choices: Array = []
static var _events: Array = []
static var _npcs: Dictionary = {} # id -> {id, name}
static var _crafts: Array = []


static func _ensure() -> void:
	if _ready:
		return
	_ready = true
	_rules = _load_json_dict("rules.json")
	_levels = _load_json_dict("levels.json")
	_texts = _load_json_dict("texts.json")
	var chars: Dictionary = _load_json_dict("characters.json")
	_characters.clear()
	for row in chars.get("characters", []):
		if typeof(row) == TYPE_DICTIONARY:
			_characters[str(row.get("id", ""))] = row
	var mons: Dictionary = _load_json_dict("monsters.json")
	_monsters.clear()
	for row in mons.get("monsters", []):
		if typeof(row) == TYPE_DICTIONARY:
			_monsters[str(row.get("id", ""))] = row
	var sk: Dictionary = _load_json_dict("skills.json")
	_skills = sk.get("skills", [])
	var sfx: Dictionary = _load_json_dict("skill_effects.json")
	_skill_effects = sfx.get("effects", [])
	var gt: Dictionary = _load_json_dict("gear_types.json")
	_gear_types.clear()
	for row in gt.get("types", []):
		if typeof(row) == TYPE_DICTIONARY:
			_gear_types[str(row.get("id", ""))] = row
	var gd: Dictionary = _load_json_dict("gear.json")
	_gear = gd.get("gear", [])
	var it: Dictionary = _load_json_dict("items.json")
	_items = it.get("items", {})
	_skill_books = it.get("skill_books", [])
	var sh: Dictionary = _load_json_dict("shops.json")
	_shops = sh.get("shops", [])
	var tr: Dictionary = _load_json_dict("traits.json")
	_traits = tr.get("traits", [])
	var rc: Dictionary = _load_json_dict("races.json")
	_races = rc.get("races", [])
	var ri: Dictionary = _load_json_dict("race_items.json")
	_race_items = ri.get("race_items", [])
	_race_name_to_id = ri.get("race_name_to_id", {})
	var ln: Dictionary = _load_json_dict("learn_skills.json")
	_learn = ln.get("learn", [])
	var mp: Dictionary = _load_json_dict("maps.json")
	_maps.clear()
	for row in mp.get("maps", []):
		if typeof(row) == TYPE_DICTIONARY:
			_maps[str(row.get("id", ""))] = row
	_story_flags.clear()
	for row in _load_json_dict("story_flags.json").get("flags", []):
		if typeof(row) == TYPE_DICTIONARY:
			_story_flags[str(row.get("id", ""))] = row
	_quests.clear()
	for row in _load_json_dict("quests.json").get("quests", []):
		if typeof(row) == TYPE_DICTIONARY:
			_quests[str(row.get("id", ""))] = row
	_quest_objectives = _load_json_dict("quest_objectives.json").get("objectives", [])
	_dialogs.clear()
	for row in _load_json_dict("dialogs.json").get("dialogs", []):
		if typeof(row) == TYPE_DICTIONARY:
			_dialogs[str(row.get("id", ""))] = row
	_dialog_choices = _load_json_dict("dialog_choices.json").get("choices", [])
	_events = _load_json_dict("events.json").get("events", [])
	_npcs.clear()
	for row in _load_json_dict("npcs.json").get("npcs", []):
		if typeof(row) == TYPE_DICTIONARY:
			_npcs[str(row.get("id", ""))] = row
	_crafts = _load_json_dict("crafts.json").get("recipes", [])
	_apply_text_overrides()


static func _load_json_dict(file_name: String) -> Dictionary:
	var path := EXPORT_DIR + file_name
	if not FileAccess.file_exists(path):
		push_warning("GameData missing export: %s" % path)
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("GameData cannot open: %s" % path)
		return {}
	var raw := f.get_as_text()
	f.close()
	var data = JSON.parse_string(raw)
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("GameData bad JSON: %s" % path)
		return {}
	return data


static func _apply_text_overrides() -> void:
	var skill_txt: Dictionary = _texts.get("skills", {})
	for i in _skills.size():
		var s: Dictionary = _skills[i]
		var sid := str(s.get("id", ""))
		if skill_txt.has(sid):
			s["desc"] = skill_txt[sid]
			s["effect_text"] = "\n".join(PackedStringArray(skill_txt[sid]))
			_skills[i] = s
	var item_txt: Dictionary = _texts.get("items", {})
	for id in _items.keys():
		var row: Dictionary = _items[id]
		if item_txt.has(id):
			row["desc"] = item_txt[id]
			_items[id] = row
	for i in _skill_books.size():
		var b: Dictionary = _skill_books[i]
		var bid := str(b.get("id", ""))
		var sk := str(b.get("skill", ""))
		if item_txt.has(bid):
			b["desc"] = item_txt[bid]
		elif skill_txt.has(sk):
			b["desc"] = skill_txt[sk]
		_skill_books[i] = b
	var gear_txt: Dictionary = _texts.get("gear", {})
	for i in _gear.size():
		var g: Dictionary = _gear[i]
		var gid := str(g.get("id", ""))
		if gear_txt.has(gid):
			g["desc"] = gear_txt[gid]
			_gear[i] = g


static func _rule_float(key: String, fallback: float) -> float:
	_ensure()
	if not _rules.has(key):
		return fallback
	return float(_rules[key])


static func _rule_int(key: String, fallback: int) -> int:
	_ensure()
	if not _rules.has(key):
		return fallback
	return int(float(_rules[key]))


static func hero() -> Dictionary:
	return character_by_id("zoro")


static func ray() -> Dictionary:
	return character_by_id("ray")


static func shadow() -> Dictionary:
	return character_by_id("shadow")


static func npc_by_id(id: String) -> Dictionary:
	_ensure()
	var row: Dictionary = _npcs.get(id, {})
	if row.is_empty():
		return {}
	return row.duplicate(true)


static func npc_name(id: String) -> String:
	return str(npc_by_id(id).get("name", ""))


static func character_by_id(id: String) -> Dictionary:
	_ensure()
	var row: Dictionary = _characters.get(id, {})
	if row.is_empty():
		return {}
	return row.duplicate(true)


static func minotaur() -> Dictionary:
	return monster_by_id("minotaur")


static func monster_by_id(id: String) -> Dictionary:
	_ensure()
	var row: Dictionary = _monsters.get(id, {})
	if row.is_empty():
		return {}
	return row.duplicate(true)


## Split monster「技能」cell: ids separated by ; or ；.
static func parse_monster_skill_ids(raw) -> Array:
	var out: Array = []
	if typeof(raw) == TYPE_ARRAY:
		for s in raw:
			var sid := str(s).strip_edges()
			if sid != "":
				out.append(sid)
		return out
	var text := str(raw).strip_edges()
	if text.is_empty():
		return out
	for part in text.replace("；", ";").split(";", false):
		var sid2 := str(part).strip_edges()
		if sid2 != "":
			out.append(sid2)
	return out


## Cooldown turns = ceil(skill_mp / cd_divisor). divisor<=0 → 0 (no cooldown).
static func monster_skill_cooldown_turns(skill_mp: int, cd_divisor: int) -> int:
	if cd_divisor <= 0:
		return 0
	var mp := maxi(0, skill_mp)
	if mp <= 0:
		return 0
	return int(ceil(float(mp) / float(cd_divisor)))


static func normalize_monster_ai(raw: String) -> String:
	var s := raw.strip_edges().to_lower()
	match s:
		"aggressive", "攻击", "进攻":
			return "aggressive"
		"tactical", "战术":
			return "tactical"
		"support", "辅助":
			return "support"
		"defensive", "防御":
			return "defensive"
		"boss", "首领", "头目":
			return "boss"
		_:
			return "aggressive"


static func all_monsters() -> Array:
	_ensure()
	var out: Array = []
	for id in _monsters.keys():
		out.append(_monsters[id])
	return out


## Parse spawn_text. Kinds: fixed | map | zone.
## Examples: "east 50, 59" | "east" | "east 高草" | multi with ； or ;
static func parse_spawns(spawn_text: String) -> Array:
	var out: Array = []
	var raw := spawn_text.strip_edges()
	if raw.is_empty():
		return out
	var chunks := raw.replace("；", ";").split(";", false)
	var re_fixed := RegEx.new()
	re_fixed.compile("^(\\S+)\\s+(\\d+)\\s*,\\s*(\\d+)$")
	for chunk in chunks:
		var t := str(chunk).strip_edges()
		if t.is_empty():
			continue
		var m := re_fixed.search(t)
		if m:
			out.append({
				"kind": "fixed",
				"map_id": m.get_string(1),
				"x": int(m.get_string(2)),
				"y": int(m.get_string(3)),
				"zone": "",
			})
			continue
		var parts := t.split(" ", false)
		if parts.size() >= 2:
			var zone := " ".join(parts.slice(1))
			out.append({
				"kind": "zone",
				"map_id": str(parts[0]),
				"x": 0,
				"y": 0,
				"zone": zone,
			})
			continue
		out.append({
			"kind": "map",
			"map_id": t,
			"x": 0,
			"y": 0,
			"zone": "",
		})
	return out


static func fixed_spawns_on_map(map_id: String) -> Array:
	## [{monster_id, x, y, monster}]
	_ensure()
	var out: Array = []
	for id in _monsters.keys():
		var mon: Dictionary = _monsters[id]
		for sp in parse_spawns(str(mon.get("spawn_text", ""))):
			if str(sp.get("kind", "")) != "fixed":
				continue
			if str(sp.get("map_id", "")) != map_id:
				continue
			out.append({
				"monster_id": id,
				"x": int(sp.get("x", 0)),
				"y": int(sp.get("y", 0)),
				"monster": mon,
			})
	return out


static func monsters_for_map_wild(map_id: String) -> Array:
	## Whole-map random pool (spawn kind "map").
	_ensure()
	var out: Array = []
	for id in _monsters.keys():
		var mon: Dictionary = _monsters[id]
		for sp in parse_spawns(str(mon.get("spawn_text", ""))):
			if str(sp.get("kind", "")) == "map" and str(sp.get("map_id", "")) == map_id:
				out.append(mon)
				break
	return out


static func monsters_for_zone(map_id: String, zone: String) -> Array:
	_ensure()
	var out: Array = []
	for id in _monsters.keys():
		var mon: Dictionary = _monsters[id]
		for sp in parse_spawns(str(mon.get("spawn_text", ""))):
			if str(sp.get("kind", "")) == "zone" and str(sp.get("map_id", "")) == map_id and str(sp.get("zone", "")) == zone:
				out.append(mon)
				break
	return out


static func monsters_for_map_encounter_pool(map_id: String) -> Array:
	## Wild + all zone spawns on this map (deduped by id). Used to roll 1～4 foes.
	_ensure()
	var seen: Dictionary = {}
	var out: Array = []
	for mon in monsters_for_map_wild(map_id):
		var id := str(mon.get("id", ""))
		if id == "" or seen.has(id):
			continue
		seen[id] = true
		out.append(mon)
	for id2 in _monsters.keys():
		var mon2: Dictionary = _monsters[id2]
		for sp in parse_spawns(str(mon2.get("spawn_text", ""))):
			if str(sp.get("kind", "")) == "zone" and str(sp.get("map_id", "")) == map_id:
				var mid := str(mon2.get("id", ""))
				if mid != "" and not seen.has(mid):
					seen[mid] = true
					out.append(mon2)
				break
	return out


static func monster_art_path(id: String) -> String:
	return _Art.monster_art_path(id)


static func bite() -> Dictionary:
	return skill_by_id("bite")


static func skills() -> Array:
	_ensure()
	return _skills.duplicate(true)


static func skill_by_id(id: String) -> Dictionary:
	_ensure()
	for s in _skills:
		if typeof(s) == TYPE_DICTIONARY and str(s.get("id", "")) == id:
			return s
	return {}


static func skill_effects_of(skill_id: String) -> Array:
	_ensure()
	var out: Array = []
	for e in _skill_effects:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("skill_id", "")) == skill_id:
			out.append(e)
	return out


static func bag_tabs() -> Array:
	return [
		{"id": "mat", "label": "材料"},
		{"id": "use", "label": "消耗品"},
		{"id": "key", "label": "重要"},
		{"id": "rare", "label": "特殊"},
		{"id": "gear", "label": "装备"},
	]


static func items() -> Dictionary:
	_ensure()
	return _items.duplicate(true)


static func gear() -> Array:
	_ensure()
	return _gear.duplicate(true)


static func gear_by_id(id: String) -> Dictionary:
	_ensure()
	for g in _gear:
		if typeof(g) == TYPE_DICTIONARY and str(g.get("id", "")) == id:
			return g
	return {}


static func gear_tabs() -> Array:
	return [
		{"id": "shield", "label": "盾牌"},
		{"id": "weapon", "label": "武器"},
		{"id": "shirt", "label": "上衣"},
		{"id": "pants", "label": "裤子"},
		{"id": "gloves", "label": "手套"},
		{"id": "boots", "label": "靴子"},
	]


static func doll_slots() -> Array:
	return [
		{"id": "weapon", "label": "武器", "col": 0, "row": 0},
		{"id": "shield", "label": "盾牌", "col": 1, "row": 0},
		{"id": "shirt", "label": "上衣", "col": 0, "row": 1},
		{"id": "pants", "label": "裤子", "col": 1, "row": 1},
		{"id": "gloves", "label": "手套", "col": 0, "row": 2},
		{"id": "boots", "label": "靴子", "col": 1, "row": 2},
	]


static func craft_recipes() -> Array:
	_ensure()
	return _crafts.duplicate(true)


static func item_by_id(id: String) -> Dictionary:
	_ensure()
	if _items.has(id):
		return _items[id]
	var book := skill_book_by_id(id)
	if not book.is_empty():
		return book
	return gear_by_id(id)


static func skill_books() -> Array:
	_ensure()
	return _skill_books.duplicate(true)


static func skill_book_by_id(id: String) -> Dictionary:
	_ensure()
	for b in _skill_books:
		if typeof(b) == TYPE_DICTIONARY and str(b.get("id", "")) == id:
			return b
	return {}


static func shops() -> Dictionary:
	## Legacy shape: kind -> stock ids for town (unlock ignored this batch).
	_ensure()
	var out: Dictionary = {}
	for s in _shops:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		if str(s.get("map", "town")) != "town":
			continue
		var kind := str(s.get("kind", ""))
		var stock: Array = s.get("stock", [])
		if out.has(kind):
			var merged: Array = out[kind]
			for id in stock:
				if id not in merged:
					merged.append(id)
			out[kind] = merged
		else:
			out[kind] = stock.duplicate()
	return out


static func shop_stock(kind: String, map_id: String = "") -> Array:
	_ensure()
	var loc := map_id
	if loc.is_empty():
		loc = "town"
	var m: Dictionary = map_by_id(loc)
	if not m.is_empty() and str(m.get("type", "")) == "room":
		var parent := str(m.get("parent", ""))
		if parent != "":
			loc = parent
	for s in _shops:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		if str(s.get("kind", "")) != kind:
			continue
		if str(s.get("map", "town")) != loc:
			continue
		# unlock is stored only; behavior stays open this batch
		return s.get("stock", [])
	# Fallback: any shop of this kind on town
	for s2 in _shops:
		if typeof(s2) == TYPE_DICTIONARY and str(s2.get("kind", "")) == kind and str(s2.get("map", "")) == "town":
			return s2.get("stock", [])
	return []


static func sell_price(price: int) -> int:
	var div := maxi(1, _rule_int("sell_divisor", 2))
	var mn := _rule_int("sell_min", 1)
	return maxi(mn, int(floor(float(price) / float(div))))


static func pastor() -> Dictionary:
	return {
		"talk": "愿圣光庇护每一位上路的旅人。",
		"revive_gold": 100,
		"rest_gold": 100,
	}


static func traits() -> Array:
	_ensure()
	return _traits.duplicate(true)


static func trait_by_name(name: String) -> Dictionary:
	_ensure()
	for t in _traits:
		if typeof(t) == TYPE_DICTIONARY and str(t.get("name", "")) == name:
			return t
	return {}


static func gear_note() -> String:
	return "这件装备要到装备界面才能装上。"


static func icon_path(id: String) -> String:
	## Skill-book grade is table data; file path convention lives in ArtCatalog.
	var book: Dictionary = skill_book_by_id(id)
	if not book.is_empty():
		return _Art.skillbook_icon_path(int(book.get("grade", 1)))
	return _Art.icon_path(id)


static func battle_art_path(id: String) -> String:
	return _Art.battle_art_path(id)


static func map_by_id(id: String) -> Dictionary:
	_ensure()
	return _maps.get(id, {})


static func maps() -> Array:
	_ensure()
	var out: Array = []
	for id in _maps.keys():
		out.append(_maps[id])
	return out


static func encounter_rate(map_id: String = "") -> float:
	_ensure()
	if map_id != "":
		var m: Dictionary = map_by_id(map_id)
		if m.has("encounter_rate") and m.get("encounter_rate") != null:
			return float(m.get("encounter_rate"))
	return 0.05


static func max_level() -> int:
	return 60


static func levels() -> Dictionary:
	_ensure()
	return _levels.duplicate(true)


static func level_rows_of(id: String) -> Array:
	var all: Dictionary = levels()
	var rows = all.get(id, [])
	return rows if typeof(rows) == TYPE_ARRAY else []


static func quality_of(id: String) -> int:
	var def: Dictionary = item_by_id(id)
	var q := int(def.get("quality", 1))
	if q >= 2 and q <= 5:
		return q
	return 1


static func quality_fill(q: int) -> Color:
	match q:
		2:
			return Color("1e8a3a")
		3:
			return Color("1f62c7")
		4:
			return Color("e07018")
		5:
			return Color("c4312b")
		_:
			return Color(0, 0, 0, 0)


static func quality_frame(id: String) -> Color:
	var fill: Color = quality_fill(quality_of(id))
	if fill.a > 0.0:
		return fill
	return Color(26.0 / 255.0, 18.0 / 255.0, 12.0 / 255.0, 0.55)


static func exp_need_for_level(id: String, level: int) -> int:
	var rows: Array = level_rows_of(id)
	if not rows.is_empty():
		var i := clampi(level - 1, 0, rows.size() - 1)
		var r = rows[i]
		if typeof(r) == TYPE_ARRAY and r.size() > 0:
			return int(r[0])
	return maxi(50, 100 * maxi(1, level))


static func gear_stat_lines(gear_def: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if gear_def.is_empty():
		return out
	var pairs := [
		["攻击", "atk"], ["防御", "def"], ["速度", "spd"],
		["暴击", "crit"], ["韧性", "tough"], ["命中", "hit"],
		["闪避", "dodge"], ["HP", "hp"], ["MP", "mp"],
	]
	for p in pairs:
		var v := int(gear_def.get(p[1], 0))
		if v != 0:
			var sign := "+" if v > 0 else ""
			out.append("%s %s%d" % [p[0], sign, v])
	return out


static func party_limit() -> int:
	return 4


static func skill_limit() -> int:
	return 4


static func crit_rule() -> Dictionary:
	return {
		"base": _rule_int("crit_base", 10),
		"point": _rule_int("crit_point", 1),
		"cap": _rule_int("crit_cap", 50),
		"mult": _rule_int("crit_mult", 2),
	}


static func hit_rule() -> Dictionary:
	return {"point": _rule_int("hit_point", 1)}


static func element_rule() -> Dictionary:
	return {
		"beats": {"水": "火", "火": "风", "风": "土", "土": "雷", "雷": "水"},
		"adv": _rule_float("elem_adv", 2.0),
		"dis": _rule_float("elem_dis", 0.5),
	}


static func flee_rule() -> Dictionary:
	return {
		"by_rank": {
			1: _rule_int("flee_rank_1", 90),
			2: _rule_int("flee_rank_2", 50),
			3: _rule_int("flee_rank_3", 15),
		},
		"block_rank": 4,
		"level_step": _rule_int("flee_level_gap", 1),
	}


static func start_gold() -> int:
	return _rule_int("start_gold", 2000)


static func empty_gear_set() -> Dictionary:
	return {"weapon": "", "shield": "", "shirt": "", "pants": "", "gloves": "", "boots": ""}


static func learn_skills_for(owner_type: String, owner_id: String) -> Array:
	_ensure()
	var rows: Array = []
	for row in _learn:
		if typeof(row) != TYPE_DICTIONARY:
			continue
		if str(row.get("owner_type", "")) != owner_type:
			continue
		if str(row.get("owner_id", "")) != owner_id:
			continue
		rows.append(row)
	rows.sort_custom(func(a, b): return int(a.get("order", 0)) < int(b.get("order", 0)))
	return rows


static func starting_learned() -> Dictionary:
	## owner_id -> [{id, on}]
	_ensure()
	var out: Dictionary = {}
	for row in _learn:
		if typeof(row) != TYPE_DICTIONARY:
			continue
		if str(row.get("owner_type", "")) != "character":
			continue
		var oid := str(row.get("owner_id", ""))
		var sid := str(row.get("skill_id", ""))
		if oid.is_empty() or sid.is_empty():
			continue
		if not out.has(oid):
			out[oid] = []
		var list: Array = out[oid]
		## Same rule as Game.learn_skill: auto 出战 while under the 4-skill limit.
		var on := list.size() < skill_limit()
		list.append({"id": sid, "on": on})
		out[oid] = list
	return out


static func race_id_of_name(race_name: String) -> String:
	_ensure()
	return str(_race_name_to_id.get(race_name, ""))


static func race_item_rule(item_id: String, race_name: String) -> Dictionary:
	_ensure()
	var rid := race_id_of_name(race_name)
	if rid.is_empty():
		return {}
	for row in _race_items:
		if typeof(row) != TYPE_DICTIONARY:
			continue
		if str(row.get("item_id", "")) == item_id and str(row.get("race_id", "")) == rid:
			return row
	return {}


static func texts() -> Dictionary:
	_ensure()
	return _texts.duplicate(true)


static func text_lines(bucket: String, key: String) -> PackedStringArray:
	_ensure()
	var bag: Dictionary = _texts.get(bucket, {})
	if not bag.has(key):
		return PackedStringArray()
	var raw = bag[key]
	if typeof(raw) == TYPE_ARRAY:
		var out := PackedStringArray()
		for line in raw:
			out.append(str(line))
		return out
	return PackedStringArray([str(raw)])


static func text_join(bucket: String, key: String, sep: String = "\n") -> String:
	return sep.join(text_lines(bucket, key))


static func quest_text(key: String) -> String:
	var t := text_join("quests", key)
	if t != "":
		return t
	return text_join("story_dialogs", key)


static func story_dialog_text(key: String) -> String:
	var t := text_join("story_dialogs", key)
	if t != "":
		return t
	return text_join("dialogs", key)


static func story_flag_def(id: String) -> Dictionary:
	_ensure()
	return _story_flags.get(id, {})


static func story_flag_defaults() -> Dictionary:
	_ensure()
	var out := {}
	for id in _story_flags.keys():
		var row: Dictionary = _story_flags[id]
		out[str(id)] = int(row.get("default", 0))
	return out


static func quest_by_id(id: String) -> Dictionary:
	_ensure()
	return _quests.get(id, {})


static func all_quests() -> Array:
	_ensure()
	var out: Array = []
	for id in _quests.keys():
		out.append(_quests[id])
	return out


static func objectives_of_quest(quest_id: String) -> Array:
	_ensure()
	var rows: Array = []
	for row in _quest_objectives:
		if typeof(row) != TYPE_DICTIONARY:
			continue
		if str(row.get("quest_id", "")) == quest_id:
			rows.append(row)
	rows.sort_custom(func(a, b): return int(a.get("order", 0)) < int(b.get("order", 0)))
	return rows


static func parse_quest_reward_items(raw: String) -> Array:
	## "potion:1;qiaokeli:2" → [{id, count}, ...]
	var out: Array = []
	var normalized := str(raw).replace("；", ";").replace("，", ",").replace("：", ":")
	for part in normalized.split(";", false):
		var p := part.strip_edges()
		if p == "":
			continue
		var item_id := p
		var count := 1
		if p.contains(":"):
			var bits := p.split(":", false, 1)
			item_id = bits[0].strip_edges()
			if bits.size() >= 2:
				count = int(bits[1].strip_edges())
		elif p.contains("x") or p.contains("X") or p.contains("*"):
			var sep := "x" if p.contains("x") else ("X" if p.contains("X") else "*")
			var bits2 := p.split(sep, false, 1)
			item_id = bits2[0].strip_edges()
			if bits2.size() >= 2:
				count = int(bits2[1].strip_edges())
		if item_id == "":
			continue
		if count < 1:
			count = 1
		out.append({"id": item_id, "count": count})
	return out


static func quest_rewards(quest_id: String) -> Dictionary:
	var def: Dictionary = quest_by_id(quest_id)
	if def.is_empty():
		return {"gold": 0, "exp": 0, "items": []}
	return {
		"gold": int(def.get("reward_gold", 0)),
		"exp": int(def.get("reward_exp", 0)),
		"items": parse_quest_reward_items(str(def.get("reward_items", ""))),
	}


static func objective_by_id(id: String) -> Dictionary:
	_ensure()
	for row in _quest_objectives:
		if typeof(row) == TYPE_DICTIONARY and str(row.get("id", "")) == id:
			return row
	return {}


static func dialog_by_id(id: String) -> Dictionary:
	_ensure()
	return _dialogs.get(id, {})


static func choices_of_dialog(dialog_id: String) -> Array:
	_ensure()
	var rows: Array = []
	for row in _dialog_choices:
		if typeof(row) != TYPE_DICTIONARY:
			continue
		if str(row.get("dialog_id", "")) == dialog_id:
			rows.append(row)
	rows.sort_custom(func(a, b): return int(a.get("order", 0)) < int(b.get("order", 0)))
	return rows


static func events() -> Array:
	_ensure()
	return _events.duplicate(true)


static func event_by_id(id: String) -> Dictionary:
	_ensure()
	for row in _events:
		if typeof(row) == TYPE_DICTIONARY and str(row.get("id", "")) == id:
			return row
	return {}


static func events_for_trigger(trigger: String) -> Array:
	_ensure()
	var out: Array = []
	for row in _events:
		if typeof(row) != TYPE_DICTIONARY:
			continue
		if str(row.get("trigger", "")) == trigger:
			out.append(row)
	return out


static func all_events() -> Array:
	_ensure()
	return _events.duplicate()


static func damage_min() -> int:
	return _rule_int("damage_min", 1)


static func defeat_gold_keep() -> float:
	return _rule_float("defeat_gold_keep", 0.5)

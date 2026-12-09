class_name GameData
extends RefCounted
## Live numbers ported from legacy js/data.js.


static func hero() -> Dictionary:
	return _member("zoro", "佐罗", "德牧消防员", "犬", "风", "辅助", 50, 30, 20, 3, 12)


static func ray() -> Dictionary:
	return _member("ray", "磊", "巴菲特转世", "狼", "火", "攻击", 60, 25, 22, 4, 12)


static func shadow() -> Dictionary:
	return _member("shadow", "影子", "骚狗", "狼", "水", "防御", 70, 20, 25, 5, 15)


static func _member(id: String, nm: String, title: String, race: String, element: String, growth: String, hp: int, mp: int, atk: int, defense: int, spd: int) -> Dictionary:
	return {
		"id": id,
		"name": nm,
		"title": title,
		"race": race,
		"element": element,
		"trait": growth,
		"max_hp": hp,
		"max_mp": mp,
		"level": 1,
		"exp": 0,
		"atk": atk,
		"def": defense,
		"spd": spd,
		"crit": 0,
		"tough": 0,
		"hit": 0,
		"dodge": 0,
	}


static func minotaur() -> Dictionary:
	return {
		"id": "minotaur",
		"name": "牛头人",
		"rank": 1,
		"max_hp": 1000,
		"atk": 10,
		"def": 8,
		"spd": 8,
		"gold": 100,
		"exp": 10,
		"horn": "牛头人的角",
		"element": "",
		"level": 1,
		"crit": 0,
		"tough": 0,
		"hit": 0,
		"dodge": 0,
	}


static func bite() -> Dictionary:
	return skill_by_id("bite")


static func skills() -> Array:
	return [
		{"id": "bite", "name": "撕咬", "mp": 10, "hit": 100, "atk_percent": 200, "element": "", "kind": "攻击", "effect_text": "以自身攻击力的200%进行攻击。", "grade": 1, "weapon": "any", "target": "enemy", "anim": "teeth"},
		{"id": "jnzhengbang", "name": "蒸蚌", "mp": 15, "hit": 100, "atk_percent": 150, "element": "", "kind": "攻击", "effect_text": "以自身攻击力的150%进行攻击。", "grade": 2, "weapon": "any", "target": "enemy", "anim": "clam"},
		{"id": "jnseyou", "name": "色诱", "mp": 10, "hit": 100, "atk_percent": 0, "element": "", "kind": "变化", "effect_text": "无攻击效果，使敌人攻击力和防御力各降低20%，持续2回合。", "grade": 2, "weapon": "any", "target": "enemy", "anim": "heart"},
		{"id": "jnshuiqiang", "name": "水枪", "mp": 10, "hit": 100, "atk_percent": 150, "element": "水", "kind": "攻击", "effect_text": "以自身攻击力的150%进行攻击。水属性。", "grade": 1, "weapon": "any", "target": "enemy", "anim": "water"},
		{"id": "jnwuyazuofeiji", "name": "乌鸦坐飞机", "mp": 15, "hit": 70, "atk_percent": 100, "element": "", "kind": "攻击", "effect_text": "以自身攻击力的100%进行攻击，有40%概率降低敌人防御30%持续2回合。", "grade": 3, "weapon": "any", "target": "enemy", "anim": "spin"},
		{"id": "jnkunbang", "name": "捆绑", "mp": 10, "hit": 70, "atk_percent": 50, "element": "", "kind": "攻击", "effect_text": "以自身攻击力50%进行攻击，有50%概率让敌人禁止行动一回合。", "grade": 2, "weapon": "any", "target": "enemy", "anim": "rope"},
		{"id": "jnbaoji", "name": "暴鸡", "mp": 20, "hit": 50, "atk_percent": 350, "element": "", "kind": "攻击", "effect_text": "以自身攻击力的350%进行攻击。", "grade": 4, "weapon": "any", "target": "enemy", "anim": "egg"},
		{"id": "jnjucilangzhinu", "name": "菊次郎之怒", "mp": 15, "hit": 70, "atk_percent": 100, "element": "", "kind": "攻击", "effect_text": "以自身攻击力的100%进行攻击，有40%概率降低敌人攻击力30%持续2回合。枪限定。", "grade": 3, "weapon": "spear", "target": "enemy", "anim": "spear"},
		{"id": "jnjinjibaoza", "name": "紧急包扎", "mp": 10, "hit": 100, "atk_percent": 0, "element": "", "kind": "回复", "effect_text": "回复目标最大生命的25%。可对出战伙伴使用。", "grade": 1, "weapon": "any", "target": "self", "anim": "bandage"},
	]


static func skill_by_id(id: String) -> Dictionary:
	for s in skills():
		if s.id == id:
			return s
	return {}


static func bag_tabs() -> Array:
	return [
		{"id": "mat", "label": "材料"},
		{"id": "use", "label": "消耗品"},
		{"id": "key", "label": "重要"},
		{"id": "rare", "label": "特殊"},
		{"id": "gear", "label": "装备"},
	]


static func items() -> Dictionary:
	return {
		"potion": {"id": "potion", "name": "小治疗药水", "price": 50, "heal": 50, "mp_heal": 0, "cat": "use", "quality": 1, "desc": ["回复 50 点生命。", "可以在背包或战斗里使用。"]},
		"qiaokeli": {"id": "qiaokeli", "name": "巧克力", "price": 60, "heal": 50, "mp_heal": 20, "cat": "use", "quality": 2, "desc": ["回复 50 点生命和 20 点魔力。", "对指定物种有额外效果。"]},
		"horn": {"id": "horn", "name": "牛头人的角", "price": 50, "heal": 0, "mp_heal": 0, "cat": "mat", "quality": 1, "desc": ["牛头人的角。击败牛头人有几率获得，", "是制作道具的基本素材。"]},
	}


static func gear() -> Array:
	return [
		{"id": "sword", "name": "短剑", "slot": "weapon", "type": "sword", "atk": 5, "def": 0, "spd": 0, "hp": 0, "mp": 0, "price": 80, "quality": 1, "cat": "gear", "desc": ["平平无奇的短剑，增加少量属性。"]},
		{"id": "shoufu", "name": "手斧", "slot": "weapon", "type": "axe", "atk": 6, "def": 0, "spd": 0, "hp": 0, "mp": 0, "price": 80, "quality": 1, "cat": "gear", "desc": ["平平无奇的手斧，增加少量属性。"]},
		{"id": "muqiang", "name": "木枪", "slot": "weapon", "type": "spear", "atk": 4, "def": 0, "spd": 0, "hp": 0, "mp": 0, "price": 80, "quality": 1, "cat": "gear", "desc": ["平平无奇的木枪，增加少量属性。"]},
		{"id": "mugong", "name": "木弓", "slot": "weapon", "type": "bow", "atk": 3, "def": 0, "spd": 0, "hp": 0, "mp": 3, "price": 80, "quality": 1, "cat": "gear", "desc": ["平平无奇的木弓，增加少量属性。"]},
		{"id": "muzhang", "name": "木杖", "slot": "weapon", "type": "staff", "atk": 3, "def": 0, "spd": 0, "hp": 0, "mp": 5, "price": 80, "quality": 1, "cat": "gear", "desc": ["平平无奇的木杖，增加少量属性。"]},
		{"id": "mudun", "name": "木盾", "slot": "shield", "type": "shield", "atk": 0, "def": 4, "spd": 0, "hp": 5, "mp": 5, "price": 100, "quality": 2, "cat": "gear", "desc": ["平平无奇的木盾，增加少量属性。"]},
		{"id": "yamachenshan", "name": "亚麻衬衫", "slot": "shirt", "type": "armor", "atk": 0, "def": 5, "spd": 0, "hp": 3, "mp": 3, "price": 100, "quality": 2, "cat": "gear", "desc": ["平平无奇的衬衫，增加少量属性。"]},
		{"id": "yamaduanku", "name": "亚麻短裤", "slot": "pants", "type": "trousers", "atk": 0, "def": 3, "spd": 2, "hp": 2, "mp": 2, "price": 70, "quality": 1, "cat": "gear", "desc": ["平平无奇的短裤，增加少量属性。"]},
		{"id": "yamashoutao", "name": "亚麻手套", "slot": "gloves", "type": "glove", "atk": 0, "def": 2, "spd": 3, "hp": 1, "mp": 1, "price": 50, "quality": 1, "cat": "gear", "desc": ["平平无奇的手套，增加少量属性。"]},
		{"id": "yamaxue", "name": "亚麻靴", "slot": "boots", "type": "boots", "atk": 0, "def": 2, "spd": 5, "hp": 1, "mp": 1, "price": 50, "quality": 1, "cat": "gear", "desc": ["平平无奇的靴子，增加少量属性。"]},
	]


static func gear_by_id(id: String) -> Dictionary:
	for g in gear():
		if g.id == id:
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


static func item_by_id(id: String) -> Dictionary:
	var all := items()
	if all.has(id):
		return all[id]
	var book := skill_book_by_id(id)
	if not book.is_empty():
		return book
	return gear_by_id(id)


static func skill_books() -> Array:
	return [
		{"id": "book_bite", "skill": "bite", "name": "撕咬技能书", "cat": "book", "price": 80, "quality": 2, "grade": 1, "desc": ["以自身攻击力的200%进行攻击。"]},
		{"id": "book_jnzhengbang", "skill": "jnzhengbang", "name": "蒸蚌技能书", "cat": "book", "price": 200, "quality": 3, "grade": 2, "desc": ["以自身攻击力的150%进行攻击。"]},
		{"id": "book_jnseyou", "skill": "jnseyou", "name": "色诱技能书", "cat": "book", "price": 200, "quality": 3, "grade": 2, "desc": ["无攻击效果，使敌人攻击力和防御力各降低20%，持续2回合。"]},
		{"id": "book_jnshuiqiang", "skill": "jnshuiqiang", "name": "水枪技能书", "cat": "book", "price": 80, "quality": 2, "grade": 1, "desc": ["以自身攻击力的150%进行攻击。水属性。"]},
		{"id": "book_jnwuyazuofeiji", "skill": "jnwuyazuofeiji", "name": "乌鸦坐飞机技能书", "cat": "book", "price": 400, "quality": 4, "grade": 3, "desc": ["以自身攻击力的100%进行攻击，有40%概率降低敌人防御30%持续2回合。"]},
		{"id": "book_jnkunbang", "skill": "jnkunbang", "name": "捆绑技能书", "cat": "book", "price": 200, "quality": 3, "grade": 2, "desc": ["以自身攻击力50%进行攻击，有50%概率让敌人禁止行动一回合。"]},
		{"id": "book_jnbaoji", "skill": "jnbaoji", "name": "暴鸡技能书", "cat": "book", "price": 800, "quality": 5, "grade": 4, "desc": ["以自身攻击力的350%进行攻击。"]},
		{"id": "book_jnjucilangzhinu", "skill": "jnjucilangzhinu", "name": "菊次郎之怒技能书", "cat": "book", "price": 400, "quality": 4, "grade": 3, "desc": ["以自身攻击力的100%进行攻击，有40%概率降低敌人攻击力30%持续2回合。枪限定。"]},
		{"id": "book_jnjinjibaoza", "skill": "jnjinjibaoza", "name": "紧急包扎技能书", "cat": "book", "price": 80, "quality": 2, "grade": 1, "desc": ["回复目标最大生命的25%。可对出战伙伴使用。"]},
	]


static func shops() -> Dictionary:
	return {
		"shop": ["potion", "qiaokeli", "book_bite", "book_jnzhengbang", "book_jnseyou", "book_jnshuiqiang", "book_jnwuyazuofeiji", "book_jnkunbang", "book_jnbaoji", "book_jnjucilangzhinu", "book_jnjinjibaoza"],
		"equip": ["sword", "shoufu", "muqiang", "mugong", "muzhang", "mudun", "yamachenshan", "yamaduanku", "yamashoutao", "yamaxue"],
	}


static func shop_stock(kind: String) -> Array:
	var all: Dictionary = shops()
	return all.get(kind, [])


static func sell_price(price: int) -> int:
	return maxi(1, int(floor(float(price) / 2.0)))


static func pastor() -> Dictionary:
	return {"talk": "愿圣光庇护每一位上路的旅人。", "revive_gold": 100}


static func skill_book_by_id(id: String) -> Dictionary:
	for b in skill_books():
		if b.id == id:
			return b
	return {}


static func traits() -> Array:
	return [
		{"id": "growth_atk", "name": "攻击", "atk": 1.2, "def": 1.0, "crit": 1.2, "tough": 1.0, "hp": 1.0, "mp": 1.2},
		{"id": "growth_def", "name": "防御", "atk": 1.0, "def": 1.2, "crit": 1.0, "tough": 1.2, "hp": 1.2, "mp": 1.0},
		{"id": "growth_aid", "name": "辅助", "atk": 1.1, "def": 1.1, "crit": 1.1, "tough": 1.1, "hp": 1.1, "mp": 1.1},
	]


static func trait_by_name(name: String) -> Dictionary:
	for t in traits():
		if t.name == name:
			return t
	return {}


static func gear_note() -> String:
	return "这件装备要到装备界面才能装上。"


static func icon_path(id: String) -> String:
	var book: Dictionary = skill_book_by_id(id)
	if not book.is_empty():
		var g := clampi(int(book.get("grade", 1)), 1, 4)
		return "res://assets/icons/skillbook%d.png" % g
	match id:
		"potion":
			return "res://assets/icons/potion.png"
		"qiaokeli":
			return "res://assets/icons/qiaokeli.png"
		"horn":
			return "res://assets/icons/horn.png"
		"sword":
			return "res://assets/icons/sword.png"
		"shoufu":
			return "res://assets/icons/shoufu.png"
		"muqiang":
			return "res://assets/icons/muqiang.png"
		"mugong":
			return "res://assets/icons/mugong.png"
		"muzhang":
			return "res://assets/icons/muzhang.png"
		"mudun":
			return "res://assets/icons/mudun.png"
		"yamachenshan":
			return "res://assets/icons/yamachenshan.png"
		"yamaduanku":
			return "res://assets/icons/yamaduanku.png"
		"yamashoutao":
			return "res://assets/icons/yamashoutao.png"
		"yamaxue":
			return "res://assets/icons/yamaxue.png"
		_:
			return ""


static func battle_art_path(id: String) -> String:
	match id:
		"ray":
			return "res://assets/characters/ray-battle.png"
		"shadow":
			return "res://assets/characters/shadow-battle.png"
		_:
			return "res://assets/characters/zoro-battle.png"


static func encounter_rate() -> float:
	## Chance to start a wild battle after a step that ends in tall grass.
	return 0.05


static func max_level() -> int:
	return 60


static func levels() -> Dictionary:
	## Compact rows: [exp to next, hp, mp, atk, def, spd]. Index 0 = level 1.
	return {
		"zoro": [
			[100,50,30,20,3,12],[120,55,30,22,4,13],[140,60,30,24,4,14],[160,65,30,26,4,15],[180,70,35,28,4,16],[200,75,35,30,5,17],[220,80,35,32,5,18],[240,85,35,34,5,19],[260,90,35,36,6,20],[280,95,40,38,6,21],
			[300,100,40,41,6,22],[320,110,40,44,7,23],[340,120,40,47,7,24],[360,130,40,50,8,25],[380,140,45,53,8,26],[400,150,45,56,8,27],[420,160,45,59,9,28],[440,170,45,62,9,29],[460,180,45,65,10,30],[480,190,50,68,10,31],
			[500,200,50,73,11,32],[520,220,50,78,12,33],[540,240,50,83,12,34],[560,260,50,88,13,35],[580,280,55,93,14,36],[600,300,55,98,14,37],[620,320,55,103,15,38],[640,340,55,108,16,39],[660,360,55,113,17,40],[680,380,60,118,17,41],
			[700,400,60,125,18,42],[720,440,60,132,19,43],[740,480,60,139,20,44],[760,520,60,146,21,45],[780,560,65,153,22,46],[800,600,65,160,23,47],[820,640,65,167,24,48],[840,680,65,174,25,49],[860,720,65,181,26,50],[880,760,70,188,27,51],
			[900,800,72,198,29,52],[920,840,74,208,30,53],[940,880,76,218,32,54],[960,920,78,228,33,55],[980,960,80,238,34,56],[1000,1000,82,248,36,57],[1020,1050,84,258,37,58],[1040,1100,86,268,39,59],[1060,1150,88,278,40,60],[1080,1200,90,288,42,61],
			[1100,1250,92,303,44,62],[1120,1300,94,318,46,63],[1140,1350,96,333,48,64],[1160,1400,98,348,50,65],[1180,1450,100,363,52,66],[1200,1500,102,378,54,67],[1220,1550,104,393,57,68],[1240,1600,106,408,59,69],[1260,1650,108,423,61,70],[1280,1700,110,438,63,71],
		],
		"ray": [
			[100,60,25,22,4,12],[120,65,25,24,5,13],[140,70,25,26,5,14],[160,75,25,28,5,15],[180,80,30,30,5,16],[200,85,30,32,6,17],[220,90,30,34,6,18],[240,95,30,36,6,19],[260,100,30,38,7,20],[280,105,35,40,7,21],
			[300,110,35,43,7,22],[320,120,35,46,8,23],[340,130,35,49,8,24],[360,140,35,52,9,25],[380,150,40,55,9,26],[400,160,40,58,9,27],[420,170,40,61,10,28],[440,180,40,64,10,29],[460,190,40,67,11,30],[480,200,45,70,11,31],
			[500,210,45,75,12,32],[520,230,45,80,13,33],[540,250,45,85,13,34],[560,270,45,90,14,35],[580,290,50,95,15,36],[600,310,50,100,15,37],[620,330,50,105,16,38],[640,350,50,110,17,39],[660,370,50,115,18,40],[680,390,55,120,18,41],
			[700,410,55,127,19,42],[720,450,55,134,20,43],[740,490,55,141,21,44],[760,530,55,148,22,45],[780,570,60,155,23,46],[800,610,60,162,24,47],[820,650,60,169,25,48],[840,690,60,176,26,49],[860,730,60,183,27,50],[880,770,65,190,28,51],
			[900,810,67,200,30,52],[920,850,69,210,31,53],[940,890,71,220,33,54],[960,930,73,230,34,55],[980,970,75,240,35,56],[1000,1010,77,250,37,57],[1020,1060,79,260,38,58],[1040,1110,81,270,40,59],[1060,1160,83,280,41,60],[1080,1210,85,290,43,61],
			[1100,1260,87,305,45,62],[1120,1310,89,320,47,63],[1140,1360,91,335,49,64],[1160,1410,93,350,51,65],[1180,1460,95,365,53,66],[1200,1510,97,380,55,67],[1220,1560,99,395,58,68],[1240,1610,101,410,60,69],[1260,1660,103,425,62,70],[1280,1710,105,440,64,71],
		],
		"shadow": [
			[100,70,20,25,5,15],[120,75,20,27,6,16],[140,80,20,29,6,17],[160,85,20,31,6,18],[180,90,25,33,6,19],[200,95,25,35,7,20],[220,100,25,37,7,21],[240,105,25,39,7,22],[260,110,25,41,8,23],[280,115,30,43,8,24],
			[300,120,30,46,8,25],[320,130,30,49,9,26],[340,140,30,52,9,27],[360,150,30,55,10,28],[380,160,35,58,10,29],[400,170,35,61,10,30],[420,180,35,64,11,31],[440,190,35,67,11,32],[460,200,35,70,12,33],[480,210,40,73,12,34],
			[500,220,40,78,13,35],[520,240,40,83,14,36],[540,260,40,88,14,37],[560,280,40,93,15,38],[580,300,45,98,16,39],[600,320,45,103,16,40],[620,340,45,108,17,41],[640,360,45,113,18,42],[660,380,45,118,19,43],[680,400,50,123,19,44],
			[700,420,50,130,20,45],[720,460,50,137,21,46],[740,500,50,144,22,47],[760,540,50,151,23,48],[780,580,55,158,24,49],[800,620,55,165,25,50],[820,660,55,172,26,51],[840,700,55,179,27,52],[860,740,55,186,28,53],[880,780,60,193,29,54],
			[900,820,62,203,31,55],[920,860,64,213,32,56],[940,900,66,223,34,57],[960,940,68,233,35,58],[980,980,70,243,36,59],[1000,1020,72,253,38,60],[1020,1070,74,263,39,61],[1040,1120,76,273,41,62],[1060,1170,78,283,42,63],[1080,1220,80,293,44,64],
			[1100,1270,82,308,46,65],[1120,1320,84,323,48,66],[1140,1370,86,338,50,67],[1160,1420,88,353,52,68],[1180,1470,90,368,54,69],[1200,1520,92,383,56,70],[1220,1570,94,398,59,71],[1240,1620,96,413,61,72],[1260,1670,98,428,63,73],[1280,1720,100,443,65,74],
		],
	}


static func level_rows_of(id: String) -> Array:
	var all: Dictionary = levels()
	var rows = all.get(id, [])
	return rows if typeof(rows) == TYPE_ARRAY else []


static func quality_of(id: String) -> int:
	## 1–5. Missing / 1 share the default dark icon frame.
	var def: Dictionary = item_by_id(id)
	var q := int(def.get("quality", 1))
	if q >= 2 and q <= 5:
		return q
	return 1


static func quality_fill(q: int) -> Color:
	## Empty Color means use the default dark frame (quality 1 / missing).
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
	## Fill behind item/gear icons. Quality 1 uses the legacy dark brown.
	var fill: Color = quality_fill(quality_of(id))
	if fill.a > 0.0:
		return fill
	return Color(26.0 / 255.0, 18.0 / 255.0, 12.0 / 255.0, 0.55)


static func exp_need_for_level(id: String, level: int) -> int:
	## Exp needed to leave this level. Falls back to a rising curve if no row.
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
	return {"base": 10, "point": 1, "cap": 50, "mult": 2}


static func hit_rule() -> Dictionary:
	return {"point": 1}


static func element_rule() -> Dictionary:
	return {
		"beats": {"水": "火", "火": "风", "风": "土", "土": "雷", "雷": "水"},
		"adv": 2.0,
		"dis": 0.5,
	}


static func flee_rule() -> Dictionary:
	return {"by_rank": {1: 90, 2: 50, 3: 15}, "block_rank": 4, "level_step": 1}


static func start_gold() -> int:
	return 2000


static func empty_gear_set() -> Dictionary:
	return {"weapon": "", "shield": "", "shirt": "", "pants": "", "gloves": "", "boots": ""}

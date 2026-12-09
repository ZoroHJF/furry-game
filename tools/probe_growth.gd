extends SceneTree
## Headless check: level table, give_exp, quality, trait panel.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var g = root.get_node_or_null("Game")
	if g == null:
		print("RESULT: FAIL")
		print("Game autoload missing")
		quit(1)
		return
	var _GameData = load("res://scripts/data/game_data.gd")
	var _Logic = load("res://scripts/combat/combat_logic.gd")
	var ok := true
	var lines: PackedStringArray = []

	var rows: Array = _GameData.level_rows_of("zoro")
	lines.append("zoro rows=%d max=%d" % [rows.size(), _GameData.max_level()])
	if rows.size() != 60:
		ok = false
		lines.append("FAIL level count")

	var sheet: Dictionary = g.combat_sheet("zoro")
	# Level 1 zoro row hp 50, trait 辅助 1.1 → max_hp 55
	lines.append("lv1 max_hp=%s atk=%s" % [sheet.max_hp, sheet.atk])
	if int(sheet.max_hp) != 55:
		ok = false
		lines.append("FAIL trait hp (want 55)")
	if int(sheet.atk) != 22:
		ok = false
		lines.append("FAIL trait atk (want 22)")

	var gap: Dictionary = g.exp_to_next("zoro")
	lines.append("gap need=%s left=%s" % [gap.need, gap.left])
	if int(gap.need) != 100 or int(gap.left) != 100:
		ok = false
		lines.append("FAIL exp_to_next")

	var grown: Dictionary = g.give_exp("zoro", 100)
	lines.append("give100 level=%s gained=%s exp=%s" % [grown.level, grown.gained, grown.exp])
	if int(grown.level) != 2 or int(grown.gained) != 1:
		ok = false
		lines.append("FAIL level up")
	var sheet2: Dictionary = g.combat_sheet("zoro")
	# Level 2 row hp 55 * 1.1 = 61; atk 22 * 1.1 = 24
	lines.append("lv2 max_hp=%s atk=%s" % [sheet2.max_hp, sheet2.atk])
	if int(sheet2.max_hp) != 61 or int(sheet2.atk) != 24:
		ok = false
		lines.append("FAIL lv2 panel")

	var q_potion: int = int(_GameData.quality_of("potion"))
	var q_mudun: int = int(_GameData.quality_of("mudun"))
	var q_baoji: int = int(_GameData.quality_of("book_jnbaoji"))
	lines.append("quality potion=%d mudun=%d baoji=%d" % [q_potion, q_mudun, q_baoji])
	if q_potion != 1 or q_mudun != 2 or q_baoji != 5:
		ok = false
		lines.append("FAIL quality")
	var fill2: Color = _GameData.quality_fill(2)
	if fill2 != Color("1e8a3a"):
		ok = false
		lines.append("FAIL quality fill")

	var grant: Dictionary = _Logic.grant_exp(250, 1, rows, 60)
	lines.append("grant250 level=%s exp=%s gained=%s" % [grant.level, grant.exp, grant.gained])
	# 100 then 120 → level 3 with 30 left
	if int(grant.level) != 3 or int(grant.exp) != 30 or int(grant.gained) != 2:
		ok = false
		lines.append("FAIL grant_exp multi")

	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	for line in lines:
		print(line)
	quit(0 if ok else 1)

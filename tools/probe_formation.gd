extends SceneTree
func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var ok := true
	var Form = load("res://scripts/combat/battle_formation.gd")
	var g = root.get_node("Game")
	g.join_party("ray")
	g.join_party("shadow")
	g.deployed = {"zoro": true, "ray": true, "shadow": true}
	g.party.zoro.hp = int(g.party.zoro.max_hp)
	g.party.ray.hp = int(g.party.ray.max_hp)
	g.party.shadow.hp = int(g.party.shadow.max_hp)
	var slots: Dictionary = Form.assign_party_slots(["zoro", "ray", "shadow"])
	print("slots=", slots)
	if str(slots.get(1,"")) != "shadow":
		ok = false; print("FAIL slot1 got ", slots.get(1,""))
	if str(slots.get(2,"")) != "ray":
		ok = false; print("FAIL slot2")
	if str(slots.get(4,"")) != "zoro":
		ok = false; print("FAIL slot4")
	if slots.has(3) and str(slots[3]) != "":
		ok = false; print("FAIL slot3")
	var cards = Form.compact_ids(slots, Form.CARD_SLOT_ORDER)
	print("cards=", cards)
	## 4→3→2→1 with slot3 empty: zoro, ray, shadow
	if str(cards) != str(["zoro", "ray", "shadow"]):
		ok = false; print("FAIL card order")
	if str(Form.CARD_SLOT_ORDER) != str([4, 3, 2, 1]):
		ok = false; print("FAIL CARD_SLOT_ORDER")
	# feet 2/3 swapped: slot2 at former BR, slot3 at former TL
	if Form.party_feet(2) != Vector2(248, 425) or Form.party_feet(3) != Vector2(172, 235):
		ok = false; print("FAIL party 2/3 feet swap")
	if Form.enemy_feet(2) != Vector2(1002, 335) or Form.enemy_feet(3) != Vector2(1078, 145):
		ok = false; print("FAIL enemy feet shift")
	# overflow def: two defenders + one atk
	# temporarily set traits via party
	var labels = Form.display_names_for_enemies([
		{"name":"史莱姆", "level": 1},{"name":"史莱姆", "level": 2},{"name":"牛头人", "level": 5}
	])
	print("labels=", labels)
	if str(labels[0]) != "Lv1 史莱姆a" or str(labels[1]) != "Lv2 史莱姆b" or str(labels[2]) != "Lv5 牛头人":
		ok = false; print("FAIL labels")
	# overflow: 3 attackers — use ids with forced trait by patching party
	var orig_z = str(g.party.zoro.trait)
	var orig_s = str(g.party.shadow.trait)
	g.party.zoro.trait = "攻击"
	g.party.shadow.trait = "攻击"
	g.party.ray.trait = "攻击"
	var s3: Dictionary = Form.assign_party_slots(["zoro", "ray", "shadow"])
	print("3atk slots=", s3)
	# 2 and 3 get first two in line order zoro,ray; overflow shadow -> 4 then 1
	# line order: zoro->2, ray->3, shadow overflow 4
	if str(s3.get(2,"")) != "zoro" or str(s3.get(3,"")) != "ray" or str(s3.get(4,"")) != "shadow":
		ok = false; print("FAIL 3atk overflow")
	g.party.zoro.trait = orig_z
	g.party.shadow.trait = orig_s
	g.party.ray.trait = "攻击"
	# build enemies without transition hang: call private via start then clear in_battle
	g.map_id = "east"
	g.in_battle = false
	g.transitioning = false
	# Directly invoke builder by starting then immediately — enemies filled before async
	g.battle_line = ["zoro", "ray", "shadow"]
	g._build_battle_enemies(true, "shilaimu")
	print("enemy_count=", g.battle_enemies.size())
	for e in g.battle_enemies:
		print("  ", e.uid, e.id, "slot", e.slot, e.name)
	if g.battle_enemies.size() < 1 or g.battle_enemies.size() > 4:
		ok = false; print("FAIL count")
	# extra def overflow
	g.party.zoro.trait = "防御"
	g.party.shadow.trait = "防御"
	g.party.ray.trait = "攻击"
	var sd: Dictionary = Form.assign_party_slots(["zoro", "shadow", "ray"])
	print("2def slots=", sd)
	# first def zoro->1, atk ray->2, second def shadow overflow 2,3,4 -> 3
	if str(sd.get(1,"")) != "zoro" or str(sd.get(2,"")) != "ray" or str(sd.get(3,"")) != "shadow":
		ok = false; print("FAIL 2def")
	g.party.zoro.trait = "辅助"
	g.party.shadow.trait = "辅助"
	g.party.ray.trait = "攻击"
	var sa: Dictionary = Form.assign_party_slots(["zoro", "shadow", "ray"])
	print("2aid slots=", sa)
	# zoro->4, ray->2, shadow overflow 2,3,1 -> 3 (2 taken)
	if str(sa.get(4,"")) != "zoro" or str(sa.get(2,"")) != "ray" or str(sa.get(3,"")) != "shadow":
		ok = false; print("FAIL 2aid")
	# 2 aid + 1 def, no atk: overflow aid prefers 2 before 3
	g.party.zoro.trait = "辅助"
	g.party.shadow.trait = "辅助"
	g.party.ray.trait = "防御"
	var sa2: Dictionary = Form.assign_party_slots(["zoro", "shadow", "ray"])
	print("2aid+def slots=", sa2)
	# ray->1, zoro->4, shadow overflow -> 2
	if str(sa2.get(1,"")) != "ray" or str(sa2.get(4,"")) != "zoro" or str(sa2.get(2,"")) != "shadow":
		ok = false; print("FAIL 2aid prefers slot2")
	# restore
	g.party.zoro.trait = "辅助"
	g.party.shadow.trait = "防御"
	g.party.ray.trait = "攻击"
	# parse battle_overlay
	var err = load("res://scripts/combat/battle_overlay.gd")
	if err == null:
		ok = false; print("FAIL load overlay")
	else:
		var overlay: Node = err.new()
		root.add_child(overlay)
		await process_frame
		var ui := overlay.get_child(0)
		var dim := ui.get_child(0) as ColorRect
		var logp := ui.get_child(2) as Panel
		var enemy := ui.get_child(3) as Panel
		var bottom := ui.get_child(4) as Panel
		if dim == null or dim.size != Vector2(1280, 720):
			ok = false; print("FAIL dim size ", dim.size if dim != null else "null")
		if logp == null or logp.position != Vector2(24, 446) or logp.size != Vector2(720, 40):
			ok = false; print("FAIL log bar ", logp.position if logp != null else "null")
		if logp != null and enemy != null and bottom != null:
			var gap_enemy := bottom.position.y - (enemy.position.y + enemy.size.y)
			var gap_log := bottom.position.y - (logp.position.y + logp.size.y)
			if not is_equal_approx(gap_enemy, gap_log) or not is_equal_approx(gap_log, 22.0):
				ok = false; print("FAIL bar gap enemy=", gap_enemy, " log=", gap_log)
	print("RESULT: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)

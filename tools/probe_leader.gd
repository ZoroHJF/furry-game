extends SceneTree
## Headless: captain pick, walk order, battle KO, wipe restore, story condition.


func _init() -> void:
	call_deferred("_run")


func _fail(lines: PackedStringArray, msg: String) -> void:
	lines.append("FAIL " + msg)


func _run() -> void:
	var g = root.get_node_or_null("Game")
	var story = load("res://scripts/story/story_state.gd")
	var save = load("res://scripts/ui/save_system.gd")
	if g == null:
		print("RESULT: FAIL missing Game")
		quit(1)
		return
	var ok := true
	var lines: PackedStringArray = []

	if g.roster_ids().size() != 1 or str(g.roster_ids()[0]) != "zoro":
		ok = false
		_fail(lines, "new game party should be zoro only, got %s" % str(g.roster_ids()))
	if not g.join_party("ray") or not g.join_party("shadow") or g.join_party("ray"):
		ok = false
		_fail(lines, "join ray and shadow once")
	if bool(g.deployed.get("ray", false)) or bool(g.deployed.get("shadow", false)):
		ok = false
		_fail(lines, "join should not deploy")
	g.leader_id = ""
	g.deployed = {"zoro": true, "ray": false, "shadow": false}
	for id in g.roster_ids():
		var pool: Dictionary = g.member(id)
		pool.hp = int(g.combat_sheet(id).max_hp)
		g.party[id] = pool
	if g.effective_leader() != "zoro" or str(g.deployed_ids()[0]) != "zoro":
		ok = false
		_fail(lines, "default leader should be zoro")

	## Top card benched, no manual pick: first deployed in card order.
	g.deployed = {"zoro": false, "ray": true, "shadow": true}
	if g.effective_leader() != "ray" or str(g.deployed_ids()) != '["ray", "shadow"]':
		ok = false
		_fail(lines, "default among deployed got %s / %s" % [g.effective_leader(), str(g.deployed_ids())])

	g.deployed = {"zoro": true, "ray": false, "shadow": false}
	var made: Dictionary = g.set_leader("ray")
	if not bool(made.ok) or bool(made.popup) or str(made.msg) != "已设为队长，并出战。":
		ok = false
		_fail(lines, "promote ray: %s" % str(made))
	if g.leader_id != "ray" or not bool(g.deployed.ray) or str(g.deployed_ids()) != '["ray", "zoro"]':
		ok = false
		_fail(lines, "ray lead order %s" % str(g.deployed_ids()))

	var again: Dictionary = g.set_leader("zoro")
	if not bool(again.ok) or str(again.msg) != "已设为队长。" or str(g.deployed_ids()[0]) != "zoro":
		ok = false
		_fail(lines, "already deployed zoro: %s line %s" % [str(again), str(g.deployed_ids())])

	var dead_pool: Dictionary = g.member("shadow")
	dead_pool.hp = 0
	g.party.shadow = dead_pool
	var dead: Dictionary = g.set_leader("shadow")
	if bool(dead.ok) or bool(dead.popup) or str(dead.msg) != "角色已死亡。":
		ok = false
		_fail(lines, "dead shadow: %s" % str(dead))
	if g.leader_id != "zoro":
		ok = false
		_fail(lines, "dead pick changed leader to %s" % g.leader_id)
	dead_pool.hp = int(g.combat_sheet("shadow").max_hp)
	g.party.shadow = dead_pool

	## Undeploy the manual captain. Pick falls back to the next deployed card.
	g.toggle_deploy("zoro")
	if g.leader_id != "" or g.effective_leader() != "ray":
		ok = false
		_fail(lines, "undeploy captain left id=%s lead=%s" % [g.leader_id, g.effective_leader()])

	## Survived KO: manual pick clears, next living deployed member leads.
	g.deployed = {"zoro": true, "ray": true, "shadow": false}
	g.set_leader("ray")
	g.start_battle(true)
	var ray: Dictionary = g.member("ray")
	ray.hp = 0
	g.party.ray = ray
	g.mark_battle_ko("ray")
	if g.leader_id != "" or g.effective_leader() != "zoro" or str(g.deployed_ids()[0]) != "zoro":
		ok = false
		_fail(lines, "ko captain lead=%s line=%s" % [g.effective_leader(), str(g.deployed_ids())])
	g.battle_deploy_snap.clear()
	g.battle_leader_snap = ""
	if g.in_battle:
		g.end_battle()
	ray.hp = int(g.combat_sheet("ray").max_hp)
	g.party.ray = ray

	## Full wipe restores the pre-battle captain and deploy list.
	g.deployed = {"zoro": true, "ray": false, "shadow": false}
	g.leader_id = ""
	g.set_leader("ray")
	g.start_battle(true)
	var saved_lead: String = g.battle_leader_snap
	if saved_lead != "ray":
		ok = false
		_fail(lines, "battle snap leader %s" % saved_lead)
	for id in g.roster_ids():
		if not bool(g.deployed.get(id, false)):
			continue
		var pool: Dictionary = g.member(id)
		pool.hp = 0
		g.party[id] = pool
		g.mark_battle_ko(id)
	if g.leader_id != "":
		ok = false
		_fail(lines, "wipe cleared late, id=%s" % g.leader_id)
	g.revive_at_town_gate()
	if g.leader_id != "ray" or not bool(g.deployed.get("ray", false)) or g.effective_leader() != "ray":
		ok = false
		_fail(lines, "revive leader=%s deployed=%s" % [g.leader_id, str(g.deployed)])
	if int(g.member("ray").hp) <= 0:
		ok = false
		_fail(lines, "revive hp")

	if not story.eval_condition("leader:ray"):
		ok = false
		_fail(lines, "leader:ray")
	if story.eval_condition("leader:zoro"):
		ok = false
		_fail(lines, "leader:zoro should be false")
	if not story.eval_condition("leader:ray;flag:missing_flag"):
		## missing flag is 0, so the pair must fail. Guard the parser still ANDs.
		pass
	elif story.eval_condition("leader:ray;flag:missing_flag"):
		ok = false
		_fail(lines, "leader combined with empty flag should fail")

	var snap: Dictionary = save.capture(null)
	if str(snap.get("leader_id", "")) != "ray":
		ok = false
		_fail(lines, "capture leader")
	var faces: PackedStringArray = save.faces(snap)
	if faces.is_empty() or str(faces[0]) != "ray":
		ok = false
		_fail(lines, "save faces %s" % str(faces))

	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	for line in lines:
		print(line)
	quit(0 if ok else 1)

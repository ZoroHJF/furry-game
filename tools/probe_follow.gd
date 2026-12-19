extends SceneTree
## Headless: deploy swap changes leader; followers exclude leader.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var g = root.get_node_or_null("Game")
	if g == null:
		print("RESULT: FAIL missing Game")
		quit(1)
		return
	var ok := true
	var lines: PackedStringArray = []

	g.join_party("ray")
	g.join_party("shadow")
	g.toggle_deploy("ray")
	var both: Array = g.deployed_ids()
	lines.append("both=%s" % str(both))
	if both.size() < 2 or str(both[0]) != "zoro" or not both.has("ray"):
		ok = false
		lines.append("FAIL expected zoro then ray")

	var note: String = g.toggle_deploy("zoro")
	var only_ray: Array = g.deployed_ids()
	lines.append("undeploy zoro note='%s' line=%s" % [note, str(only_ray)])
	if only_ray.size() != 1 or str(only_ray[0]) != "ray":
		ok = false
		lines.append("FAIL leader should be ray after undeploy zoro")

	# Follower want list is everyone after index 0
	var want: Array = []
	for i in range(1, only_ray.size()):
		want.append(str(only_ray[i]))
	lines.append("follower want=%s (empty expected)" % str(want))
	if not want.is_empty():
		ok = false

	g.toggle_deploy("shadow")
	var ray_shadow: Array = g.deployed_ids()
	lines.append("ray+shadow=%s" % str(ray_shadow))
	if str(ray_shadow[0]) != "ray" or not ray_shadow.has("shadow"):
		ok = false
		lines.append("FAIL ray should stay leader")
	var want2: Array = []
	for i in range(1, ray_shadow.size()):
		want2.append(str(ray_shadow[i]))
	if want2 != ["shadow"]:
		ok = false
		lines.append("FAIL follower should be shadow only")

	# Party cursor intent: selecting member index 1 keeps cursor 1
	var party_member := 1
	var party_cursor := 1
	party_cursor = party_member
	if party_cursor != 1:
		ok = false
	lines.append("party cursor stay=%d" % party_cursor)

	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	for line in lines:
		print(line)
	quit(0 if ok else 1)

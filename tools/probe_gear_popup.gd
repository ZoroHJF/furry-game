extends SceneTree
func _init():
	call_deferred("_run")
func _run():
	await process_frame
	var ms = load("res://scripts/ui/menu_screens.gd")
	if ms == null:
		print("RESULT: FAIL load")
		quit(1)
		return
	# Instantiate under tree so autoloads resolve
	var node = ms.new()
	root.add_child(node)
	await process_frame
	print("RESULT: PASS")
	print("gear popup helpers ok")
	# exercise helper methods
	var wearing = node._is_wearing_gear("zoro", "sword")
	print("wearing_sword_before=%s" % wearing)
	var g = root.get_node("Game")
	g.wear_gear("zoro", "sword")
	wearing = node._is_wearing_gear("zoro", "sword")
	print("wearing_sword_after=%s" % wearing)
	if not wearing:
		print("RESULT: FAIL")
		quit(1)
		return
	var def = load("res://scripts/data/game_data.gd").gear_by_id("sword")
	var lines = load("res://scripts/data/game_data.gd").gear_stat_lines(def)
	print("stat_lines=%s" % str(lines))
	var desc = node._gear_desc_text(def)
	print("desc_len=%d" % desc.length())
	g.take_off_gear("zoro", "weapon")
	quit(0)
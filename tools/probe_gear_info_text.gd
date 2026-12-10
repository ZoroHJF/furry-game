extends SceneTree
func _init():
	call_deferred("_run")
func _run():
	await process_frame
	var ms = load("res://scripts/ui/menu_screens.gd").new()
	root.add_child(ms)
	await process_frame
	var def = load("res://scripts/data/game_data.gd").gear_by_id("sword")
	var text: String = ms._format_gear_info_text(def)
	print("RESULT: PASS")
	print(text)
	quit(0)
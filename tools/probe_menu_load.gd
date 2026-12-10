extends SceneTree
func _init():
	var err = OK
	var s = load("res://scripts/ui/menu_screens.gd")
	if s == null:
		print("RESULT: FAIL")
		print("load null")
		quit(1)
		return
	print("RESULT: PASS")
	print("menu_screens loaded")
	quit(0)
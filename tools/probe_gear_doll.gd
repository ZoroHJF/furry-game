extends SceneTree
## Gear left doll must use full bust texture (not square atlas crop).


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ok := true
	var lines: PackedStringArray = []
	var ms = load("res://scripts/ui/menu_screens.gd").new()
	root.add_child(ms)
	ms._on_open("gear")
	var ActorVisual = load("res://scripts/presentation/actor_visual.gd")
	var who: String = str(ms._gear_who)
	var expect: Texture2D = ActorVisual.bust_texture_for(who)
	var matched := false
	for n in _collect(ms):
		if not (n is TextureRect):
			continue
		var tr: TextureRect = n
		if tr.size.x < 180.0 or tr.size.y < 300.0:
			continue
		if tr.texture is AtlasTexture:
			ok = false
			lines.append("FAIL gear doll still uses AtlasTexture crop size=%s" % str(tr.size))
		elif tr.texture == expect:
			matched = true
			lines.append("ok gear doll full bust for %s size=%s" % [who, str(tr.size)])
		else:
			lines.append("doll tex path-ish height=%s expect_h=%s" % [
				str(tr.texture.get_height() if tr.texture else -1),
				str(expect.get_height() if expect else -1),
			])
			if tr.texture != null and expect != null and tr.texture.get_height() == expect.get_height() and tr.texture.get_width() == expect.get_width():
				matched = true
				lines.append("ok gear doll full bust by dimensions")
	if not matched:
		ok = false
		lines.append("FAIL could not match gear doll to bust_texture_for")
	for L in lines:
		print(L)
	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	ms.queue_free()
	quit(0 if ok else 1)


func _collect(n: Node) -> Array:
	var out: Array = [n]
	for c in n.get_children():
		out.append_array(_collect(c))
	return out
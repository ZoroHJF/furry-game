extends SceneTree
## Headless B3: props.json meta, remaps, origin placement, south-wall terrain.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var RoyalKeepProps = load("res://scripts/maps/royal_keep_props.gd")
	var ArtCatalog = load("res://scripts/presentation/art_catalog.gd")
	var ok := true
	var lines: PackedStringArray = []

	RoyalKeepProps.ensure_loaded()
	for id in ["keep", "chapel", "inn", "smithy", "well", "lantern_post", "bench", "wall_banner_red"]:
		var m: Dictionary = RoyalKeepProps.meta_of(id)
		var path: String = RoyalKeepProps.texture_path(id)
		lines.append("%s group=%s path=%s" % [id, str(m.get("group", "")), path.get_file()])
		if m.is_empty():
			ok = false
			lines.append("FAIL meta %s" % id)
		if path.is_empty() or ArtCatalog.load_texture(path) == null:
			ok = false
			lines.append("FAIL texture %s" % id)

	if RoyalKeepProps.remap_building_visual("shop") != "inn":
		ok = false
		lines.append("FAIL shop remap")
	if RoyalKeepProps.remap_building_visual("equip") != "smithy":
		ok = false
		lines.append("FAIL equip remap")
	if RoyalKeepProps.remap_prop_visual("lamp") != "lantern_post":
		ok = false
		lines.append("FAIL lamp remap")

	var spr := Sprite2D.new()
	var foot := Vector2(100, 200)
	if not RoyalKeepProps.apply_sprite(spr, "smithy", foot, Vector2i(9, 5)):
		ok = false
		lines.append("FAIL apply_sprite smithy")
	else:
		lines.append("smithy pos=%s scale=%s" % [str(spr.position), str(spr.scale)])
		if spr.texture == null:
			ok = false
			lines.append("FAIL smithy texture null after apply")
		## Origin should land near foot (within 1 px).
		var m2: Dictionary = RoyalKeepProps.meta_of("smithy")
		var ov = m2.get("origin", [0, 0])
		var ox := float(ov[0]) * spr.scale.x
		var oy := float(ov[1]) * spr.scale.y
		var landed := spr.position + Vector2(ox, oy)
		var dist := landed.distance_to(foot)
		lines.append("smithy origin land dist=%.3f" % dist)
		if dist > 1.0:
			ok = false
			lines.append("FAIL origin not on foot")
	spr.free()

	## Library helpers still OK after B3 field rollback (not wired into field_world).
	if not RoyalKeepProps.south_wall_in_pilot(30) or RoyalKeepProps.south_wall_in_pilot(10):
		ok = false
		lines.append("FAIL south_wall_in_pilot range")
	lines.append("note: B3 building/wall field wiring rolled back; assets+helpers kept")

	for L in lines:
		print(L)
	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)

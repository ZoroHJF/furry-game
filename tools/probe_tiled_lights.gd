extends SceneTree
## Headless: type=light objects load as tiled_lights; candelabra + lanterns present.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var DayNight = load("res://scripts/presentation/day_night.gd")
	var ok := true
	var lines: PackedStringArray = []

	var town: Dictionary = load("res://scripts/maps/town_data.gd").build()
	var lights: Array = town.get("tiled_lights", [])
	lines.append("tiled_lights=%d" % lights.size())
	var kinds := {}
	for L in lights:
		var k := str(L.get("kind", "?"))
		kinds[k] = int(kinds.get(k, 0)) + 1
		lines.append(" light %s @(%.1f,%.1f)" % [k, float(L.px), float(L.py)])
	for k in kinds.keys():
		lines.append("kind %s x%d" % [k, int(kinds[k])])

	if lights.size() < 10:
		ok = false
		lines.append("FAIL expected >=10 lights (9+ lanterns + candelabra), got %d" % lights.size())
	if not kinds.has("candelabra"):
		ok = false
		lines.append("FAIL missing candelabra light")
	if int(kinds.get("lantern_post", 0)) + int(kinds.get("lantern_post_double", 0)) < 9:
		ok = false
		lines.append("FAIL expected >=9 lantern posts")

	## Near (16,12): candelabra foot ~514,402
	var found_c := false
	for L2 in lights:
		if str(L2.get("kind")) != "candelabra":
			continue
		if abs(float(L2.px) - 514.0) < 2.0 and abs(float(L2.py) - 402.0) < 2.0:
			found_c = true
	if not found_c:
		ok = false
		lines.append("FAIL candelabra near (16,12) missing")

	var night_e: float = DayNight.LIGHT_ENERGY_NIGHT
	var day_e: float = DayNight.LIGHT_ENERGY_DAY
	lines.append("energy night=%.2f day=%.2f indoor=%.2f" % [
		night_e, day_e, DayNight.INDOOR_LIGHT_ENERGY
	])
	if night_e <= day_e:
		ok = false
		lines.append("FAIL night energy should exceed day")

	for L3 in lines:
		print(L3)
	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)

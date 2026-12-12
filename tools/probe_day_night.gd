extends SceneTree
## Headless: DayNight period bands, indoor tint, system clock readable.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var DayNight = load("res://scripts/presentation/day_night.gd")
	var ok := true
	var lines: PackedStringArray = []

	var cases := [
		[0, DayNight.Period.NIGHT],
		[4, DayNight.Period.NIGHT],
		[5, DayNight.Period.MORNING],
		[10, DayNight.Period.MORNING],
		[11, DayNight.Period.DAY],
		[16, DayNight.Period.DAY],
		[17, DayNight.Period.DUSK],
		[19, DayNight.Period.DUSK],
		[20, DayNight.Period.NIGHT],
		[23, DayNight.Period.NIGHT],
	]
	for c in cases:
		var hour: int = int(c[0])
		var want: int = int(c[1])
		var got: int = DayNight.period_from_hour(hour)
		lines.append("hour %02d -> %s" % [hour, DayNight.period_label(got)])
		if got != want:
			ok = false
			lines.append("FAIL hour %d want %s got %s" % [hour, DayNight.period_label(want), DayNight.period_label(got)])

	var indoor: Color = DayNight.color_for_map(true)
	if indoor != DayNight.COLOR_INDOOR:
		ok = false
		lines.append("FAIL indoor color")
	else:
		lines.append("indoor=%s" % str(indoor))

	var h: int = DayNight.local_hour()
	if h < 0 or h > 23:
		ok = false
		lines.append("FAIL local_hour=%d" % h)
	else:
		lines.append("system local_hour=%d period=%s outdoor=%s" % [
			h,
			DayNight.period_label(DayNight.current_period()),
			str(DayNight.color_for_map(false)),
		])

	## Town outdoor uses clock; rooms flag indoor in map data.
	var town: Dictionary = load("res://scripts/maps/town_data.gd").build()
	var room: Dictionary = load("res://scripts/maps/room_data.gd").build("shop")
	lines.append("town indoor=%s room indoor=%s" % [str(town.get("indoor")), str(room.get("indoor"))])
	if bool(town.get("indoor", true)):
		ok = false
		lines.append("FAIL town should be outdoor")
	if not bool(room.get("indoor", false)):
		ok = false
		lines.append("FAIL shop room should be indoor")

	for L in lines:
		print(L)
	print("RESULT: %s" % ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)

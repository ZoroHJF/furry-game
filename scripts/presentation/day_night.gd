class_name DayNight
extends RefCounted
## Field atmosphere from the OS local clock (4 outdoor periods).
## Indoor maps use a fixed warm tint. Not saved — always re-read from the system clock.


enum Period { MORNING, DAY, DUSK, NIGHT }

## Local hour ranges [start, end) ; night wraps past midnight.
const MORNING_START := 5
const DAY_START := 11
const DUSK_START := 17
const NIGHT_START := 20

const COLOR_MORNING := Color(0.96, 0.94, 1.0)
const COLOR_DAY := Color(1.0, 1.0, 1.0)
const COLOR_DUSK := Color(1.0, 0.78, 0.62)
const COLOR_NIGHT := Color(0.52, 0.58, 0.82)
const COLOR_INDOOR := Color(1.0, 0.92, 0.82)

## PointLight2D energy multiplier by outdoor period (indoor uses INDOOR_LIGHT_ENERGY).
const LIGHT_ENERGY_MORNING := 0.0
const LIGHT_ENERGY_DAY := 0.0
const LIGHT_ENERGY_DUSK := 0.55
const LIGHT_ENERGY_NIGHT := 1.0
const INDOOR_LIGHT_ENERGY := 0.75

const PERIOD_LABELS := {
	Period.MORNING: "清晨",
	Period.DAY: "白天",
	Period.DUSK: "黄昏",
	Period.NIGHT: "夜晚",
}


static func period_from_hour(hour: int) -> int:
	hour = clampi(hour, 0, 23)
	if hour >= NIGHT_START or hour < MORNING_START:
		return Period.NIGHT
	if hour < DAY_START:
		return Period.MORNING
	if hour < DUSK_START:
		return Period.DAY
	return Period.DUSK


static func local_hour() -> int:
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	return int(dt.get("hour", 12))


static func current_period() -> int:
	return period_from_hour(local_hour())


static func period_label(period: int) -> String:
	return str(PERIOD_LABELS.get(period, "?"))


static func outdoor_color(period: int) -> Color:
	match period:
		Period.MORNING:
			return COLOR_MORNING
		Period.DUSK:
			return COLOR_DUSK
		Period.NIGHT:
			return COLOR_NIGHT
		_:
			return COLOR_DAY


static func color_for_map(indoor: bool) -> Color:
	if indoor:
		return COLOR_INDOOR
	return outdoor_color(current_period())


static func light_energy_for_map(indoor: bool) -> float:
	if indoor:
		return INDOOR_LIGHT_ENERGY
	match current_period():
		Period.MORNING:
			return LIGHT_ENERGY_MORNING
		Period.DUSK:
			return LIGHT_ENERGY_DUSK
		Period.NIGHT:
			return LIGHT_ENERGY_NIGHT
		_:
			return LIGHT_ENERGY_DAY


static func debug_suffix(indoor: bool) -> String:
	if indoor:
		return "室内暖光"
	var h := local_hour()
	return "%s %02d时" % [period_label(current_period()), h]

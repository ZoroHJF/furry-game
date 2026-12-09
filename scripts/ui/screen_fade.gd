extends ColorRect
## Full-screen fade for map transitions.


func _ready() -> void:
	add_to_group("screen_fade")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color(0, 0, 0, 0)
	z_index = 100


func fade_to(alpha: float, duration: float = 0.18) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if alpha > 0.01 else Control.MOUSE_FILTER_IGNORE
	var tween := create_tween()
	tween.tween_property(self, "color:a", alpha, duration)
	await tween.finished
	if alpha <= 0.01:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

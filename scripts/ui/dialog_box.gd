extends Control
## Bottom dialog panel. Z / Enter closes.

const _Ui = preload("res://scripts/ui/ui_style.gd")

@onready var panel: Panel = $Panel
@onready var label: Label = $Panel/Label


func _ready() -> void:
	visible = false
	panel.add_theme_stylebox_override("panel", _Ui.panel_style(Color(0.16, 0.11, 0.07, 0.94), Color("e6c36a")))
	_Ui.apply_label(label, 22)
	Game.dialog_requested.connect(_on_dialog)
	Game.dialog_closed.connect(_on_closed)


func _on_dialog(text: String) -> void:
	label.text = text
	visible = true


func _on_closed() -> void:
	visible = false

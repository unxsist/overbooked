class_name LockerScreen
extends Control
## Placeholder (being built).


func _ready() -> void:
	var l := UiKit.label("Crew Locker - coming soon", 48, Color.WHITE, 8)
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	add_child(l)


func _process(_dt: float) -> void:
	if InputHub.any_pressed("back") != "" or InputHub.any_pressed("grab") != "":
		get_parent().goto("title")

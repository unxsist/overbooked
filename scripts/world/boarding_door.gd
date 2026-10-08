class_name BoardingDoor
extends Station
## Main cabin door. Must be closed (hold use) before takeoff.

var is_open := true
var progress := 0.0
var panel: MeshInstance3D
var arrow: Billboard


func _ready() -> void:
	super()
	label = "Door"
	var v := Vox.new()
	v.box(0, 0, 0, 14, 30, 2, Color("e3e6ea"))
	v.box(2, 18, -1, 6, 24, 0, Color("8fd3ff"), 1.4)
	v.box(9, 12, -1, 13, 14, 0, Color("e8433f"))
	panel = MeshInstance3D.new()
	panel.mesh = v.build(Models.S)
	add_child(panel)
	_place_panel()
	arrow = Billboard.make(Icons.bubble("question", Color("fff3c4")))
	arrow.modulate.a = 0.0  # shown as a HUD card instead
	arrow.position = Vector3(0, 2.2, 0.4)
	arrow.visible = false
	add_child(arrow)


func _place_panel() -> void:
	panel.position = Vector3(0.75, 0, -0.45) if is_open else Vector3.ZERO
	panel.rotation.y = -0.9 if is_open else 0.0


func need_close(on: bool) -> void:
	arrow.visible = (on and is_open) or (not on and not is_open)


func can_target(att) -> bool:
	if flight.phase == "deplane":
		return not is_open and att.held == null
	return is_open and att.held == null and flight.phase in ["prep", "boarding"]


func grab(_att) -> bool:
	return false


func use(_att, dt: float) -> float:
	if flight.phase == "deplane" and not is_open:
		progress += dt
		if progress >= 0.8:
			is_open = true
			progress = 0.0
			_place_panel()
			Audio.play("door")
			flight.events.begin_exit()
			return 1.0
		return progress / 0.8
	if not is_open or flight.phase != "prep":
		return -1.0
	progress += dt
	if progress >= 0.8:
		is_open = false
		_place_panel()
		arrow.visible = false
		Audio.play("door")
		flight.shake(0.15)
		return 1.0
	return progress / 0.8

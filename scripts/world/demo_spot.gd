class_name DemoSpot
extends Station
## Safety demonstration marker in the aisle. Hold USE here during taxi.

var done := false
var progress := 0.0
var marker: MeshInstance3D
var icon: Billboard
const NEED := 3.5


func _ready() -> void:
	super()
	label = "Safety demo"
	marker = mesh_node(Models.demo_spot(), Vector3(0, 0.01, 0))
	marker.scale.y = 0.2
	marker.visible = false
	icon = Billboard.make(Icons.bubble("belt", Color("d9efff")))
	icon.modulate.a = 0.0  # shown as a HUD card instead
	icon.position = Vector3(0, 1.4, 0)
	icon.visible = false
	add_child(icon)


func activate(on: bool) -> void:
	marker.visible = on and not done
	icon.visible = on and not done


func can_target(att) -> bool:
	return marker.visible and att.held == null and att.pushing == null


func grab(_att) -> bool:
	return false


func use(att, dt: float) -> float:
	if done or not marker.visible:
		return -1.0
	progress += dt
	att.rig.working = true
	if progress >= NEED:
		done = true
		activate(false)
		flight.add_tips(12, global_position + Vector3.UP * 1.8)
		flight.popup(tr("Safety first!"), global_position + Vector3.UP * 1.5, Color("7fd0ff"))
		Audio.play("happy", -4.0)
		return 1.0
	return progress / NEED

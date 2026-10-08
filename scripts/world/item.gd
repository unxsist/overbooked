class_name Item
extends Node3D
## A carriable object. kind: coffee, water, meal, blanket, trash, bag, extinguisher.
## state: meal -> cold|hot|burnt ; bag -> owner tag (color seed).

var kind := ""
var state := ""
var owner_passenger: Node = null
var mesh: MeshInstance3D
var steam: CPUParticles3D


static func make(k: String, st := "") -> Item:
	var it := Item.new()
	it.kind = k
	it.state = st
	return it


func _ready() -> void:
	mesh = MeshInstance3D.new()
	add_child(mesh)
	_refresh()


func set_state(st: String) -> void:
	state = st
	if is_inside_tree():
		_refresh()


func _refresh() -> void:
	mesh.mesh = Models.item(kind, state)
	var steamy := kind == "coffee" or (kind == "meal" and state == "hot")
	var smoky := kind == "meal" and state == "burnt"
	if (steamy or smoky) and steam == null:
		steam = CPUParticles3D.new()
		steam.amount = 6
		steam.lifetime = 1.0
		steam.direction = Vector3.UP
		steam.spread = 12.0
		steam.gravity = Vector3(0, 0.4, 0)
		steam.initial_velocity_min = 0.15
		steam.initial_velocity_max = 0.3
		steam.scale_amount_min = 0.5
		steam.scale_amount_max = 1.0
		var qm := BoxMesh.new()
		qm.size = Vector3.ONE * 0.04
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		qm.material = m
		steam.mesh = qm
		var grad := Gradient.new()
		grad.set_color(0, Color(1, 1, 1, 0.8))
		grad.set_color(1, Color(1, 1, 1, 0.0))
		steam.color_ramp = grad
		steam.position = Vector3(0, 0.3, 0)
		add_child(steam)
	if steam:
		steam.emitting = steamy or smoky
		steam.color = Color(0.25, 0.22, 0.2) if smoky else Color.WHITE


func is_drink() -> bool:
	return kind == "coffee" or kind == "water" or kind == "wine"


## The request type this item satisfies.
func serves() -> String:
	if kind == "meal":
		return "meal" if state == "hot" else ""
	return kind

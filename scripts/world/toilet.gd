class_name Toilet
extends Station
## Lavatory. Gets dirty after several uses; dirty toilets are refused until cleaned.

const DIRTY_AFTER := 3
var occupant: Node = null
var uses := 0
var dirty := false
var clean_progress := 0.0
var visual: MeshInstance3D
var sign_mesh: MeshInstance3D
var sign_light: OmniLight3D
var dirty_icon: Billboard
var stink: CPUParticles3D


func _ready() -> void:
	super()
	visual = mesh_node(CabinModels.toilet_room(true, accent))
	interact_offset = Vector3(0, 0, -0.75)
	label = "Lavatory"
	sign_mesh = mesh_node(Models.sign_light(Color("4fe86a"), 4, 2), Vector3(0.3, 1.35, -0.55))
	sign_light = OmniLight3D.new()
	sign_light.light_color = Color("4fe86a")
	sign_light.omni_range = 1.5
	sign_light.light_energy = 0.7
	sign_light.position = Vector3(0.3, 1.45, -0.7)
	add_child(sign_light)
	dirty_icon = Billboard.make(Icons.bubble("clean", Color("e9ffe4")))
	dirty_icon.modulate.a = 0.0  # shown as a HUD card instead
	dirty_icon.position = Vector3(0, 2.0, 0)
	dirty_icon.visible = false
	add_child(dirty_icon)
	stink = CPUParticles3D.new()
	stink.amount = 10
	stink.lifetime = 1.8
	stink.emitting = false
	stink.gravity = Vector3(0, 0.35, 0)
	stink.initial_velocity_min = 0.05
	stink.initial_velocity_max = 0.15
	stink.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	stink.emission_box_extents = Vector3(0.3, 0.1, 0.3)
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.05
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("a6d84a")
	bm.material = m
	stink.mesh = bm
	stink.position = Vector3(0, 0.6, 0.3)
	add_child(stink)


func door_pos() -> Vector3:
	return global_position + global_transform.basis * Vector3(0, 0, -0.85)


func is_free() -> bool:
	return occupant == null and not dirty


func enter(p: Node) -> void:
	occupant = p
	visual.mesh = CabinModels.toilet_room(false, accent)
	_set_sign(true)


func leave() -> void:
	occupant = null
	visual.mesh = CabinModels.toilet_room(true, accent)
	_set_sign(false)
	Audio.play("toilet_flush", -4.0)
	# the whole cubicle shudders with the vacuum flush
	Juice.squish(visual, 0.07, 0.6)
	FX.burst(flight.world, door_pos() + Vector3.UP * 1.1, "sparkle")
	uses += 1
	if uses >= DIRTY_AFTER and flight.lvl.get("dirty_loos", true):
		dirty = true
		dirty_icon.visible = true
		stink.emitting = true


func _set_sign(occupied: bool) -> void:
	var c := Color("ff3a3a") if occupied else Color("4fe86a")
	sign_mesh.mesh = Models.sign_light(c, 4, 2)
	sign_light.light_color = c


func seat_pos() -> Vector3:
	return global_position + global_transform.basis * Vector3(0, 0.08, 0.15)


func grab(_att) -> bool:
	return false


func use(_att, dt: float) -> float:
	if not dirty or occupant:
		return -1.0
	clean_progress += dt
	if Engine.get_process_frames() % 25 == 0:
		Audio.play("scrub", -6.0, 0.1, 0.5)
	if clean_progress >= 2.0:
		dirty = false
		uses = 0
		clean_progress = 0.0
		dirty_icon.visible = false
		stink.emitting = false
		flight.add_tips(6, global_position + Vector3.UP * 1.8)
		flight.popup(tr("Sparkling!"), global_position + Vector3.UP * 1.5, Color("7fd0ff"))
		return 1.0
	return clean_progress / 2.0

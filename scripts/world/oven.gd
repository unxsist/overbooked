class_name Oven
extends Station
## Heats cold meals. Leave it too long and it burns and catches fire.

const HEAT_TIME := 5.0
const BURN_TIME := 12.0
var cook := 0.0
var on_fire := false
var glow: OmniLight3D
var fire_light: OmniLight3D
var flames: CPUParticles3D
var smoke: CPUParticles3D
var fire_icon: Billboard
var extinguish := 0.0
var ready_icon: Billboard


func _ready() -> void:
	super()
	mesh_node(CabinModels.counter("oven", livery))
	mesh_node(CabinModels.oven(), Vector3(0, 15 * Models.S, 0.05))
	interact_offset = Vector3(0, 0, -0.55)
	slot_pos = Vector3(0, 15 * Models.S + 0.12, -0.05)
	label = "Oven"
	add_icon("meal")
	glow = OmniLight3D.new()
	glow.light_color = Color("ff8a2a")
	glow.omni_range = 1.6
	glow.light_energy = 0.0
	glow.position = Vector3(-0.1, 1.2, -0.45)
	add_child(glow)
	fire_light = OmniLight3D.new()
	fire_light.light_color = Color("ff5a1a")
	fire_light.omni_range = 3.5
	fire_light.light_energy = 0.0
	fire_light.shadow_enabled = true
	fire_light.position = Vector3(0, 1.6, -0.3)
	add_child(fire_light)
	flames = _particles(Color("ffb02e"), Color("ff3a1a"), 0.08, 2.2, 28)
	smoke = _particles(Color(0.25, 0.24, 0.26, 0.9), Color(0.4, 0.4, 0.42, 0.0), 0.12, 1.2, 18)
	smoke.position.y += 0.3
	smoke.lifetime = 2.2
	fire_icon = Billboard.make(Icons.bubble("fire", Color("ffd7c2")))
	fire_icon.modulate.a = 0.0  # shown as a HUD card instead
	fire_icon.position = Vector3(0, 2.1, 0)
	fire_icon.visible = false
	add_child(fire_icon)
	ready_icon = Billboard.make(Icons.bubble("meal", Color("c8ffd0")), 0.03)
	ready_icon.modulate.a = 0.0  # shown as a HUD card instead
	ready_icon.position = Vector3(0, 2.05, 0)
	ready_icon.visible = false
	add_child(ready_icon)


func _particles(c0: Color, c1: Color, size: float, vel: float, amount: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 0.7
	p.emitting = false
	p.direction = Vector3.UP
	p.spread = 25.0
	p.gravity = Vector3(0, 1.0, 0)
	p.initial_velocity_min = vel * 0.5
	p.initial_velocity_max = vel
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.3, 0.05, 0.25)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.material = m
	p.mesh = bm
	var g := Gradient.new()
	g.set_color(0, Color(c0.r * 2.0, c0.g * 2.0, c0.b * 2.0, c0.a))
	g.set_color(1, c1)
	p.color_ramp = g
	p.position = Vector3(0, 1.3, -0.1)
	add_child(p)
	return p


func grab(att) -> bool:
	if on_fire:
		return false
	if att.held and slot_item == null and att.held.kind == "meal" and att.held.state != "burnt":
		place(att.release_item())
		cook = HEAT_TIME if slot_item.state == "hot" else 0.0
		Audio.play("drop", -4.0)
		return true
	if att.held == null and slot_item:
		att.hold_item(take())
		glow.light_energy = 0.0
		show_progress(-1.0)
		return true
	return false


func use(att, dt: float) -> float:
	if not on_fire or att.held == null or att.held.kind != "extinguisher":
		return -1.0
	extinguish += dt
	if Engine.get_process_frames() % 20 == 0:
		Audio.play("extinguisher", -6.0, 0.05, 0.6)
	if extinguish >= 1.2:
		set_fire(false)
		flight.popup(tr("Fire out!"), global_position + Vector3.UP * 1.6, Color("7fd0ff"))
		flight.add_tips(5, global_position + Vector3.UP * 1.8)
		return 1.0
	return extinguish / 1.2


func set_fire(on: bool) -> void:
	on_fire = on
	flames.emitting = on
	smoke.emitting = on
	fire_icon.visible = on
	extinguish = 0.0
	if on:
		Audio.play("fire")
		flight.shake(0.25)
		FX.burst(flight.world, global_position + Vector3.UP * 1.4, "smoke", 14)
		if flight.get("juice"):
			flight.juice.on_fire(global_position)
		flight.popup(tr("FIRE!"), global_position + Vector3.UP * 1.6, Color("ff5a1a"))
	else:
		fire_light.light_energy = 0.0


func _process(dt: float) -> void:
	ready_icon.visible = slot_item != null and slot_item.state == "hot" and not on_fire
	if ready_icon.visible:
		ready_icon.position.y = 2.05 + absf(sin(Time.get_ticks_msec() * 0.006)) * 0.12
	if slot_item == null:
		return
	if on_fire:
		fire_light.light_energy = 2.5 + sin(Time.get_ticks_msec() * 0.03) * 0.8 + randf() * 0.5
		flight.add_anger(dt * 1.6)
		return
	if slot_item.state == "burnt":
		# extinguished: the charred tray just sits there until someone bins it
		glow.light_energy = 0.0
		return
	cook += dt
	glow.light_energy = 0.8 + sin(cook * 8.0) * 0.15
	if cook < HEAT_TIME:
		show_progress(cook / HEAT_TIME, Color("f08a3a"))
	elif slot_item.state == "cold":
		slot_item.set_state("hot")
		Audio.play("oven_ding", -4.0, 0.0)
		show_progress(-1.0)
	elif cook > HEAT_TIME + 2.5:
		# warning flicker before burning
		var f := (cook - HEAT_TIME - 2.5) / (BURN_TIME - HEAT_TIME - 2.5)
		show_progress(f, Color("e8433f"))
		if cook >= BURN_TIME:
			slot_item.set_state("burnt")
			show_progress(-1.0)
			set_fire(true)

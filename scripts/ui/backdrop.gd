class_name Backdrop
extends SubViewportContainer
## Pixel-rendered 3D diorama used behind menus: a slowly orbiting cutaway cabin
## flying above the clouds, with a few idle passengers and attendants.

var viewport: SubViewport
var world: Node3D
var camera: Camera3D
var cabin: Cabin
var orbit := 0.0
var night := false
var focus := Vector3.ZERO
var radius := 15.0
var height := 9.0
var orbit_speed := 0.06
var fake_flight: Node


func _ready() -> void:
	stretch = true
	stretch_shrink = 2
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport = SubViewport.new()
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	add_child(viewport)
	world = Node3D.new()
	viewport.add_child(world)
	var we := WorldEnvironment.new()
	var dummy_lvl := {"night": night}
	we.environment = _env()
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.light_energy = 1.2 if not night else 0.35
	sun.light_color = Color("fff0d6") if not night else Color("7d8fd8")
	sun.rotation_degrees = Vector3(-55, -150, 0)
	world.add_child(sun)
	fake_flight = MenuFlight.new()
	add_child(fake_flight)
	cabin = Cabin.new()
	cabin.flight = fake_flight
	world.add_child(cabin)
	cabin.build(Game.PLANES.a320, night)
	cabin.exterior_ground.visible = false
	cabin.jetbridge.visible = false
	cabin.clouds.visible = true
	cabin.terrain.visible = true
	cabin.door.is_open = false
	focus = cabin.center()
	_populate()
	camera = Camera3D.new()
	camera.fov = 32
	world.add_child(camera)
	var quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2, 2)
	quad.mesh = qm
	var mat := ShaderMaterial.new()
	mat.shader = Flight.outline_shader()
	mat.render_priority = Material.RENDER_PRIORITY_MIN
	quad.material_override = mat
	quad.extra_cull_margin = 16384.0
	camera.add_child(quad)
	quad.position = Vector3(0, 0, -1)


func _env() -> Environment:
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("4c9be8") if not night else Color("0b1030")
	sm.sky_horizon_color = Color("a9d6ff") if not night else Color("27306a")
	sm.ground_horizon_color = sm.sky_horizon_color
	sm.ground_bottom_color = Color("6fb2ec") if not night else Color("070a1c")
	sky.sky_material = sm
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.glow_enabled = true
	e.glow_intensity = 0.7
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	e.ssao_enabled = true
	e.ssao_intensity = 1.5
	e.volumetric_fog_enabled = true
	e.volumetric_fog_density = 0.01
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = Color("a9d6ff") if not night else Color("141a3a")
	e.fog_depth_begin = 40.0
	e.fog_depth_end = 220.0
	e.fog_density = 0.85
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.15
	return e


func _populate() -> void:
	var picks := cabin.seats.duplicate()
	picks.shuffle()
	for s in picks.slice(0, int(picks.size() * 0.6)):
		var p := Passenger.new()
		p.flight = fake_flight
		p.seat = s
		p.row_node = s.row_node
		p.position = s.pos
		world.add_child(p)
		p.state = "seated"
		p.rig.seated = true
		p.collider.disabled = true
		p.rig.rotation.y = PI * 0.5
		if randf() < 0.15:
			p.set_request(["coffee", "water", "meal", "blanket", "call"].pick_random())


func add_attendant(idx: int, pos: Vector3, dev := "") -> Attendant:
	var a := Attendant.new()
	a.flight = fake_flight
	a.index = idx
	a.device = dev
	a.color = Game.PLAYER_COLORS[idx]
	a.position = pos
	world.add_child(a)
	return a


func _process(dt: float) -> void:
	orbit += dt * orbit_speed
	var p := focus + Vector3(sin(orbit) * radius, height, cos(orbit) * radius)
	camera.position = p
	camera.look_at(focus, Vector3.UP)
	cabin.update_clouds(dt, 7.0)


## Minimal stand-in for Flight so actors can live in the menu diorama.
class MenuFlight:
	extends Node
	var turbulence_on := false
	var phase := "menu"

	func meals_available() -> bool: return true
	func ticking() -> bool: return false
	func controls_enabled() -> bool: return false
	func add_anger(_a: float) -> void: pass
	func popup(_t: String, _p: Vector3, _c := Color.WHITE) -> void: pass
	func add_tips(_a: int, _p: Vector3) -> void: pass
	func shake(_a: float) -> void: pass
	func is_wanted(_t: String) -> bool: return false
	func seat_phase() -> bool: return false
	func interactables() -> Array: return []
	func puddle_at(_p: Vector3) -> Node: return null
	func blocker_ahead(_m: Node, _d: Vector3, _x: float) -> Node: return null

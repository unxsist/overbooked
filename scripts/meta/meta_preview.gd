class_name MetaPreview
extends SubViewportContainer
## Live 3D preview for the Crew Locker / Hangar: a crew member (in their cosmetics),
## a trolley or an airliner on a little turntable, pixel-rendered with outlines like
## the game. Drag with the mouse to spin it.

var viewport: SubViewport
var world: Node3D
var camera: Camera3D
var turntable: Node3D
var pedestal: MeshInstance3D
var rig: Rig
var spin_speed := 0.45
var _focus := Vector3(0, 0.8, 0)
var _dist := 4.0
var _elev := 0.32
var _drag := false
var _t := 0.0
var _sway := 0.0
var _yaw0 := 0.0
var bg := Color("1a2140")
var _env: Environment


func _ready() -> void:
	stretch = true
	stretch_shrink = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	viewport = SubViewport.new()
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.own_world_3d = true
	viewport.audio_listener_enable_3d = false
	add_child(viewport)
	world = Node3D.new()
	viewport.add_child(world)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = bg
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("b8c6ff")
	e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	world.add_child(we)
	_env = e
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.25
	sun.light_color = Color("fff0d6")
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-50, -35, 0)
	world.add_child(sun)
	var rim := OmniLight3D.new()
	rim.light_color = Color("7fb0ff")
	rim.light_energy = 1.4
	rim.omni_range = 8.0
	rim.position = Vector3(-1.5, 2.2, 2.2)
	world.add_child(rim)
	turntable = Node3D.new()
	world.add_child(turntable)
	pedestal = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5
	cm.bottom_radius = 0.56
	cm.height = 0.12
	cm.radial_segments = 24
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color("2b3557")
	pm.roughness = 0.6
	cm.material = pm
	pedestal.mesh = cm
	pedestal.position.y = -0.06
	world.add_child(pedestal)
	camera = Camera3D.new()
	camera.fov = 30.0
	camera.environment = _env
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
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(quad)
	quad.position = Vector3(0, 0, -1)
	gui_input.connect(_on_input)


func _clear() -> void:
	rig = null
	for c in turntable.get_children():
		turntable.remove_child(c)
		c.queue_free()


## A crew member of colour `index`, wearing their equipped cosmetics (+ override).
func show_crew(index: int, override := {}) -> void:
	_clear()
	rig = Rig.new()
	turntable.add_child(rig)
	rig.scale = Vector3.ONE * 1.1
	rig.setup(MetaCosmetics.dress(index, MetaCosmetics.base_look(index), override))
	MetaCosmetics.decorate(rig, index, override)
	rig.look_camera = 0.0
	pedestal.visible = true
	(pedestal.mesh.material as StandardMaterial3D).albedo_color = MetaCosmetics.crew_color(index).darkened(0.45)
	_focus = Vector3(0, 0.74, 0)
	_dist = 4.8
	_elev = 0.26
	_yaw0 = 0.0
	_sway = 0.0
	turntable.rotation.y = 0.0
	spin_speed = 0.45


func show_mesh(mesh: Mesh, scale := 1.0, focus_y := 0.5, dist := 3.2) -> void:
	_clear()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.scale = Vector3.ONE * scale
	turntable.add_child(mi)
	var c := mesh.get_aabb().get_center() * scale
	mi.position = Vector3(-c.x, 0, -c.z)
	pedestal.visible = true
	(pedestal.mesh.material as StandardMaterial3D).albedo_color = Color("2b3557")
	_focus = Vector3(0, focus_y, 0)
	_dist = dist
	_elev = 0.38
	spin_speed = 0.4


## An airliner in the given livery (AirportModels.airliner format).
func show_airliner(liv: Dictionary) -> void:
	_clear()
	var mi := MeshInstance3D.new()
	mi.mesh = AirportModels.airliner(liv, false, false)
	turntable.add_child(mi)
	var ab := mi.mesh.get_aabb()
	var k := 3.2 / maxf(0.01, maxf(ab.size.x, ab.size.z))
	mi.scale = Vector3.ONE * k
	var c := ab.get_center() * k
	mi.position = Vector3(-c.x, 0.05, -c.z)
	pedestal.visible = false
	_focus = Vector3(0, ab.size.y * k * 0.45, 0)
	_dist = 6.2
	_elev = 0.42
	spin_speed = 0.3


## Happy hop + cheer (after buying / equipping).
func celebrate() -> void:
	if rig:
		rig.react("happy", 1.3, "cheer", false, 1.2)
	var tw := turntable.create_tween()
	turntable.scale = Vector3.ONE * 1.12
	tw.tween_property(turntable, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_drag = e.pressed
	elif e is InputEventMouseMotion and _drag:
		turntable.rotation.y += e.relative.x * 0.012
		_yaw0 = turntable.rotation.y - sin(_sway * 0.7) * 0.75


func _process(dt: float) -> void:
	_t += dt
	if not _drag:
		if rig:
			_sway += dt
			turntable.rotation.y = lerp_angle(turntable.rotation.y, _yaw0 + sin(_sway * 0.7) * 0.75, minf(1.0, dt * 3.0))
		else:
			turntable.rotation.y += dt * spin_speed
	if rig:
		rig.speed = 0.0
	# keep wide things (airliners) in frame in narrow previews
	var d := _dist
	if not rig and size.y > 0.0:
		d *= 1.4 / clampf(size.x / size.y, 0.6, 1.4)
	camera.position = _focus + Vector3(0, sin(_elev), -cos(_elev)) * d
	camera.look_at(_focus, Vector3.UP)

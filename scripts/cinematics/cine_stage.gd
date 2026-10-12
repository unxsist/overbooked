class_name CineStage
extends SubViewportContainer
## Pixel-rendered 3D stage for the cutscenes (boot intro, campaign ending): a SubViewport
## at half resolution with the game's pixel-outline post-process, a procedural sky, a sun
## and a free camera. Also builds the Overbooked airliner and simple props.

## House livery for the hero plane (red/gold like the A320 in the game).
const LIVERY := {"name": "OVERBOOKED", "top": Color("f4f5f2"), "belly": Color("c9ced6"), "tail": Color("e8433f"),
	"accent": Color("f2c230"), "engine": Color("e8433f"), "logo": "sun"}

var viewport: SubViewport
var world: Node3D
var camera: Camera3D
var sun: DirectionalLight3D
var env: Environment


## sky: {top, horizon, ground, sun_color, sun_energy, sun_rot (Vector3 degrees), fog (Color)}
func setup(sky: Dictionary) -> void:
	stretch = true
	stretch_shrink = clampi(int(Game.settings.get("pixel", 2)), 1, 3)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport = SubViewport.new()
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	add_child(viewport)
	world = Node3D.new()
	viewport.add_child(world)
	env = Environment.new()
	var s := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = sky.get("top", Color("4c9be8"))
	sm.sky_horizon_color = sky.get("horizon", Color("a9d6ff"))
	sm.ground_horizon_color = sky.get("horizon", Color("a9d6ff"))
	sm.ground_bottom_color = sky.get("ground", Color("6fb2ec"))
	sm.sun_angle_max = 40.0
	s.sky_material = sm
	env.sky = s
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = Game.settings.get("bloom", true)
	env.glow_intensity = 0.7
	env.glow_bloom = 0.15
	env.fog_enabled = true
	env.fog_light_color = sky.get("fog", sky.get("horizon", Color("a9d6ff")))
	env.fog_density = 0.004
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = int(Game.settings.get("shadows", 2)) > 0
	sun.light_energy = sky.get("sun_energy", 1.2)
	sun.light_color = sky.get("sun_color", Color("fff0d6"))
	sun.rotation_degrees = sky.get("sun_rot", Vector3(-40, -150, 0))
	sun.directional_shadow_max_distance = 160.0
	world.add_child(sun)
	camera = Camera3D.new()
	camera.fov = 50
	camera.far = 900.0
	world.add_child(camera)
	if Game.settings.get("outline", true):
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


func mesh(m: Mesh, pos: Vector3, rot_y := 0.0, scl := 1.0, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.rotation.y = rot_y
	mi.scale = Vector3.ONE * scl
	(parent if parent else world).add_child(mi)
	return mi


## The hero airliner (nose toward -Z, pivot on the ground under the centre).
func airliner(lit := false) -> Node3D:
	var root := Node3D.new()
	world.add_child(root)
	mesh(AirportModels.airliner(LIVERY, false, lit), Vector3.ZERO, 0.0, 1.0, root)
	return root


func box(size: Vector3, pos: Vector3, col: Color, emit := 0.0, parent: Node3D = null) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	if emit > 0.0:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = emit
	bm.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.position = pos
	(parent if parent else world).add_child(mi)
	return mi


## A free-standing voxel character (crew or passenger) for the cutscenes.
func character(look: Dictionary, pos: Vector3, face_y := 0.0, scl := 1.1) -> Rig:
	var r := Rig.new()
	world.add_child(r)
	r.setup(look)
	r.position = pos
	r.rotation.y = face_y
	r.scale = Vector3.ONE * scl
	return r


static func crew_look(i: int) -> Dictionary:
	var color: Color = Game.PLAYER_COLORS[i % Game.PLAYER_COLORS.size()]
	return {
		"skin": [Models.SKIN[0], Models.SKIN[2], Models.SKIN[3], Models.SKIN[1]][i % 4],
		"hair": [Color("2b1d14"), Color("e8c66a"), Color("1a1a1a"), Color("a33a2a")][i % 4],
		"hair_style": [2, 0, 1, 4][i % 4],
		"shirt": Models.NAVY, "pants": Models.NAVY.darkened(0.25), "shoe": Color("15151a"),
		"body_kind": "crew", "body_extra": color, "accessory": "crew_hat", "acc_color": color, "cuff": color,
	}


static func pilot_look() -> Dictionary:
	return {
		"skin": Models.SKIN[1], "hair": Color("d8d8d8"), "hair_style": 0,
		"shirt": Color("f4f4f0"), "pants": Models.NAVY, "shoe": Color("15151a"),
		"body_kind": "crew", "body_extra": Color("d8b24a"), "accessory": "pilot_hat+moustache",
		"acc_color": Models.NAVY, "cuff": Color("d8b24a"),
	}


static func passenger_look(rng: RandomNumberGenerator) -> Dictionary:
	return {
		"skin": Models.SKIN[rng.randi() % Models.SKIN.size()],
		"hair": Models.HAIR[rng.randi() % Models.HAIR.size()],
		"hair_style": [0, 1, 2, 4, 5, 6, 7, 9, 10, 12][rng.randi() % 10],
		"shirt": Models.SHIRTS[rng.randi() % Models.SHIRTS.size()],
		"pants": Models.PANTS[rng.randi() % Models.PANTS.size()],
		"shoe": [Color("2a2a2a"), Color("f0f0f0"), Color("7a4a2a")][rng.randi() % 3],
		"body_kind": ["plain", "tee", "hawaii", "stripe", "plain"][rng.randi() % 5],
		"body_extra": Models.SHIRTS[rng.randi() % Models.SHIRTS.size()],
		"build": ["", "", "slim", "wide"][rng.randi() % 4],
	}

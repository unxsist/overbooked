class_name Atmosphere
extends Node3D
## Time of day + weather for a flight: environment, sun, sky palette, cloud tint,
## rain/snow outside the cut-away fuselage, and storm lightning.

const PALETTES := {
	"day": {
		"sky_top": Color("4c9be8"), "sky_horizon": Color("a9d6ff"), "ground_bottom": Color("6fb2ec"),
		"sun": Color("ffe2b8"), "sun_energy": 1.35, "sun_rot": Vector3(-52, -140, 0),
		"ambient": 0.55, "exposure": 1.05, "fog": Color("a9d6ff"), "cloud": Color(1, 1, 1),
		"saturation": 1.15,
	},
	"sunset": {
		"sky_top": Color("3d4a96"), "sky_horizon": Color("ff9e6a"), "ground_bottom": Color("8a6aa0"),
		"sun": Color("ffb27a"), "sun_energy": 1.5, "sun_rot": Vector3(-26, -110, 0),
		"ambient": 0.5, "exposure": 1.08, "fog": Color("f2a882"), "cloud": Color(1.0, 0.82, 0.72),
		"saturation": 1.22,
	},
	"night": {
		"sky_top": Color("0b1030"), "sky_horizon": Color("27306a"), "ground_bottom": Color("070a1c"),
		"sun": Color("7d8fd8"), "sun_energy": 0.35, "sun_rot": Vector3(-52, -140, 0),
		"ambient": 0.9, "exposure": 1.2, "fog": Color("141a3a"), "cloud": Color(0.32, 0.36, 0.55),
		"saturation": 1.1,
	},
}

var time := "day"
var weather := "clear"
var pal: Dictionary
var env: Environment
var sun: DirectionalLight3D
var flash_light: OmniLight3D
var precip: Array = []          # CPUParticles3D outside the fuselage
var _lightning_t := 6.0
var _flash := 0.0
var _hw := 2.0
var _len := 15.0
var outside := true             # weather only while on the ground / low


func setup(t: String, w: String, cabin: Cabin) -> void:
	time = t
	weather = w
	pal = PALETTES.get(t, PALETTES.day)
	_hw = cabin.hw
	_len = cabin.xb
	var we := WorldEnvironment.new()
	env = _make_env()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 45.0
	sun.shadow_blur = 0.6
	sun.light_angular_distance = 0.5
	sun.light_color = pal.sun
	sun.light_energy = pal.sun_energy * (0.6 if weather in ["rain", "storm", "snow"] else 1.0)
	sun.rotation_degrees = pal.sun_rot
	add_child(sun)
	flash_light = OmniLight3D.new()
	flash_light.light_color = Color("dfe8ff")
	flash_light.omni_range = 40.0
	flash_light.light_energy = 0.0
	flash_light.position = Vector3(_len * 0.5, 14, -6)
	add_child(flash_light)
	if weather in ["rain", "storm"]:
		_make_precip(false)
	elif weather == "snow":
		_make_precip(true)


func _make_env() -> Environment:
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	var gloomy := weather in ["rain", "storm", "snow"]
	sm.sky_top_color = pal.sky_top.lerp(Color("5a6270"), 0.45 if gloomy and time != "night" else 0.0)
	sm.sky_horizon_color = pal.sky_horizon.lerp(Color("8a929c"), 0.45 if gloomy and time != "night" else 0.0)
	sm.ground_horizon_color = sm.sky_horizon_color
	sm.ground_bottom_color = pal.ground_bottom
	sm.sun_angle_max = 8.0
	sky.sky_material = sm
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_sky_contribution = 1.0
	e.ambient_light_energy = pal.ambient
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = pal.exposure
	e.glow_enabled = true
	e.glow_intensity = 0.75
	e.glow_strength = 1.0
	e.glow_bloom = 0.06
	e.glow_hdr_threshold = 1.0
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	e.set_glow_level(0, 1.0)
	e.set_glow_level(1, 1.0)
	e.set_glow_level(2, 0.6)
	e.set_glow_level(3, 0.3)
	e.ssao_enabled = true
	e.ssao_radius = 0.5
	e.ssao_intensity = 1.6
	e.ssao_power = 1.4
	e.volumetric_fog_enabled = true
	e.volumetric_fog_density = 0.012 if time == "day" else 0.02
	e.volumetric_fog_albedo = Color(1, 1, 1) if time != "night" else Color("8a7cff")
	if time == "sunset":
		e.volumetric_fog_albedo = Color("ffc49a")
	e.volumetric_fog_length = 40.0
	e.volumetric_fog_sky_affect = 0.0
	e.volumetric_fog_ambient_inject = 0.0
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = pal.fog.lerp(Color("8a929c"), 0.4 if gloomy and time != "night" else 0.0)
	e.fog_depth_begin = 40.0 if not gloomy else 28.0
	e.fog_depth_end = 220.0 if not gloomy else 120.0
	e.fog_depth_curve = 1.2
	e.fog_density = 0.85
	e.adjustment_enabled = true
	e.adjustment_saturation = pal.saturation * (0.85 if gloomy else 1.0)
	e.adjustment_contrast = 1.06
	return e


func _make_precip(snow: bool) -> void:
	# two big volumes beside the fuselage plus one ahead and behind; never inside the cabin
	var boxes := [
		[Vector3(_len * 0.5, 7, _hw + 7.0), Vector3(_len * 0.5 + 10, 0.5, 6.2)],
		[Vector3(_len * 0.5, 7, -_hw - 7.0), Vector3(_len * 0.5 + 10, 0.5, 6.2)],
		[Vector3(-7.0, 7, 0), Vector3(4.0, 0.5, _hw + 1.0)],
		[Vector3(_len + 5.0, 7, 0), Vector3(4.0, 0.5, _hw + 1.0)],
	]
	for b in boxes:
		var p := CPUParticles3D.new()
		p.amount = 260 if not snow else 200
		p.lifetime = 1.4 if not snow else 4.5
		p.preprocess = 3.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = b[1]
		p.position = b[0]
		p.direction = Vector3(0.15, -1, 0) if not snow else Vector3(0.3, -1, 0.1)
		p.spread = 4.0 if not snow else 25.0
		p.gravity = Vector3(0, -9.0, 0) if not snow else Vector3(0.3, -0.6, 0)
		p.initial_velocity_min = 9.0 if not snow else 0.6
		p.initial_velocity_max = 12.0 if not snow else 1.4
		var bm := BoxMesh.new()
		bm.size = Vector3(0.025, 0.55, 0.025) if not snow else Vector3(0.07, 0.07, 0.07)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.75, 0.85, 1.0, 0.45) if not snow else Color(1, 1, 1, 0.9)
		bm.material = m
		p.mesh = bm
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		precip.append(p)
	Audio.loop("weather", "rain_loop" if not snow else "wind_loop", true, -16.0)


## Weather only shows near the ground (boarding/taxi/landing), and storms at altitude.
func set_outside(on: bool) -> void:
	outside = on
	for p in precip:
		p.emitting = on
		p.visible = on
	if weather != "clear":
		Audio.loop("weather", "rain_loop" if weather != "snow" else "wind_loop", on, -16.0)


var _aurora: Array = []
var _aurora_target := 0.0
var _aurora_level := 0.0


func show_aurora(on: bool) -> void:
	if _aurora.is_empty():
		var sh: Shader = load("res://shaders/aurora.gdshader")
		for i in 3:
			var mi := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(70, 22)
			mi.mesh = q
			var m := ShaderMaterial.new()
			m.shader = sh
			m.set_shader_parameter("seed", i * 2.3)
			mi.material_override = m
			mi.position = Vector3(_len * 0.5 + (i - 1) * 16.0, -7.0 + i * 1.5, -11.0 - i * 4.0)
			mi.rotation.y = (i - 1) * 0.25
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_aurora.append(mi)
	_aurora_target = 0.55 if on else 0.0


func cloud_tint() -> Color:
	return pal.cloud


func _process(dt: float) -> void:
	if weather == "storm":
		_lightning_t -= dt
		if _lightning_t <= 0.0:
			_lightning_t = randf_range(5.0, 11.0)
			_flash = 1.0
			flash_light.position = Vector3(randf_range(-5, _len + 5), 14, randf_range(-14, -4))
			get_tree().create_timer(randf_range(0.4, 1.2)).timeout.connect(func(): Audio.play("thunder", -4.0, 0.15))
	if not _aurora.is_empty():
		_aurora_level = move_toward(_aurora_level, _aurora_target, dt * 0.4)
		for mi in _aurora:
			mi.material_override.set_shader_parameter("intensity", _aurora_level)
		flash_light.light_color = Color("7dffb0")
		if _flash <= 0.0:
			flash_light.light_energy = _aurora_level * 0.6
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - dt * 3.0)
		var f := _flash * (0.6 + 0.4 * sin(_flash * 40.0))
		flash_light.light_energy = f * 6.0
		env.background_energy_multiplier = 1.0 + f * 3.0

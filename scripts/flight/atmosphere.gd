class_name Atmosphere
extends Node3D
## Time of day + weather for a flight: environment, sun, sky palette, cloud tint,
## rain/snow outside the cut-away fuselage, and storm lightning.

## A lightning strike lights up the sky (strength ~0.5 far, 1.0 close).
signal lightning(pos: Vector3, strength: float)
## ...and its thunder arrives a moment later (sooner and louder when close).
signal thunder(pos: Vector3, strength: float)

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
var streaks: Array = []         # rain/snow rushing past the fuselage at altitude
var _lightning_t := 6.0
var _flash := 0.0
var _flash_age := 9.0
var _flash_str := 0.0
var rough := false              # turbulence: livelier storm (set by the flight's Juice)
var bolt_light: DirectionalLight3D  # lightning wash over the whole cabin (no per-mesh light limits)
var _bolt: MeshInstance3D           # visible jagged bolt in the sky
var _bolt_mat: StandardMaterial3D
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
	if weather == "storm":
		bolt_light = DirectionalLight3D.new()
		bolt_light.light_color = Color("aac0ff")
		bolt_light.light_energy = 0.0
		bolt_light.shadow_enabled = false
		bolt_light.rotation_degrees = Vector3(-62, 20, 0)
		bolt_light.visible = false
		add_child(bolt_light)
		_bolt = MeshInstance3D.new()
		_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bolt_mat = StandardMaterial3D.new()
		_bolt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_bolt_mat.albedo_color = Color(2.4, 2.6, 3.2)
		_bolt_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_bolt_mat.disable_fog = true
		_bolt_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_bolt.visible = false
		add_child(_bolt)
	if weather in ["rain", "storm"]:
		_make_precip(false)
	elif weather == "snow":
		_make_precip(true)
	if weather != "clear":
		_make_streaks(weather == "snow")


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
		p.amount = int((260 if not snow else 200) * Game.fx_mult())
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


## At cruise the weather streaks past the plane horizontally (the nose points to -x):
## a band beyond the far wall and one below the near side, never over the cabin.
func _make_streaks(snow: bool) -> void:
	var boxes := [
		[Vector3(_len * 0.5, -2.5, -_hw - 6.0), Vector3(_len * 0.5 + 12, 3.5, 4.5)],
		[Vector3(_len * 0.5, -5.0, _hw + 4.0), Vector3(_len * 0.5 + 12, 2.0, 2.5)],
	]
	for b in boxes:
		var p := CPUParticles3D.new()
		p.amount = int((90 if not snow else 70) * Game.fx_mult())
		p.lifetime = 0.7 if not snow else 1.4
		p.preprocess = 1.0
		p.emitting = false
		p.visible = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = b[1]
		p.position = b[0]
		p.direction = Vector3(1, -0.12, 0) if not snow else Vector3(1, -0.2, 0.05)
		p.spread = 2.0 if not snow else 10.0
		p.gravity = Vector3.ZERO
		p.initial_velocity_min = 26.0 if not snow else 12.0
		p.initial_velocity_max = 34.0 if not snow else 18.0
		p.particle_flag_align_y = true
		var bm := BoxMesh.new()
		bm.size = Vector3(0.03, 1.1, 0.03) if not snow else Vector3(0.06, 0.22, 0.06)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.75, 0.85, 1.0, 0.35) if not snow else Color(1, 1, 1, 0.75)
		bm.material = m
		p.mesh = bm
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		streaks.append(p)


## Graphics settings: ambient occlusion, bloom, volumetric light, shadows, weather particles.
func apply_quality() -> void:
	var st: Dictionary = Game.settings
	if env:
		env.ssao_enabled = st.get("ssao", true)
		env.glow_enabled = st.get("bloom", true)
		env.volumetric_fog_enabled = st.get("fog", true)
	if sun:
		var sh := int(st.get("shadows", 2))
		sun.shadow_enabled = sh > 0
		sun.shadow_blur = [0.0, 1.0, 0.6, 0.4][clampi(sh, 0, 3)]
		sun.directional_shadow_max_distance = 30.0 if sh == 1 else 45.0
	set_outside(outside, false)


## Weather only shows near the ground (boarding/taxi/landing), and storms at altitude.
func set_outside(on: bool, sound := true) -> void:
	outside = on
	var fx: bool = Game.settings.get("weather_fx", true)
	for p in streaks:
		p.emitting = not on and fx
		p.visible = not on and fx
	for p in precip:
		p.emitting = on and fx
		p.visible = on and fx
	if not sound:
		return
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


## Current lightning brightness 0..1 (double flicker, then a soft fade; never a strobe).
func flash_level() -> float:
	var t := _flash_age
	var e := 0.0
	if t < 0.06:
		e = 1.0
	elif t < 0.12:
		e = 0.2
	elif t < 0.2:
		e = 0.75
	else:
		e = 0.75 * exp(-(t - 0.2) * 6.0)
	return e * _flash_str * float(Game.settings.get("flash", 1.0))


func strike(close: bool) -> void:
	_flash_age = 0.0
	_flash_str = 1.0 if close else randf_range(0.45, 0.6)
	_flash = 1.0
	var pos := Vector3(randf_range(-2, _len + 2), 14, randf_range(-14, -4))
	flash_light.position = pos
	# place the bolt so it streaks down the strip of sky visible behind the fuselage
	var bz := randf_range(-16.0, -12.0) if close else randf_range(-30.0, -22.0)
	_make_bolt(Vector3(randf_range(-4.0, _len + 4.0), (8.5 - 0.766 * absf(bz)) / 0.643, bz))
	lightning.emit(pos, _flash_str)
	var delay := randf_range(0.15, 0.35) if close else randf_range(0.8, 1.6)
	var s := _flash_str
	get_tree().create_timer(delay).timeout.connect(func():
		if not is_instance_valid(self):
			return
		if close and Audio.has("thunder_close"):
			Audio.play("thunder_close", -2.0, 0.1)
		else:
			Audio.play("thunder", -4.0 - (1.0 - s) * 4.0, 0.15)
		thunder.emit(pos, s))


func _process(dt: float) -> void:
	if weather == "storm":
		_lightning_t -= dt
		if _lightning_t <= 0.0:
			# storms get livelier while the plane is being thrown around
			_lightning_t = randf_range(3.5, 6.5) if rough else randf_range(6.0, 11.0)
			strike(randf() < (0.5 if rough else 0.3))
	if not _aurora.is_empty():
		_aurora_level = move_toward(_aurora_level, _aurora_target, dt * 0.4)
		for mi in _aurora:
			mi.material_override.set_shader_parameter("intensity", _aurora_level)
		flash_light.light_color = Color("7dffb0")
		if _flash <= 0.0:
			flash_light.light_energy = _aurora_level * 0.6
	if _flash > 0.0:
		_flash_age += dt
		var f := flash_level()
		if _flash_age > 1.2:
			_flash = 0.0
			f = 0.0
		flash_light.light_energy = f * 6.0
		env.background_energy_multiplier = 1.0 + f * 2.0
		env.ambient_light_energy = pal.ambient * (1.0 + f * 0.35)
		if bolt_light:
			bolt_light.visible = f > 0.01
			bolt_light.light_energy = f * 0.6
		if _bolt:
			_bolt.visible = _flash_age < 0.3 and f > 0.15
			_bolt_mat.albedo_color.a = clampf(f * 1.5, 0.0, 1.0)



## A jagged pixel lightning bolt (with a side fork) from the clouds downwards.
func _make_bolt(top: Vector3) -> void:
	if _bolt == null:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p := top
	var fork_at := randi_range(3, 7)
	var zig := 1.0 if randf() < 0.5 else -1.0
	for i in 16:
		zig = -zig if randf() < 0.75 else zig
		var q := p + Vector3(zig * randf_range(0.35, 1.0), -randf_range(0.8, 1.5), randf_range(-0.2, 0.2))
		_segment(st, p, q, 0.2 - i * 0.008)
		if i == fork_at:
			var f := p
			for j in 3:
				var g := f + Vector3(randf_range(1.0, 2.2) * (1.0 if randf() < 0.5 else -1.0), -randf_range(1.2, 2.0), 0)
				_segment(st, f, g, 0.1)
				f = g
		p = q
	_bolt.mesh = st.commit()
	_bolt.material_override = _bolt_mat


func _segment(st: SurfaceTool, a: Vector3, b: Vector3, w: float) -> void:
	# camera-facing-ish flat ribbon (the camera looks down the +z axis from above)
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3(0, 0.6, 0.8)).normalized() * w
	var v := [a - side, a + side, b + side, b - side]
	for idx in [0, 1, 2, 0, 2, 3]:
		st.add_vertex(v[idx])

class_name Flight
extends Node
## One flight (level): builds the pixel-rendered 3D world, runs the phases and scoring:
## boarding -> prep -> taxi -> crew_seats -> takeoff -> cruise (acts + events) -> descent
## -> landing_seats -> landing -> taxi_in -> deplane -> done

signal finished(result: Dictionary)
## Gameplay event bus: meta systems (challenges, achievements, adaptive music,
## announcements) listen to these instead of patching the flight.
signal phase_changed(phase: String)
signal request_served(passenger: Node, type: String, frac: float, amount: int)
signal request_missed(passenger: Node, type: String)
signal event_started(kind: String)
signal tips_added(amount: int, category: String)
signal mood_changed(anger: float)

const PIXEL_SCALE := 2


static func outline_shader() -> Shader:
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		return load("res://shaders/pixel_outline.gdshader")
	return load("res://shaders/pixel_outline_compat.gdshader")


var lvl: Dictionary
var plane: Dictionary
var night := false

var container: SubViewportContainer
var viewport: SubViewport
var world: Node3D
var cabin: Cabin
var camera: Camera3D
var env: Environment
var sun: DirectionalLight3D
var hud: Hud

var attendants: Array = []
var passengers: Array = []
var trolleys: Array = []
var puddles: Array = []
var toilet_queue: Array = []
var _interactables: Array = []
var _inter_frame := -1

var phase := "intro"
var phase_time := 0.0
var flight_time := 0.0
var tips := 0
var anger := 0.0
var combo := 0
var _last_serve := -10.0
var served_count := 0
var failed_count := 0
var turbulence_on := false
var _turb_left := 0.0
var _turb_index := 0
var _spawn_queue: Array = []
var _spawn_t := 0.0
var _req_t := 3.0
var _toilet_t := 8.0
var _baby_t := {}
var departure_slot := 0.0
var _delay_t := 0.0
var trauma := 0.0
var _cam_base := Transform3D()
var _cloud_speed := 0.0
var paused := false
var player_mult := 1.0
var result := {}
var checklist := []
var _wanted := {}
var _wanted_frame := -1
var airport: Airport
var atmo: Atmosphere
var tutorial: Tutorial
var outline_quad: MeshInstance3D
var coach: Coach
var events: FlightEvents
## Season-2 mechanics director (duty-free, passports, unruly, celebrity, boss flights...).
var mech: MechDirector
var floor_bags: Array = []
var _ouch := {}
var _seat_window := 0.0
var _zoom := 0.0
var tilt := 0.0
var _holding := false
var _hold_t := 0.0
var _gust := 0.0
var _gust_t := 6.0
var juice: Juice
var cam_kick := Vector3.ZERO    # camera punch (touchdown, jolts), decays quickly


func _ready() -> void:
	lvl = Game.level().duplicate()
	if OS.get_cmdline_user_args().has("--video"):
		# a tighter flight for the gameplay video
		lvl.cruise_time = 85.0
		lvl.turbulence = [48.0]
		lvl.boarding_interval = 1.15
	if OS.get_cmdline_user_args().has("--short"):
		lvl.cruise_time = 20.0
		lvl.load = 0.3
	plane = MetaCosmetics.plane_for(lvl.plane)  # Game.plane() + the Crew Locker livery
	night = lvl.get("time", "day") == "night"
	player_mult = 1.0 + 0.3 * (maxi(1, Game.players.size()) - 1)
	_build_view()
	_build_world()
	_spawn_attendants()
	_prepare_manifest()
	hud = Hud.new()
	hud.flight = self
	add_child(hud)
	if lvl.get("tutorial", false) and not OS.get_cmdline_user_args().has("--bot"):
		tutorial = Tutorial.new()
		add_child(tutorial)
		tutorial.setup(self)
	coach = Coach.new()
	add_child(coach)
	coach.setup(self)
	apply_graphics()
	Game.settings_changed.connect(apply_graphics)
	if _speed_setting_applies():
		Engine.time_scale = clampf(float(Game.settings.get("game_speed", 1.0)), 0.5, 1.0)
	Game.flight_started.emit(self)
	Audio.music("tutorial" if lvl.get("tutorial", false) else lvl.get("music", "flight"))
	if plane.get("id", "") == "prop":
		Audio.loop("prop", "prop_loop", true, -18.0)
	Audio.ambience(true)
	_set_phase("intro")


## Follow the graphics settings (also live, when changed from the pause menu).
func apply_graphics() -> void:
	var px := clampi(int(Game.settings.get("pixel", PIXEL_SCALE)), 1, 3)
	if container.stretch_shrink != px:
		container.stretch_shrink = px
		_fit_camera()
	outline_quad.visible = Game.settings.get("outline", true)
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if int(Game.settings.get("aa", 0)) > 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.positional_shadow_atlas_size = 0 if int(Game.settings.get("shadows", 2)) == 0 else 2048
	atmo.apply_quality()
	if hud:
		hud.apply_scale()


## Accessibility "game speed" (dev/test runs control the time scale themselves).
func _speed_setting_applies() -> bool:
	var args := OS.get_cmdline_user_args()
	for a in ["--speed", "--bot", "--ai-flight", "--scene-shot", "--showcase", "--video"]:
		for x in args:
			if x.begins_with(a):
				return false
	return true


func _exit_tree() -> void:
	Audio.stop_loops()
	Audio.ambience(false)
	if _speed_setting_applies():
		Engine.time_scale = 1.0


# ------------------------------------------------------------------ setup

func _build_view() -> void:
	container = SubViewportContainer.new()
	container.stretch = true
	container.stretch_shrink = clampi(int(Game.settings.get("pixel", PIXEL_SCALE)), 1, 3)
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(container)
	viewport = SubViewport.new()
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.positional_shadow_atlas_size = 2048
	viewport.audio_listener_enable_3d = false
	container.add_child(viewport)
	world = Node3D.new()
	viewport.add_child(world)


func _build_world() -> void:
	atmo = Atmosphere.new()
	world.add_child(atmo)

	cabin = Cabin.new()
	cabin.flight = self
	world.add_child(cabin)
	cabin.build(plane, night)
	atmo.setup(lvl.get("time", "day"), lvl.get("weather", "clear"), cabin)
	env = atmo.env
	sun = atmo.sun
	cabin.tint_clouds(atmo.cloud_tint())
	cabin.set_seatbelt(false)
	cabin.exterior_ground.visible = false
	cabin.jetbridge.visible = false
	airport = Airport.new()
	world.add_child(airport)
	if airport.get_method_argument_count("build") >= 5:
		airport.call("build", cabin, night, lvl.get("theme", "city"), lvl.get("time", "day"), lvl.get("weather", "clear"))
	else:
		airport.build(cabin, night)
	airport.segment_done.connect(_on_segment_done)
	events = FlightEvents.new()
	add_child(events)
	events.setup(self)
	mech = MechDirector.new()
	add_child(mech)
	mech.setup(self)
	juice = Juice.new()
	add_child(juice)
	juice.setup(self)

	var t := Trolley.new()
	t.flight = self
	t.livery = plane.livery
	t.meals_enabled = meals_available()
	t.dock_pos = cabin.dock_pos
	t.position = cabin.dock_pos
	world.add_child(t)
	trolleys.append(t)

	camera = Camera3D.new()
	camera.fov = 30.0
	camera.near = 0.5
	camera.far = 120.0
	world.add_child(camera)
	_fit_camera()
	viewport.size_changed.connect(_fit_camera)
	var quad := MeshInstance3D.new()
	outline_quad = quad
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


## Fixed camera that frames the whole cabin for the current aspect ratio.
func _fit_camera() -> void:
	var vs := Vector2(viewport.size)
	var aspect := vs.x / maxf(1.0, vs.y)
	var elev := deg_to_rad(50.0)
	var half_v := deg_to_rad(camera.fov * 0.5)
	# frame the cabin tightly: the cockpit is only half in shot so the cabin fills the screen
	var x0 := -1.7
	var x1 := cabin.length() + 0.15
	var want_w := x1 - x0 + 0.5
	var want_h := (cabin.hw * 2.0 + 2.2) * sin(elev) + 1.6 * cos(elev)
	var dist := maxf(want_w / (2.0 * tan(half_v) * aspect), want_h / (2.0 * tan(half_v)))
	var c := Vector3((x0 + x1) * 0.5, 0.3, -0.15)
	camera.position = c + Vector3(0, sin(elev) * dist, cos(elev) * dist)
	camera.look_at(c, Vector3.UP)
	_cam_base = camera.transform


func _make_env() -> Environment:
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	if night:
		sm.sky_top_color = Color("0b1030")
		sm.sky_horizon_color = Color("27306a")
		sm.ground_horizon_color = Color("1a1f45")
		sm.ground_bottom_color = Color("070a1c")
		sm.sun_angle_max = 1.0
	else:
		sm.sky_top_color = Color("4c9be8")
		sm.sky_horizon_color = Color("a9d6ff")
		sm.ground_horizon_color = Color("a9d6ff")
		sm.ground_bottom_color = Color("6fb2ec")
	sky.sky_material = sm
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_sky_contribution = 1.0
	e.ambient_light_energy = 0.55 if not night else 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.05 if not night else 1.2
	e.glow_enabled = true
	e.glow_intensity = 0.7
	e.glow_strength = 1.0
	e.glow_bloom = 0.05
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
	e.volumetric_fog_density = 0.012 if not night else 0.02
	e.volumetric_fog_albedo = Color(1, 1, 1) if not night else Color("8a7cff")
	e.volumetric_fog_length = 40.0
	e.volumetric_fog_sky_affect = 0.0
	e.volumetric_fog_ambient_inject = 0.0
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = Color("a9d6ff") if not night else Color("141a3a")
	e.fog_depth_begin = 40.0
	e.fog_depth_end = 220.0
	e.fog_depth_curve = 1.2
	e.fog_density = 0.85
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.15
	e.adjustment_contrast = 1.06
	return e


func _spawn_attendants() -> void:
	var ps := Game.players
	if ps.is_empty():
		ps = [{"device": "kb0", "color": 0}]
		Game.players = ps.duplicate()
	var spots := [Vector3(1.3, 0, -0.55), Vector3(2.7, 0, 0.55), Vector3(2.7, 0, -0.55), Vector3(1.3, 0, 0.55)]
	for i in ps.size():
		var a := Attendant.new()
		a.flight = self
		a.device = ps[i].device
		a.index = ps[i].color
		a.color = Game.PLAYER_COLORS[ps[i].color]
		a.position = spots[i % 4]
		world.add_child(a)
		attendants.append(a)


func _prepare_manifest() -> void:
	var seat_list := cabin.seats.duplicate()
	seat_list.shuffle()
	var count := int(round(seat_list.size() * lvl.load))
	seat_list = seat_list.slice(0, count)
	# board roughly back-to-front, with some chaos
	var keys := {}
	for s in seat_list:
		keys[s] = s.row + randf_range(-2.5, 2.5)
	seat_list.sort_custom(func(a, b): return keys[a] > keys[b])
	var babies: int = lvl.babies
	for s in seat_list:
		var info := {"seat": s, "bag": randf() < lvl.bag_chance, "baby": false, "kid": s.idx > 0 and randf() < float(lvl.get("kid_ratio", 0.1))}
		if info.kid:
			info.bag = false
		if babies > 0 and s.idx > 0 and randf() < 0.2:
			info.baby = true
			info.bag = false
			babies -= 1
		_spawn_queue.append(info)
	# never board more luggage than the bins + crew closet can hold (leave a little slack)
	var cap := 0
	for b in cabin.bins:
		cap += b.capacity
	for st in cabin.stations:
		if st is Dispenser and st.kind == "closet":
			cap += st.capacity
	var budget := cap - 3
	var ski: bool = lvl.get("mods", []).has("ski_bags") or lvl.get("mods", []).has("kit_bags")
	for info in _spawn_queue:
		if info.bag:
			budget -= 2 if ski else 1
			if budget < 0:
				info.bag = false
	departure_slot = 25.0 + count * lvl.boarding_interval * 1.1


## Dev/showcase helper: seat everyone instantly and jump straight to the in-flight service.
func debug_skip_to_cruise() -> void:
	while not _spawn_queue.is_empty():
		var info: Dictionary = _spawn_queue.pop_front()
		info.bag = false
		_spawn_passenger(info)
		var p: Passenger = passengers.back()
		p.global_position = info.seat.pos
		p.path = []
		p.state = "seated"
		p.rig.seated = true
		p.collider.disabled = true
	cabin.door.is_open = false
	cabin.door._place_panel()
	airport.visible = false
	airport.bridge_visible(true, false)
	cabin.clouds.visible = true
	cabin.terrain.visible = true
	_cloud_speed = 9.0
	atmo.set_outside(false)
	_set_phase("cruise")


## True when some attendant is holding an item that satisfies this request type.
func is_wanted(type: String) -> bool:
	var f := Engine.get_physics_frames()
	if f != _wanted_frame:
		_wanted_frame = f
		_wanted = {}
		for a in attendants:
			if a.held:
				_wanted[a.held.serves()] = true
	return _wanted.has(type)


func meals_available() -> bool:
	return lvl.meals


# ------------------------------------------------------------------ phases

func _set_phase(p: String) -> void:
	phase = p
	phase_changed.emit.call_deferred(p)
	phase_time = 0.0
	if hud:
		hud._tip_t = 0.0
	match p:
		"intro":
			hud.banner("%s  >  %s" % [lvl.from, lvl.to], tr(lvl.title))
			Audio.play("door", -6.0)
		"boarding":
			Audio.voice("pa_welcome")
			var intro: String = {"ams_lhr": "pa_tutorial", "lhr_nce": "pa_vip", "bcn_jfk": "pa_storm", "jfk_mia": "pa_party",
				"mia_sxm": "pa_tilt", "mia_las": "pa_vip", "ams_nrt": "pa_longhaul"}.get(lvl.id, "")
			if intro != "":
				get_tree().create_timer(6.5).timeout.connect(func(): if is_instance_valid(self): Audio.voice(intro))
			hud.banner(tr("BOARDING"), tr("Seat passengers & stow bags!"))
		"prep":
			Audio.voice("pa_takeoff")
			Audio.play("seatbelt_chime")
			cabin.set_seatbelt(true)
			hud.banner(tr("PREPARE FOR PUSHBACK"), tr("Close the door & bins, dock the trolley"))
			cabin.door.need_close(true)
		"taxi":
			airport.bridge_visible(true, false)
			airport.play_departure()
			Audio.play("tug")
			Audio.voice("pa_pushback")
			hud.banner(tr("PUSHBACK"), tr("Safety demo + check seatbelts, trays & phones"))
			events.start_taxi()
			get_tree().create_timer(4.0).timeout.connect(func(): if phase == "taxi": Audio.voice("pa_safety"))
		"crew_seats":
			Audio.voice("pa_crew_seats")
			Audio.play("seatbelt_chime")
			hud.banner(tr("CREW, TAKE YOUR SEATS!"), tr("Stand on a jump seat before the takeoff roll"))
			_release_trolleys()
			_ouch.clear()
		"takeoff":
			events.end_taxi()
			airport.release_hold()
			Audio.play("takeoff")
			Audio.loop("taxi", "taxi_loop", false)
			hud.banner(tr("TAKEOFF!"), "")
		"cruise":
			atmo.set_outside(false)
			_unstrap_all()
			airport.visible = false
			cabin.terrain.visible = true
			Audio.voice("pa_service")
			Audio.play("seatbelt_chime", -4.0)
			cabin.set_seatbelt(false)
			_req_t = 2.0
			_toilet_t = randf_range(lvl.toilet_interval[0], lvl.toilet_interval[1]) * 0.5
			for p2 in passengers:
				if p2.has_baby:
					_baby_t[p2] = randf_range(10.0, 30.0)
		"descent":
			cabin.set_cabin_dim(1.0)
			Audio.voice("pa_descent")
			Audio.play("seatbelt_chime")
			cabin.set_seatbelt(true)
			hud.banner(tr("DESCENT"), tr("Collect trash, dock the trolley, everyone seated"))
			for p3 in passengers:
				if p3.state in ["to_toilet", "queue"]:
					p3.cancel_toilet()
				if p3.state == "seated" and p3.request.is_empty() and on_menu("trash") and randf() < 0.18:
					p3.set_request("trash")
		"landing_seats":
			# everyone settles for landing: open requests are dropped (the descent
			# checklist already penalised anything left undone)
			for p4 in passengers:
				if not p4.request.is_empty() and p4.request.type != "doctor":
					p4.clear_request()
			Audio.voice("pa_landing_seats")
			hud.banner(tr("SEATS FOR LANDING!"), tr("Get to a jump seat"))
			_release_trolleys()
			_ouch.clear()
		"landing":
			atmo.set_outside(true)
			airport.visible = true
			cabin.terrain.visible = false
			airport.play_arrival()
			Audio.play("gear", -4.0)
			hud.banner(tr("FINAL APPROACH"), "")
		"taxi_in":
			_unstrap_all()
			if _landing_clean:
				# the classic holiday-flight landing applause
				Audio.play("applause", -2.0)
				for p5 in passengers:
					if p5.state == "seated" and randf() < 0.7:
						p5._emote("heart", 2.0)
						p5.rig.poke(0.8)
				popup(tr("Smooth landing!"), cabin.center() + Vector3(0, 2.6, 0), Color("7fe08a"))
			Audio.loop("taxi", "taxi_loop", true, -12.0)
			hud.banner(tr("TAXI TO THE GATE"), tr("Keep everyone seated!"))
			events.start_taxi_in()
		"deplane":
			Audio.loop("taxi", "taxi_loop", false)
			Audio.voice("pa_vegas" if lvl.id == "mia_las" else ("pa_good_landing" if _landing_clean else "pa_arrival"))
			if lvl.id == "mia_las":
				Audio.play("slot")
			hud.banner(tr("WELCOME TO %s!") % lvl.to, tr("Open the door, then wave everyone goodbye"))
			events.start_deplane()
			cabin.door.need_close(false)
		"done":
			_finish(false)
		"failed":
			if OS.get_cmdline_user_args().has("--trace"):
				print("[trace] anger sources: ", anger_sources)
			Audio.voice("pa_fail")
			_finish(true)


func _release_trolleys() -> void:
	for a in attendants:
		if a.pushing:
			a.pushing.release(a)


func controls_enabled() -> bool:
	return phase not in ["done", "failed"]


func ticking() -> bool:
	return phase not in ["intro", "done", "failed"]


## Crew must be strapped into jump seats during these phases.
func seat_phase() -> bool:
	return phase in ["crew_seats", "takeoff", "landing_seats", "landing"]


func _on_segment_done(name: String) -> void:
	match name:
		"pushback":
			airport.detach_tug()
			Audio.loop("taxi", "taxi_loop", true, -12.0)
		"lineup":
			if phase == "taxi":
				if events.taxi_checklist().all(func(c): return c[1]):
					_set_phase("crew_seats")
				else:
					_holding = true
					_hold_t = 0.0
					hud.banner(tr("HOLDING SHORT"), tr("The captain won't go until the cabin is ready!"))
		"roll":
			Audio.play("gear", -4.0)
		"climb":
			if phase == "takeoff":
				_set_phase("cruise")
		"approach":
			_landing_clean = attendants.all(func(a): return a.strapped)
			trauma = 0.7
			Audio.play("landing")
			Audio.play("reverse_thrust", -2.0)
			_flung("Touchdown!")
		"rollout":
			if phase == "landing":
				_set_phase("taxi_in")


## Island-hopper prop plane: the cabin rocks and gusts bank it hard.
func _update_tilt(dt: float) -> void:
	if not lvl.get("mods", []).has("tilt") or not phase in ["taxi", "cruise", "descent", "landing", "taxi_in"]:
		tilt = move_toward(tilt, 0.0, dt * 0.2)
		return
	_gust_t -= dt
	if _gust_t <= 0.0 and phase == "cruise":
		_gust_t = randf_range(8.0, 15.0)
		_gust = (1.0 if randf() < 0.5 else -1.0) * randf_range(0.14, 0.2)
		Audio.play("tilt_creak", -2.0, 0.15)
		popup(tr("Gust!"), cabin.center() + Vector3(0, 2.6, 0), Color("ffd76a"))
		juice.on_gust(signf(_gust))
		for p in passengers:
			if p.state == "seated" and randf() < 0.3:
				p.rig.wobble = 1.0
	_gust = move_toward(_gust, 0.0, dt * 0.08)
	var want := sin(phase_time * 0.45) * 0.05 + _gust
	tilt = lerpf(tilt, want, minf(1.0, dt * 2.0))


## Physical push on loose crew/items from the plane accelerating or turning.
## Taxiing is gentle: only the takeoff roll and the landing rollout shove unseated crew.
func inertia_push() -> Vector3:
	var tilt_push := Vector3(0, 0, tilt * 4.0)
	if not airport or not airport.visible or not airport.playing:
		return tilt_push
	if not phase in ["crew_seats", "takeoff", "landing"]:
		return tilt_push
	var long := airport.accel
	var lat := airport.speed * airport.yaw_rate()
	return Vector3(long * 0.55, 0, lat * 0.35) + tilt_push


func _flung(what: String) -> void:
	for a in attendants:
		if not a.strapped and not _ouch.has(a):
			_ouch[a] = true
			add_anger(3.0)
			popup(tr("Ouch! Not seated!"), a.global_position + Vector3.UP * 1.6, Color("e8433f"))
			if a.held:
				var it: Item = a.release_item()
				if it.is_drink():
					spawn_puddle(a.global_position)
				it.queue_free()


func _update_straps() -> void:
	var t := Time.get_ticks_msec() * 0.008
	for i in cabin.jump_markers.size():
		var js: Vector3 = cabin.jump_seats[i]
		var taken := attendants.any(func(o): return o.strapped and o.global_position.distance_to(js) < 0.1)
		var mk: Billboard = cabin.jump_markers[i]
		mk.visible = seat_phase() and not taken
		mk.position.y = 1.5 + absf(sin(t + i)) * 0.25
	if not seat_phase():
		return
	for a in attendants:
		if a.strapped:
			continue
		for js in cabin.jump_seats:
			if Vector2(a.global_position.x - js.x, a.global_position.z - js.z).length() < 0.55:
				var taken := attendants.any(func(o): return o != a and o.strapped and o.global_position.distance_to(js) < 0.1)
				if not taken:
					a.strap(js)
					break


func _unstrap_all() -> void:
	for a in attendants:
		a.unstrap()


func _process(dt: float) -> void:
	if phase in ["done", "failed"]:
		return
	_update_camera(dt)
	cabin.update_clouds(dt, _cloud_speed)
	cabin.update_exterior(dt, phase in ["cruise", "descent"] or (phase == "takeoff" and airport.current() == "climb"))
	phase_time += dt
	if ticking():
		flight_time += dt
		if anger < 50.0:
			anger = maxf(0.0, anger - dt * 0.3)
	_update_straps()
	_update_tilt(dt)
	match phase:
		"intro":
			if phase_time > 2.5:
				_set_phase("boarding")
		"boarding":
			_update_boarding(dt)
		"prep":
			_update_departure(dt)
			checklist = _prep_checklist()
			if checklist.all(func(c): return c[1]):
				_set_phase("taxi")
		"taxi":
			checklist = events.taxi_checklist()
			if airport.current() == "pushback":
				trauma = maxf(trauma, 0.05)
			if _holding:
				_hold_t += dt
				if checklist.all(func(c): return c[1]):
					_holding = false
					_set_phase("crew_seats")
				elif _hold_t > 6.0:
					# every few seconds of waiting at the runway costs a little goodwill
					_hold_t = 0.0
					add_anger(2.5)
					popup(tr("Captain: cabin crew, are we ready?!"), cabin.center() + Vector3(0, 2.4, -1.0), Color("ffd76a"))
		"crew_seats":
			if phase_time > 5.0:
				_set_phase("takeoff")
		"takeoff":
			var seg := airport.current()
			if seg == "roll":
				trauma = maxf(trauma, 0.15 + airport.speed / 78.0 * 0.25)
				if airport.speed > 25.0:
					_flung("Takeoff")
			elif seg == "climb":
				trauma = maxf(trauma, 0.12)
				if airport.height > 15.0:
					cabin.clouds.visible = true
					_cloud_speed = 9.0
		"cruise":
			_update_cruise(dt)
			events.update_cruise(dt)
			if phase_time >= lvl.cruise_time:
				_set_phase("descent")
		"descent":
			_update_turbulence(dt)
			checklist = _descent_checklist()
			if phase_time >= 25.0 or (phase_time > 8.0 and checklist.all(func(c): return c[1])):
				for c in checklist:
					if not c[1]:
						add_anger(8.0)
						popup(tr("Not done: %s") % c[0], cabin.center() + Vector3.UP * 2.5, Color("e8433f"))
				_set_phase("landing_seats")
		"landing_seats":
			if phase_time > 5.0:
				_set_phase("landing")
		"landing":
			var seg2 := airport.current()
			if seg2 == "approach":
				if airport.height < 25.0:
					cabin.clouds.visible = false
					_cloud_speed = 0.0
			elif seg2 == "rollout":
				trauma = maxf(trauma, 0.1)
		"taxi_in":
			events.update_taxi_in(dt)
			if not airport.playing:
				_set_phase("deplane")
		"deplane":
			events.update_deplane(dt)
			checklist = [[tr("Door open"), cabin.door.is_open], [tr("Passengers off: %d left") % events.remaining(), events.remaining() == 0]]
			if events.remaining() == 0 or phase_time > 90.0:
				if events.remaining() > 0:
					add_anger(2.0 * events.remaining())
				_set_phase("done")
	if ticking() and anger >= 100.0:
		_set_phase("failed")


func _update_boarding(dt: float) -> void:
	_update_departure(dt)
	_spawn_t -= dt
	if _spawn_t <= 0.0 and not _spawn_queue.is_empty():
		# don't spawn into someone standing at the door
		var spawn := _door_spawn()
		if blocker_at(spawn, 0.45, null) == null:
			_spawn_t = lvl.boarding_interval * randf_range(0.7, 1.3)
			_spawn_passenger(_spawn_queue.pop_front())
	if _spawn_queue.is_empty() and passengers.all(func(p): return p.state == "seated"):
		_set_phase("prep")


func _update_departure(dt: float) -> void:
	if flight_time > departure_slot:
		_delay_t += dt
		if _delay_t > 4.0:
			_delay_t = 0.0
			add_anger(4.0)
			popup(tr("Delayed!"), cabin.center() + Vector3(0, 2.5, -1.0), Color("e8433f"))


func _door_spawn() -> Vector3:
	return Vector3(cabin.door_x, 0, -cabin.hw - 1.4)


func _spawn_passenger(info: Dictionary) -> void:
	var p := Passenger.new()
	p.flight = self
	p.seat = info.seat
	p.row_node = info.seat.row_node
	p.has_bag = info.bag
	p.has_baby = info.baby
	p.is_kid = info.get("kid", false)
	p.bag_tag = str(randi() % 1000)
	if (lvl.get("mods", []).has("ski_bags") or lvl.get("mods", []).has("kit_bags")) and info.bag and randf() < 0.55:
		p.bag_tag = "ski"
	p.patience_mult = 1.0 - 0.03 * mini(Game.current_level, 6)
	var mods: Array = lvl.get("mods", [])
	p.is_vip = mods.has("vip_all") or (mods.has("vip") and (info.seat.get("class", "eco") == "biz" or (plane.get("biz_rows", 0) == 0 and randf() < 0.1)))
	if lvl.get("tutorial", false):
		p.patience_mult = 1.5
	if Game.settings.get("relaxed", false):
		p.patience_mult *= 1.45
	if attendants.size() <= 1:
		p.patience_mult *= 1.2  # a solo crew has to cover the whole cabin
	p.speed = randf_range(1.5, 1.95)
	p.position = _door_spawn()
	info.seat.passenger = p
	if mech:
		mech.on_spawn(p, info)
	p.path = [Vector3(cabin.door_x, 0, -cabin.hw + 0.3), Vector3(cabin.door_x, 0, 0), Vector3(info.seat.pos.x, 0, 0)]
	world.add_child(p)
	passengers.append(p)


func _prep_checklist() -> Array:
	var bins_closed := cabin.bins.all(func(b): return not b.is_open)
	var docked := trolleys.all(func(t): return t.docked)
	var seated := passengers.all(func(p): return p.state == "seated")
	return [[tr("Door closed"), not cabin.door.is_open], [tr("Bins closed"), bins_closed], [tr("Trolley docked"), docked], [tr("All seated"), seated]]


func _descent_checklist() -> Array:
	var docked := trolleys.all(func(t): return t.docked)
	var seated := passengers.all(func(p): return p.state == "seated")
	var trash := passengers.all(func(p): return p.request.is_empty() or p.request.type != "trash")
	var held := attendants.all(func(a): return a.held == null or a.held.kind != "trash")
	return [[tr("Trash collected"), trash and held], [tr("Trolley docked"), docked], [tr("All seated"), seated]]


func _update_cruise(dt: float) -> void:
	_update_turbulence(dt)
	if _turb_index < lvl.turbulence.size() and phase_time >= lvl.turbulence[_turb_index]:
		_turb_index += 1
		start_turbulence(11.0)
	var seated := passengers.filter(func(p): return p.state == "seated" and p.request.is_empty())
	if tutorial and tutorial.holding_requests:
		return
	# Overcooked-style order pacing: new requests keep coming, but never more than the
	# crew can juggle at once. A freed slot refills after a short breather.
	_req_t -= dt * player_mult * events.request_rate()
	var active := passengers.filter(func(q): return not q.request.is_empty()).size()
	if active >= request_cap():
		_req_t = maxf(_req_t, 0.9)
	elif _req_t <= 0.0 and not seated.is_empty():
		_req_t = randf_range(lvl.request_interval[0], lvl.request_interval[1])
		var p: Passenger = seated.pick_random()
		p.set_request(_pick_request())
	if not turbulence_on:
		_toilet_t -= dt * player_mult
		var going := passengers.filter(func(q): return q.state in ["standing_up", "to_toilet", "queue", "to_stall", "in_toilet"]).size()
		if _toilet_t <= 0.0 and not seated.is_empty() and going < cabin.toilets.size() * 2 + 1:
			_toilet_t = randf_range(lvl.toilet_interval[0], lvl.toilet_interval[1])
			var cand: Passenger = seated.pick_random()
			cand.stand_for_toilet()
	for p2 in _baby_t.keys():
		if not is_instance_valid(p2):
			continue
		_baby_t[p2] -= dt
		if _baby_t[p2] <= 0.0:
			_baby_t[p2] = randf_range(28.0, 45.0)
			if p2.state == "seated" and p2.request.is_empty():
				p2.set_request("baby")


## Can passengers on this flight ask for this? (early flights have a short menu)
func on_menu(type: String) -> bool:
	return not lvl.has("menu") or lvl.menu.has(type)


## Most open requests the regular spawner allows (events can still add a few on top).
func request_cap() -> int:
	var cap: int = lvl.get("max_requests", 4) + 2 * (maxi(1, attendants.size()) - 1)
	if Game.settings.get("relaxed", false):
		cap -= 1
	return maxi(2, cap)


func _pick_request() -> String:
	var w: Dictionary = events.weights().duplicate()
	if not meals_available():
		w.erase("meal")
	# early flights only ask for what's been taught so far
	if lvl.has("menu"):
		for k in w.keys():
			if not lvl.menu.has(k):
				w.erase(k)
		if w.is_empty():
			w = {"water": 1.0}
	if night and w.has("blanket"):
		w.blanket *= 1.5
	var total := 0.0
	for k in w:
		total += w[k]
	var r := randf() * total
	for k in w:
		r -= w[k]
		if r <= 0.0:
			return k
	return "water"


func start_turbulence(dur: float) -> void:
	turbulence_on = true
	_turb_left = dur
	Audio.voice("pa_turbulence")
	Audio.play("seatbelt_chime")
	cabin.set_seatbelt(true)
	hud.banner(tr("TURBULENCE!"), tr("Hold on to your drinks!"))
	events.on_turbulence()
	for p in passengers:
		if p.state in ["to_toilet", "queue", "standing_up"]:
			p.cancel_toilet()


func _update_turbulence(dt: float) -> void:
	if not turbulence_on:
		return
	_turb_left -= dt
	# a steady low rumble; the Juice director adds the rhythmic jolts, bounces and flickers
	trauma = maxf(trauma, 0.12 + 0.05 * sin(phase_time * 3.0))
	if randf() < dt * 1.5:
		Audio.play("turbulence", -6.0, 0.1, 2.0)
	if _turb_left <= 0.0:
		turbulence_on = false
		cabin.set_cabin_dim(events.dim())
		if phase == "cruise":
			cabin.set_seatbelt(false)
			Audio.play("seatbelt_chime", -4.0)


func _update_camera(dt: float) -> void:
	trauma = maxf(0.0, trauma - dt * 0.8)
	# every shake source (incl. direct trauma writes) is scaled by the screen-shake setting
	var amt: float = Game.settings.get("shake", 1.0)
	var s := trauma * trauma * amt
	var t := Time.get_ticks_msec() / 1000.0
	camera.transform = _cam_base
	camera.translate(Vector3(sin(t * 37.0) * s * 0.35, cos(t * 43.0) * s * 0.3, 0) + cam_kick * amt)
	cam_kick = cam_kick.lerp(Vector3.ZERO, minf(1.0, dt * 10.0))
	camera.rotate_object_local(Vector3.FORWARD, sin(t * 29.0) * s * 0.02 + tilt * 0.45)
	# pull the camera back a little while on the ground so the airport reads
	var want_zoom := 1.5 if phase in ["taxi", "crew_seats", "takeoff", "landing", "taxi_in"] else 0.0
	if phase == "takeoff" and airport.current() == "climb":
		want_zoom = 0.0
	_zoom = lerpf(_zoom, want_zoom, minf(1.0, dt * 0.8))
	camera.translate(Vector3(0, 0, _zoom))
	if phase == "intro":
		var k := clampf(phase_time / 2.2, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - k, 3.0)
		camera.translate(Vector3(0, 0, (1.0 - e) * 14.0))


func shake(amount: float) -> void:
	trauma = minf(1.0, trauma + amount)


## Short directional camera punch (camera-local metres), e.g. a touchdown thump.
func kick(v: Vector3) -> void:
	cam_kick += v


# ------------------------------------------------------------------ scoring

## Category keys stay English (also used for ordering); results_screen tr()s them at display.
# i18n: "Service tips", "VIP service", "Combo bonus", "Extras & events", "Goodbye tips", "Happy cabin bonus"
# i18n: "Flawless service", "Crew seated for landing", "Trick shots", "Captain's gratitude", "Duty-free haggling"
# i18n: "Celebrity", "Teamwork", "Chant bonus", "Emergency drill", "Evacuation speed", "Nap time"
# i18n: "Waves cleared", "Royal protocol", "Survival bonus"
var breakdown := {}   # category -> tips


func add_tips(amount: int, pos: Vector3, category := "Extras & events") -> void:
	tips += amount
	tips_added.emit(amount, category)
	breakdown[category] = breakdown.get(category, 0) + amount
	popup("+$%d" % amount, pos, Color("f7c843"))
	hud.bump_tips()
	hud.fly_coins(world_to_hud(pos), clampi(amount / 6, 1, 5))
	_check_star_reached()


var _stars_reached := 0
var _landing_clean := false


func _breakdown_list() -> Array:
	var order := ["Service tips", "VIP service", "Combo bonus", "Extras & events", "Goodbye tips",
		"Happy cabin bonus", "Flawless service", "Crew seated for landing"]
	var out: Array = []
	for k in order:
		if breakdown.get(k, 0) > 0:
			out.append([k, breakdown[k]])
	for k in breakdown:
		if not order.has(k) and breakdown[k] > 0:
			out.append([k, breakdown[k]])
	return out


func _check_star_reached() -> void:
	var th: Array = Game.star_thresholds(lvl, Game.players.size())
	while _stars_reached < 3 and tips >= th[_stars_reached]:
		_stars_reached += 1
		hud.star_reached(_stars_reached)


## Project a world point to HUD (canvas) coordinates.
func world_to_hud(pos: Vector3) -> Vector2:
	if not camera.is_inside_tree():
		return Vector2.ZERO
	var px := camera.unproject_position(pos)
	var vs := Vector2(viewport.size)
	var hs: Vector2 = hud.root.size if hud and hud.root else Vector2(1920, 1080)
	return px * (hs / vs)


var anger_sources := {}


func add_anger(a: float) -> void:
	if not ticking():
		return
	if OS.get_cmdline_user_args().has("--trace"):
		var st := get_stack()
		if st.size() > 1:
			var key: String = "%s:%d" % [str(st[1].source).get_file(), st[1].line]
			anger_sources[key] = anger_sources.get(key, 0.0) + a
	# the gameplay-video recording never fails, so every phase gets shown
	var cap := 92.0 if OS.get_cmdline_user_args().has("--video") else 100.0
	if tutorial or Game.settings.get("relaxed", false):
		cap = 85.0
	anger = clampf(anger + a, 0.0, cap)
	mood_changed.emit(anger)


func served(p: Node, type: String, frac: float) -> void:
	var base: int = Passenger.TIPS.get(type, 5)
	if base <= 0:
		return
	var now := flight_time
	if now - _last_serve < 6.0:
		combo = mini(combo + 1, 8)
	else:
		combo = 0
	_last_serve = now
	var mult := 1.0 + combo * 0.15
	var vip_mult := 2.2 if p.get("is_vip") else 1.0
	var plain := int(round(base * (1.0 + frac) * vip_mult))
	var amount := int(round(plain * mult))
	served_count += 1
	anger = maxf(0.0, anger - 1.5 * frac)
	tips += amount
	breakdown["VIP service" if vip_mult > 1.0 else "Service tips"] = breakdown.get("VIP service" if vip_mult > 1.0 else "Service tips", 0) + plain
	if amount > plain:
		breakdown["Combo bonus"] = breakdown.get("Combo bonus", 0) + amount - plain
	popup("+$%d" % amount, p.global_position + Vector3.UP * 1.9, Color("ffd76a") if vip_mult > 1.0 else Color("f7c843"))
	hud.bump_tips()
	hud.fly_coins(world_to_hud(p.global_position + Vector3.UP * 1.6), clampi(amount / 6, 1, 6))
	_check_star_reached()
	FX.burst(world, p.global_position + Vector3.UP * 1.3, "hearts", 6 if frac < 0.5 else 10)
	Audio.play("serve", -4.0, 0.0)
	juice.on_served(p, frac, vip_mult > 1.0)
	request_served.emit(p, type, frac, amount)
	if combo >= 2:
		hud.combo(combo)
		Audio.play("combo", -6.0 + combo * 0.5, 0.0)


func request_failed(p: Node, type: String) -> void:
	failed_count += 1
	if OS.get_cmdline_user_args().has("--trace"):
		print("[trace] missed %s in %s t=%.0f" % [type, phase, phase_time])
	combo = 0
	add_anger(7.0 if type != "toilet" else 5.0)
	popup(tr("Too slow!"), p.global_position + Vector3.UP * 2.0, Color("e8433f"))
	FX.burst(world, p.global_position + Vector3.UP * 1.4, "angry")
	hud.flash(Color(1, 0.1, 0.1, 0.18))
	Audio.play("fail", -6.0, 0.0)
	shake(0.12)
	juice.on_failed(p)
	request_missed.emit(p, type)


func _finish(failed: bool) -> void:
	if not failed:
		var happy := int(round((100.0 - anger) * 0.8))
		if happy > 0:
			tips += happy
			breakdown["Happy cabin bonus"] = happy
		if failed_count == 0 and served_count > 0:
			tips += 40
			breakdown["Flawless service"] = 40
		if _landing_clean:
			tips += 25
			breakdown["Crew seated for landing"] = 25
	var thresholds: Array = Game.star_thresholds(lvl, Game.players.size())
	var stars := 0
	if not failed:
		for th in thresholds:
			if tips >= th:
				stars += 1
	result = {
		"failed": failed, "tips": tips, "stars": stars, "thresholds": thresholds,
		"served": served_count, "missed": failed_count, "anger": anger, "level_id": lvl.id,
		"breakdown": _breakdown_list(), "mode": str(lvl.get("mode", "campaign")),
	}
	var prev_best: int = Game.best_tips.get(lvl.id, -1)
	result["first_clear"] = not failed and stars >= 1 and int(Game.progress.get(lvl.id, 0)) < 1
	result["new_best"] = not failed and prev_best >= 0 and tips > prev_best and not result.first_clear
	Game.last_result = result
	if not failed and not lvl.has("mode"):  # endless/daily keep their own leaderboards (Modes)
		Game.record_result(stars, tips)
	Audio.stop_loops()
	get_tree().create_timer(2.5 if failed else 1.0).timeout.connect(func(): finished.emit(result))


# ------------------------------------------------------------------ world queries for actors

func interactables() -> Array:
	var f := Engine.get_physics_frames()
	if f != _inter_frame:
		_inter_frame = f
		_interactables = get_tree().get_nodes_in_group("interactable")
	return _interactables


func blockers() -> Array:
	var out: Array = []
	for p in passengers:
		if p.is_standing() and not p.collider.disabled:
			out.append(p)
	out.append_array(attendants)
	out.append_array(trolleys)
	for b in floor_bags:
		if is_instance_valid(b) and b.slot_item:
			out.append(b)
	return out


func _blocker_point(b: Node, from: Vector3) -> Vector3:
	if b is Trolley:
		var h: Vector3 = b.heading * 0.3
		var a: Vector3 = b.global_position - h
		var c: Vector3 = b.global_position + h
		var ab := c - a
		var t := clampf((from - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		return a + ab * t
	return b.global_position


func blocker_ahead(me: Node, dir: Vector3, dist: float) -> Node:
	var best: Node = null
	var best_along := INF
	var pos: Vector3 = me.global_position
	for b in blockers():
		if b == me:
			continue
		var bp := _blocker_point(b, pos)
		var rel := bp - pos
		rel.y = 0.0
		var along := rel.dot(dir)
		if along <= 0.05 or along > dist:
			continue
		var lateral := (rel - dir * along).length()
		var lim := 0.42 if b is Trolley else 0.36
		if lateral < lim and along < best_along:
			best_along = along
			best = b
	return best


func blocker_at(point: Vector3, radius: float, except: Node) -> Node:
	for b in blockers():
		if b == except:
			continue
		var bp := _blocker_point(b, point)
		if Vector2(bp.x - point.x, bp.z - point.z).length() < radius:
			return b
	return null


func trolley_near(att: Node, d: float) -> Trolley:
	for t in trolleys:
		if t.pusher == att or t.global_position.distance_to(att.global_position) < d:
			return t
	return null


func in_aisle_zone(p: Vector3) -> bool:
	return cabin.in_aisle_zone(p)


func dock_hint(_t: Trolley) -> void:
	pass


func passenger_seated(_p: Node) -> void:
	pass


func join_queue(p: Node) -> void:
	if not toilet_queue.has(p):
		toilet_queue.append(p)


func leave_queue(p: Node) -> void:
	toilet_queue.erase(p)


func queue_index(p: Node) -> int:
	var i := toilet_queue.find(p)
	return i if i >= 0 else toilet_queue.size()


func queue_has_people() -> bool:
	return not toilet_queue.is_empty()


func queue_pos(i: int) -> Vector3:
	return cabin.queue_pos(i)


func free_toilet() -> Toilet:
	for t in cabin.toilets:
		if t.is_free():
			return t
	# dirty toilets annoy the queue
	if not toilet_queue.is_empty():
		add_anger(get_physics_process_delta_time() * 0.4)  # called from passengers' physics step
	return null


func rear_x() -> float:
	return cabin.rear0 + 0.3


func floor_bag_at(pos: Vector3) -> Node:
	for b in floor_bags:
		if is_instance_valid(b) and b.slot_item and Vector2(b.global_position.x - pos.x, b.global_position.z - pos.z).length() < 0.3:
			return b
	return null


func puddle_at(pos: Vector3) -> Puddle:
	for p in puddles:
		if Vector2(p.global_position.x - pos.x, p.global_position.z - pos.z).length() < p.radius:
			return p
	return null


func spawn_puddle(pos: Vector3) -> void:
	var p := Puddle.new()
	p.flight = self
	p.position = Vector3(pos.x, 0.0, clampf(pos.z, -cabin.hw + 0.3, cabin.hw - 0.3))
	world.add_child(p)
	puddles.append(p)


func remove_puddle(p: Puddle) -> void:
	puddles.erase(p)
	p.remove_from_group("interactable")
	p.queue_free()


func drop_on_floor(it: Item, pos: Vector3) -> void:
	var f := FloorSpot.new()
	f.flight = self
	f.position = Vector3(clampf(pos.x, 0.3, cabin.xb - 0.3), 0, clampf(pos.z, -cabin.hw + 0.3, cabin.hw - 0.3))
	world.add_child(f)
	f.place(it)
	if it.kind == "bag":
		floor_bags.append(f)


func popup(text: String, pos: Vector3, col := Color.WHITE) -> void:
	# "Floating text: less" skips the tip amounts (the coins already fly to the counter)
	# and keeps the rest small and quick
	var less: bool = Game.settings.get("ui_popups", "all") == "less"
	if less and text.begins_with("+$"):
		return
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.011 if less else 0.014
	l.font_size = 24
	l.outline_size = 10
	l.modulate = col
	l.outline_modulate = Color("1c1c24")
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	l.render_priority = 20
	l.outline_render_priority = 19
	l.position = pos
	world.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", pos.y + 0.7, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.4).set_delay(0.6)
	tw.tween_callback(l.queue_free)


## One-line "what should we be doing right now" for the HUD.
func objective() -> String:
	if tutorial and tutorial.step < tutorial.steps.size():
		return ""
	match phase:
		"intro": return tr("Get ready, passengers are coming!")
		"boarding":
			if passengers.any(func(p): return p.state == "need_bag"):
				return tr("A bag doesn't fit! Take it to a bin with space")
			return tr("Passengers are boarding: help them stow bags")
		"prep": return tr("Close the door & all bins, park the trolley on its dock")
		"taxi": return tr("Do the safety demo + fix seatbelts, trays & phones")
		"crew_seats", "landing_seats":
			var free := attendants.filter(func(a): return not a.strapped).size()
			return tr("Everyone to a yellow JUMP SEAT!") if free > 0 else tr("All crew seated. Hold on!")
		"takeoff": return tr("Takeoff! Stay seated")
		"cruise":
			if events.event_label != "":
				match events.event_label:
					"Medical emergency!": return tr("Find the doctor (green cross), escort them, bring water")
					"Dog on the loose!": return tr("Catch the dog and bring it back to its owner")
					"Chicken on the loose!": return tr("Catch the chicken (dash!) and return it")
					"Entertainment outage!": return tr("Hold USE on the cockpit door to reboot the screens")
					"Northern lights!": return tr("Sit the standing passengers back down")
				return tr(events.event_label)
			if cabin.cockpit.wants_coffee:
				return tr("The captain wants coffee! Bring it to the cockpit door")
			for o in cabin.stations:
				if o is Oven and o.on_fire:
					return tr("FIRE in the galley! Grab the extinguisher")
			if turbulence_on:
				return tr("Turbulence! Careful with drinks")
			return tr("%s: serve the requests") % tr(events.act_name) if events.act_name != "" else tr("Serve the requests")
		"descent": return tr("Collect trash, dock the trolley, everyone seated")
		"landing": return tr("Landing! Stay seated")
		"taxi_in": return tr("Sit down passengers who stand up too early")
		"deplane":
			if not cabin.door.is_open:
				return tr("Hold USE on the door to open it")
			return tr("Return lost items & wave goodbye at the door")
	return ""

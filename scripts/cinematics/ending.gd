class_name EndingScreen
extends Control
## Season ending: the Overbooked airliner lands at sunset, the crew and passengers line
## up on the tarmac waving and cheering under fireworks, then the credits roll with the
## crew's campaign stats. Any key skips the cutscene to the credits, a second press leaves.
## Shown once, after the first clear of a season's final flight (see should_play), from the
## results screen. Test: godot -- --shots=video_tmp/x --screen=ending --at=3,8,14

const TOUCHDOWN := 4.0
const STOP := 7.4
const PARTY := 7.6
const CREDITS := 14.0
const SCROLL_SPEED := 70.0   # px per second (1080p canvas)

## Level index of the finale that was just cleared (-1: the last level).
static var level_index := -1
## Screen to return to afterwards.
static var then := "map"

var stage: CineStage
var plane: Node3D
var smoke: CPUParticles3D
var crew: Array = []
var crowd: Array = []
var fireworks: Fireworks
var shade: ColorRect
var title_box: VBoxContainer
var credits: VBoxContainer
var hint: Label
var fade: ColorRect
var t := 0.0
var _cues := {}
var _leaving := false
var _credits_on := false
var _scroll := 0.0
var _hold := 0.0
var _fw_t := 0.0
var _sfx: AudioStreamPlayer
var lvl: Dictionary
var season := 0


## True for the first clear of a season's final flight (campaign only).
static func should_play(res: Dictionary, idx: int, before_stars: int) -> bool:
	if res.get("failed", false) or int(res.get("stars", 0)) < 1:
		return false
	if str(res.get("mode", "campaign")) != "campaign" or not Game.custom_level.is_empty():
		return false
	if before_stars >= 1 and not res.get("first_clear", false):
		return false
	return is_season_finale(idx)


## The last flight of a season: SEASONS[].levels[1], a level flagged "season_end"/"finale",
## or the last campaign level.
static func is_season_finale(idx: int) -> bool:
	if idx < 0 or idx >= Game.LEVELS.size():
		return false
	var seasons: Array = Game.get_script().get_script_constant_map().get("SEASONS", [])
	for s in seasons:
		var lv: Array = s.get("levels", [])
		if lv.size() >= 2 and int(lv[1]) == idx:
			return true
	var l: Dictionary = Game.LEVELS[idx]
	if l.get("season_end", false) or l.get("finale", false):
		return true
	return idx == Game.LEVELS.size() - 1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var idx := level_index if level_index >= 0 and level_index < Game.LEVELS.size() else Game.LEVELS.size() - 1
	for i in Game.LEVELS.size():
		if i <= idx and is_season_finale(i):
			season += 1
	lvl = Game.LEVELS[idx]
	var bg := ColorRect.new()
	bg.color = Color("0b0d18")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_build_stage()
	fireworks = Fireworks.new()
	add_child(fireworks)
	shade = ColorRect.new()
	shade.color = Color(0.03, 0.03, 0.09, 0.0)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_build_title()
	_build_credits()
	hint = UiKit.label(tr("Press any key to skip"), 22, Color(1, 1, 1, 0.0), 6)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.offset_left = -480
	hint.offset_top = -50
	hint.offset_right = -24
	hint.offset_bottom = -16
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(hint)
	fade = ColorRect.new()
	fade.color = Color(0.043, 0.051, 0.094, 1.0)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	_sfx = AudioStreamPlayer.new()
	_sfx.bus = "SFX"
	add_child(_sfx)
	Audio.music("", 0.6)
	Audio.ambience(false)


# ------------------------------------------------------------------ stage

func _build_stage() -> void:
	stage = CineStage.new()
	add_child(stage)
	stage.setup({"top": Color("3b2a6e"), "horizon": Color("ff9a5a"), "ground": Color("5a3a5a"),
		"sun_color": Color("ffb070"), "sun_energy": 1.1, "sun_rot": Vector3(-12, -60, 0), "fog": Color("f0a070")})
	stage.env.fog_density = 0.006
	var w := stage.world
	# ground, runway, markings, edge lights
	stage.box(Vector3(900, 0.2, 900), Vector3(0, -0.1, 0), Color("4f6a34"))
	stage.box(Vector3(30, 0.06, 420), Vector3(0, 0.03, -20), Color("3b3e46"))
	for z in range(-220, 190, 14):
		stage.box(Vector3(0.6, 0.08, 6.0), Vector3(0, 0.05, z), Color("e8e6dc"))
	for side in [-1, 1]:
		stage.box(Vector3(0.5, 0.08, 420), Vector3(side * 14.2, 0.05, -20), Color("e8e6dc"))
		for z in range(-220, 190, 10):
			stage.box(Vector3(0.35, 0.3, 0.35), Vector3(side * 16.0, 0.15, z), Color("ffe2a8"), 4.0)
	for x in range(-12, 13, 3):
		stage.box(Vector3(0.4, 0.3, 0.4), Vector3(x, 0.15, 185), Color("4dff7a"), 5.0)
		stage.box(Vector3(1.4, 0.08, 7.0), Vector3(x, 0.05, 170), Color("e8e6dc"))
	# skyline: tower, hangars, trees
	stage.mesh(AirportModels.control_tower("city", true), Vector3(-70, 0, -110))
	stage.mesh(AirportModels.hangar(Color("1f2a4d"), true, "OVERBOOKED"), Vector3(-120, 0, -30), PI * 0.5)
	stage.mesh(AirportModels.hangar(Color("e8433f"), true, "MRO"), Vector3(-120, 0, 40), PI * 0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 40:
		var x := rng.randf_range(40, 200) * (1 if rng.randf() < 0.7 else -1)
		var z := rng.randf_range(-260, 200)
		if absf(x) < 140 and x < 0:
			continue
		stage.mesh(AirportModels.tree(["oak", "pine"][i % 2], i % 3), Vector3(x, 0, z), rng.randf() * TAU, rng.randf_range(0.8, 1.3))
	for i in 16:
		stage.mesh(Models.cloud(i % 12), Vector3(rng.randf_range(-300, 300), rng.randf_range(60, 110), rng.randf_range(-400, -150)), rng.randf() * TAU, rng.randf_range(5.0, 9.0))
	plane = stage.airliner(true)
	# tire smoke at the main gear
	smoke = CPUParticles3D.new()
	smoke.emitting = false
	smoke.one_shot = true
	smoke.amount = 40
	smoke.lifetime = 1.6
	smoke.explosiveness = 0.85
	smoke.direction = Vector3(0, 0.5, 1)
	smoke.spread = 40.0
	smoke.initial_velocity_min = 2.0
	smoke.initial_velocity_max = 6.0
	smoke.gravity = Vector3(0, 0.6, 0)
	smoke.scale_amount_min = 0.8
	smoke.scale_amount_max = 2.2
	var sm := BoxMesh.new()
	sm.size = Vector3.ONE * 0.5
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.92, 0.9, 0.88, 0.8)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = smat
	smoke.mesh = sm
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.9))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	smoke.color_ramp = ramp
	plane.add_child(smoke)
	smoke.position = Vector3(0, 0.3, 4.0)
	# the welcome party (hidden until the plane has stopped)
	var party := Node3D.new()
	party.name = "Party"
	party.visible = false
	w.add_child(party)
	var front := Vector3(-14.0, 0, -50.0)
	var pilot := stage.character(CineStage.pilot_look(), front + Vector3(0, 0, -2.6), PI * 0.5 + 0.3, 1.25)
	pilot.reparent(party)
	crew.append(pilot)
	var n_crew := clampi(Game.players.size(), 1, 4)
	n_crew = maxi(n_crew, 2)
	for i in n_crew:
		var r := stage.character(CineStage.crew_look(i), front + Vector3(0.6 * (i % 2), 0, -0.6 + i * 1.5), PI * 0.5 + 0.3, 1.2)
		r.reparent(party)
		crew.append(r)
	var prng := RandomNumberGenerator.new()
	prng.seed = 5
	for i in 12:
		var p := front + Vector3(-2.2 - (i % 3) * 1.3, 0, -3.5 + (i / 3) * 1.6 + (i % 3) * 0.4)
		var r2 := stage.character(CineStage.passenger_look(prng), p, PI * 0.5 + prng.randf_range(-0.3, 0.5), 1.05)
		r2.reparent(party)
		crowd.append(r2)
	_place_plane(0.0)


func _place_plane(tt: float) -> void:
	var pos := Vector3.ZERO
	var pitch := 0.0
	if tt < TOUCHDOWN:
		var k := tt / TOUCHDOWN
		pos = Vector3(0, 26.0 * pow(1.0 - k, 1.7), lerpf(190.0, 12.0, k))
		pitch = lerpf(0.04, 0.11, k)   # flare
	elif tt < STOP:
		var k2 := (tt - TOUCHDOWN) / (STOP - TOUCHDOWN)
		var e := 1.0 - pow(1.0 - k2, 2.2)
		pos = Vector3(0, 0, lerpf(12.0, -50.0, e))
		pitch = lerpf(0.11, 0.0, clampf(k2 * 3.0, 0.0, 1.0))
	else:
		pos = Vector3(0, 0, -50.0)
	plane.position = pos
	plane.rotation.x = pitch


func _camera(tt: float) -> void:
	var cam := stage.camera
	if tt < STOP + 0.2:
		# runway-side spotter shot following the plane in
		var k := clampf(tt / STOP, 0.0, 1.0)
		cam.position = Vector3(34.0 - k * 6.0, 3.0 + (1.0 - k) * 2.0, lerpf(40.0, -10.0, k))
		cam.look_at(plane.position + Vector3(0, 3.5, 0), Vector3.UP)
	else:
		# the welcome party in front of the parked plane, slow push-in / orbit
		var k3 := tt - PARTY
		var focus := Vector3(-13.0, 1.6, -50.0)
		var ang := -2.25 + k3 * 0.035
		var rad := 15.0 - minf(k3, 6.0) * 0.5
		cam.position = focus + Vector3(cos(ang) * rad, 3.2 + sin(k3 * 0.3) * 0.4, sin(ang) * rad)
		cam.look_at(focus + Vector3(0, 1.8, -3.0), Vector3.UP)


# ------------------------------------------------------------------ overlays

func _build_title() -> void:
	title_box = VBoxContainer.new()
	title_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	title_box.add_theme_constant_override("separation", 4)
	title_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title_box.offset_top = 70
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title_box)
	var city: String = Game.AIRPORTS.get(lvl.to, [lvl.to])[0]
	var h := UiKit.shadowed(tr("WELCOME TO %s!") % tr(city).to_upper(), 92, UiKit.CREAM, 14)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_box.add_child(h)
	var seasons: Array = Game.get_script().get_script_constant_map().get("SEASONS", [])
	var sname := tr("CAMPAIGN COMPLETE")
	if seasons.size() > 1 and season >= 1:
		var sd: Dictionary = seasons[clampi(season - 1, 0, seasons.size() - 1)]
		var sn: String = tr(str(sd.name)) if sd.has("name") else tr("SEASON %d") % season
		sname = tr("%s COMPLETE") % sn
	var s := UiKit.label(sname, 46, UiKit.GOLD, 10)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_box.add_child(s)
	title_box.modulate.a = 0.0


func _line(text: String, size: int, col: Color, outline := 8) -> Label:
	var l := UiKit.label(text, size, col, outline)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credits.add_child(l)
	return l


func _gap(h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	credits.add_child(c)


func _build_credits() -> void:
	credits = VBoxContainer.new()
	credits.add_theme_constant_override("separation", 10)
	credits.mouse_filter = Control.MOUSE_FILTER_IGNORE
	credits.visible = false
	add_child(credits)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/ui/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(700, 395)
	credits.add_child(logo)
	_gap(30)
	_line(tr("CREW LOGBOOK"), 30, Color(1, 1, 1, 0.55), 6)
	# campaign stats
	var stars := Game.total_stars()
	var cleared := 0
	var perfect := 0
	var best := 0
	for l in Game.LEVELS:
		var st := int(Game.progress.get(l.id, 0))
		if st >= 1:
			cleared += 1
		if st >= 3:
			perfect += 1
		best += int(Game.best_tips.get(l.id, 0))
	_stat(tr("Stars earned"), "%d / %d" % [stars, Game.LEVELS.size() * 3])
	_stat(tr("Flights cleared"), "%d / %d" % [cleared, Game.LEVELS.size()])
	_stat(tr("Three-star flights"), str(perfect))
	_stat(tr("Best tips, all routes"), "$%d" % best)
	var meta := get_node_or_null("/root/Meta")
	if meta:
		var md = meta.get("data")
		var ms: Dictionary = md.get("stats", {}) if md is Dictionary else {}
		if int(ms.get("served", 0)) > 0:
			_stat(tr("Passengers served"), str(int(ms.served)))
		if int(ms.get("flights", 0)) > 0:
			_stat(tr("Flights flown"), str(int(ms.flights)))
		if int(ms.get("diverted", 0)) > 0:
			_stat(tr("Diverted to Reykjavik"), tr("%d (sorry)") % int(ms.diverted))
	# this season's routes
	_gap(30)
	_line(tr("THE ROUTES"), 30, Color(1, 1, 1, 0.55), 6)
	var first := 0
	var last := Game.LEVELS.size() - 1
	var seasons: Array = Game.get_script().get_script_constant_map().get("SEASONS", [])
	if season >= 1 and season <= seasons.size():
		var lv: Array = seasons[season - 1].get("levels", [0, last])
		first = int(lv[0])
		last = mini(int(lv[1]), Game.LEVELS.size() - 1)
	for i in range(first, last + 1):
		var l2: Dictionary = Game.LEVELS[i]
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 14)
		var rl := UiKit.label("%s > %s   %s" % [l2.from, l2.to, tr(l2.title)], 30, Color.WHITE, 8)
		rl.custom_minimum_size = Vector2(560, 0)
		row.add_child(rl)
		var st2 := int(Game.progress.get(l2.id, 0))
		for k in 3:
			var ic := UiKit.icon_rect("star", 30)
			ic.modulate = Color.WHITE if k < st2 else Color(1, 1, 1, 0.18)
			row.add_child(ic)
		var tl := UiKit.label("  $%d" % int(Game.best_tips.get(l2.id, 0)), 28, UiKit.GOLD, 8)
		tl.custom_minimum_size = Vector2(130, 0)
		row.add_child(tl)
		credits.add_child(row)
	# credits proper
	_gap(60)
	for block in [
		[tr("A GAME BY"), ["Jeroen Nijhuis"]],
		[tr("DESIGN, CODE & VOXELS"), ["Jeroen Nijhuis", tr("with a lot of help from Claude")]],
		[tr("YOUR CAPTAIN TODAY"), [tr("%s (ElevenLabs voice)") % "Eric"]],
		[tr("FIRST OFFICER"), [tr("%s (ElevenLabs voice)") % "Charlie"]],
		[tr("MUSIC & SOUND"), [tr("Made with ElevenLabs Music & Sound Effects")]],
		[tr("ENGINE"), ["Godot Engine 4.7"]],
		[tr("FONT"), ["Pixelify Sans"]],
		[tr("CABIN CREW"), [tr("You. Obviously.")]],
		[tr("SPECIAL THANKS"), [tr("Everyone who pressed the call button"), tr("The chicken"), tr("Reykjavik, for always taking us in")]],
	]:
		_line(block[0], 26, UiKit.GOLD, 6)
		for n in block[1]:
			_line(n, 40, UiKit.CREAM, 10)
		_gap(36)
	_gap(140)
	var thanks := _line(tr("THANK YOU FOR FLYING OVERBOOKED"), 60, UiKit.CREAM, 12)
	thanks.name = "Thanks"
	_line(tr("See you on the next flight."), 30, Color(1, 1, 1, 0.7), 6)


func _stat(label: String, value: String) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 30)
	var l := UiKit.label(label, 34, Color(1, 1, 1, 0.85), 8)
	l.custom_minimum_size = Vector2(460, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(l)
	var v := UiKit.label(value, 38, UiKit.GOLD, 8)
	v.custom_minimum_size = Vector2(300, 0)
	row.add_child(v)
	credits.add_child(row)


# ------------------------------------------------------------------ timeline

func _cue(name: String, at: float) -> bool:
	if t >= at and not _cues.has(name):
		_cues[name] = true
		return true
	return false


func _process(dt: float) -> void:
	t += dt
	fade.color.a = maxf(0.0, 1.0 - t / 0.8) if not _leaving else fade.color.a
	if _cue("engines", 0.2):
		Audio.play("whoosh_big", -8.0, 0.0)
		Audio.play("takeoff", -12.0, 0.0)
	if _cue("gear", 1.2):
		Audio.play("gear", -6.0, 0.0)
	if _cue("touchdown", TOUCHDOWN):
		Audio.play("landing", -2.0, 0.0)
		Audio.director.sting("sting_landing", -3.0, 0.0)
		smoke.restart()
		smoke.emitting = true
	if _cue("reverse", TOUCHDOWN + 0.4):
		Audio.play("reverse_thrust", -6.0, 0.0)
	if _cue("party", PARTY):
		_start_party()
	_place_plane(t)
	_camera(t)
	# crew and passengers keep cheering
	if t >= PARTY:
		for r in crew + crowd:
			if not r.reacting() and randf() < dt * 1.6:
				r.react("love" if randf() < 0.3 else "happy", randf_range(1.2, 2.2), "cheer", false, randf_range(0.6, 1.2))
		_fw_t -= dt
		var rate := 0.45 if not _credits_on else 1.3
		if _fw_t <= 0.0:
			_fw_t = randf_range(rate * 0.6, rate * 1.4)
			fireworks.launch(Vector2(randf_range(size.x * 0.1, size.x * 0.9), size.y), randf_range(size.y * 0.12, size.y * 0.45))
		if int(t / 2.3) != int((t - dt) / 2.3) and not _credits_on:
			_sfx.stream = Audio.director.stream("fireworks")
			_sfx.volume_db = -8.0
			_sfx.pitch_scale = randf_range(0.9, 1.1)
			_sfx.play()
	# title card
	var tk := clampf((t - PARTY - 0.5) / 0.4, 0.0, 1.0) * (1.0 - clampf((t - CREDITS + 1.0) / 0.8, 0.0, 1.0))
	title_box.modulate.a = tk
	title_box.pivot_offset = title_box.size * 0.5
	title_box.scale = Vector2.ONE * (1.0 + (1.0 - tk) * 0.4) if t < CREDITS - 1.0 else Vector2.ONE
	if _cue("credits", CREDITS):
		_start_credits()
	if _credits_on:
		shade.color.a = minf(0.62, shade.color.a + dt * 0.6)
		var thanks: Control = credits.get_node("Thanks")
		var stop_at := size.y * 0.5 - thanks.position.y - thanks.size.y * 0.5
		credits.position.x = (size.x - credits.size.x) * 0.5
		var y := size.y + 20.0 - _scroll
		if y <= stop_at:
			y = stop_at
			_hold += dt
			if _hold > 4.0:
				_leave()
		else:
			_scroll += dt * SCROLL_SPEED
		credits.position.y = y
	hint.label_settings.font_color.a = clampf((t - 1.0) / 0.5, 0.0, 0.45)
	if _leaving:
		fade.color.a = minf(1.0, fade.color.a + dt * 2.0)


func _start_party() -> void:
	stage.world.get_node("Party").visible = true
	# everyone turns to face the camera (rigs face -Z, so look_at points them at it)
	_camera(PARTY + 2.0)
	var cam := stage.camera.global_position
	for r in crew + crowd:
		var rig: Node3D = r
		rig.look_at(Vector3(cam.x, rig.global_position.y, cam.z), Vector3.UP)
		rig.rotate_y(randf_range(-0.25, 0.25))
	Audio.music("ending", 0.4)
	Audio.play("applause", -2.0, 0.0)
	Audio.play("cheer_small", -4.0, 0.0)
	Audio.play("confetti", -6.0, 0.0)
	for r in crew + crowd:
		r.react("happy", randf_range(1.0, 2.0), "cheer", false, 1.0)
	for i in 3:
		fireworks.launch(Vector2(size.x * (0.25 + i * 0.25), size.y), size.y * randf_range(0.15, 0.3))


func _start_credits() -> void:
	if _credits_on:
		return
	_credits_on = true
	if not _cues.has("party"):
		_cues["party"] = true
		_start_party()
	t = maxf(t, CREDITS)
	_cues["credits"] = true
	credits.visible = true
	credits.reset_size()
	credits.position = Vector2((size.x - credits.size.x) * 0.5, size.y + 20.0)


func _input(event: InputEvent) -> void:
	if t < 0.4 or _leaving:
		return
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventJoypadButton and event.pressed) \
		or (event is InputEventMouseButton and event.pressed)
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if not _credits_on:
		# jump straight to the celebration + credits
		t = CREDITS
		_start_credits()
	else:
		_leave()


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	var m := get_parent()
	if m and m.has_method("goto"):
		m.goto(then)


## 2D pixel fireworks: rockets with sparkly trails that burst into falling embers.
class Fireworks:
	extends Control
	const COLORS := [Color("f7c843"), Color("e8433f"), Color("4fa3e0"), Color("f28cb1"), Color("7fe08a"), Color("fff3c4")]
	var rockets: Array = []   # {p, v, top, col}
	var sparks: Array = []    # {p, v, life, max, col}
	var flashes: Array = []   # {p, life, col}: the bright pop at the centre of a burst

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func launch(from: Vector2, top_y: float) -> void:
		var col: Color = COLORS.pick_random()
		rockets.append({"p": from, "v": Vector2(randf_range(-60, 60), -randf_range(900, 1200)), "top": top_y, "col": col})

	func _burst(at: Vector2, col: Color) -> void:
		var n := int(90 * Game.fx_mult())
		flashes.append({"p": at, "life": 0.0, "col": col})
		var alt: Color = COLORS.pick_random()
		for i in n:
			var a := randf() * TAU
			var sp := randf_range(120, 420)
			sparks.append({"p": at, "v": Vector2(cos(a), sin(a)) * sp, "life": 0.0,
				"max": randf_range(0.9, 1.6), "col": col if i % 4 != 0 else alt})

	func _process(dt: float) -> void:
		for r in rockets.duplicate():
			var v: Vector2 = r.v
			var p: Vector2 = r.p
			v.y += 500.0 * dt
			p += v * dt
			r.v = v
			r.p = p
			if randf() < 0.7:
				sparks.append({"p": p, "v": Vector2(randf_range(-20, 20), randf_range(20, 60)), "life": 0.0, "max": 0.35, "col": Color(1, 0.9, 0.6)})
			if p.y <= float(r.top) or v.y > -120.0:
				_burst(p, r.col)
				rockets.erase(r)
		var keep: Array = []
		var damp := pow(0.25, dt)
		for s in sparks:
			var sv: Vector2 = s.v
			sv = sv * damp + Vector2(0, 160.0 * dt)
			s.v = sv
			s.p = (s.p as Vector2) + sv * dt
			s.life = float(s.life) + dt
			if float(s.life) < float(s.max):
				keep.append(s)
		sparks = keep
		for f in flashes.duplicate():
			f.life = float(f.life) + dt
			if float(f.life) > 0.25:
				flashes.erase(f)
		queue_redraw()

	func _draw() -> void:
		for r in rockets:
			draw_rect(Rect2(r.p - Vector2(3, 3), Vector2(6, 6)), Color(1, 0.95, 0.8))
		for s in sparks:
			var k: float = 1.0 - s.life / s.max
			var c: Color = s.col
			c.a = k
			var sz := 5.0 + 7.0 * k
			draw_rect(Rect2(s.p - Vector2(sz, sz) * 0.5 + Vector2(2, 2), Vector2(sz, sz)), Color(0.1, 0.05, 0.2, 0.35 * k))
			draw_rect(Rect2(s.p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), c)
		for f in flashes:
			var fk: float = 1.0 - float(f.life) / 0.25
			draw_circle(f.p, 30.0 + 90.0 * (1.0 - fk), Color(1, 0.97, 0.85, 0.55 * fk))

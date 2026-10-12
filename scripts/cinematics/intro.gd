class_name IntroScreen
extends Control
## Boot sequence before the title (~8.5 s, once per session, any key / button skips):
## a studio card, the Overbooked airliner roaring past through the clouds, then the logo
## slams in with a flash, sparkles, confetti and the announcer. Ends on the title screen
## with the menu music already rolling.

const SLAM := 6.0
const LENGTH := 8.6

static var played := false

var stage: CineStage
var plane: Node3D
var clouds: Array = []
var black: ColorRect
var card: VBoxContainer
var card_plane: TextureRect
var logo: TextureRect
var flash: ColorRect
var fx: Confetti
var sparkles: Control
var hint: Label
var t := 0.0
var _cues := {}
var _leaving := false
var _shake := 0.0


## Whether the boot intro should run (first boot of the session, not in dev/test runs).
static func should_play() -> bool:
	if played:
		return false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots") or a in ["--no-intro", "--bot", "--video", "--showcase", "--scene-shot", "--ai-flight"]:
			return false
	return true


func _ready() -> void:
	played = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black = ColorRect.new()
	black.color = Color("0b0d18")
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	_build_stage()
	# studio card
	card = VBoxContainer.new()
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_theme_constant_override("separation", 6)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	var who := UiKit.label("JEROEN NIJHUIS", 84, UiKit.CREAM, 0)
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(who)
	var pres := UiKit.label(tr("presents"), 40, UiKit.GOLD, 0)
	pres.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(pres)
	card.modulate.a = 0.0
	card_plane = UiKit.icon_rect("plane", 56)
	card_plane.modulate.a = 0.0
	add_child(card_plane)
	# logo + effects
	logo = TextureRect.new()
	logo.texture = load("res://assets/ui/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.visible = false
	add_child(logo)
	sparkles = Control.new()
	sparkles.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sparkles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sparkles.draw.connect(_draw_sparkles)
	add_child(sparkles)
	fx = Confetti.new()
	add_child(fx)
	flash = ColorRect.new()
	flash.color = Color(1, 1, 1, 0)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)
	hint = UiKit.label(tr("Press any key to skip"), 22, Color(1, 1, 1, 0.0), 6)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.offset_left = -480
	hint.offset_top = -50
	hint.offset_right = -24
	hint.offset_bottom = -16
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(hint)
	Audio.music("", 0.2)


func _build_stage() -> void:
	stage = CineStage.new()
	add_child(stage)
	stage.setup({"top": Color("3f86e0"), "horizon": Color("bfe3ff"), "ground": Color("8fc4f0"),
		"sun_color": Color("fff0d6"), "sun_energy": 1.35, "sun_rot": Vector3(-35, -120, 0), "fog": Color("cfe8ff")})
	stage.modulate.a = 0.0
	stage.env.fog_density = 0.0016
	plane = stage.airliner(false)
	# clouds: a soft floor far below plus puffs scattered along the flight path
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 46:
		var p := Vector3(rng.randf_range(-90, 90), rng.randf_range(-34, -26), rng.randf_range(-220, 120))
		clouds.append(stage.mesh(Models.cloud(i % 12), p, rng.randf() * TAU, rng.randf_range(3.0, 6.0)))
	for i in 26:
		# keep clear of the camera rig (x ~ 10..20) and the plane's lane
		var x := rng.randf_range(-60, -12) if rng.randf() < 0.55 else rng.randf_range(38, 70)
		var p2 := Vector3(x, rng.randf_range(-12, 14), rng.randf_range(-200, 110))
		clouds.append(stage.mesh(Models.cloud(i % 12 + 3), p2, rng.randf() * TAU, rng.randf_range(1.6, 3.4)))
	_place(2.4)


## Plane flight path and camera for time t (seconds since the intro started).
func _place(tt: float) -> void:
	var k := tt - 2.4
	var z := 70.0 - k * 36.0
	plane.position = Vector3(sin(k * 0.9) * 2.0, 2.0 + sin(k * 1.3) * 0.8, z)
	plane.rotation = Vector3(0.04 + sin(k * 0.7) * 0.03, sin(k * 0.5) * 0.06, sin(k * 0.9 + 0.6) * 0.16)
	# camera: low and to the side of the path, tracking the plane as it roars past
	var cam := Vector3(16.0 - k * 0.6, -1.5 + k * 0.5, -6.0 - k * 2.0)
	stage.camera.position = cam
	var aim := plane.position + Vector3(0, 3.0, -6.0)
	if tt > SLAM:
		# after the slam: drift up and watch it fly off into the sky
		aim = aim.lerp(plane.position + Vector3(0, 8.0, -40.0), clampf((tt - SLAM) / 2.0, 0.0, 1.0))
	stage.camera.look_at(aim, Vector3.UP)


func _cue(name: String, at: float) -> bool:
	if t >= at and not _cues.has(name):
		_cues[name] = true
		return true
	return false


func _process(dt: float) -> void:
	t += dt
	var k: float
	# --- studio card
	if _cue("card", 0.35):
		Audio.play("pop", -6.0, 0.0)
	k = clampf((t - 0.35) / 0.4, 0.0, 1.0) * (1.0 - clampf((t - 2.1) / 0.35, 0.0, 1.0))
	card.modulate.a = k
	card.position.y = (1.0 - clampf((t - 0.35) / 0.5, 0.0, 1.0)) * 18.0
	# a little plane draws a dotted line under the name
	var pk := clampf((t - 0.6) / 1.4, 0.0, 1.0)
	card_plane.modulate.a = k
	card_plane.position = Vector2(lerpf(size.x * 0.3, size.x * 0.7, _ease_io(pk)) - 28, size.y * 0.5 + 120 - sin(pk * PI) * 12.0)
	card_plane.rotation = cos(pk * PI) * -0.25
	if _cue("card_whoosh", 0.65):
		Audio.play("dash", -10.0, 0.0)
	sparkles.queue_redraw()
	# --- flyby
	if _cue("roar", 2.3):
		Audio.play("takeoff", -6.0, 0.0)
	if _cue("whoosh", 3.9):
		Audio.play("whoosh_big", -2.0, 0.0)
	stage.modulate.a = clampf((t - 2.3) / 0.6, 0.0, 1.0)
	if t >= 2.3:
		_place(t)
		for c in clouds:
			c.position.z += dt * 6.0
	# --- logo slam
	if _cue("sting", SLAM - 0.32):
		Audio.director.jingle("intro_logo", -2.0)
	if _cue("slam", SLAM):
		_slam()
	if _cue("voice", SLAM + 0.45):
		Audio.voice("title")
		TitleScreen._voiced = true
	if _cue("music", SLAM + 0.9):
		Audio.music("menu", 1.6)
	if logo.visible:
		var lt := t - SLAM
		var s := 1.0
		if lt < 0.16:
			s = lerpf(3.2, 0.92, lt / 0.16)
		else:
			s = 1.0 + (0.92 - 1.0) * exp(-(lt - 0.16) * 9.0) * cos((lt - 0.16) * 22.0)
		logo.scale = Vector2.ONE * s * (1.0 + sin(t * 2.2) * 0.01)
		logo.rotation = sin(t * 1.1) * 0.02
		logo.modulate.a = clampf(lt / 0.08, 0.0, 1.0)
	flash.color.a = maxf(0.0, flash.color.a - dt * 2.6)
	_shake = maxf(0.0, _shake - dt * 2.5)
	var amt := _shake * _shake * float(Game.settings.get("shake", 1.0)) * 28.0
	position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * amt
	hint.label_settings.font_color.a = clampf((t - 1.0) / 0.5, 0.0, 0.45) * (1.0 - clampf((t - SLAM) / 0.3, 0.0, 1.0))
	if t >= LENGTH:
		_leave()


func _slam() -> void:
	var lh := minf(size.y * 0.5, 792.0)
	var lw := minf(lh * 1402.0 / 792.0, size.x * 0.9)
	lh = lw * 792.0 / 1402.0
	logo.size = Vector2(lw, lh)
	logo.position = Vector2((size.x - lw) * 0.5, size.y * 0.42 - lh * 0.5)
	logo.pivot_offset = logo.size * 0.5
	logo.visible = true
	flash.color.a = 0.85 * float(Game.settings.get("flash", 1.0))
	_shake = 1.0
	var c := logo.position + logo.size * 0.5
	fx.sparkle(c, 18, lw * 0.45, Color("fff3c4"))
	fx.burst(Vector2(0, size.y), 70, Vector2(1, -1.3).normalized(), 0.45, 1500.0)
	fx.burst(Vector2(size.x, size.y), 70, Vector2(-1, -1.3).normalized(), 0.45, 1500.0)
	Audio.play("confetti", -6.0, 0.0)


func _draw_sparkles() -> void:
	# studio card: the little plane's dotted contrail
	if card.modulate.a > 0.01 and t > 0.6:
		var y := card_plane.position.y + 30.0
		var x := size.x * 0.3
		while x < card_plane.position.x - 6.0:
			var yy := y - sin(clampf((x - size.x * 0.3) / (size.x * 0.4), 0.0, 1.0) * PI) * 12.0
			sparkles.draw_rect(Rect2(x, yy, 10, 4), Color(UiKit.GOLD, 0.8 * card.modulate.a))
			x += 22.0
	if not logo.visible:
		return
	var r := Rect2(logo.position, logo.size)
	var grow := clampf((t - SLAM) / 0.4, 0.0, 1.0)
	for i in 16:
		var h := fposmod(sin(i * 91.7) * 4375.85, 1.0)
		var h2 := fposmod(sin(i * 37.3 + 2.0) * 9123.1, 1.0)
		var ph := fposmod(t / (1.2 + h * 1.4) + h2, 1.0)
		var kk := sin(ph * PI)
		if kk <= 0.05:
			continue
		var ang := TAU * (i / 16.0) + h * 0.4
		var p := r.get_center() + Vector2(cos(ang) * r.size.x * (0.38 + h2 * 0.14), sin(ang) * r.size.y * (0.38 + h * 0.14)) * grow
		var s := (9.0 + h * 15.0) * kk
		Confetti.star4(sparkles, p, s + 3.0, Color(UiKit.INK, 0.5 * kk))
		Confetti.star4(sparkles, p, s, Color(1, 0.97, 0.8, kk))


func _ease_io(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


func _input(event: InputEvent) -> void:
	if t < 0.25 or _leaving:
		return
	var pressed := false
	if event is InputEventKey and event.pressed and not event.echo:
		pressed = true
	elif event is InputEventJoypadButton and event.pressed:
		pressed = true
	elif event is InputEventMouseButton and event.pressed:
		pressed = true
	if pressed:
		get_viewport().set_input_as_handled()
		Audio.director.stop_sting()
		if not _cues.has("music"):
			Audio.music("menu", 0.8)
		_leave()


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	var m := get_parent()
	if m and m.has_method("goto"):
		m.goto("title")

class_name TitleScreen
extends Control
## Title: orbiting cabin diorama, the bobbing logo with sparkles and a small
## vertical menu. The device that presses GRAB on Play becomes player 1.

# i18n-const: ITEMS
const ITEMS := [
	["play", "Campaign", "plane"], ["modes", "Endless & Daily", "storm"], ["locker", "Crew Locker", "crown"],
	["hangar", "Hangar", "trolley"], ["logbook", "Logbook", "star"], ["settings", "Settings", "gear"], ["quit", "Quit", "bye"],
]

static var _voiced := false
static var _last_sel := 0

var backdrop: Backdrop
var logo: TextureRect
var sparkles: Control
var menu: VBoxContainer
var buttons: Array = []
var cursor: TextureRect
var sel := 0
var t := 0.0
var _intro := 0.0
var _cooldown := 0.2


func _ready() -> void:
	sel = _last_sel
	backdrop = Backdrop.new()
	add_child(backdrop)
	# soft gradient so the menu reads over the busy diorama
	var grad := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.04, 0.12, 0.0))
	g.set_color(1, Color(0.03, 0.04, 0.12, 0.7))
	g.add_point(0.45, Color(0.03, 0.04, 0.12, 0.05))
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	grad.texture = gt
	grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	grad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(grad)
	logo = TextureRect.new()
	logo.texture = load("res://assets/ui/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logo)
	sparkles = Control.new()
	sparkles.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sparkles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sparkles.draw.connect(_draw_sparkles)
	add_child(sparkles)
	menu = VBoxContainer.new()
	menu.add_theme_constant_override("separation", 8)
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(menu)
	for it in ITEMS:
		var b := PanelContainer.new()
		b.custom_minimum_size = Vector2(420, 0)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var h := HBoxContainer.new()
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_theme_constant_override("separation", 14)
		b.add_child(h)
		var ic := UiKit.icon_rect(it[2], 36)
		h.add_child(ic)
		var l := UiKit.label(tr(it[1]).to_upper(), 34, Color.WHITE, 8)
		h.add_child(l)
		menu.add_child(b)
		buttons.append({"node": b, "label": l, "icon": ic})
	cursor = UiKit.icon_rect("plane", 64)
	add_child(cursor)
	var hints := UiKit.hint_bar([[["@u", "@d"], tr("Choose")], [UiKit.action_keys("grab"), tr("Select")]], 22)
	hints.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hints.offset_top = -100
	hints.offset_bottom = -60
	hints.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hints.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(hints)
	var credits := UiKit.label(tr("A game by Jeroen Nijhuis   -   Made with Godot   -   Voices & music made with ElevenLabs"), 20, Color(1, 1, 1, 0.5), 6)
	credits.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	credits.offset_top = -40
	credits.offset_bottom = -12
	credits.grow_horizontal = Control.GROW_DIRECTION_BOTH
	credits.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(credits)
	var ver := UiKit.label("v1.0", 20, Color(1, 1, 1, 0.35), 6)
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.offset_left = -90
	ver.offset_top = -40
	add_child(ver)
	_refresh()
	resized.connect(_layout)
	_layout()
	Audio.music("menu")
	if not _voiced:
		_voiced = true
		get_tree().create_timer(0.6).timeout.connect(func(): Audio.voice("title"))


func _layout() -> void:
	# logo takes the upper ~58%, the menu sits underneath
	var lh := minf(size.y * 0.44, 792.0)
	var lw := minf(lh * 1402.0 / 792.0, size.x * 0.9)
	lh = lw * 792.0 / 1402.0
	logo.size = Vector2(lw, lh)
	logo.position = Vector2((size.x - lw) * 0.5, size.y * 0.035)
	logo.pivot_offset = logo.size * 0.5
	menu.reset_size()
	menu.position = Vector2((size.x - menu.size.x) * 0.5, logo.position.y + lh + size.y * 0.02)


func _refresh() -> void:
	for i in buttons.size():
		var b: Dictionary = buttons[i]
		var on := i == sel
		var sb := UiKit.box(UiKit.GOLD if on else Color(0.06, 0.08, 0.16, 0.72), 22, Color("c99a1e") if on else Color(1, 1, 1, 0.18), 3, 24)
		sb.border_width_bottom = 9 if on else 4
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		b.node.add_theme_stylebox_override("panel", sb)
		b.label.label_settings.font_color = UiKit.INK if on else Color(1, 1, 1, 0.85)
		b.label.label_settings.outline_size = 0 if on else 10
		b.icon.modulate = Color.WHITE if on else Color(1, 1, 1, 0.6)


func _process(dt: float) -> void:
	t += dt
	_intro = minf(1.0, _intro + dt * 1.6)
	_cooldown -= dt
	# logo: pop in, then a gentle bob and tilt
	var pop := _back(_intro)
	logo.scale = Vector2.ONE * (pop * (1.0 + sin(t * 2.2) * 0.012))
	logo.rotation = sin(t * 1.1) * 0.022
	logo.position.y = size.y * 0.035 + sin(t * 1.6) * 10.0
	sparkles.queue_redraw()
	# menu buttons
	for i in buttons.size():
		var n: Control = buttons[i].node
		n.pivot_offset = n.size * 0.5
		var target := 1.06 if i == sel else 1.0
		n.scale = n.scale.lerp(Vector2.ONE * target, dt * 14.0)
		var appear := clampf((t - 0.35 - i * 0.08) / 0.3, 0.0, 1.0)
		n.modulate.a = appear
	var sb: Control = buttons[sel].node
	var goal := sb.global_position + Vector2(-86 - 6.0 * sin(t * 6.0), sb.size.y * 0.5 - 32)
	cursor.position = cursor.position.lerp(goal, minf(1.0, dt * 16.0)) if t > 0.1 else goal
	cursor.rotation = sin(t * 3.0) * 0.08
	cursor.modulate.a = clampf((t - 0.5) / 0.3, 0.0, 1.0)
	if _cooldown > 0.0:
		return
	var nav := InputHub.any_nav()
	if nav.y != 0:
		sel = wrapi(sel + nav.y, 0, buttons.size())
		_last_sel = sel
		Audio.play("ui_move", -6.0, 0.0)
		_refresh()
		var n2: Control = buttons[sel].node
		n2.scale = Vector2.ONE * 1.22
	var d := InputHub.any_pressed("grab")
	if d != "":
		var n3: Control = buttons[sel].node
		n3.scale = Vector2.ONE * 0.9
		match ITEMS[sel][0]:
			"play", "modes":
				Audio.play("ui_confirm", -2.0, 0.0)
				Game.players = []
				Game.add_player(d)
				Game.custom_level = {}
				Game.after_join = "map" if ITEMS[sel][0] == "play" else "modes"
				get_parent().goto("join")
			"locker", "hangar", "logbook":
				Audio.play("ui_confirm", -2.0, 0.0)
				get_parent().goto(ITEMS[sel][0])
			"settings":
				Audio.play("ui_confirm", -2.0, 0.0)
				get_parent().goto("settings")
			"quit":
				Audio.play("ui_back", -2.0, 0.0)
				get_tree().quit()
	elif InputHub.any_pressed("back") != "" and sel != ITEMS.size() - 1:
		sel = ITEMS.size() - 1
		Audio.play("ui_back", -6.0, 0.0)
		_refresh()


func _back(x: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)


func _draw_sparkles() -> void:
	# twinkling 4-point stars scattered around the logo
	var r := Rect2(logo.position, logo.size)
	for i in 14:
		var h := fposmod(sin(i * 91.7) * 4375.85, 1.0)
		var h2 := fposmod(sin(i * 37.3 + 2.0) * 9123.1, 1.0)
		var period := 1.6 + h * 1.8
		var ph := fposmod(t / period + h2, 1.0)
		var k := sin(ph * PI)
		if k <= 0.05:
			continue
		# positions hug the logo outline
		var ang := TAU * (i / 14.0) + h * 0.4
		var p := r.get_center() + Vector2(cos(ang) * r.size.x * (0.36 + h2 * 0.12), sin(ang) * r.size.y * (0.36 + h * 0.12))
		p.y += sin(t * 1.6) * 10.0
		var s := (8.0 + h * 14.0) * k * _intro
		Confetti.star4(sparkles, p, s + 3.0, Color(UiKit.INK, 0.5 * k))
		Confetti.star4(sparkles, p, s, Color(1, 0.97, 0.8, k))

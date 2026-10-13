class_name Hud
extends CanvasLayer
## In-flight HUD drawn at full resolution over the pixel viewport.
## Top-left: order tickets. Top-right: route progress, timer, tips, stars, cabin mood.

## Translated when shown; GRAB / USE become the (translated) action names on the player chips.
# i18n-const: TIPS
const TIPS := {
	"boarding": [
		"Passengers stuck in the aisle need help: GRAB their bag, then GRAB a bin with space.",
		"Bins full? Carry bags to an emptier bin or the crew closet in the galley.",
		"Hold a direction into someone to squeeze past them.",
	],
	"prep": [
		"Hold USE on the boarding door to close it.",
		"GRAB open overhead bins to slam them shut.",
		"Park the trolley on the yellow dock in the galley.",
	],
	"cruise": [
		"GRAB drinks, snacks or blankets in the galley, then GRAB the passenger's row to serve.",
		"Coffee: GRAB the machine to brew, GRAB again to take the cup.",
		"Burgers: heat a tray in the oven, and take it out before it burns!",
		"GRAB the trolley to push it. Hold USE on a row to serve straight from it.",
		"The trolley blocks the aisle! Passengers who need the toilet get furious.",
		"Hold USE on call bells and crying babies.",
		"Dirty lavatory? Hold USE on it to clean. Spills: hold USE to mop.",
		"Serve quickly in a row to build a tip combo!",
		"Tap USE while carrying something to THROW it. Passengers who want it will catch it!",
		"Gold-star VIPs tip double, but they won't wait long.",
	],
	"descent": [
		"Collect all trash, dock the trolley and get everyone seated before touchdown!",
	],
	"taxi": [
		"Hold USE on the blue safety-demo spots in the aisle.",
		"Hold USE on rows with seatbelt / tray / phone icons to fix them.",
	],
	"crew_seats": ["Stand on a yellow jump seat, or you'll be flung down the aisle!"],
	"landing_seats": ["Stand on a yellow jump seat, or you'll be flung down the aisle!"],
	"taxi_in": ["Hold USE on passengers standing up too early to sit them back down."],
	"deplane": [
		"Hold USE on the door to open it. Stand near the door to wave goodbye (+tips).",
		"Grab items left on seats and bring them to their owners before they leave!",
		"Someone is fast asleep: hold USE on their row to wake them.",
	],
}
const MAX_TICKETS := 7
const BG := Color(0.06, 0.08, 0.15, 0.86)

var flight: Flight
var root: Control
var tickets_box: HBoxContainer
var tickets: Array = []
var route: RouteBar
var timer_label: Label
var phase_label: Label
var _phase_fit := ""
var tips_label: Label
var combo_label: Label
var stars_bar: Control
var mood_fill: ColorRect
var mood_bar: ColorRect
var mood_face: TextureRect
var banner_box: VBoxContainer
var banner_title: Label
var banner_sub: Label
var checklist_box: VBoxContainer
var checklist_panel: PanelContainer
var pause_panel: PanelContainer
var pause_items: Array = []
var pause_sel := 0
var tip_label: Label
var _tip_t := 0.0
var _tip_i := 0
var _tip_scale := 1.0
var _shown_tips := 0.0
var cards: RequestCards
var players_box: HBoxContainer
var objective_panel: PanelContainer
var objective_label: Label
var vignette: TextureRect
var mood_label: Label
var _mood_warned := false
var modern: HudModern
var status_panels: Control
var top_left: Control
var _obj_t := 0.0          # time since the objective text changed (toast / fade objective modes)
var _obj_seen := 0.0


static func font(size: int, outline := 8) -> LabelSettings:
	var ls := LabelSettings.new()
	ls.font = load("res://assets/fonts/PixelifySans.ttf")
	ls.font_size = size
	ls.outline_size = outline
	ls.outline_color = Color("101426")
	return ls


static func panel_style(bg := BG, border := Color(1, 1, 1, 0.14), radius := 18) -> StyleBoxFlat:
	if Game.settings.get("high_contrast", false):
		bg = Color(0.0, 0.0, 0.04, 1.0)
		if border.a < 0.5:
			border = Color(1, 1, 1, 0.9)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(0, 0, 0, 0.3)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 4)
	return sb


static func card_style(bg := Color("f6f4ee"), radius := 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	cards = RequestCards.new()
	cards.flight = flight
	root.add_child(cards)

	# ---- top-left: order tickets
	var tl := VBoxContainer.new()
	top_left = tl
	tl.position = Vector2(24, 20)
	tl.add_theme_constant_override("separation", 12)
	root.add_child(tl)
	tickets_box = HBoxContainer.new()
	tickets_box.add_theme_constant_override("separation", 10)
	tl.add_child(tickets_box)
	for i in MAX_TICKETS:
		tickets.append(_make_ticket())
	checklist_panel = PanelContainer.new()
	checklist_panel.add_theme_stylebox_override("panel", panel_style())
	checklist_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tl.add_child(checklist_panel)
	checklist_box = VBoxContainer.new()
	checklist_panel.add_child(checklist_box)

	# ---- top-right: route + timer, tips + stars, mood
	var tr := VBoxContainer.new()
	status_panels = tr
	tr.anchor_left = 1.0
	tr.anchor_right = 1.0
	tr.offset_left = -560
	tr.offset_right = -24
	tr.offset_top = 20
	tr.add_theme_constant_override("separation", 10)
	root.add_child(tr)
	var rp := PanelContainer.new()
	rp.add_theme_stylebox_override("panel", panel_style())
	tr.add_child(rp)
	var rh := HBoxContainer.new()
	rh.add_theme_constant_override("separation", 18)
	rp.add_child(rh)
	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rh.add_child(rv)
	route = RouteBar.new()
	route.flight = flight
	route.custom_minimum_size = Vector2(330, 34)
	rv.add_child(route)
	phase_label = _label(rv, "", 24, 6)
	phase_label.label_settings.font_color = Color("ffd76a")
	phase_label.clip_text = true  # long (translated) objectives shrink to fit the route panel
	var sep := ColorRect.new()
	sep.color = Color(1, 1, 1, 0.15)
	sep.custom_minimum_size = Vector2(3, 0)
	rh.add_child(sep)
	var clock := HBoxContainer.new()
	clock.add_theme_constant_override("separation", 8)
	rh.add_child(clock)
	var ci := ClockIcon.new()
	ci.custom_minimum_size = Vector2(36, 36)
	ci.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	clock.add_child(ci)
	timer_label = _label(clock, "0:00", 44, 8)
	timer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var sp := PanelContainer.new()
	sp.add_theme_stylebox_override("panel", panel_style())
	tr.add_child(sp)
	var sv := VBoxContainer.new()
	sp.add_child(sv)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 10)
	sv.add_child(th)
	var coin := TextureRect.new()
	coin.texture = Icons.tex("coin", 4)
	coin.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	coin.custom_minimum_size = Vector2(48, 48)
	coin.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	th.add_child(coin)
	tips_label = _label(th, "$0", 46)
	tips_label.pivot_offset = Vector2(0, 28)
	combo_label = _label(th, "", 30)
	combo_label.label_settings.font_color = Color("ff9ac8")
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(fill)
	mood_face = TextureRect.new()
	mood_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mood_face.custom_minimum_size = Vector2(44, 44)
	mood_face.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	mood_label = _label(th, tr("MOOD"), 20, 5)
	mood_label.label_settings.font_color = Color("cfd8ff")
	mood_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(mood_face)
	mood_bar = ColorRect.new()
	mood_bar.color = Color("232842")
	mood_bar.custom_minimum_size = Vector2(130, 16)
	mood_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(mood_bar)
	mood_fill = ColorRect.new()
	mood_bar.add_child(mood_fill)
	stars_bar = StarBar.new()
	stars_bar.flight = flight
	stars_bar.custom_minimum_size = Vector2(300, 44)
	sv.add_child(stars_bar)

	# ---- banner
	# objective pill (bottom centre) + critical-mood vignette
	objective_panel = PanelContainer.new()
	objective_panel.add_theme_stylebox_override("panel", panel_style(Color(0.06, 0.08, 0.15, 0.88), Color("ffd76a"), 22))
	objective_panel.anchor_left = 0.5
	objective_panel.anchor_right = 0.5
	objective_panel.anchor_top = 1.0
	objective_panel.anchor_bottom = 1.0
	objective_panel.offset_top = -200
	objective_panel.offset_bottom = -146
	objective_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	root.add_child(objective_panel)
	objective_label = _label(objective_panel, "", 30, 6)
	objective_label.label_settings.font_color = Color("fff3c4")
	objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vignette = TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 1.05)
	var gg := Gradient.new()
	gg.set_color(0, Color(1, 0, 0, 0))
	gg.set_color(1, Color(0.9, 0.05, 0.05, 0.55))
	gg.add_point(0.6, Color(1, 0, 0, 0))
	gt.gradient = gg
	vignette.texture = gt
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.modulate.a = 0.0
	root.add_child(vignette)
	root.move_child(vignette, 0)

	banner_box = VBoxContainer.new()
	banner_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	banner_box.offset_top = 190
	banner_box.offset_left = -700
	banner_box.offset_right = 700
	banner_box.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(banner_box)
	banner_title = _label(banner_box, "", 96, 18)
	banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_title.label_settings.font_color = Color("ffd76a")
	banner_sub = _label(banner_box, "", 36, 10)
	banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_box.modulate.a = 0.0
	banner_box.pivot_offset = Vector2(700, 60)

	# ---- bottom: tips + player chips
	tip_label = Label.new()
	tip_label.label_settings = font(24, 6)
	tip_label.label_settings.font_color = Color("d6ecff")
	tip_label.anchor_top = 1.0
	tip_label.anchor_bottom = 1.0
	tip_label.anchor_left = 0.5
	tip_label.anchor_right = 0.5
	tip_label.offset_top = -136
	tip_label.offset_bottom = -100
	tip_label.offset_left = -900
	tip_label.offset_right = 900
	tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(tip_label)
	players_box = HBoxContainer.new()
	players_box.anchor_top = 1.0
	players_box.anchor_bottom = 1.0
	players_box.anchor_left = 0.5
	players_box.anchor_right = 0.5
	players_box.offset_top = -88
	players_box.offset_left = -800
	players_box.offset_right = 800
	players_box.alignment = BoxContainer.ALIGNMENT_CENTER
	players_box.add_theme_constant_override("separation", 20)
	root.add_child(players_box)
	for a in flight.attendants:
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", panel_style(Color(0.06, 0.08, 0.15, 0.78), a.color, 14))
		players_box.add_child(pc)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		pc.add_child(row)
		var t := _label(row, tr(Game.PLAYER_NAMES[a.index]) + "  ", 22, 6)
		t.label_settings.font_color = a.color.lightened(0.4)
		if CrewAI.is_ai(a):
			var tag := CrewAI.ui_tag(CrewAI.skill_of(a.device), 18)
			tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(tag)
			continue
		for act in [["grab", tr("grab")], ["use", tr("use")], ["dash", tr("dash")]]:
			var kc := UiKit.keycap(InputHub.hint(a.device, act[0]), 20)
			kc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(kc)
			var al := _label(row, act[1] + "  ", 20, 5)
			al.label_settings.font_color = Color(1, 1, 1, 0.85)

	if Game.settings.get("control_hints", "auto") == "never" or HudModern.dock_on():
		players_box.modulate.a = 0.0
	modern = HudModern.new()
	modern.hud = self
	modern.flight = flight
	root.add_child(modern)
	_build_pause()
	get_viewport().size_changed.connect(_fit_root)
	apply_scale()


func _make_ticket() -> Dictionary:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", panel_style(BG, Color(1, 1, 1, 0.14), 16))
	pc.visible = false
	tickets_box.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	v.add_child(h)
	var face_card := PanelContainer.new()
	face_card.add_theme_stylebox_override("panel", card_style(Color("dfe9f7")))
	h.add_child(face_card)
	var face := TextureRect.new()
	face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	face.custom_minimum_size = Vector2(52, 52)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face_card.add_child(face)
	var icon_card := PanelContainer.new()
	icon_card.add_theme_stylebox_override("panel", card_style())
	h.add_child(icon_card)
	var icon := TextureRect.new()
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(52, 52)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_card.add_child(icon)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 6)
	v.add_child(bh)
	var row_l := Label.new()
	row_l.label_settings = font(18, 4)
	row_l.label_settings.font_color = Color("cfd8ff")
	row_l.custom_minimum_size = Vector2(34, 0)
	bh.add_child(row_l)
	var bar_bg := ColorRect.new()
	bar_bg.color = Color("232842")
	bar_bg.custom_minimum_size = Vector2(0, 10)
	bar_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bh.add_child(bar_bg)
	var bar := ColorRect.new()
	bar_bg.add_child(bar)
	return {"panel": pc, "face": face, "icon": icon, "bar_bg": bar_bg, "bar": bar, "row": row_l}


func _label(parent: Node, text: String, size: int, outline := 8) -> Label:
	var l := Label.new()
	l.text = text
	l.label_settings = font(size, outline)
	parent.add_child(l)
	return l


var _banner_tw: Tween


func banner(title: String, sub: String) -> void:
	banner_title.text = title
	banner_sub.text = sub
	if _banner_tw:
		_banner_tw.kill()
	var slim := HudModern.ui("banners") != "big"
	# slim banners: a smaller headline tucked under the top bar instead of a giant title over the cabin
	banner_title.label_settings.font_size = 50 if slim else 96
	banner_title.label_settings.outline_size = 12 if slim else 18
	banner_sub.label_settings.font_size = 24 if slim else 36
	banner_sub.label_settings.outline_size = 8 if slim else 10
	banner_box.offset_top = banner_box.offset_top if slim else 190.0
	banner_box.visible = not (slim and HudModern.dock_on())  # the dock shows it instead
	_banner_tw = create_tween()
	banner_box.scale = Vector2(1.25, 1.25) if slim else Vector2(1.6, 1.6)
	_banner_tw.tween_property(banner_box, "modulate:a", 1.0, 0.15)
	_banner_tw.parallel().tween_property(banner_box, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tw.tween_interval(1.3 if slim else 1.8)
	_banner_tw.tween_property(banner_box, "modulate:a", 0.0, 0.35)


func bump_tips() -> void:
	_tip_scale = 1.35


## Coins arc from a screen point into the tip counter.
func fly_coins(from: Vector2, count: int) -> void:
	if from == Vector2.ZERO:
		return
	var to := tips_label.get_global_rect().get_center() - Vector2(40, 0)
	if modern and modern.coin_target() != Vector2.INF:
		to = modern.coin_target() - Vector2(30, 0)
	for i in count:
		var c := TextureRect.new()
		c.texture = Icons.tex("coin", 3)
		c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		c.size = Vector2(36, 36)
		c.position = from + Vector2(randf_range(-30, 30), randf_range(-20, 10))
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(c)
		var mid := (c.position + to) * 0.5 + Vector2(randf_range(-120, 120), -180)
		var tw := c.create_tween()
		var start := c.position
		tw.tween_method(func(k: float):
			var a := start.lerp(mid, k)
			var b := mid.lerp(to, k)
			c.position = a.lerp(b, k)
			c.scale = Vector2.ONE * lerpf(1.2, 0.7, k), 0.0, 1.0, 0.55 + i * 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func():
			Audio.play("coin", -14.0, 0.2, 0.02)
			c.queue_free())


var _flash_rect: ColorRect


## HUD size setting: scale the whole HUD layer, keeping it full-screen.
func apply_scale() -> void:
	var k: float = clampf(float(Game.settings.get("hud_scale", 1.0)), 0.7, 1.5)
	scale = Vector2(k, k)
	_fit_root()


func _fit_root() -> void:
	if root == null:
		return
	root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	root.position = Vector2.ZERO
	root.size = get_viewport().get_visible_rect().size / scale.x


func flash(col: Color) -> void:
	col.a *= float(Game.settings.get("flash", 1.0))
	if _flash_rect == null:
		_flash_rect = ColorRect.new()
		_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(_flash_rect)
		root.move_child(_flash_rect, 0)
	_flash_rect.color = col
	var tw := create_tween()
	tw.tween_property(_flash_rect, "color:a", 0.0, 0.45)


func star_reached(n: int) -> void:
	Audio.play("star", 0.0, 0.0)
	flash(Color(1, 0.9, 0.4, 0.15))
	var l := _label(root, I18n.tn("%d STAR!", "%d STARS!", n) % n, 72, 14)
	l.label_settings.font_color = Color("ffd76a")
	l.position = Vector2(root.size.x * 0.5 - 300, 260)
	l.size = Vector2(600, 90)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.pivot_offset = Vector2(300, 45)
	l.scale = Vector2.ONE * 2.0
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)


func combo(n: int) -> void:
	combo_label.text = "x%d!" % n
	combo_label.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.8)
	tw.tween_property(combo_label, "modulate:a", 0.0, 0.5)


func _process(dt: float) -> void:
	if pause_panel.visible:
		_pause_input()
	elif InputHub.any_pressed("pause") != "" and flight.phase not in ["intro", "done", "failed"]:
		toggle_pause()
	_update_tip(dt)
	_update_tickets()
	_update_objective()
	_update_prompts()
	_shown_tips = move_toward(_shown_tips, flight.tips, maxf(1.0, absf(flight.tips - _shown_tips) * dt * 8.0))
	tips_label.text = "$%d" % int(_shown_tips)
	_tip_scale = move_toward(_tip_scale, 1.0, dt * 3.0)
	tips_label.scale = Vector2.ONE * _tip_scale
	var names := {
		"intro": tr("Welcome aboard"), "boarding": tr("Boarding"), "prep": tr("Pushback prep"),
		"taxi": tr("Taxiing"), "crew_seats": tr("Crew, seats!"), "takeoff": tr("Taking off"),
		"cruise": tr("In-flight service"), "descent": tr("Descent"), "landing_seats": tr("Seats for landing"),
		"landing": tr("Landing"), "taxi_in": tr("Taxi to gate"), "deplane": tr("Deplaning"),
		"done": tr("Arrived"), "failed": tr("Diverted!"),
	}
	phase_label.text = names.get(flight.phase, flight.phase)
	if flight.phase == "cruise":
		# event / act names stay English in Events (they're compared elsewhere): translate here
		var ev: String = flight.events.event_label
		phase_label.text = tr(ev) if ev != "" else (tr(flight.events.act_name) if flight.events.act_name != "" else phase_label.text)
	var t_left := 0.0
	var warn := false
	match flight.phase:
		"boarding", "prep":
			t_left = flight.departure_slot - flight.flight_time
			phase_label.text = (tr("%s  -  departs in") if t_left > 0 else tr("%s  -  DELAYED")) % phase_label.text
			warn = t_left < 10
		"cruise":
			t_left = flight.lvl.cruise_time - flight.phase_time + 25.0
		"descent":
			t_left = 25.0 - flight.phase_time
			warn = true
		"crew_seats", "landing_seats":
			t_left = 5.0 - flight.phase_time
			warn = true
		"taxi", "taxi_in", "takeoff", "landing":
			t_left = flight.airport.time_left()
			if flight._holding:
				phase_label.text = tr("HOLDING - finish the checks!")
				t_left = 0.0
				warn = true
		"deplane":
			t_left = 90.0 - flight.phase_time
	timer_label.text = _fmt(absf(t_left))
	if phase_label.text != _phase_fit:
		_phase_fit = phase_label.text
		var pf: Font = phase_label.label_settings.font
		var fs := 24
		while fs > 15 and pf.get_string_size(_phase_fit, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 330.0:
			fs -= 1
		phase_label.label_settings.font_size = fs
	timer_label.label_settings.font_color = Color("ff7a6a") if warn else Color.WHITE
	# checklist
	var show_check := flight.phase in ["prep", "descent", "taxi", "deplane"]
	checklist_panel.visible = show_check
	if show_check:
		var items: Array = flight.checklist
		while checklist_box.get_child_count() < items.size():
			_label(checklist_box, "", 26, 6)
		for i in checklist_box.get_child_count():
			var l: Label = checklist_box.get_child(i)
			l.visible = i < items.size()
			if i < items.size():
				var ok: bool = items[i][1]
				l.text = ("[x] " if ok else "[ ] ") + items[i][0]
				l.label_settings.font_color = Color("7fe08a") if ok else Color("ffffff")
	# mood
	var a := flight.anger / 100.0
	mood_fill.size = Vector2(mood_bar.size.x * a, mood_bar.size.y)
	mood_fill.color = Color("5ccb6b").lerp(Color("f7c843"), clampf(a * 2.0, 0.0, 1.0)).lerp(Color("e8433f"), clampf(a * 2.0 - 1.0, 0.0, 1.0))
	if a > 0.75:
		mood_fill.color = mood_fill.color.lerp(Color.WHITE, (sin(Time.get_ticks_msec() * 0.02) + 1.0) * 0.2)
	mood_face.texture = Icons.tex("heart" if a < 0.3 else ("question" if a < 0.6 else "angry"), 3)
	mood_label.text = tr("HAPPY") if a < 0.3 else (tr("GRUMPY") if a < 0.7 else tr("FURIOUS!"))
	mood_label.label_settings.font_color = Color("7fe08a") if a < 0.3 else (Color("f7c843") if a < 0.7 else Color("ff6a5a"))
	_apply_layout()


## Show / hide the classic HUD blocks according to the Interface settings.
func _apply_layout() -> void:
	status_panels.visible = HudModern.ui("status") == "panels"
	tickets_box.visible = HudModern.ui("orders") == "tickets"
	if HudModern.ui("checklist") != "panel":
		checklist_panel.visible = false
	tip_label.visible = tip_label.visible and HudModern.ui("objective") in ["pill"]
	top_left.position = Vector2(24, 20)
	# slim banners sit just under the top bar (and under its one-line checklist)
	if HudModern.ui("banners") != "big" and modern:
		var y := 24.0
		if modern.capsule.visible:
			y = modern.capsule.position.y + modern.capsule.size.y + 10.0
			if modern.cap_check.visible:
				y += 34.0
		banner_box.offset_top = y


func _update_tickets() -> void:
	var reqs: Array = []
	for p in flight.passengers:
		if not p.request.is_empty():
			reqs.append(p)
	reqs.sort_custom(func(x, y): return x.request.time / x.request.total < y.request.time / y.request.total)
	for i in MAX_TICKETS:
		var tk: Dictionary = tickets[i]
		var pc: PanelContainer = tk.panel
		if i >= reqs.size():
			pc.visible = false
			continue
		var p: Passenger = reqs[i]
		pc.visible = true
		tk.face.texture = Icons.portrait(p.look)
		tk.icon.texture = Icons.tex(Passenger.ICON.get(p.request.type, p.request.type), 4)
		tk.row.text = "R%d" % (p.seat.row + 1)
		var f: float = clampf(p.request.time / p.request.total, 0.0, 1.0)
		var bar: ColorRect = tk.bar
		bar.size = Vector2(tk.bar_bg.size.x * f, tk.bar_bg.size.y)
		bar.color = RequestCards.patience_color(f)
		var urgent := f < 0.25
		pc.modulate = Color(1, 0.75, 0.75) if urgent and int(Time.get_ticks_msec() / 250) % 2 == 0 else Color.WHITE
		var vip: bool = p.is_vip
		if pc.get_meta("vip", false) != vip:
			pc.set_meta("vip", vip)
			pc.add_theme_stylebox_override("panel", panel_style(BG, Color("ffd76a") if vip else Color(1, 1, 1, 0.14), 16))


func _update_tip(dt: float) -> void:
	if flight.tutorial:
		tip_label.text = ""
		return
	var list: Array = TIPS.get(flight.phase, []).filter(func(t): return flight.meals_available() or not "urger" in t)
	if flight.phase == "deplane" and _tip_t > 0.0 and tip_label.text == "":
		_tip_t = 0.0
	if list.is_empty():
		tip_label.text = ""
		return
	_tip_t -= dt
	if _tip_t <= 0.0:
		_tip_t = 7.0
		_tip_i += 1
		# GRAB / USE in tips refer to the action names on the player chips at the bottom
		var tip: String = I18n.keyed(tr(list[_tip_i % list.size()]), tr("grab").to_upper(), tr("use").to_upper())
		tip_label.text = tr("TIP: %s") % tip
		tip_label.modulate.a = 0.0
		create_tween().tween_property(tip_label, "modulate:a", 1.0, 0.4)


func _fmt(t: float) -> String:
	t = maxf(0.0, t)
	return "%d:%02d" % [int(t) / 60, int(t) % 60]


# ------------------------------------------------------------------ pause

func _build_pause() -> void:
	pause_panel = PanelContainer.new()
	pause_panel.add_theme_stylebox_override("panel", panel_style(Color(0.05, 0.06, 0.12, 0.95)))
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pause_panel.offset_left = -260
	pause_panel.offset_right = 260
	pause_panel.offset_top = -240
	pause_panel.offset_bottom = 240
	pause_panel.visible = false
	root.add_child(pause_panel)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 18)
	pause_panel.add_child(v)
	var t := _label(v, tr("PAUSED"), 64, 12)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for s in PAUSE_ITEMS:
		var l := _label(v, tr(s), 40)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pause_items.append(l)


func toggle_pause() -> void:
	var on := not pause_panel.visible
	pause_panel.visible = on
	get_tree().paused = on
	pause_sel = 0
	_refresh_pause()
	Audio.play("ui_confirm" if on else "ui_back", -6.0, 0.0)


func _refresh_pause() -> void:
	for i in pause_items.size():
		var l: Label = pause_items[i]
		l.label_settings.font_color = Color("ffd76a") if i == pause_sel else Color(1, 1, 1, 0.7)
		l.text = ("> %s <" if i == pause_sel else "%s") % (tr("Endless & Daily") if i == 3 and flight.lvl.has("mode") else tr(PAUSE_ITEMS[i]))


# i18n-const: PAUSE_ITEMS
const PAUSE_ITEMS := ["Resume", "Settings", "Restart flight", "Route map"]
var _settings_overlay: Node = null


func _pause_input() -> void:
	if is_instance_valid(_settings_overlay):
		return  # the settings overlay has the controls
	var n := InputHub.any_nav()
	if n.y != 0:
		pause_sel = wrapi(pause_sel + n.y, 0, pause_items.size())
		_refresh_pause()
		Audio.play("ui_move", -8.0, 0.0)
	if InputHub.any_pressed("pause") != "" or InputHub.any_pressed("back") != "":
		toggle_pause()
		return
	if InputHub.any_pressed("grab") != "":
		Audio.play("ui_confirm", -6.0, 0.0)
		if pause_sel == 1:
			# settings on top of the paused flight; graphics changes apply live behind it
			var layer := CanvasLayer.new()
			layer.layer = 60
			layer.process_mode = Node.PROCESS_MODE_ALWAYS
			add_child(layer)
			var ss := SettingsScreen.new()
			ss.overlay = true
			ss.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			layer.add_child(ss)
			_settings_overlay = layer
			ss.closed.connect(func(): layer.queue_free())
			return
		get_tree().paused = false
		pause_panel.visible = false
		match pause_sel:
			2: get_tree().root.get_node("Main").goto("flight")
			3: get_tree().root.get_node("Main").goto("modes" if flight.lvl.has("mode") else "map")


## Flight route progress: FROM ---- plane ---- TO
class RouteBar:
	extends Control
	var flight: Flight

	func _process(_dt: float) -> void:
		queue_redraw()

	func progress() -> float:
		match flight.phase:
			"takeoff": return 0.04 * clampf(flight.phase_time / 5.0, 0.0, 1.0)
			"cruise": return 0.04 + 0.84 * clampf(flight.phase_time / flight.lvl.cruise_time, 0.0, 1.0)
			"descent": return 0.88 + 0.1 * clampf(flight.phase_time / 25.0, 0.0, 1.0)
			"landing", "done": return 1.0
		return 0.0

	func _draw() -> void:
		var font: Font = load("res://assets/fonts/PixelifySans.ttf")
		var fs := 26
		var from: String = flight.lvl.from
		var to: String = flight.lvl.to
		var fw := font.get_string_size(from, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var tw := font.get_string_size(to, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var y := size.y * 0.5
		draw_string(font, Vector2(0, y + 9), from, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		draw_string(font, Vector2(size.x - tw, y + 9), to, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		var x0 := fw + 14
		var x1 := size.x - tw - 14
		var p := progress()
		var px := lerpf(x0, x1, p)
		var x := x0
		while x < x1:
			draw_rect(Rect2(x, y - 2, 8, 4), Color("ffd76a") if x < px else Color(1, 1, 1, 0.3))
			x += 14
		var pts := [Vector2(16, 0), Vector2(-8, -4), Vector2(-12, -14), Vector2(-16, -14), Vector2(-13, 0), Vector2(-16, 14), Vector2(-12, 14), Vector2(-8, 4)]
		var poly := PackedVector2Array()
		for q in pts:
			poly.append(Vector2(px, y) + q)
		draw_colored_polygon(poly, Color("ffd76a"))


class ClockIcon:
	extends Control

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 2
		draw_arc(c, r, 0, TAU, 24, Color.WHITE, 4)
		var t := Time.get_ticks_msec() / 1000.0
		draw_line(c, c + Vector2(0, -r * 0.6), Color.WHITE, 3)
		draw_line(c, c + Vector2(cos(t), sin(t)) * r * 0.75, Color("ffd76a"), 3)

	func _process(_dt: float) -> void:
		queue_redraw()


class StarBar:
	extends Control
	var flight: Flight

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var th: Array = Game.star_thresholds(flight.lvl, Game.players.size())
		var maxv: float = th[2] * 1.1
		var w := size.x - 20
		var y := 16.0
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("232842")
		sb.set_corner_radius_all(6)
		draw_style_box(sb, Rect2(0, y, w, 14))
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color("ffd76a")
		fill.set_corner_radius_all(6)
		var fw := w * clampf(flight.tips / maxv, 0.0, 1.0)
		if fw > 4:
			draw_style_box(fill, Rect2(0, y, fw, 14))
		for i in 3:
			var x: float = w * th[i] / maxv
			var got: bool = flight.tips >= th[i]
			draw_texture(Icons.tex("star", 3), Vector2(x - 18, y - 11), Color.WHITE if got else Color(0.3, 0.32, 0.4))



func _update_objective() -> void:
	var o: String = flight.objective()
	if o != objective_label.text:
		objective_label.text = o
		_obj_t = 0.0
		objective_panel.pivot_offset = objective_panel.size * 0.5
		objective_panel.scale = Vector2(1.12, 1.12)
		create_tween().tween_property(objective_panel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# objective modes: pill (always) | toast (a few seconds after it changes) | fade (toast + an
	# occasional reminder) | dock (shown in the bottom dock instead)
	var om := HudModern.ui("objective")
	_obj_t += get_process_delta_time()
	var obj_on := o != "" and not (flight.coach and flight.coach.showing())
	match om:
		"toast":
			obj_on = obj_on and _obj_t < 4.5
		"fade":
			obj_on = obj_on and (_obj_t < 4.5 or fmod(_obj_t, 25.0) < 3.5)
		"dock":
			obj_on = false
	objective_panel.visible = obj_on
	objective_panel.offset_top = -200 - (modern.bottom_inset() - 60.0 if modern and modern.dock.visible else 0.0)
	objective_panel.offset_bottom = objective_panel.offset_top + 54
	tip_label.visible = o == "" and flight.flight_time < 60.0
	var hints: String = Game.settings.get("control_hints", "auto")
	var show_chips: bool = hints == "always" or (hints == "auto" and flight.flight_time < 25.0) or pause_panel.visible
	if HudModern.dock_on() and not pause_panel.visible:
		show_chips = false  # the dock already shows each crew member's keys
	players_box.modulate.a = lerpf(players_box.modulate.a, 1.0 if show_chips else 0.0, 0.05)
	# critical cabin mood: pulsing red edges + one-time warning
	var a: float = flight.anger / 100.0
	var crit := a > 0.7 and flight.ticking()
	var target_a := 0.0
	if crit:
		target_a = 0.5 + 0.5 * absf(sin(Time.get_ticks_msec() * 0.005)) * (a - 0.5) * 2.0
	vignette.modulate.a = lerpf(vignette.modulate.a, target_a, 0.15)
	if crit and not _mood_warned:
		_mood_warned = true
		banner(tr("PASSENGERS ARE FURIOUS!"), tr("Serve fast or the flight gets diverted!"))
		Audio.play("grumble", 0.0, 0.0)
	elif a < 0.5:
		_mood_warned = false



var _prompt_boxes := {}   # attendant -> PanelContainer


## Action prompts above the crew. Modes (Settings > Interface > Action prompts):
## pills: key + text in a panel | keycap: just the key and a short word, no panel |
## fade: pills that fade out once you've seen them | dock: shown in the bottom dock instead.
func _update_prompts() -> void:
	var mode := HudModern.ui("prompts")
	var placed: Array = []
	for a in flight.attendants:
		var box: PanelContainer = _prompt_boxes.get(a)
		if box != null and box.get_meta("mode", "") != mode:
			box.queue_free()
			box = null
		if box == null:
			box = PanelContainer.new()
			box.set_meta("mode", mode)
			if mode == "keycap":
				box.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
			else:
				box.add_theme_stylebox_override("panel", panel_style(Color(0.05, 0.06, 0.12, 0.82), a.color, 12))
			box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var v := VBoxContainer.new()
			v.add_theme_constant_override("separation", 2)
			box.add_child(v)
			root.add_child(box)
			_prompt_boxes[a] = box
		var v: VBoxContainer = box.get_child(0)
		var lines: Array = a.prompt_lines
		# status-only lines ("Brewing...") are dropped; when the action is already shown
		# inside a request card, the pill above the attendant hides
		lines = lines.filter(func(ln): return ln[0] != "" or not cards.focused(a))
		if mode == "keycap":
			lines = lines.filter(func(ln): return ln[0] != "")
		var show: bool = not lines.is_empty() and flight.controls_enabled() and flight.phase != "intro" and not pause_panel.visible and not cards.claims(a) and mode != "dock"
		box.visible = show
		if not show:
			continue
		var key := str(lines)
		if box.get_meta("key", "") != key:
			box.set_meta("key", key)
			box.set_meta("since", Time.get_ticks_msec())
			for c in v.get_children():
				c.queue_free()
			for ln in lines:
				var h := HBoxContainer.new()
				h.add_theme_constant_override("separation", 6 if mode == "keycap" else 8)
				v.add_child(h)
				if ln[0] != "":
					var kc := PanelContainer.new()
					var sb := StyleBoxFlat.new()
					sb.bg_color = Color("f4f1e8")
					sb.set_corner_radius_all(6)
					sb.content_margin_left = 7
					sb.content_margin_right = 7
					sb.content_margin_bottom = 1
					sb.border_width_bottom = 3
					sb.border_color = a.color.darkened(0.2) if mode == "keycap" else Color("9aa3ae")
					kc.add_theme_stylebox_override("panel", sb)
					h.add_child(kc)
					var kl := Label.new()
					kl.text = ln[0]
					kl.label_settings = font(17 if mode != "keycap" else 16, 0)
					kl.label_settings.font_color = Color("1c1c24")
					kc.add_child(kl)
				var tl := Label.new()
				tl.text = ln[1]
				tl.label_settings = font(19 if mode != "keycap" else 17, 5 if mode != "keycap" else 6)
				tl.label_settings.font_color = Color.WHITE if ln[0] != "" else Color("ffd76a")
				h.add_child(tl)
			box.reset_size()
			box.scale = Vector2(0.85, 0.85)
			create_tween().tween_property(box, "scale", Vector2.ONE, 0.12)
		# fade mode: once read (2.5 s), the prompt steps back until it changes
		if mode in ["fade", "keycap"]:
			var age := (Time.get_ticks_msec() - int(box.get_meta("since", 0))) / 1000.0
			var hold := 2.5 if mode == "fade" else 4.0
			box.modulate.a = clampf(1.0 - (age - hold) / 0.6, 0.0, 1.0)
		else:
			box.modulate.a = 1.0
		var sp: Vector2 = flight.world_to_hud(a.global_position + Vector3.UP * 1.7)
		var sz := box.get_combined_minimum_size()
		box.pivot_offset = Vector2(sz.x * 0.5, sz.y)
		# crew standing together: stack their hints instead of overlapping them
		var r := Rect2(sp - Vector2(sz.x * 0.5, sz.y + 6), sz)
		for _i in 3:
			var hit := false
			for q in placed:
				if r.grow(2).intersects(q):
					r.position.y = q.position.y - sz.y - 4
					hit = true
			if not hit:
				break
		placed.append(r)
		box.position = r.position

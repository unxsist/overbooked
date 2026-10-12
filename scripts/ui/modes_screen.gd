class_name ModesScreen
extends Control
## Endless & Daily: two big cards side by side. ENDLESS SHIFT (waves until the
## cabin boils over) and DAILY FLIGHT (one generated route per day, the same for
## every crew). Each shows your best and a local top-10 leaderboard; the daily
## card previews today's route, plane, weather and twists with a countdown to
## the next one. Left/right (or mouse hover) picks a card, GRAB (or click) flies.

const CARDS := ["endless", "daily"]
const ACCENT := {"endless": Color("6b4fd8"), "daily": Color("e8433f")}
const ACCENT2 := {"endless": Color("36c9c0"), "daily": Color("f7c843")}

var backdrop: Backdrop
var content: Control
var row: HBoxContainer
var cards: Array = []        # [{id, node, button}]
var sel := 0
var t := 0.0
var shake_amt := 0.0
var daily: Dictionary
var countdown: Label
var _cooldown := 0.25
var _cd_last := -1
var _launching := false

static var _last_sel := 0


func _ready() -> void:
	sel = _last_sel
	daily = Modes.daily_level(Modes.today())
	backdrop = Backdrop.new()
	add_child(backdrop)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.04, 0.12, 0.55)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	content = Control.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)
	_build_banner()
	row = HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 56
	row.offset_right = -56
	row.offset_top = 132
	row.offset_bottom = -100
	row.add_theme_constant_override("separation", 44)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(row)
	_add_card("endless", _endless_body())
	_add_card("daily", _daily_body())
	_build_hints()
	_refresh()
	Audio.music("menu")
	# entrance: cards rise in one after the other
	await get_tree().process_frame
	for i in cards.size():
		var n: Control = cards[i].node
		n.modulate.a = 0.0
		var y := n.position.y
		n.position.y += 60
		var tw := n.create_tween().set_parallel()
		tw.tween_property(n, "modulate:a", 1.0, 0.25).set_delay(0.08 * i)
		tw.tween_property(n, "position:y", y, 0.45).set_delay(0.08 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ------------------------------------------------------------------ layout

func _build_banner() -> void:
	var banner := HBoxContainer.new()
	banner.position = Vector2(56, 30)
	banner.add_theme_constant_override("separation", 18)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(banner)
	var ribbon := PanelContainer.new()
	var sb := UiKit.box(UiKit.RED, 14, Color("a52a26"), 0, 22)
	sb.border_width_bottom = 8
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_offset = Vector2(0, 8)
	ribbon.add_theme_stylebox_override("panel", sb)
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(ribbon)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	ribbon.add_child(h)
	h.add_child(UiKit.icon_rect("storm", 52))
	h.add_child(UiKit.shadowed(tr("ENDLESS & DAILY"), 58, UiKit.CREAM, 12))
	# crew chip
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UiKit.box(Color(0.06, 0.08, 0.15, 0.85), 18, Color(1, 1, 1, 0.15), 3, 16))
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(chip)
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 8)
	chip.add_child(ch)
	ch.add_child(UiKit.label(tr("CREW"), 20, Color(1, 1, 1, 0.6), 0, true))
	for m in Modes.crew():
		var dot := ColorRect.new()
		dot.color = Game.PLAYER_COLORS[int(m[1]) % Game.PLAYER_COLORS.size()]
		dot.custom_minimum_size = Vector2(22, 22)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ch.add_child(dot)
	var n := Modes.crew().size()
	ch.add_child(UiKit.label(tr("%d crew") % n if n > 1 else tr("solo"), 26, Color.WHITE, 6))


func _build_hints() -> void:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UiKit.box(Color(0.06, 0.08, 0.15, 0.82), 22, Color(1, 1, 1, 0.12), 3, 20))
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.anchor_left = 0.5
	bar.anchor_right = 0.5
	bar.offset_top = -86
	bar.offset_bottom = -26
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(UiKit.hint_bar([[["@l", "@r"], tr("Choose")], [UiKit.action_keys("grab"), tr("Fly!")], [UiKit.action_keys("back"), tr("Title")]], 24))
	content.add_child(bar)


func _add_card(id: String, body: Control) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 1.0
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	card.add_child(v)
	# header strip
	var head := PanelContainer.new()
	var hsb := UiKit.box(ACCENT[id], 0, Color(0, 0, 0, 0), 0, 22)
	hsb.corner_radius_top_left = 18
	hsb.corner_radius_top_right = 18
	hsb.border_width_bottom = 6
	hsb.border_color = ACCENT2[id]
	head.add_theme_stylebox_override("panel", hsb)
	v.add_child(head)
	var hh := HBoxContainer.new()
	hh.add_theme_constant_override("separation", 14)
	head.add_child(hh)
	hh.add_child(UiKit.icon_rect("storm" if id == "endless" else "sun", 54))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", -6)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hh.add_child(tv)
	var title := UiKit.shadowed(tr("ENDLESS SHIFT") if id == "endless" else tr("DAILY FLIGHT"), 50, Color.WHITE, 10)
	title.label_settings.outline_color = ACCENT[id].darkened(0.5)
	tv.add_child(title)
	var tag := UiKit.label(tr("Survive the waves") if id == "endless" else tr("One route a day, the same for everyone"), 22, ACCENT2[id].lightened(0.3), 5)
	tag.label_settings.outline_color = ACCENT[id].darkened(0.5)
	tv.add_child(tag)
	if id == "daily":
		var date_box := VBoxContainer.new()
		date_box.add_theme_constant_override("separation", -4)
		var dl := UiKit.label(Modes.long_date(Modes.today()).to_upper(), 22, Color.WHITE, 5, true)
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		dl.label_settings.outline_color = ACCENT[id].darkened(0.5)
		date_box.add_child(dl)
		countdown = UiKit.label("", 22, ACCENT2[id], 5)
		countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		countdown.label_settings.outline_color = ACCENT[id].darkened(0.5)
		date_box.add_child(countdown)
		date_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hh.add_child(date_box)
	# body
	var m := MarginContainer.new()
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 26)
	m.add_theme_constant_override("margin_top", 14)
	m.add_theme_constant_override("margin_bottom", 18)
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(m)
	m.add_child(body)
	# action button
	var act := PanelContainer.new()
	var ah := HBoxContainer.new()
	ah.alignment = BoxContainer.ALIGNMENT_CENTER
	ah.add_theme_constant_override("separation", 14)
	act.add_child(ah)
	ah.add_child(UiKit.icon_rect("plane", 40))
	var al := UiKit.label(tr("Start the shift!") if id == "endless" else tr("Fly today's route!"), 34, UiKit.INK)
	ah.add_child(al)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 6)
	for k in UiKit.action_keys("grab"):
		var kc := UiKit.keycap(k, 22)
		kc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		keys.add_child(kc)
	ah.add_child(keys)
	body.add_child(act)
	_pass_mouse(card)
	var idx := cards.size()
	card.gui_input.connect(func(e: InputEvent): _card_mouse(idx, e))
	card.mouse_entered.connect(func(): _hover(idx))
	cards.append({"id": id, "node": card, "button": act, "label": al, "keys": keys})


## Let clicks anywhere on a card reach the card itself.
func _pass_mouse(n: Node) -> void:
	for c in n.get_children():
		if c is Control and c.mouse_filter == Control.MOUSE_FILTER_STOP:
			c.mouse_filter = Control.MOUSE_FILTER_PASS
		_pass_mouse(c)


func _section(text: String, col := Color(UiKit.NAVY, 0.55)) -> Label:
	return UiKit.label(text, 18, col, 0, true)


func _chip(icon: String, text: String, bg: Color, border := Color(0, 0, 0, 0), tip := "") -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UiKit.box(bg, 12, border, 3 if border.a > 0 else 0, 10))
	pc.tooltip_text = tip
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	pc.add_child(h)
	h.add_child(UiKit.icon_rect(icon, 28))
	var l := UiKit.label(text, 21, UiKit.NAVY)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	return pc


func _flow() -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 8)
	f.add_theme_constant_override("v_separation", 8)
	return f


func _best_row(mode: String, extra: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 26)
	var b := Modes.best(mode)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 0)
	bv.add_child(_section(tr("YOUR BEST") if mode == "endless" else tr("BEST DAILY EVER")))
	bv.add_child(UiKit.label("$%d" % int(b.score) if not b.is_empty() else "--", 46, Color("2f9e6a") if not b.is_empty() else Color(UiKit.NAVY, 0.35)))
	h.add_child(bv)
	for e in extra:
		var ev := VBoxContainer.new()
		ev.add_theme_constant_override("separation", 0)
		ev.add_child(_section(e[0]))
		ev.add_child(UiKit.label(e[1], 34, UiKit.NAVY))
		h.add_child(ev)
	return h


func _board(mode: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.add_child(_section(tr("TOP 10  -  THIS MACHINE") if mode == "endless" else tr("TOP 10  -  BEST RUN PER DAY")))
	var lb := LeaderboardView.new()
	var hl := 0.0
	if str(Game.last_result.get("mode", "")) == mode:
		hl = float(Game.last_result.get("ts", 0.0))
	lb.setup(Modes.board(mode), mode, 10, hl, true, 19)
	v.add_child(lb)
	return v


func _endless_body() -> VBoxContainer:
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 12)
	var d := UiKit.label(tr("One shift that never lands. A random plane, then wave after wave: more requests, less patience, turbulence and every kind of trouble the campaign has to offer. The shift is over when the cabin mood boils over."), 23, Color("4a4f63"))
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bv.add_child(d)
	var f := _flow()
	f.add_child(_chip("plane", tr("Random plane & sky"), Color("e9e1cc")))
	f.add_child(_chip("fire", tr("New wave every %ds") % int(EndlessDirector.WAVE_LEN), Color("e9e1cc")))
	f.add_child(_chip("angry", tr("Ends when the mood boils over"), Color("f6c9c0"), Color("e8433f")))
	f.add_child(_chip("coin", tr("Score: tips + survival"), Color("fff0b8"), Color("f2b230")))
	bv.add_child(f)
	bv.add_child(_rule())
	var b := Modes.best("endless")
	var extra: Array = []
	if not b.is_empty():
		extra = [[tr("WAVE"), str(int(b.get("wave", 0)))], [tr("SURVIVED"), Modes.fmt_clock(float(b.get("time", 0.0)))]]
	bv.add_child(_best_row("endless", extra))
	var lb := _board("endless")
	lb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bv.add_child(lb)
	return bv


func _daily_body() -> VBoxContainer:
	var lvl := daily
	var pl: Dictionary = Game.PLANES[lvl.plane]
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 8)
	# route: FROM  ...plane...  TO, with the flight's name
	var route := HBoxContainer.new()
	route.add_theme_constant_override("separation", 10)
	bv.add_child(route)
	route.add_child(_endpoint(lvl.from, HORIZONTAL_ALIGNMENT_LEFT))
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 0)
	var nm := UiKit.label(tr(lvl.title), 30, UiKit.NAVY)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(nm)
	var pr := HBoxContainer.new()
	pr.alignment = BoxContainer.ALIGNMENT_CENTER
	pr.add_theme_constant_override("separation", 6)
	pr.add_child(UiKit.label(". . . .", 22, Color(UiKit.NAVY, 0.35)))
	var pim := UiKit.icon_rect("plane", 46)
	pim.modulate = pl.livery.lightened(0.2)
	pr.add_child(pim)
	pr.add_child(UiKit.label(". . . .", 22, Color(UiKit.NAVY, 0.35)))
	mid.add_child(pr)
	route.add_child(mid)
	route.add_child(_endpoint(lvl.to, HORIZONTAL_ALIGNMENT_RIGHT))
	# conditions, twists and events in one flow
	var f := _flow()
	var time_icon: String = {"day": "sun", "sunset": "sunset", "night": "moon"}.get(lvl.time, "sun")
	f.add_child(_chip("plane", tr(pl.name), Color("e9e1cc")))
	f.add_child(_chip(time_icon, tr(UiKit.TIME_NAMES.get(lvl.time, lvl.time)), Color("e9e1cc")))
	f.add_child(_chip(lvl.weather, tr(UiKit.WEATHER_NAMES.get(lvl.weather, lvl.weather)), Color("e9e1cc")))
	for m in lvl.get("mods", []):
		if m == "vip" and lvl.get("twists", []).has("vip_all"):
			continue
		var md: Array = UiKit.MODS.get(m, ["question", m])
		if (m == "party" and lvl.get("twists", []).has("party")) or (m == "ski_bags" and lvl.get("twists", []).has("ski")) or m == "vip_all":
			continue
		f.add_child(_chip(md[0], tr(md[1]), Color("f3d9a6")))
	bv.add_child(f)
	var tw_box := VBoxContainer.new()
	tw_box.add_theme_constant_override("separation", 6)
	tw_box.add_child(_section(tr("TODAY'S TWISTS") if lvl.twists.size() > 1 else tr("TODAY'S TWIST"), Color("c0392b")))
	for tw in lvl.twists:
		var td: Array = Modes.TWISTS[tw]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var c := _chip(td[0], tr(td[1]), Color("fff0b8"), Color("f2b230"))
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(c)
		var dl := UiKit.label(tr(td[2]), 19, Color("4a4f63"))
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(dl)
		tw_box.add_child(h)
	bv.add_child(tw_box)
	# events on board
	var ev := HBoxContainer.new()
	ev.add_theme_constant_override("separation", 6)
	ev.add_child(_section(tr("EXPECT")))
	for b in lvl.get("big", []):
		var ed: Array = UiKit.EVENTS.get(b[1], ["question", b[1]])
		ev.add_child(_chip(ed[0], tr(ed[1]), Color("f6c9c0"), Color("e8433f")))
	for e in lvl.get("small", []):
		var ed: Array = UiKit.EVENTS.get(e, ["question", e])
		var ic := PanelContainer.new()
		ic.add_theme_stylebox_override("panel", UiKit.box(Color("e9e1cc"), 10, Color(0, 0, 0, 0), 0, 4))
		ic.add_child(UiKit.icon_rect(ed[0], 32))
		ic.tooltip_text = tr(ed[1])
		ev.add_child(ic)
	bv.add_child(ev)
	bv.add_child(_rule())
	# today
	var rec := Modes.daily_record(Modes.today())
	var today_best: Variant = rec.get("best")
	var th: Array = Game.star_thresholds(lvl, maxi(1, Game.players.size()))
	var best_row := _best_row("daily", [
		[tr("ATTEMPTS TODAY"), str(int(rec.get("attempts", 0)))],
		[tr("TODAY'S BEST"), "$%d" % int(today_best.score) if today_best is Dictionary else "--"],
	])
	bv.add_child(best_row)
	var tg := VBoxContainer.new()
	tg.add_theme_constant_override("separation", 0)
	tg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cap := _section(tr("TARGETS"))
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tg.add_child(cap)
	for i in 3:
		var tr := HBoxContainer.new()
		tr.alignment = BoxContainer.ALIGNMENT_END
		tr.add_theme_constant_override("separation", 0)
		for k in i + 1:
			tr.add_child(UiKit.icon_rect("star", 16))
		tr.add_child(UiKit.label("  $%d" % th[i], 18, UiKit.NAVY))
		tg.add_child(tr)
	best_row.add_child(tg)
	var lb := _board("daily")
	lb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bv.add_child(lb)
	return bv


func _endpoint(code: String, align: HorizontalAlignment) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", -6)
	var code_l := UiKit.label(code, 54, UiKit.NAVY)
	code_l.horizontal_alignment = align
	b.add_child(code_l)
	var city := UiKit.label(tr(Game.AIRPORTS[code][0]), 22, Color("6a6f83"))
	city.horizontal_alignment = align
	b.add_child(city)
	return b


func _rule() -> Control:
	var r := ColorRect.new()
	r.color = Color(UiKit.NAVY, 0.12)
	r.custom_minimum_size = Vector2(0, 3)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


# ------------------------------------------------------------------ selection & input

func _refresh() -> void:
	for i in cards.size():
		var c: Dictionary = cards[i]
		var on := i == sel
		var csb := UiKit.box(UiKit.PAPER, 18, UiKit.GOLD if on else Color(0, 0, 0, 0), 6 if on else 0, 0)
		csb.shadow_color = Color(0, 0, 0, 0.45)
		csb.shadow_size = 26 if on else 12
		csb.shadow_offset = Vector2(0, 12)
		c.node.add_theme_stylebox_override("panel", csb)
		var bsb := UiKit.box(UiKit.GOLD if on else Color("d9d2bf"), 16, Color("c99a1e") if on else Color("b8b09b"), 0, 12)
		bsb.border_width_bottom = 6
		c.button.add_theme_stylebox_override("panel", bsb)
		c.label.label_settings.font_color = UiKit.INK if on else Color("5a5446")
		c.keys.visible = on
		c.node.modulate = Color.WHITE if on else Color(0.82, 0.84, 0.9)


func _hover(i: int) -> void:
	if i != sel and not _launching:
		sel = i
		_last_sel = sel
		Audio.play("ui_move", -8.0, 0.0)
		_refresh()


func _card_mouse(i: int, e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_hover(i)
		_launch()


func _launch() -> void:
	if _launching:
		return
	_launching = true
	var id: String = cards[sel].id
	Audio.play("ui_confirm", -2.0, 0.0)
	Audio.play("takeoff", -10.0, 0.0)
	var n: Control = cards[sel].button
	n.pivot_offset = n.size * 0.5
	n.scale = Vector2.ONE * 0.92
	if id == "endless":
		Modes.prepare_endless()
	else:
		Modes.prepare_daily()
	get_parent().goto("flight")


func _process(dt: float) -> void:
	t += dt
	_cooldown -= dt
	_fit_row()
	for i in cards.size():
		var n: Control = cards[i].node
		n.pivot_offset = n.size * 0.5
		var target := 1.0 if i == sel else 0.965
		n.scale = n.scale.lerp(Vector2.ONE * target, minf(1.0, dt * 12.0))
		var b: Control = cards[i].button
		b.pivot_offset = b.size * 0.5
		if i == sel and not _launching:
			b.scale = b.scale.lerp(Vector2.ONE * (1.0 + 0.025 * sin(t * 5.0)), minf(1.0, dt * 10.0))
		elif not _launching:
			b.scale = b.scale.lerp(Vector2.ONE, minf(1.0, dt * 10.0))
	# countdown to the next daily flight (rolls the card over at midnight)
	var left := Modes.seconds_to_next_daily()
	if left != _cd_last and countdown:
		_cd_last = left
		countdown.text = tr("Next daily in %s") % Modes.fmt_hms(left)
	if daily.get("day", "") != Modes.today() and not _launching:
		get_parent().goto("modes")
		_launching = true
		return
	if _cooldown > 0.0 or _launching:
		return
	var nav := InputHub.any_nav()
	if nav.x != 0:
		var ns := clampi(sel + nav.x, 0, cards.size() - 1)
		if ns != sel:
			sel = ns
			_last_sel = sel
			Audio.play("ui_move", -6.0, 0.0)
			_refresh()
			var c: Control = cards[sel].node
			c.scale = Vector2.ONE * 1.025
	if InputHub.any_pressed("grab") != "":
		_launch()
	elif InputHub.any_pressed("back") != "":
		Audio.play("ui_back", -4.0, 0.0)
		_launching = true
		get_parent().goto("title")


## Short screens: scale the cards down so they never run into the hint bar.
func _fit_row() -> void:
	var avail := size.y - 132.0 - 100.0
	var need := row.get_combined_minimum_size().y
	var k := clampf(avail / maxf(1.0, need), 0.6, 1.0)
	row.pivot_offset = Vector2(row.size.x * 0.5, 0.0)
	row.scale = Vector2(k, k)

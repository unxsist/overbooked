class_name MetaRewards
extends VBoxContainer
## Results-screen block: the flight's three challenges (ticked off one by one), an
## Air Miles count-up ("+1,240") with each bonus line popping in, and the airline
## level bar filling up (LEVEL UP! stamp). Works for campaign, endless and daily
## results: setup(result) awards the flight if Meta hasn't yet (Meta.award).
## Host screens call `await play(host)`; host.skip (bool) fast-forwards.

var res: Dictionary
var m: Dictionary
var miles_l: Label
var line_l: Label
var lv_l: Label
var lv_title: Label
var bar: Control
var bar_frac := 0.0
var bal_l: Label
var ch_rows: Array = []
var _lv := 1
var host: Node


func setup(result: Dictionary) -> void:
	res = result
	m = Meta.award(res) if not res.has("meta") else res.meta
	m["toasted"] = true   # this block shows the achievement toasts itself
	add_theme_constant_override("separation", 10)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	add_child(top)
	# miles
	var mp := PanelContainer.new()
	mp.add_theme_stylebox_override("panel", UiKit.box(Color(UiKit.GOLD, 0.1), 16, Color(UiKit.GOLD, 0.55), 3, 14))
	mp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(mp)
	var mh := HBoxContainer.new()
	mh.add_theme_constant_override("separation", 12)
	mp.add_child(mh)
	mh.add_child(MetaUi.icon_rect("miles", 56))
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", -4)
	mh.add_child(mv)
	miles_l = UiKit.label("+0", 50, UiKit.GOLD, 9)
	mv.add_child(miles_l)
	line_l = UiKit.label(tr("AIR MILES"), 18, Color(UiKit.GOLD, 0.75), 0, true)
	mv.add_child(line_l)
	# level
	var lp := PanelContainer.new()
	lp.add_theme_stylebox_override("panel", UiKit.box(Color(1, 1, 1, 0.05), 16, Color(1, 1, 1, 0.14), 3, 14))
	lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(lp)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 4)
	lp.add_child(lv)
	var lh := HBoxContainer.new()
	lh.add_theme_constant_override("separation", 10)
	lv.add_child(lh)
	var before: Array = Meta.level_info(int(m.get("life_before", Meta.lifetime())))
	_lv = before[0]
	bar_frac = before[1]
	lv_l = UiKit.label(tr("LVL %d") % _lv, 28, Color("7fd0ff"), 7, true)
	lh.add_child(lv_l)
	lv_title = UiKit.label(MetaCatalog.level_title(_lv), 24, Color.WHITE, 6)
	lv_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lh.add_child(lv_title)
	bar = Control.new()
	bar.custom_minimum_size = Vector2(0, 16)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(func():
		bar.draw_rect(Rect2(Vector2(0, 3), bar.size), Color(0, 0, 0, 0.35))
		bar.draw_rect(Rect2(Vector2.ZERO, bar.size), Color(1, 1, 1, 0.12))
		bar.draw_rect(Rect2(Vector2.ZERO, Vector2(bar.size.x * bar_frac, bar.size.y)), Color("7fd0ff")))
	lv.add_child(bar)
	bal_l = UiKit.label(tr("Balance: %s Air Miles") % MetaCatalog.fmt(int(m.get("balance", Meta.miles()))), 18, Color(1, 1, 1, 0.55), 4)
	lv.add_child(bal_l)
	# challenges (campaign) or the bonus lines (other modes)
	var chs: Array = m.get("challenges", [])
	if not chs.is_empty():
		var cap := HBoxContainer.new()
		cap.add_child(UiKit.label(tr("FLIGHT CHALLENGES"), 18, Color(1, 1, 1, 0.55), 0, true))
		add_child(cap)
		for c in chs:
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 10)
			var ic := MetaUi.icon_rect(c.icon, 30)
			h.add_child(ic)
			var l := UiKit.label(c.text, 24, Color(1, 1, 1, 0.8), 5)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(l)
			var st := HBoxContainer.new()
			st.add_theme_constant_override("separation", 6)
			h.add_child(st)
			h.modulate.a = 0.35
			add_child(h)
			ch_rows.append({"row": h, "c": c, "icon": ic, "label": l, "status": st})


func _wait(d: float) -> void:
	if host and host.get("skip"):
		return
	await get_tree().create_timer(d).timeout


func _alive() -> bool:
	return is_inside_tree()


func play(h: Node) -> void:
	host = h
	# challenges tick off
	for r in ch_rows:
		if not _alive():
			return
		var c: Dictionary = r.c
		r.row.modulate.a = 1.0
		var st: HBoxContainer = r.status
		if c.done:
			r.icon.texture = MetaUi.icon("check")
			r.label.label_settings.font_color = Color("7fe08a")
			if c.get("new", false):
				st.add_child(MetaUi.badge(tr("NEW  +%d") % MetaCatalog.MILES_CHALLENGE, Color("5ccb6b"), UiKit.INK, 16))
				Audio.play("star", -4.0, 0.0)
			else:
				st.add_child(UiKit.label(tr("DONE"), 16, Color("7fe08a"), 0, true))
				Audio.play("tick", -6.0, 0.0)
			_pop(r.icon, 1.6)
		elif c.get("was", false):
			st.add_child(UiKit.label(tr("DONE BEFORE"), 16, Color(1, 1, 1, 0.45), 0, true))
			r.label.label_settings.font_color = Color(1, 1, 1, 0.5)
		else:
			r.icon.modulate = Color(1, 1, 1, 0.4)
			r.label.label_settings.font_color = Color(1, 1, 1, 0.45)
			Audio.play("tick", -12.0, 0.0)
		await _wait(0.28)
	# miles count-up, one bonus line at a time
	var total := 0
	var lines: Array = m.get("lines", []).duplicate()
	for id in m.get("achievements", []):
		var a := MetaCatalog.achievement(id)
		lines.append([tr("Achievement: %s") % tr(str(a.get("name", ""))), int(a.get("miles", 0)), "trophy"])
	for l in lines:
		if not _alive():
			return
		if int(l[1]) <= 0:
			continue
		line_l.text = ("%s  +%s" % [str(l[0]), MetaCatalog.fmt(int(l[1]))]).to_upper()
		await _count(total, total + int(l[1]), 0.45)
		total += int(l[1])
		miles_l.text = "+" + MetaCatalog.fmt(total)
		_pop(miles_l, 1.25)
		Audio.play("coin", -6.0, 0.05)
		await _wait(0.15)
	if not _alive():
		return
	line_l.text = tr("AIR MILES EARNED")
	miles_l.text = "+" + MetaCatalog.fmt(int(m.get("miles", total)))
	# achievement toasts
	for id in m.get("achievements", []):
		Meta.toast_achievement(id)
	# level bar fills (with level-ups)
	var life_b := int(m.get("life_before", 0))
	var life_a := int(m.get("life_after", life_b))
	var steps := 24 if not (host and host.get("skip")) else 1
	for k in steps:
		if not _alive():
			return
		var life := int(lerpf(life_b, life_a, float(k + 1) / steps))
		var info: Array = Meta.level_info(life)
		if info[0] > _lv:
			_lv = info[0]
			lv_l.text = tr("LVL %d") % _lv
			lv_title.text = MetaCatalog.level_title(_lv)
			bal_l.text = tr("LEVEL UP!  New Locker items & upgrades")
			bal_l.label_settings = UiKit.ls(20, UiKit.GOLD, 6, true)
			_pop(bal_l, 1.5)
			_pop(lv_l, 1.6)
			Audio.play("win", -4.0, 0.0)
			Meta.toasts.push(tr("AIRLINE LEVEL %d") % _lv, tr("%s: new Locker items & upgrades") % MetaCatalog.level_title(_lv), "plane", "", "blue")
		bar_frac = info[1]
		bar.queue_redraw()
		await _wait(0.03)


func _count(from: int, to: int, dur: float) -> void:
	if host and host.get("skip"):
		miles_l.text = "+" + MetaCatalog.fmt(to)
		return
	var el := 0.0
	while el < dur:
		await get_tree().process_frame
		if not _alive():
			return
		if host and host.get("skip"):
			break
		el += get_process_delta_time()
		var k := 1.0 - pow(1.0 - clampf(el / dur, 0.0, 1.0), 2.0)
		miles_l.text = "+" + MetaCatalog.fmt(int(round(lerpf(from, to, k))))
	miles_l.text = "+" + MetaCatalog.fmt(to)


func _pop(c: Control, s: float) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2.ONE * s
	c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

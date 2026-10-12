class_name LeaderboardView
extends VBoxContainer
## Local top-N leaderboard list used on the modes screen and the results screen:
## rank medal, score, crew colours, crew size, detail (wave / route) and date.

var light := false      # dark text on paper instead of white on navy
var font_size := 24


## entries: Modes board entries. highlight_ts: the run to highlight (0 = none).
func setup(entries: Array, mode: String, rows: int, highlight_ts := 0.0, p_light := false, p_font := 24) -> void:
	light = p_light
	font_size = p_font
	add_theme_constant_override("separation", 3)
	for c in get_children():
		c.queue_free()
	if entries.is_empty():
		var l := UiKit.label(tr("No runs yet. Be the first on the board!"), font_size, _dim(), 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(0, font_size * 2.2)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(l)
		return
	var shown := entries.slice(0, rows)
	var hl_index := -1
	for i in entries.size():
		if highlight_ts > 0.0 and absf(float(entries[i].get("ts", -1.0)) - highlight_ts) < 0.001:
			hl_index = i
	for i in shown.size():
		add_child(_row(i, shown[i], mode, i == hl_index))
	if hl_index >= rows:
		add_child(_row(hl_index, entries[hl_index], mode, true))


func _ink() -> Color:
	return UiKit.NAVY if light else Color.WHITE


func _dim() -> Color:
	return Color(UiKit.NAVY, 0.5) if light else Color(1, 1, 1, 0.55)


func _row(i: int, e: Dictionary, mode: String, hl: bool) -> PanelContainer:
	var pc := PanelContainer.new()
	var bg := Color(0, 0, 0, 0)
	if hl:
		bg = Color("ffe9a0") if light else Color(1, 0.84, 0.3, 0.22)
	elif i % 2 == 0:
		bg = Color(UiKit.NAVY, 0.06) if light else Color(1, 1, 1, 0.05)
	var sb := UiKit.box(bg, 8, Color("f2b230") if hl else Color(0, 0, 0, 0), 2 if hl else 0, 8)
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	pc.add_child(h)
	# rank medal
	var medal := PanelContainer.new()
	var mcol: Color = [Color("f7c843"), Color("c8d0dc"), Color("d98c4a")][i] if i < 3 else (Color(UiKit.NAVY, 0.12) if light else Color(1, 1, 1, 0.12))
	var msb := UiKit.box(mcol, 8, mcol.darkened(0.3) if i < 3 else Color(0, 0, 0, 0), 2 if i < 3 else 0, 4)
	msb.content_margin_top = 0
	msb.content_margin_bottom = 0
	medal.add_theme_stylebox_override("panel", msb)
	medal.custom_minimum_size = Vector2(font_size * 2.0, 0)
	var ml := UiKit.label("#%d" % (i + 1), font_size - 2, UiKit.INK if i < 3 else _ink(), 0, true)
	ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	medal.add_child(ml)
	medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(medal)
	# score
	var sc := UiKit.label("$%d" % int(e.get("score", 0)), font_size + 2, Color("2f9e6a") if light else UiKit.GOLD, 0 if light else 5)
	sc.custom_minimum_size = Vector2(font_size * 3.6, 0)
	h.add_child(sc)
	# crew colours + size
	var crew_box := HBoxContainer.new()
	crew_box.add_theme_constant_override("separation", 3)
	crew_box.custom_minimum_size = Vector2(font_size * 3.0, 0)
	var crew: Array = e.get("crew", [])
	var names: Array = []
	for m in crew:
		if m is Array and m.size() >= 2:
			var cr := ColorRect.new()
			cr.color = Game.PLAYER_COLORS[int(m[1]) % Game.PLAYER_COLORS.size()]
			cr.custom_minimum_size = Vector2(font_size * 0.6, font_size * 0.6)
			cr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			crew_box.add_child(cr)
			names.append(tr(str(m[0])))
	var n := int(e.get("size", crew.size()))
	var cl := UiKit.label(" " + (tr("%d crew") % n if n != 1 else tr("solo")), font_size - 4, _dim())
	cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crew_box.add_child(cl)
	crew_box.tooltip_text = ", ".join(names)
	h.add_child(crew_box)
	# detail
	var detail := ""
	if mode == "endless":
		detail = tr("Wave %d  %s") % [int(e.get("wave", 0)), Modes.fmt_clock(float(e.get("time", 0.0)))]
	else:
		detail = str(e.get("route", ""))
	var dl := UiKit.label(detail, font_size - 4, _ink())
	dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dl.clip_text = true
	dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(dl)
	var dt := UiKit.label(Modes.short_date(str(e.get("day", e.get("date", "")))), font_size - 4, _dim())
	dt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dt.custom_minimum_size = Vector2(font_size * 3.0, 0)
	h.add_child(dt)
	return pc

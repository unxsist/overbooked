class_name LogbookScreen
extends Control
## Logbook: achievements gallery (locked / unlocked / hidden), lifetime stats, and a
## per-flight record (best stars, best tips, challenges).
## LB/RB (Q, Tab, mouse) switch pages, arrows choose, BACK leaves.

# i18n-keys: name
const TABS := [
	{"id": "ach", "name": "Achievements", "icon": "trophy"},
	{"id": "stats", "name": "Lifetime stats", "icon": "star"},
	{"id": "flights", "name": "Flight records", "icon": "plane"},
]
const ACOLS := 7
const BADGE := Vector2(138, 132)

var f: Dictionary
var tab_nodes: Array = []
var tab := 0
var sel := 0
var t := 0.0
var page: Control
var cells: Array = []       # selectable nodes on the current page
var scroll: ScrollContainer
# detail panel
var d_icon: TextureRect
var d_title: Label
var d_sub: Label
var d_text: Label
var d_extra: VBoxContainer


func _ready() -> void:
	f = MetaUi.frame(self, tr("LOGBOOK"), "trophy", tr("Every flight, every spill, every triumph."))
	var got := 0
	for a in MetaCatalog.ACHIEVEMENTS:
		if Meta.has_ach(a.id):
			got += 1
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UiKit.box(Color(UiKit.GOLD, 0.12), 18, Color(UiKit.GOLD, 0.6), 3, 16))
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 10)
	chip.add_child(ch)
	ch.add_child(MetaUi.icon_rect("trophy", 44))
	ch.add_child(UiKit.label("%d / %d" % [got, MetaCatalog.ACHIEVEMENTS.size()], 38, UiKit.GOLD, 8))
	f.head.add_child(MetaUi.level_chip(Meta.lifetime()))
	f.head.add_child(chip)
	var tb: Array = MetaUi.tabs(TABS, func(i): _set_tab(i))
	f.body.add_child(tb[0])
	tab_nodes = tb[1]
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 20)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	f.body.add_child(cols)
	scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(ACOLS * BADGE.x + (ACOLS - 1) * 10 + 10, 640)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	cols.add_child(scroll)
	cols.add_child(_build_detail())
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 30)
	f.body.add_child(foot)
	foot.add_child(UiKit.hint_bar([[["LB", "RB"], tr("Page")], [["@l", "@r", "@u", "@d"], tr("Choose")], [UiKit.action_keys("back"), tr("Back")]], 20))
	var back := MetaUi.button(tr("Done"), "", 26)
	MetaUi.button_style(back, true)
	back.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_leave())
	foot.add_child(back)
	_set_tab(0, false)
	Audio.music("menu")
	MetaUi.pop_in(f.panel)


func _build_detail() -> Control:
	var dp := PanelContainer.new()
	dp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dp.add_theme_stylebox_override("panel", UiKit.box(Color(1, 1, 1, 0.05), 22, Color(1, 1, 1, 0.1), 2, 26))
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 12)
	dp.add_child(dv)
	var ib := PanelContainer.new()
	ib.add_theme_stylebox_override("panel", UiKit.box(Color(UiKit.GOLD, 0.16), 20, Color(UiKit.GOLD, 0.5), 3, 14))
	ib.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	dv.add_child(ib)
	d_icon = MetaUi.icon_rect("trophy", 88)
	ib.add_child(d_icon)
	d_title = UiKit.label("", 38, UiKit.GOLD, 8)
	d_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_title.custom_minimum_size = Vector2(440, 0)
	dv.add_child(d_title)
	d_sub = UiKit.label("", 22, Color("7fd0ff"), 5, true)
	dv.add_child(d_sub)
	dv.add_child(MetaUi.hrule())
	d_text = UiKit.label("", 25, Color(1, 1, 1, 0.78), 5)
	d_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_text.custom_minimum_size = Vector2(440, 0)
	dv.add_child(d_text)
	d_extra = VBoxContainer.new()
	d_extra.add_theme_constant_override("separation", 10)
	dv.add_child(d_extra)
	return dp


func _set_tab(i: int, sound := true) -> void:
	tab = wrapi(i, 0, TABS.size())
	MetaUi.tabs_style(tab_nodes, tab)
	if page:
		scroll.remove_child(page)
		page.queue_free()
	cells.clear()
	sel = 0
	match TABS[tab].id:
		"ach": page = _page_ach()
		"stats": page = _page_stats()
		"flights": page = _page_flights()
	scroll.add_child(page)
	scroll.scroll_vertical = 0
	page.modulate.a = 0.0
	page.create_tween().tween_property(page, "modulate:a", 1.0, 0.2)
	if sound:
		Audio.play("ui_move", -4.0, 0.0)
	_refresh()


# ------------------------------------------------------------------ pages

func _page_ach() -> Control:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 6)
	m.add_theme_constant_override("margin_left", 4)
	m.add_theme_constant_override("margin_bottom", 10)
	var g := GridContainer.new()
	g.columns = ACOLS
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	m.add_child(g)
	# unlocked first (newest first), then locked, hidden last
	var list: Array = MetaCatalog.ACHIEVEMENTS.duplicate()
	list.sort_custom(func(a, b):
		var ka: int = (0 if Meta.has_ach(a.id) else (2 if a.get("hidden", false) else 1))
		var kb: int = (0 if Meta.has_ach(b.id) else (2 if b.get("hidden", false) else 1))
		return ka < kb)
	for a in list:
		var got := Meta.has_ach(a.id)
		var secret: bool = a.get("hidden", false) and not got
		var pc := PanelContainer.new()
		pc.custom_minimum_size = BADGE
		pc.mouse_filter = Control.MOUSE_FILTER_STOP
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 4)
		pc.add_child(v)
		var ic := MetaUi.icon_rect("secret" if secret else a.icon, 64)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if not got:
			ic.modulate = Color(0.35, 0.38, 0.5, 0.9)
		v.add_child(ic)
		var nm := UiKit.label("???" if secret else tr(a.name), 17, Color.WHITE if got else Color(1, 1, 1, 0.45), 5)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nm.custom_minimum_size = Vector2(BADGE.x - 14, 0)
		UiKit.fit_words(nm, BADGE.x - 20)
		v.add_child(nm)
		if not got and a.has("stat") and not secret and float(a.n) > 1.0:
			var bar := Control.new()
			bar.custom_minimum_size = Vector2(BADGE.x - 34, 8)
			bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var fr := clampf(Meta.stat(a.stat) / float(a.n), 0.0, 1.0)
			bar.draw.connect(func():
				bar.draw_rect(Rect2(Vector2.ZERO, bar.size), Color(1, 1, 1, 0.1))
				bar.draw_rect(Rect2(Vector2.ZERO, Vector2(bar.size.x * fr, bar.size.y)), Color("7fd0ff")))
			v.add_child(bar)
		g.add_child(pc)
		var idx := cells.size()
		cells.append({"node": pc, "ach": a, "got": got, "secret": secret})
		pc.gui_input.connect(func(e): _cell_mouse(idx, e))
	return m


func _page_stats() -> Control:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 6)
	m.add_theme_constant_override("margin_right", 10)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 8)
	m.add_child(g)
	for s in MetaCatalog.STATS:
		var pc := PanelContainer.new()
		pc.custom_minimum_size = Vector2(486, 0)
		pc.add_theme_stylebox_override("panel", UiKit.box(Color(1, 1, 1, 0.04), 14, Color(1, 1, 1, 0.06), 2, 14))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		pc.add_child(h)
		h.add_child(MetaUi.icon_rect(s[2], 34))
		var l := UiKit.label(tr(s[1]), 24, Color(1, 1, 1, 0.8), 5)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(l)
		var val := ""
		match s[0]:
			"playtime": val = MetaUi.fmt_time(Meta.stat("playtime"))
			"tips": val = "$" + MetaCatalog.fmt(int(Meta.stat("tips")))
			"max_combo": val = "x%d" % int(Meta.stat("max_combo"))
			_: val = MetaCatalog.fmt(int(Meta.stat(s[0])))
		h.add_child(UiKit.label(val, 28, UiKit.GOLD, 6))
		g.add_child(pc)
	return m


func _page_flights() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	for i in Game.LEVELS.size():
		var lvl: Dictionary = Game.LEVELS[i]
		var open := Game.is_unlocked(i)
		var pc := PanelContainer.new()
		pc.mouse_filter = Control.MOUSE_FILTER_STOP
		pc.custom_minimum_size = Vector2(0, 62)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		pc.add_child(h)
		h.add_child(UiKit.label("%d" % (i + 1), 28, Color(1, 1, 1, 0.4), 6, true))
		var nm := UiKit.label(tr(lvl.title) if open else "???", 28, Color.WHITE if open else Color(1, 1, 1, 0.4), 6)
		nm.custom_minimum_size = Vector2(300, 0)
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(nm)
		var rt := UiKit.label("%s > %s" % [lvl.from, lvl.to], 22, Color(1, 1, 1, 0.5), 5, true)
		rt.custom_minimum_size = Vector2(170, 0)
		rt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(rt)
		var best: int = int(Game.progress.get(lvl.id, 0))
		for k in 3:
			var s := MetaUi.icon_rect("star", 34)
			if k >= best:
				s.modulate = Color(0.3, 0.32, 0.42, 0.7)
			h.add_child(s)
		var tips := UiKit.label("$%d" % int(Game.best_tips[lvl.id]) if Game.best_tips.has(lvl.id) else "--", 26, Color("7fe08a") if Game.best_tips.has(lvl.id) else Color(1, 1, 1, 0.3), 6)
		tips.custom_minimum_size = Vector2(110, 0)
		tips.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(tips)
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(gap)
		for done in Meta.challenge_flags(lvl):
			var c := MetaUi.icon_rect("check" if done else "lock", 32)
			if not done:
				c.modulate = Color(1, 1, 1, 0.25)
			h.add_child(c)
		v.add_child(pc)
		var idx := cells.size()
		cells.append({"node": pc, "lvl": lvl, "open": open})
		pc.gui_input.connect(func(e): _cell_mouse(idx, e))
	return v


# ------------------------------------------------------------------ detail & selection

func _refresh() -> void:
	for i in cells.size():
		var c: Dictionary = cells[i]
		var on := i == sel
		var col := UiKit.GOLD
		var bg := Color(1, 1, 1, 0.04)
		if c.has("ach"):
			col = UiKit.GOLD if c.got else Color(1, 1, 1, 0.12)
			bg = Color(UiKit.GOLD, 0.12) if c.got else Color(1, 1, 1, 0.03)
		var sb := UiKit.box(bg.lightened(0.1) if on else bg, 16, UiKit.CREAM if on else col, 4 if on else 2, 10)
		if on:
			sb.bg_color = Color(1, 1, 1, 0.12)
		c.node.add_theme_stylebox_override("panel", sb)
	for ch in d_extra.get_children():
		d_extra.remove_child(ch)
		ch.queue_free()
	match TABS[tab].id:
		"ach": _detail_ach()
		"stats": _detail_stats()
		"flights": _detail_flight()
	_scroll_to_sel()


func _detail_ach() -> void:
	if cells.is_empty():
		return
	var c: Dictionary = cells[sel]
	var a: Dictionary = c.ach
	d_icon.texture = MetaUi.icon("secret" if c.secret else a.icon)
	d_icon.modulate = Color.WHITE if c.got else Color(0.5, 0.52, 0.62)
	d_title.text = tr("Hidden achievement") if c.secret else tr(a.name)
	d_title.label_settings.font_color = UiKit.GOLD if c.got else Color.WHITE
	if c.got:
		var when := Time.get_date_string_from_unix_time(int(Meta.data.ach.get(a.id, 0)))
		d_sub.text = tr("UNLOCKED  %s") % when
		d_sub.label_settings.font_color = Color("7fe08a")
	else:
		d_sub.text = tr("LOCKED")
		d_sub.label_settings.font_color = Color(1, 1, 1, 0.45)
	d_text.text = tr("Keep flying to find out...") if c.secret else tr(a.desc)
	if not c.secret and a.has("stat") and not c.got and float(a.n) > 1.0:
		d_extra.add_child(UiKit.label(tr("Progress: %s / %s") % [MetaCatalog.fmt(int(Meta.stat(a.stat))), MetaCatalog.fmt(int(a.n))], 24, Color("7fd0ff"), 5))
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	r.add_child(MetaUi.icon_rect("miles", 34))
	r.add_child(UiKit.label(tr("+%s Air Miles") % MetaCatalog.fmt(int(a.get("miles", 0))), 26, UiKit.GOLD, 6))
	d_extra.add_child(r)
	if a.has("item") and not c.secret:
		var it := MetaCatalog.item(a.item)
		var r2 := HBoxContainer.new()
		r2.add_theme_constant_override("separation", 8)
		r2.add_child(MetaUi.icon_rect("shirt", 34))
		r2.add_child(UiKit.label(tr("Unlocks: %s") % tr(it.get("name", "?")), 26, MetaUi.rarity_color(it.get("rarity", "common")), 6))
		d_extra.add_child(r2)


func _detail_stats() -> void:
	d_icon.texture = MetaUi.icon("plane")
	d_icon.modulate = Color.WHITE
	d_title.text = Meta.airline_name()
	d_title.label_settings.font_color = UiKit.GOLD
	var lv := Meta.airline_level()
	d_sub.text = tr("LEVEL %d  ·  %s") % [lv, MetaCatalog.level_title(lv).to_upper()]
	d_sub.label_settings.font_color = Color("7fd0ff")
	d_text.text = tr("%d flights flown, %s on duty.\n\nAir Miles in the bank: %s\nEarned in total: %s") % [
		int(Meta.stat("flights")), MetaUi.fmt_time(Meta.stat("playtime")), MetaCatalog.fmt(Meta.miles()), MetaCatalog.fmt(Meta.lifetime())]
	d_extra.add_child(UiKit.label(tr("Campaign stars: %d / %d") % [Game.total_stars(), Game.LEVELS.size() * 3], 26, UiKit.GOLD, 6))
	d_extra.add_child(UiKit.label(tr("Challenges: %d / %d") % [Meta.challenges_completed(), Game.LEVELS.size() * 3], 26, Color("7fe08a"), 6))
	d_extra.add_child(UiKit.label(tr("Locker items: %d  ·  Upgrades: %d") % [Meta.owned_count(), Meta.total_upgrades()], 24, Color(1, 1, 1, 0.7), 5))


func _detail_flight() -> void:
	if cells.is_empty():
		return
	var c: Dictionary = cells[sel]
	var lvl: Dictionary = c.lvl
	d_icon.texture = MetaUi.icon("plane" if c.open else "lock")
	d_icon.modulate = Game.PLANES[lvl.plane].livery.lightened(0.3) if c.open else Color.WHITE
	d_title.text = tr(lvl.title) if c.open else tr("Locked flight")
	d_title.label_settings.font_color = UiKit.GOLD
	d_sub.text = "%s > %s  ·  %s" % [lvl.from, lvl.to, tr(Game.PLANES[lvl.plane].name).to_upper()]
	d_sub.label_settings.font_color = Color("7fd0ff")
	d_text.text = tr(lvl.get("blurb", "")) if c.open else tr("Earn a star on the previous flight to unlock it.")
	d_extra.add_child(UiKit.label(tr("CHALLENGES"), 20, Color(UiKit.GOLD, 0.8), 0, true))
	var flags: Array = Meta.challenge_flags(lvl)
	var cl := Challenges.for_level(lvl)
	for i in cl.size():
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var ok: bool = flags[i]
		var ic := MetaUi.icon_rect("check" if ok else Challenges.icon(cl[i]), 34)
		if not ok:
			ic.modulate = Color(1, 1, 1, 0.5)
		h.add_child(ic)
		var l := UiKit.label(Challenges.text(cl[i]), 24, Color("7fe08a") if ok else Color(1, 1, 1, 0.75), 5)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(380, 0)
		h.add_child(l)
		d_extra.add_child(h)


func _scroll_to_sel() -> void:
	await get_tree().process_frame
	if sel < 0 or sel >= cells.size() or not is_instance_valid(scroll):
		return
	var n: Control = cells[sel].node
	var top := n.position.y
	var bottom := top + n.size.y + 20
	if top < scroll.scroll_vertical:
		scroll.scroll_vertical = int(maxf(0.0, top - 10))
	elif bottom > scroll.scroll_vertical + scroll.size.y:
		scroll.scroll_vertical = int(bottom - scroll.size.y)


func _cell_mouse(i: int, e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT and sel != i:
			sel = i
			Audio.play("ui_move", -6.0, 0.0)
			_refresh()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll.scroll_vertical += 60
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll.scroll_vertical -= 60


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_TAB:
				_set_tab(tab + (-1 if event.shift_pressed else 1))
			KEY_Q, KEY_PAGEUP, KEY_BRACKETLEFT:
				_set_tab(tab - 1)
			KEY_PAGEDOWN, KEY_BRACKETRIGHT:
				_set_tab(tab + 1)
	if event is InputEventMouseButton and event.pressed and TABS[tab].id == "stats":
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll.scroll_vertical += 60
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll.scroll_vertical -= 60


func _process(dt: float) -> void:
	t += dt
	if MetaUi.pad_edge(JOY_BUTTON_LEFT_SHOULDER):
		_set_tab(tab - 1)
	if MetaUi.pad_edge(JOY_BUTTON_RIGHT_SHOULDER):
		_set_tab(tab + 1)
	var n := InputHub.any_nav()
	if n != Vector2i.ZERO:
		match TABS[tab].id:
			"ach":
				var s := sel
				if n.x != 0:
					s = clampi(sel + n.x, 0, cells.size() - 1)
				else:
					s = sel + n.y * ACOLS
					if s < 0 or s >= cells.size():
						s = sel
				if s != sel:
					sel = s
					Audio.play("ui_move", -6.0, 0.0)
					_refresh()
			"flights":
				if n.y != 0:
					sel = wrapi(sel + n.y, 0, cells.size())
					Audio.play("ui_move", -6.0, 0.0)
					_refresh()
				elif n.x != 0:
					_set_tab(tab + n.x)
			"stats":
				if n.y != 0:
					scroll.scroll_vertical += n.y * 80
				elif n.x != 0:
					_set_tab(tab + n.x)
	if InputHub.any_pressed("back") != "":
		_leave()


func _leave() -> void:
	Audio.play("ui_back", -4.0, 0.0)
	get_parent().goto("title")

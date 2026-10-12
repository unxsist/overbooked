class_name JoinScreen
extends Control
## Crew check-in: devices join by pressing grab; any crew member presses
## grab again to continue. Back leaves (or returns to title).
## AI crew: Use adds an AI attendant to the open seat under the cursor (or removes
## the AI under it), left/right picks a seat, up/down sets the AI's skill. Mouse works too.

var backdrop: Backdrop
var slots: Array = []  # PanelContainer per seat
var crew := {}  # device -> Attendant (3D preview)
var ready_banner: PanelContainer
var ready_keys: HBoxContainer
var fx: Confetti
var t := 0.0
var _cooldown := 0.25
var _pulse: Array = []  # labels that breathe
var _was_ready := false
var _banner_t := 0.0
var cursor := -1  # slot the AI controls act on (an AI card or the first open seat)
var _last_skill := CrewAI.DEFAULT_SKILL
var sub_label: Label
var cursor_arrow: TextureRect


func _ready() -> void:
	backdrop = Backdrop.new()
	add_child(backdrop)
	backdrop.orbit_speed = 0.0
	backdrop.orbit = 0.0
	backdrop.focus = Vector3(2.6, 0.2, 0.6)
	backdrop.radius = 7.5
	backdrop.height = 5.2
	# darken the bottom so the cards read
	var grad := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.04, 0.12, 0.35))
	g.set_color(1, Color(0.03, 0.04, 0.12, 0.75))
	g.add_point(0.3, Color(0.03, 0.04, 0.12, 0.0))
	g.add_point(0.6, Color(0.03, 0.04, 0.12, 0.0))
	gt.gradient = g
	gt.fill_to = Vector2(0, 1)
	grad.texture = gt
	grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	grad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(grad)
	# title ribbon
	var top := VBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.offset_top = 34
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 10)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	var ribbon := PanelContainer.new()
	var rsb := UiKit.box(UiKit.RED, 16, Color("a52a26"), 0, 30)
	rsb.border_width_bottom = 9
	ribbon.add_theme_stylebox_override("panel", rsb)
	ribbon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	top.add_child(ribbon)
	var rh := HBoxContainer.new()
	rh.add_theme_constant_override("separation", 18)
	ribbon.add_child(rh)
	rh.add_child(UiKit.icon_rect("captain", 60))
	rh.add_child(UiKit.fit(UiKit.shadowed(tr("CREW CHECK-IN"), 76, UiKit.CREAM, 14), 1000.0))
	rh.add_child(UiKit.icon_rect("bag", 60))
	var sub := UiKit.label(tr("Up to 4 flight attendants. Grab a uniform!"), 30, Color.WHITE, 10)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(sub)
	sub_label = sub
	# seat cards
	var row := HBoxContainer.new()
	row.anchor_left = 0.0
	row.anchor_right = 1.0
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.offset_top = -400
	row.offset_bottom = -86
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 28)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	for i in 4:
		var pc := PanelContainer.new()
		pc.custom_minimum_size = Vector2(410, 300)
		pc.mouse_filter = Control.MOUSE_FILTER_STOP
		pc.gui_input.connect(func(e): _slot_mouse(i, e))
		row.add_child(pc)
		slots.append(pc)
	# ready banner
	ready_banner = PanelContainer.new()
	var bsb := UiKit.box(UiKit.GOLD, 24, Color("c99a1e"), 0, 30)
	bsb.border_width_bottom = 10
	bsb.shadow_color = Color(0, 0, 0, 0.35)
	bsb.shadow_size = 0
	bsb.shadow_offset = Vector2(0, 8)
	ready_banner.add_theme_stylebox_override("panel", bsb)
	ready_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	ready_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ready_banner.offset_top = 210
	ready_banner.offset_bottom = 290
	ready_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ready_banner)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 16)
	bh.alignment = BoxContainer.ALIGNMENT_CENTER
	ready_banner.add_child(bh)
	bh.add_child(UiKit.icon_rect("check", 48))
	bh.add_child(UiKit.label(tr("READY!"), 46, UiKit.INK, 0, true))
	# one sentence for translators; the keycaps go where {keys} is
	var press_parts := tr("Press {keys} to continue").split("{keys}")
	if press_parts[0].strip_edges() != "":
		bh.add_child(UiKit.label(press_parts[0].strip_edges(), 36, UiKit.INK))
	ready_keys = HBoxContainer.new()
	ready_keys.add_theme_constant_override("separation", 8)
	bh.add_child(ready_keys)
	if press_parts.size() > 1 and press_parts[1].strip_edges() != "":
		bh.add_child(UiKit.label(press_parts[1].strip_edges(), 36, UiKit.INK))
	ready_banner.visible = false
	var hints := UiKit.hint_bar([[UiKit.action_keys("grab"), tr("Join / continue")], [UiKit.action_keys("use"), tr("Add / remove AI crew")],
		[["@l", "@r"], tr("Pick seat")], [["@u", "@d"], tr("AI skill")], [UiKit.action_keys("back"), tr("Leave")]], 22)
	hints.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hints.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hints.offset_top = -66
	hints.offset_bottom = -24
	hints.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(hints)
	fx = Confetti.new()
	add_child(fx)
	# gold chevron over the seat the AI controls act on
	var img := Image.create(9, 6, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 5:
		for x in range(y, 9 - y):
			img.set_pixel(x, y, UiKit.INK if (x == y or x == 8 - y or y == 0) else UiKit.GOLD)
	img.set_pixel(4, 5, UiKit.INK)
	cursor_arrow = TextureRect.new()
	cursor_arrow.texture = ImageTexture.create_from_image(img)
	cursor_arrow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cursor_arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cursor_arrow.size = Vector2(60, 40)
	cursor_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cursor_arrow)
	_refresh()


func _clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


func _free_keys() -> Array:
	# grab keys of devices that haven't joined yet
	var out := []
	for d in ["kb0", "kb1", "pad0"]:
		var used := Game.players.any(func(p): return p.device == d or (d == "pad0" and p.device.begins_with("pad")))
		if not used or d == "pad0":
			var k := InputHub.hint(d, "grab")
			if not out.has(k):
				out.append(k)
	return out


func _refresh() -> void:
	_pulse.clear()
	_fix_cursor()
	for i in 4:
		var pc: PanelContainer = slots[i]
		_clear(pc)
		if i < Game.players.size() and Game.players[i].get("ai", false):
			_fill_ai(pc, i, Game.players[i])
		elif i < Game.players.size():
			_fill_joined(pc, i, Game.players[i])
		else:
			_fill_empty(pc, i)
	var solo := Game.players.size() == 1 and Game.human_players().size() == 1
	sub_label.text = tr("Playing solo? Add an AI crew member to lend a hand!") if solo else tr("Up to 4 flight attendants. Grab a uniform!")
	sub_label.label_settings.font_color = UiKit.GOLD if solo else Color.WHITE
	# ready banner (only humans can press continue)
	_clear(ready_keys)
	var keys := []
	for p in Game.human_players():
		var k := InputHub.hint(p.device, "grab")
		if not keys.has(k):
			keys.append(k)
	for k in keys:
		ready_keys.add_child(UiKit.keycap(k, 30))
	var ready := not Game.human_players().is_empty()
	ready_banner.visible = ready
	if ready and not _was_ready:
		_banner_t = 0.0
	_was_ready = ready
	_sync_crew()


func _fill_joined(pc: PanelContainer, i: int, p: Dictionary) -> void:
	var c: Color = Game.PLAYER_COLORS[p.color]
	var sb := UiKit.box(Color(0.06, 0.07, 0.13, 0.92), 20, c, 5, 0)
	sb.shadow_color = Color(c, 0.35)
	sb.shadow_size = 14
	pc.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	pc.add_child(v)
	var head := PanelContainer.new()
	var hsb := UiKit.box(c, 0, Color(0, 0, 0, 0), 0, 16)
	hsb.corner_radius_top_left = 15
	hsb.corner_radius_top_right = 15
	hsb.border_width_bottom = 6
	hsb.border_color = c.darkened(0.35)
	head.add_theme_stylebox_override("panel", hsb)
	v.add_child(head)
	var hh := HBoxContainer.new()
	hh.add_theme_constant_override("separation", 12)
	head.add_child(hh)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UiKit.box(Color.WHITE, 10, Color(0, 0, 0, 0), 0, 10))
	badge.add_child(UiKit.label("P%d" % (i + 1), 30, c.darkened(0.3), 0, true))
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hh.add_child(badge)
	var nm := UiKit.label(tr(Game.PLAYER_NAMES[p.color]).to_upper(), 44, Color.WHITE, 10, true)
	nm.label_settings.outline_color = c.darkened(0.55)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hh.add_child(nm)
	hh.add_child(UiKit.icon_rect("check", 40))
	var body := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		body.add_theme_constant_override("margin_" + side, 16)
	v.add_child(body)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 10)
	body.add_child(bv)
	var dev := UiKit.label(InputHub.device_label(p.device), 24, Color(1, 1, 1, 0.6), 0)
	dev.clip_text = true
	bv.add_child(dev)
	for a in [["grab", tr("Grab / serve")], ["use", tr("Use (hold)")], ["dash", tr("Dash")]]:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 12)
		var kc := UiKit.keycap(InputHub.hint(p.device, a[0]), 22)
		kc.custom_minimum_size = Vector2(130, 0)
		kc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var kwrap := HBoxContainer.new()
		kwrap.custom_minimum_size = Vector2(150, 0)
		kwrap.add_child(kc)
		r.add_child(kwrap)
		var l := UiKit.label(a[1], 28, Color.WHITE, 6)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		r.add_child(l)
		bv.add_child(r)


func _fill_empty(pc: PanelContainer, i: int) -> void:
	var sb := UiKit.box(Color(0.06, 0.07, 0.13, 0.5), 20, Color(1, 1, 1, 0.22), 3, 16)
	pc.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	pc.add_child(v)
	var seat := UiKit.icon_rect("seat", 72)
	seat.modulate = Color(1, 1, 1, 0.35)
	seat.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(seat)
	var l := UiKit.label(tr("P%d  -  open seat") % (i + 1), 24, Color(1, 1, 1, 0.6), 0, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var press := UiKit.label(tr("Press to join!"), 38, UiKit.CREAM, 10)
	press.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(press)
	_pulse.append(press)
	var keys := HBoxContainer.new()
	keys.alignment = BoxContainer.ALIGNMENT_CENTER
	keys.add_theme_constant_override("separation", 8)
	var free := _free_keys()
	for k in free.size():
		if k > 0:
			keys.add_child(UiKit.label("/", 24, Color(1, 1, 1, 0.4)))
		keys.add_child(UiKit.keycap(free[k], 24))
	v.add_child(keys)
	if i == cursor:
		# the AI offer lives on the first open seat
		sb.border_color = Color(UiKit.GOLD, 0.8)
		sb.set_border_width_all(4)
		seat.visible = false
		var add := HBoxContainer.new()
		add.alignment = BoxContainer.ALIGNMENT_CENTER
		add.add_theme_constant_override("separation", 8)
		add.add_child(UiKit.label(tr("or"), 22, Color(1, 1, 1, 0.55)))
		var uk := UiKit.action_keys("use")
		for k in uk.size():
			if k > 0:
				add.add_child(UiKit.label("/", 22, Color(1, 1, 1, 0.4)))
			add.add_child(UiKit.keycap(uk[k], 22))
		add.add_child(UiKit.fit(UiKit.label(tr("Add AI crew"), 26, UiKit.GOLD, 8, true), 250.0))
		v.add_child(add)


func _sync_crew() -> void:
	var want := {}
	for i in Game.players.size():
		want[Game.players[i].device] = i
	for d in crew.keys():
		if not want.has(d):
			crew[d].queue_free()
			crew.erase(d)
	for d in want:
		var i: int = want[d]
		var pos := Vector3(2.0 + (i - (Game.players.size() - 1) * 0.5) * 0.9, 0, 0.0)
		if not crew.has(d):
			var a := backdrop.add_attendant(Game.players[i].color, pos, d)
			a.rig.poke(1.0)
			crew[d] = a
		crew[d].position = pos
		if Game.players[i].get("ai", false):
			var skill: String = Game.players[i].get("skill", CrewAI.DEFAULT_SKILL)
			if crew[d].get_meta("skill", "") != skill:
				crew[d].set_meta("skill", skill)
				CrewAI.attach_badge(crew[d], skill)


func _pop_slot(i: int) -> void:
	var pc: PanelContainer = slots[i]
	pc.pivot_offset = pc.size * 0.5
	pc.scale = Vector2(0.75, 0.75)
	create_tween().tween_property(pc, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	fx.sparkle(pc.get_global_rect().get_center(), 12, 200.0, Game.PLAYER_COLORS[Game.players[i].color].lightened(0.3))


func _process(dt: float) -> void:
	t += dt
	_cooldown -= dt
	for a in crew.values():
		a.facing = Vector3(0, 0, 1)
		a.rig.rotation.y = lerp_angle(a.rig.rotation.y, PI, dt * 6.0)
		a.rig.working = fmod(Time.get_ticks_msec() / 1000.0 + a.index, 3.0) < 0.6
	for i in _pulse.size():
		var n: Control = _pulse[i]
		var k := 0.5 + 0.5 * sin(t * 4.0 - i * 0.6)
		n.modulate.a = 0.7 + 0.3 * k
		n.pivot_offset = n.size * 0.5
		n.scale = Vector2.ONE * (1.0 + 0.06 * k)
	# joined cards bob gently; the ready banner breathes
	for i in Game.players.size():
		var pc: PanelContainer = slots[i]
		pc.rotation = sin(t * 1.8 + i * 1.1) * 0.008
	if ready_banner.visible:
		_banner_t += dt
		ready_banner.pivot_offset = ready_banner.size * 0.5
		var pop := UiKit.back_ease(minf(1.0, _banner_t / 0.4))
		ready_banner.scale = Vector2.ONE * (0.4 + 0.6 * pop) * (1.0 + 0.025 * sin(t * 5.0))
	cursor_arrow.visible = cursor >= 0 and cursor < 4
	if cursor_arrow.visible:
		var r: Rect2 = slots[cursor].get_global_rect()
		cursor_arrow.global_position = Vector2(r.get_center().x - 30, r.position.y - 50 - absf(sin(t * 5.0)) * 10.0)
	if _cooldown > 0.0:
		return
	if _ai_input():
		return
	for d in InputHub.devices():
		if d.begins_with("ai"):
			continue
		var joined := Game.players.any(func(p): return p.device == d)
		if InputHub.pressed(d, "grab"):
			if joined:
				Audio.play("ui_confirm", -2.0, 0.0)
				get_parent().goto(Game.after_join)
				return
			var bots: Array = Game.players.filter(func(p): return p.get("ai", false))
			if Game.players.size() >= 4 and not bots.is_empty():
				Game.remove_player(bots.back().device)  # a human takes the last AI's seat
			var idx := Game.add_player(d)
			if idx >= 0:
				Audio.play("join", -2.0, 0.0)
				_refresh()
				_pop_slot(idx)
		elif InputHub.pressed(d, "back"):
			if joined:
				Game.remove_player(d)
				Audio.play("ui_back", -4.0, 0.0)
				if Game.human_players().is_empty():
					Game.players = []  # nobody left to fly with the AI crew
					get_parent().goto("title")
					return
				_refresh()


# ------------------------------------------------------------------ AI crew

## Slots the AI controls can act on: every AI card plus the first open seat.
func _ai_targets() -> Array:
	var out: Array = []
	for i in Game.players.size():
		if Game.players[i].get("ai", false):
			out.append(i)
	if Game.players.size() < 4:
		out.append(Game.players.size())
	return out


func _fix_cursor() -> void:
	var tg := _ai_targets()
	if tg.is_empty():
		cursor = -1
	elif not tg.has(cursor):
		# nearest target at or after the old spot (the open seat on first visit)
		var pick: int = tg.back()
		for t2 in tg:
			if t2 >= cursor and cursor >= 0:
				pick = t2
				break
		cursor = pick


func _is_ai_slot(i: int) -> bool:
	return i >= 0 and i < Game.players.size() and Game.players[i].get("ai", false)


## Keyboard / gamepad controls for the AI crew. Returns true when it handled input.
func _ai_input() -> bool:
	var tg := _ai_targets()
	var n := InputHub.any_nav()
	if n.x != 0 and tg.size() > 1:
		var k := tg.find(cursor)
		cursor = tg[wrapi(k + n.x, 0, tg.size())]
		Audio.play("ui_move", -8.0, 0.0)
		_refresh()
		_nudge(cursor)
		return true
	if n.y != 0 and _is_ai_slot(cursor):
		_set_skill(cursor, CrewAI.next_skill(Game.players[cursor].get("skill", CrewAI.DEFAULT_SKILL), -n.y))
		return true
	if InputHub.any_pressed("use") != "":
		if _is_ai_slot(cursor):
			_remove_ai(cursor)
		elif cursor >= 0 and cursor == Game.players.size():
			_add_ai()
		return true
	return false


func _add_ai() -> void:
	var idx := Game.add_ai_player(_last_skill)
	if idx < 0:
		return
	Audio.play("join", -2.0, 0.0)
	cursor = idx
	_refresh()
	_pop_slot(idx)
	crew[Game.players[idx].device].rig.poke(1.0)


func _remove_ai(i: int) -> void:
	Game.remove_player(Game.players[i].device)
	Audio.play("ui_back", -4.0, 0.0)
	_refresh()


func _set_skill(i: int, skill: String) -> void:
	if not _is_ai_slot(i) or Game.players[i].get("skill", "") == skill:
		return
	Game.players[i]["skill"] = skill
	_last_skill = skill
	Audio.play("ui_move", -6.0, 0.0)
	_refresh()
	var d: String = Game.players[i].device
	if crew.has(d):
		crew[d].rig.poke(0.8)


func _nudge(i: int) -> void:
	var pc: PanelContainer = slots[i]
	pc.pivot_offset = pc.size * 0.5
	pc.scale = Vector2(1.04, 1.04)
	create_tween().tween_property(pc, "scale", Vector2.ONE, 0.18)


func _slot_mouse(i: int, e: InputEvent) -> void:
	if _cooldown > 0.0:
		return
	var tg := _ai_targets()
	if e is InputEventMouseMotion and tg.has(i) and cursor != i:
		cursor = i
		_refresh()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if i >= Game.players.size():
			cursor = Game.players.size()
			_add_ai()


func _fill_ai(pc: PanelContainer, i: int, p: Dictionary) -> void:
	var c: Color = Game.PLAYER_COLORS[p.color]
	var skill: String = p.get("skill", CrewAI.DEFAULT_SKILL)
	var sel := i == cursor
	var sb := UiKit.box(Color(0.06, 0.07, 0.13, 0.92), 20, UiKit.GOLD if sel else c, 5, 0)
	sb.shadow_color = Color(UiKit.GOLD if sel else c, 0.35)
	sb.shadow_size = 14
	pc.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(v)
	var head := PanelContainer.new()
	var hsb := UiKit.box(c, 0, Color(0, 0, 0, 0), 0, 16)
	hsb.corner_radius_top_left = 15
	hsb.corner_radius_top_right = 15
	hsb.border_width_bottom = 6
	hsb.border_color = c.darkened(0.35)
	head.add_theme_stylebox_override("panel", hsb)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	var hh := HBoxContainer.new()
	hh.add_theme_constant_override("separation", 12)
	head.add_child(hh)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UiKit.box(Color.WHITE, 10, Color(0, 0, 0, 0), 0, 10))
	badge.add_child(UiKit.label("P%d" % (i + 1), 30, c.darkened(0.3), 0, true))
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hh.add_child(badge)
	var nm := UiKit.label(tr(Game.PLAYER_NAMES[p.color]).to_upper(), 44, Color.WHITE, 10, true)
	nm.label_settings.outline_color = c.darkened(0.55)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hh.add_child(nm)
	var tag := CrewAI.ui_tag(skill, 24)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hh.add_child(tag)
	# remove button (mouse)
	var x := PanelContainer.new()
	x.add_theme_stylebox_override("panel", UiKit.box(Color(0, 0, 0, 0.25), 8, Color(1, 1, 1, 0.5), 2, 6))
	x.mouse_filter = Control.MOUSE_FILTER_STOP
	x.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	x.tooltip_text = tr("Remove AI crew member")
	x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var xl := UiKit.label("X", 24, Color.WHITE, 4, true)
	xl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	x.add_child(xl)
	x.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_remove_ai(i))
	hh.add_child(x)
	var body := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		body.add_theme_constant_override("margin_" + side, 16)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(body)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 10)
	bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(bv)
	bv.add_child(UiKit.label(tr("AI crew member  -  skill"), 24, Color(1, 1, 1, 0.6), 0))
	# skill picker: three chips, click or up/down
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 8)
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bv.add_child(chips)
	for s2 in CrewAI.SKILLS:
		var info := CrewAI.skill_info(s2)
		var on: bool = s2 == skill
		var col: Color = info.color
		var chip := PanelContainer.new()
		var csb := UiKit.box(col if on else Color(1, 1, 1, 0.06), 10, col if on else Color(1, 1, 1, 0.25), 3 if on else 2, 10)
		csb.content_margin_top = 4
		csb.content_margin_bottom = 4
		chip.add_theme_stylebox_override("panel", csb)
		chip.mouse_filter = Control.MOUSE_FILTER_STOP
		chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cl := UiKit.label(tr(String(info.name)).to_upper(), 24, UiKit.INK if on else Color(1, 1, 1, 0.7), 0, true)
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.add_child(cl)
		chip.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				cursor = i
				_set_skill(i, s2))
		chips.add_child(chip)
	var desc := UiKit.label(tr(String(CrewAI.skill_info(skill).desc)), 22, Color(1, 1, 1, 0.85), 0)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	bv.add_child(desc)
	if sel:
		var hint := HBoxContainer.new()
		hint.add_theme_constant_override("separation", 6)
		hint.add_child(UiKit.keycap("@u", 18))
		hint.add_child(UiKit.keycap("@d", 18))
		hint.add_child(UiKit.label(tr("skill") + "   ", 20, Color(1, 1, 1, 0.75)))
		var uk := UiKit.action_keys("use")
		for k in uk.size():
			if k > 0:
				hint.add_child(UiKit.label("/", 18, Color(1, 1, 1, 0.4)))
			hint.add_child(UiKit.keycap(uk[k], 18))
		hint.add_child(UiKit.label(tr("remove"), 20, Color(1, 1, 1, 0.75)))
		bv.add_child(hint)

class_name JoinScreen
extends Control
## Crew check-in: devices join by pressing grab; any crew member presses
## grab again to continue. Back leaves (or returns to title).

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
	rh.add_child(UiKit.shadowed("CREW CHECK-IN", 76, UiKit.CREAM, 14))
	rh.add_child(UiKit.icon_rect("bag", 60))
	var sub := UiKit.label("Up to 4 flight attendants. Grab a uniform!", 30, Color.WHITE, 10)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(sub)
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
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	bh.add_child(UiKit.label("READY!", 46, UiKit.INK, 0, true))
	bh.add_child(UiKit.label("Press", 36, UiKit.INK))
	ready_keys = HBoxContainer.new()
	ready_keys.add_theme_constant_override("separation", 8)
	bh.add_child(ready_keys)
	bh.add_child(UiKit.label("to continue", 36, UiKit.INK))
	ready_banner.visible = false
	var hints := UiKit.hint_bar([[UiKit.action_keys("grab"), "Join / continue"], [UiKit.action_keys("back"), "Leave"]], 22)
	hints.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hints.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hints.offset_top = -66
	hints.offset_bottom = -24
	hints.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(hints)
	fx = Confetti.new()
	add_child(fx)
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
	for i in 4:
		var pc: PanelContainer = slots[i]
		_clear(pc)
		if i < Game.players.size():
			_fill_joined(pc, i, Game.players[i])
		else:
			_fill_empty(pc, i)
	# ready banner
	_clear(ready_keys)
	var keys := []
	for p in Game.players:
		var k := InputHub.hint(p.device, "grab")
		if not keys.has(k):
			keys.append(k)
	for k in keys:
		ready_keys.add_child(UiKit.keycap(k, 30))
	var ready := not Game.players.is_empty()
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
	var nm := UiKit.label(Game.PLAYER_NAMES[p.color].to_upper(), 44, Color.WHITE, 10, true)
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
	for a in [["grab", "Grab / serve"], ["use", "Use (hold)"], ["dash", "Dash"]]:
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
	var l := UiKit.label("P%d  -  open seat" % (i + 1), 24, Color(1, 1, 1, 0.6), 0, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var press := UiKit.label("Press to join!", 38, UiKit.CREAM, 10)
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
	if _cooldown > 0.0:
		return
	for d in InputHub.devices():
		var joined := Game.players.any(func(p): return p.device == d)
		if InputHub.pressed(d, "grab"):
			if joined:
				Audio.play("ui_confirm", -2.0, 0.0)
				get_parent().goto(Game.after_join)
				return
			var idx := Game.add_player(d)
			if idx >= 0:
				Audio.play("join", -2.0, 0.0)
				_refresh()
				_pop_slot(idx)
		elif InputHub.pressed(d, "back"):
			if joined:
				Game.remove_player(d)
				Audio.play("ui_back", -4.0, 0.0)
				_refresh()
				if Game.players.is_empty():
					get_parent().goto("title")
					return

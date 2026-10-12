class_name Coach
extends Node
## In-flight coaching for new mechanics. At the start of a flight a card lists
## what's new; then, the first time each mechanic actually shows up, a short tip
## slides in with the players' real keys and a bouncing arrow over the thing to
## use. Each tip is shown once per save (Game.seen). The request that triggered a
## tip gets its patience topped up, so learning never costs you.

const SHOW_TIME := 8.5
const GAP := 2.5

var flight: Flight
var panel: PanelContainer
var icon: TextureRect
var title: Label
var text: Label
var timer_bar: ColorRect
var _bar_holder: Control
var intro: PanelContainer
var arrow: Billboard
var current := ""
var _t := 0.0
var _gap := 1.0
var _target: Variant = null
var _shown := {}
var _intro_done := false


func setup(f: Flight) -> void:
	flight = f
	_build_panel()
	arrow = Billboard.make(_arrow_tex(), 0.05)
	arrow.visible = false
	arrow.modulate = Color(1.3, 1.2, 0.6)
	f.world.add_child(arrow)
	if f.tutorial:
		# the guided first flight teaches its own mechanics step by step
		for m in f.lvl.get("new", []):
			_shown[m] = true


## True while a tip or the intro card is on screen (the HUD hides its objective pill).
func showing() -> bool:
	return (panel != null and panel.visible) or (intro != null and intro.visible)


func enabled() -> bool:
	return Game.settings.get("coach", true) and not OS.get_cmdline_user_args().has("--bot")


# ------------------------------------------------------------------ triggers

## Returns a target (Node, Vector3, or true for "no arrow") when the mechanic is
## happening right now, otherwise null.
func _trigger(id: String) -> Variant:
	var f := flight
	var cruise := f.phase == "cruise"
	match id:
		"bags": return _pax(func(p): return p.state == "need_bag")
		"call": return _req("call")
		"serve":
			if cruise and _req_any(["water", "coffee", "snack"]) != null:
				return _station(func(s): return s is Dispenser and s.kind == "water")
		"safety":
			if f.phase == "taxi":
				for d in f.cabin.demo_spots:
					if not d.done:
						return d
		"jumpseat":
			if f.seat_phase() and f.attendants.any(func(a): return not a.strapped):
				return f.cabin.jump_seats[0]
		"meal":
			if _req("meal") != null:
				return _station(func(s): return s is Oven)
		"trolley":
			if cruise and f.phase_time > 7.0 and f.lvl.get("new", []).has("trolley"):
				return f.trolleys[0]
		"trash":
			if _req("trash") != null:
				return _station(func(s): return s is TrashBin)
		"toilet":
			for t in f.cabin.toilets:
				if t.dirty:
					return t
		"throw":
			if cruise and f.phase_time > 35.0 and f.attendants.any(func(a): return a.held != null and a.held.serves() != ""):
				return true
		"vip": return _pax(func(p): return p.is_vip and not p.request.is_empty() and p.request.type != "toilet")
		"blanket":
			if _req("blanket") != null:
				return _station(func(s): return s is Dispenser and s.kind == "blankets")
		"wine":
			if _req_any(["wine", "ring"]) != null:
				return _station(func(s): return s is Dispenser and s.kind == "water")
		"recline": return _req("fight")
		"proposal": return _req("ring")
		"captain":
			if f.cabin.cockpit.wants_coffee:
				return f.cabin.cockpit
		"turbulence":
			if f.turbulence_on:
				return true
		"baby": return _req("baby")
		"snore": return _req_any(["snore", "chatter"])
		"wifi":
			if f.events.outage:
				return f.cabin.cockpit
		"party":
			for b in f.events.balls:
				if is_instance_valid(b):
					return b
		"kid": return _pax(func(p): return p.state == "running")
		"bins":
			for b in f.floor_bags:
				if is_instance_valid(b) and b.slot_item:
					return b
		"pet", "chicken":
			var pet = f.events.pet
			if pet and is_instance_valid(pet) and (pet.kind == "dog") == (id == "pet"):
				return pet
		"tilt":
			if cruise and f.lvl.get("mods", []).has("tilt") and f.phase_time > 4.0:
				return true
		"doctor":
			var doc = _pax(func(p): return p.doctor_waiting)
			if doc != null:
				return doc
		"ski":
			var sk = _pax(func(p): return p.state in ["walk_in", "at_row", "stow", "need_bag"] and p.bag_tag == "ski" and p.has_bag)
			if sk != null:
				return sk
		"aurora":
			if f.events.event_label == "Northern lights!":
				return _pax(func(p): return p.state == "early_stand")
	# season-2 mechanics report their own triggers
	return f.mech.coach_trigger(id) if f.mech else null


func _pax(cond: Callable) -> Variant:
	for p in flight.passengers:
		if p.visible and cond.call(p):
			return p
	return null


func _req(type: String) -> Variant:
	return _pax(func(p): return not p.request.is_empty() and p.request.type == type)


func _req_any(types: Array) -> Variant:
	return _pax(func(p): return not p.request.is_empty() and types.has(p.request.type))


func _station(cond: Callable) -> Variant:
	for s in flight.cabin.stations:
		if cond.call(s):
			return s
	return null


# ------------------------------------------------------------------ flow

func _process(dt: float) -> void:
	if flight == null:
		return
	if flight.tutorial:
		# the guided first flight teaches its own mechanics; count them as learned
		if flight.phase == "done" and not _intro_done:
			_intro_done = true
			for m in flight.lvl.get("new", []):
				Game.seen[m] = true
			Game.save_progress()
		return
	if not enabled() or flight.phase in ["done", "failed"]:
		_hide()
		return
	if not _intro_done and flight.phase == "boarding" and flight.phase_time > 1.0:
		_intro_done = true
		_show_intro()
	if current != "":
		_t += dt
		timer_bar.size = Vector2(_bar_holder.size.x * clampf(1.0 - _t / SHOW_TIME, 0.0, 1.0), 5)
		_update_arrow()
		if _t >= SHOW_TIME:
			_end()
		return
	_gap -= dt
	if _gap > 0.0 or (intro and intro.visible):
		return
	for id in Game.MECHANICS:
		if Game.seen.has(id) or _shown.has(id):
			continue
		var tgt: Variant = _trigger(id)
		if tgt != null:
			_begin(id, tgt)
			return


func _begin(id: String, tgt: Variant) -> void:
	current = id
	_shown[id] = true
	_target = tgt
	_t = 0.0
	var m: Array = Game.MECHANICS[id]
	icon.texture = UiKit.icon(m[0], 4)
	title.text = tr("NEW!  %s") % tr(m[1]).to_upper()
	text.text = keyed(m[2])
	panel.visible = true
	panel.modulate.a = 0.0
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(0.85, 0.85)
	var tw := panel.create_tween().set_parallel()
	tw.tween_property(panel, "modulate:a", 1.0, 0.2)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Audio.play("ui_confirm", -4.0, 0.0)
	# learning shouldn't cost you: top up the passenger this tip is about
	if tgt is Passenger and not tgt.request.is_empty():
		tgt.request.time = tgt.request.total


func _end() -> void:
	if current != "":
		Game.seen[current] = true
		Game.save_progress()
	current = ""
	_target = null
	_gap = GAP
	arrow.visible = false
	var tw := panel.create_tween()
	tw.tween_property(panel, "modulate:a", 0.0, 0.25)
	tw.tween_callback(func(): panel.visible = false)


func _hide() -> void:
	if panel:
		panel.visible = false
	if intro:
		intro.visible = false
	if arrow:
		arrow.visible = false


func _update_arrow() -> void:
	var p := Vector3.INF
	if typeof(_target) == TYPE_OBJECT and is_instance_valid(_target) and _target is Node and _target.is_inside_tree():
		p = _target.interact_pos() if _target.has_method("interact_pos") else _target.global_position
	elif _target is Vector3:
		p = _target
	if p == Vector3.INF:
		arrow.visible = false
		return
	arrow.visible = true
	arrow.global_position = Vector3(p.x, 2.35 + absf(sin(Time.get_ticks_msec() * 0.006)) * 0.3, p.z)


## Translate a how-to, then swap GRAB / USE for the joined players' keys,
## e.g. "hold [E]" or "hold [E / /]".
func keyed(s: String) -> String:
	var caps := {}
	for act in ["grab", "use"]:
		var keys: Array = []
		for a in CrewAI.humans(flight):
			var k := InputHub.hint(a.device, act)
			if not keys.has(k):
				keys.append(k)
		caps[act] = "[" + " / ".join(keys) + "]"
	return I18n.keyed(tr(s), caps.grab, caps.use)


# ------------------------------------------------------------------ UI

func _build_panel() -> void:
	var root: Control = flight.hud.root
	panel = PanelContainer.new()
	var sb := Hud.panel_style(Color(0.07, 0.09, 0.18, 0.94), Color("ffd76a"), 18)
	sb.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", sb)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -470
	panel.offset_right = 470
	panel.offset_bottom = -104
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.visible = false
	root.add_child(panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	panel.add_child(h)
	var ic_bg := PanelContainer.new()
	ic_bg.add_theme_stylebox_override("panel", Hud.card_style(Color("fff3c4"), 14))
	ic_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic_bg)
	icon = TextureRect.new()
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(72, 72)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic_bg.add_child(icon)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	title = Label.new()
	title.label_settings = Hud.font(28, 6)
	title.label_settings.font_color = Color("ffd76a")
	v.add_child(title)
	text = Label.new()
	text.label_settings = Hud.font(26, 5)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(760, 0)
	v.add_child(text)
	_bar_holder = Control.new()
	_bar_holder.custom_minimum_size = Vector2(0, 5)
	v.add_child(_bar_holder)
	timer_bar = ColorRect.new()
	timer_bar.color = Color("ffd76a")
	timer_bar.size = Vector2(0, 5)
	_bar_holder.add_child(timer_bar)


func _show_intro() -> void:
	var news: Array = flight.lvl.get("new", []).filter(func(m): return Game.MECHANICS.has(m))
	if news.is_empty() or flight.tutorial:
		return
	intro = PanelContainer.new()
	intro.add_theme_stylebox_override("panel", Hud.panel_style(Color(0.07, 0.09, 0.18, 0.94), Color("ffd76a"), 18))
	intro.anchor_left = 0.5
	intro.anchor_right = 0.5
	intro.anchor_top = 1.0
	intro.anchor_bottom = 1.0
	intro.offset_bottom = -104
	intro.grow_horizontal = Control.GROW_DIRECTION_BOTH
	intro.grow_vertical = Control.GROW_DIRECTION_BEGIN
	intro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flight.hud.root.add_child(intro)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	intro.add_child(v)
	var t := Label.new()
	t.text = tr("NEW ON THIS FLIGHT")
	t.label_settings = Hud.font(30, 6)
	t.label_settings.font_color = Color("ffd76a")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	for m in news:
		var md: Array = Game.MECHANICS[m]
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 2)
		var bg := PanelContainer.new()
		bg.add_theme_stylebox_override("panel", Hud.card_style(Color("fff3c4"), 12))
		bg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var ir := TextureRect.new()
		ir.texture = UiKit.icon(md[0], 4)
		ir.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ir.custom_minimum_size = Vector2(56, 56)
		ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		bg.add_child(ir)
		cell.add_child(bg)
		var l := Label.new()
		l.text = tr(md[1])
		l.label_settings = Hud.font(20, 5)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(l)
		row.add_child(cell)
	var sub := Label.new()
	sub.text = tr("You'll get a quick tip the first time each one happens.")
	sub.label_settings = Hud.font(20, 5)
	sub.label_settings.font_color = Color("cfd8ff")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	intro.modulate.a = 0.0
	var tw := intro.create_tween()
	tw.tween_property(intro, "modulate:a", 1.0, 0.3)
	tw.tween_interval(7.0)
	tw.tween_property(intro, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func(): intro.visible = false)
	Audio.play("star", -6.0, 0.0)


static func _arrow_tex() -> ImageTexture:
	var img := Image.create(13, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var k := Color("1c1c24")
	var y := Color("ffd76a")
	for r in 5:
		for x in range(4, 9):
			img.set_pixel(x, r, k if x == 4 or x == 8 or r == 0 else y)
	for r in 6:
		for x in range(r, 13 - r):
			img.set_pixel(x, 5 + r, k if x == r or x == 12 - r else y)
	return ImageTexture.create_from_image(img)

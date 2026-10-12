class_name Tutorial
extends Node
## Guided first flight: an objective card in the HUD plus a bouncing arrow over
## whatever the player should interact with. Scripts a few requests in cruise.

var flight: Flight
var step := -1
var steps: Array = []
var arrow: Billboard
var panel: PanelContainer
var title: Label
var text: Label
var _t := 0.0
var _start_pos := Vector3.ZERO
var _served_at_start := 0
var _forced: Passenger = null
var holding_requests := true


func setup(f: Flight) -> void:
	flight = f
	arrow = Billboard.make(_arrow_tex(), 0.05)
	arrow.visible = false
	arrow.modulate = Color(1.3, 1.2, 0.6)
	f.world.add_child(arrow)
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Hud.panel_style(Color(0.08, 0.1, 0.2, 0.92), Color("ffd76a"), 18))
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -520
	panel.offset_right = 520
	panel.offset_top = -270
	panel.offset_bottom = -150
	f.hud.root.add_child(panel)
	var v := VBoxContainer.new()
	panel.add_child(v)
	title = Label.new()
	title.label_settings = Hud.font(26, 6)
	title.label_settings.font_color = Color("ffd76a")
	v.add_child(title)
	text = Label.new()
	text.label_settings = Hud.font(30, 6)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD
	text.custom_minimum_size = Vector2(1000, 0)
	v.add_child(text)
	var dev: String = CrewAI.lead(f).device  # the first human (AI crew members need no lessons)
	var g := InputHub.hint(dev, "grab")
	var u := InputHub.hint(dev, "use")
	# GRAB / USE in the texts become the lead player's keys
	steps = [
		{"title": tr("WELCOME ABOARD"), "text": tr("Move around with %s. Passengers are boarding!") % ("WASD" if dev == "kb0" else (tr("the arrow keys") if dev == "kb1" else tr("the left stick"))),
			"done": func(): return _t > 3.0 and CrewAI.lead(flight).global_position.distance_to(_start_pos) > 1.2},
		{"title": tr("LUGGAGE"), "text": I18n.keyed(tr("A bag doesn't fit! Stand next to the stuck passenger and press GRAB to take it."), g, u),
			"skip": func(): return flight.phase != "boarding" or (_t > 14.0 and _need_bag() == null),
			"target": func(): return _need_bag(),
			"done": func(): return _held_kind("bag") or (_need_bag() == null and _t > 3.0)},
		{"title": tr("LUGGAGE"), "text": I18n.keyed(tr("Now face an overhead bin with space and press GRAB to stow it."), g, u),
			"skip": func(): return not _held_kind("bag"),
			"target": func(): return _bin_with_space(),
			"done": func(): return not _held_kind("bag")},
		{"title": tr("BEFORE PUSHBACK"), "text": I18n.keyed(tr("Close every open overhead bin (GRAB), and hold USE on the door to shut it."), g, u),
			"wait_phase": "prep",
			"target": func(): return _open_bin() if _open_bin() else flight.cabin.door,
			"done": func(): return flight.phase != "prep"},
		{"title": tr("SAFETY FIRST"), "text": I18n.keyed(tr("Stand on the blue spot in the aisle and hold USE to do the safety demo."), g, u),
			"wait_phase": "taxi",
			"target": func(): return _demo(),
			"done": func(): return _demo() == null},
		{"title": tr("SEATBELTS"), "text": I18n.keyed(tr("Rows with a seatbelt, tray or phone icon need fixing: hold USE next to them."), g, u),
			"target": func(): return _row_with(["belt", "tray", "phone"]),
			"done": func(): return _row_with(["belt", "tray", "phone"]) == null or flight.phase != "taxi"},
		{"title": tr("CREW, SEATS!"), "text": tr("Takeoff! Stand on a yellow jump seat, or you'll fly down the aisle."),
			"wait_phase": "crew_seats",
			"target": func(): return _jump_seat(),
			"done": func(): return flight.phase == "cruise"},
		{"title": tr("FIRST ORDER"), "text": I18n.keyed(tr("Someone wants water. Press GRAB at the water station (blue cup icon), then GRAB on their row."), g, u),
			"start": func(): _force("water"),
			"target": func(): return _water_target(),
			"done": func(): return _forced_done()},
		{"title": tr("COFFEE"), "text": I18n.keyed(tr("Coffee time! Press GRAB on the coffee machine to brew, GRAB again to take the cup, then serve it."), g, u),
			"start": func(): _force("coffee"),
			"target": func(): return _coffee_target(),
			"done": func(): return _forced_done()},
		{"title": tr("CALL BELL"), "text": I18n.keyed(tr("A call bell! Hold USE on that row to find out what they want, then sort it out."), g, u),
			"start": func(): _force("call"),
			"target": func(): return _forced.row_node if _forced and is_instance_valid(_forced) else null,
			"done": func(): return _forced_done()},
		{"title": tr("PRO TIP"), "text": I18n.keyed(tr("Tap USE while holding something to THROW it to a teammate or a passenger who wants it!"), g, u),
			"done": func(): return _t > 7.0},
		{"title": tr("YOU'RE ON YOUR OWN"), "text": tr("Requests will start coming in. Watch the order tickets top-left: the reddest are about to expire!"),
			"start": func(): holding_requests = false,
			"done": func(): return _t > 8.0},
		{"title": tr("DESCENT"), "text": tr("Park the trolley on its yellow dock and make sure everyone is seated."),
			"wait_phase": "descent",
			"done": func(): return flight.phase != "descent"},
		{"title": tr("LANDING"), "text": tr("Back to a jump seat for landing!"),
			"target": func(): return _jump_seat(),
			"done": func(): return flight.phase == "taxi_in"},
		{"title": tr("ARRIVAL"), "text": I18n.keyed(tr("At the gate: hold USE on the door to open it, then stand near it to wave goodbye for tips."), g, u),
			"wait_phase": "deplane",
			"target": func(): return flight.cabin.door if not flight.cabin.door.is_open else null,
			"done": func(): return flight.cabin.door.is_open and _t > 6.0},
	]
	_next()


func _arrow_tex() -> ImageTexture:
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


func _next() -> void:
	step += 1
	_t = 0.0
	if step >= steps.size():
		panel.visible = false
		arrow.visible = false
		holding_requests = false
		return
	var s: Dictionary = steps[step]
	title.text = tr("TRAINING  %d/%d  -  %s") % [step + 1, steps.size(), s.title]
	text.text = s.text
	panel.modulate.a = 0.0
	panel.create_tween().tween_property(panel, "modulate:a", 1.0, 0.3)
	Audio.play("pop", -6.0, 0.0)
	_start_pos = CrewAI.lead(flight).global_position
	_started = false


var _started := false


func _process(dt: float) -> void:
	if step < 0 or step >= steps.size():
		return
	var s: Dictionary = steps[step]
	if s.has("wait_phase") and flight.phase != s.wait_phase and not _started:
		panel.visible = false
		arrow.visible = false
		return
	panel.visible = true
	if not _started:
		_started = true
		_t = 0.0
		if s.has("start"):
			s.start.call()
	_t += dt
	if s.has("skip") and s.skip.call() and _t > 0.5:
		_next()
		return
	var tgt: Variant = s.target.call() if s.has("target") else null
	if tgt is Node and is_instance_valid(tgt):
		var p: Vector3 = tgt.interact_pos() if tgt.has_method("interact_pos") else tgt.global_position
		arrow.visible = true
		arrow.global_position = Vector3(p.x, 2.4 + absf(sin(Time.get_ticks_msec() * 0.006)) * 0.35, p.z)
	elif tgt is Vector3:
		arrow.visible = true
		arrow.global_position = tgt + Vector3(0, 1.8 + absf(sin(Time.get_ticks_msec() * 0.006)) * 0.35, 0)
	else:
		arrow.visible = false
	if s.done.call():
		Audio.play("ui_confirm", -4.0, 0.0)
		FX.burst(flight.world, CrewAI.lead(flight).global_position + Vector3.UP * 1.4, "stars", 6)
		_next()


# ------------------------------------------------------------------ helpers

func _need_bag() -> Node:
	for p in flight.passengers:
		if p.state == "need_bag":
			return p
	return null


func _held_kind(k: String) -> bool:
	return flight.attendants.any(func(a): return a.held and a.held.kind == k)


func _bin_with_space() -> Node:
	for b in flight.cabin.bins:
		if b.has_space():
			return b
	return null


func _open_bin() -> Node:
	for b in flight.cabin.bins:
		if b.is_open:
			return b
	return null


func _demo() -> Node:
	for d in flight.cabin.demo_spots:
		if not d.done:
			return d
	return null


func _row_with(types: Array) -> Node:
	for p in flight.passengers:
		if p.state == "seated" and not p.request.is_empty() and types.has(p.request.type):
			return p.row_node
	return null


func _jump_seat() -> Variant:
	return flight.cabin.jump_seats[0]


func _force(type: String) -> void:
	var cand := flight.passengers.filter(func(p): return p.state == "seated" and p.request.is_empty() and p.seat.row <= 2)
	if cand.is_empty():
		cand = flight.passengers.filter(func(p): return p.state == "seated" and p.request.is_empty())
	if cand.is_empty():
		return
	_forced = cand.pick_random()
	_forced.set_request(type)
	_forced.request.time *= 3.0
	_forced.request.total *= 3.0


func _forced_done() -> bool:
	return _forced == null or not is_instance_valid(_forced) or _forced.request.is_empty()


func _water_target() -> Node:
	if _held_kind("water"):
		return _forced.row_node if _forced and is_instance_valid(_forced) else null
	for s in flight.cabin.stations:
		if s is Dispenser and s.kind == "water":
			return s
	return null


func _coffee_target() -> Node:
	if _held_kind("coffee"):
		return _forced.row_node if _forced and is_instance_valid(_forced) else null
	for s in flight.cabin.stations:
		if s is CoffeeMachine:
			return s
	return null

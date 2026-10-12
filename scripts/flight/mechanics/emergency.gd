extends Mech
## Emergency landing: mid-cruise an engine goes BANG. Alarms, red lights, oxygen masks
## drop. Before the countdown runs out the crew must brace every row (hold USE at the
## row), stow the bags that tumbled out of the bins and dock the trolley. Then: brace,
## brace, brace, a hard landing on the nearest runway, and an evacuation down the slide
## (hold USE on the door; hold USE on anyone who stops to grab their bag), scored on speed.

const COUNTDOWN := 44.0
# i18n-const: LABEL
# i18n: "Emergency drill", "Evacuation speed"
const LABEL := "EMERGENCY! Brace every row, stow bags, dock the trolley!"

var active := false
var happened := false
var evac := false
var _left := 0.0
var _secure_bonus := 0
var _secured := false
var masks: Array = []
var red: OmniLight3D
var smoke: CPUParticles3D
var slide: MeshInstance3D
var _alarm_t := 0.0
var _bump_t := 0.0
var _evac_t := -1.0
var _wait_t := 0.0
var _whee_t := 0.0
var _evac_done := false
var ui: PanelContainer
var ui_time: Label
var ui_list: Label


func _ready() -> void:
	process_priority = -10        # run before the flight so the evac bonus lands before scoring
	process_physics_priority = -10
	set_physics_process(true)


func start_big(kind: String) -> bool:
	if kind != "emergency" or happened or not cruising():
		return false
	happened = true
	active = true
	_left = COUNTDOWN * (1.2 if flight.attendants.size() <= 1 else 1.0)
	Audio.play("engine_bang", 0.0, 0.0)
	Audio.play("alarm", -2.0, 0.0)
	get_tree().create_timer(1.2).timeout.connect(func(): Audio.voice("pa_emergency"))
	flight.shake(0.9)
	flight.kick(Vector3(0.1, -0.25, 0))
	flight.hud.flash(Color(1, 0.1, 0.05, 0.3 * float(Game.settings.get("flash", 1.0))))
	flight.hud.banner(tr("MAYDAY! MAYDAY!"), tr("Brace every row, stow the bags, dock the trolley!"))
	flight.events.event_label = LABEL
	flight.juice.ripple(cabin.center(), 99.0, "jump", 10.0, 0.9, 99, 3)
	Audio.play("crowd_whoa", -2.0, 0.0)
	_calm_everything()
	_drop_masks()
	_red_light()
	_engine_smoke()
	_burst_bins()
	_build_ui()
	return true


## Everyone back in their seats: cancel loo trips, events and open requests.
func _calm_everything() -> void:
	for p in flight.passengers:
		if not is_instance_valid(p):
			continue
		if p.mech_owner != null and p.mech_owner != self and p.state in ["mech_stand", "mech_walk"]:
			p.mech_owner = null
			p.state = "return"
			p.path = [p.aisle_point()]
		if not p.request.is_empty() and p.request.type != "toilet":
			p.clear_request()
		match p.state:
			"to_toilet", "queue", "standing_up":
				p.cancel_toilet()
			"early_stand", "running":
				p.state = "return"
				p.rig.seated = false
				p.path = [p.aisle_point()]
	flight.events.event_label = LABEL


func _drop_masks() -> void:
	var mesh := S2Models.oxygen_mask()
	for s in cabin.seats:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.position = s.pos + Vector3(-0.22, 3.4, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flight.world.add_child(mi)
		masks.append(mi)
		var tw := mi.create_tween()
		tw.tween_interval(0.05 * s.row + randf() * 0.15)
		tw.tween_property(mi, "position:y", 2.45, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	Audio.play("masks_drop", -2.0, 0.0)


func _red_light() -> void:
	red = OmniLight3D.new()
	red.light_color = Color("ff2a1a")
	red.light_energy = 0.0
	red.omni_range = cabin.length() * 0.8
	red.position = cabin.center() + Vector3(0, 2.4, 0)
	flight.world.add_child(red)


func _engine_smoke() -> void:
	smoke = CPUParticles3D.new()
	smoke.amount = 40
	smoke.lifetime = 2.2
	smoke.local_coords = false
	smoke.direction = Vector3(1, 0.2, 0)
	smoke.spread = 12.0
	smoke.initial_velocity_min = 6.0
	smoke.initial_velocity_max = 9.0
	smoke.gravity = Vector3(0, 0.6, 0)
	smoke.scale_amount_min = 1.5
	smoke.scale_amount_max = 3.5
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.22
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	bm.material = m
	smoke.mesh = bm
	var g := Gradient.new()
	g.set_color(0, Color(0.15, 0.13, 0.12, 0.9))
	g.set_color(1, Color(0.3, 0.3, 0.32, 0.0))
	smoke.color_ramp = g
	if not cabin.contrails.is_empty():
		smoke.position = cabin.contrails[0].position
	else:
		smoke.position = Vector3(cabin.row_x(cabin.exit_row), -1.1, cabin.hull_radius() + 1.0)
	cabin.add_child(smoke)
	if not cabin.contrails.is_empty():
		cabin.contrails[0].visible = false
	# a few flames at the nozzle
	var fire := CPUParticles3D.new()
	fire.amount = 16
	fire.lifetime = 0.4
	fire.direction = Vector3(1, 0, 0)
	fire.spread = 20.0
	fire.initial_velocity_min = 2.0
	fire.initial_velocity_max = 4.0
	fire.gravity = Vector3.ZERO
	var fm := BoxMesh.new()
	fm.size = Vector3.ONE * 0.12
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color(3.0, 1.2, 0.3)
	fm.material = fmat
	fire.mesh = fm
	fire.position = smoke.position
	cabin.add_child(fire)
	fire.set_meta("emg", true)


func _burst_bins() -> void:
	var bins := cabin.bins.filter(func(b): return b.bags > 0)
	bins.shuffle()
	for b in bins.slice(0, 2):
		var n: int = b.burst()
		for i in n:
			var it := Item.make("bag", str(randi() % 1000))
			flight.drop_on_floor(it, Vector3(b.global_position.x + randf_range(-0.6, 0.6), 0, randf_range(-0.22, 0.22)))


func _build_ui() -> void:
	ui = PanelContainer.new()
	var sb := Hud.panel_style(Color(0.25, 0.02, 0.02, 0.92), Color("ff4a3a"), 16)
	sb.set_border_width_all(5)
	ui.add_theme_stylebox_override("panel", sb)
	ui.anchor_left = 0.5
	ui.anchor_right = 0.5
	ui.offset_top = 170
	ui.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flight.hud.root.add_child(ui)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	ui.add_child(v)
	ui_time = Label.new()
	ui_time.label_settings = Hud.font(38, 10)
	ui_time.label_settings.font_color = Color("ffdf6a")
	ui_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ui_time)
	ui_list = Label.new()
	ui_list.label_settings = Hud.font(21, 6)
	ui_list.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ui_list)


# ------------------------------------------------------------------ frame

func _unbraced() -> Array:
	return flight.passengers.filter(func(p): return is_instance_valid(p) and p.state != "gone" and not p.has_meta("braced"))


func _loose_bags() -> int:
	return flight.floor_bags.filter(func(b): return is_instance_valid(b) and b.slot_item).size()


func _physics_process(dt: float) -> void:
	if flight == null or flight.phase in ["done", "failed"]:
		return
	if red:
		red.light_energy = (1.6 + 1.2 * absf(sin(Time.get_ticks_msec() * 0.004))) * (1.0 if active or evac or flight.phase in ["landing_seats", "landing", "taxi_in"] else 0.0)
	if active:
		_update_brace(dt)
	if evac:
		_update_evac(dt)


func _update_brace(dt: float) -> void:
	if flight.phase != "cruise":
		return
	_left -= dt
	# nothing else happens on board right now
	flight.events._small_t = maxf(flight.events._small_t, 5.0)
	flight._toilet_t = maxf(flight._toilet_t, 5.0)
	for k in flight._baby_t.keys():
		flight._baby_t[k] = maxf(flight._baby_t[k], 5.0)
	# anyone who just sat down gets a brace call
	for p in flight.passengers:
		# one brace call per row-side (bracing it braces everyone sitting there)
		if p.state == "seated" and p.request.is_empty() and not p.has_meta("braced") and p.mech_owner == null \
				and p.row_node.best(["brace"]) == null:
			set_req(p, "brace", {"on_fulfill": _brace.bind(p), "title": tr("Brace this row!")}, true)
	_alarm_t -= dt
	if _alarm_t <= 0.0:
		_alarm_t = 1.7
		Audio.play("alarm", -10.0, 0.0)
	_bump_t -= dt
	if _bump_t <= 0.0:
		_bump_t = randf_range(2.0, 3.4)
		flight.juice.bump(randf_range(0.4, 0.8))
	var left := _unbraced().size()
	var bags := _loose_bags()
	var docked := flight.trolleys.all(func(t): return t.docked)
	if left == 0 and bags == 0 and docked and not _secured:
		_secured = true
		_secure_bonus = int(_left * 2.0)
		popup(tr("CABIN SECURE!"), cabin.center() + Vector3(0, 2.6, 0), Color("7fe08a"))
		Audio.play("star", -2.0, 0.0)
		_left = minf(_left, 3.0)
	if ui:
		ui_time.text = tr("BRACE FOR IMPACT  %d") % ceili(maxf(0.0, _left))
		ui_list.text = "\n".join([
			("[x] " if left == 0 else "[ ] ") + tr("Passengers braced: %d left") % left,
			("[x] " if bags == 0 else "[ ] ") + tr("Loose bags: %d") % bags,
			("[x] " if docked else "[ ] ") + tr("Trolley docked")])
		ui.modulate = Color(1, 1, 1, 1) if _left > 10.0 or int(_left * 4) % 2 == 0 else Color(1.4, 1.1, 1.1, 1)
	if _left <= 0.0:
		_impact()


func _brace(_with: String, p: Passenger) -> bool:
	# the whole row-side braces at once
	for q in p.row_node.passengers():
		if not q.request.is_empty() and q.request.type == "brace":
			q.clear_request()
		if not q.has_meta("braced"):
			q.set_meta("braced", true)
			q.rig._stoop = 0.62
			q.rig.look_camera = 0.0
			q.rig.hop(0.6)
	flight.served(p, "brace", 1.0)
	popup(tr("Heads down!"), head(p, 2.0), Color("7fd0ff"))
	Audio.play("whoa", -12.0, 0.1, 0.1)
	return true


func _impact() -> void:
	active = false
	flight.events.event_label = ""
	var left := _unbraced()
	var bags := _loose_bags()
	var docked := flight.trolleys.all(func(t): return t.docked)
	var braced := flight.passengers.size() - left.size()
	if braced > 0:
		flight.add_tips(braced * 2, cabin.center() + Vector3(0, 2.2, 0), "Emergency drill")
	if _secure_bonus > 0:
		flight.add_tips(_secure_bonus, cabin.center() + Vector3(0, 2.6, 0), "Emergency drill")
	if not left.is_empty():
		flight.add_anger(minf(22.0, left.size() * 1.6))
		popup(tr("%d not braced!") % left.size(), cabin.center() + Vector3(0, 2.4, 0), Color("e8433f"))
		for p in left:
			if p.state == "seated":
				p.rig.react("shock", 1.0, "flail", false, 1.2)
	if bags > 0:
		flight.add_anger(bags * 3.0)
		popup(tr("Loose bags flying!"), cabin.center() + Vector3(1.5, 2.2, 0), Color("e8433f"))
	if not docked:
		flight.add_anger(6.0)
		popup(tr("The trolley!!"), flight.trolleys[0].global_position + Vector3.UP * 1.6, Color("e8433f"))
	for p in flight.passengers:
		if not p.request.is_empty():
			p.clear_request()
	if ui:
		ui.queue_free()
		ui = null
	cabin.set_seatbelt(true)
	flight._set_phase("landing_seats")
	flight.hud.banner(tr("BRACE! BRACE! BRACE!"), tr("Crew: jump seats NOW!"))
	Audio.voice("pa_brace")


func on_phase(ph: String) -> void:
	if not happened:
		return
	match ph:
		"taxi_in":
			# stopped on the runway: no taxiing to a gate today
			flight.airport.playing = false
			flight.airport.speed = 0.0
		"deplane":
			_start_evac()


func _start_evac() -> void:
	evac = true
	_wait_t = 0.0
	for p in flight.passengers:
		p.lost_item = ""
		if not p.request.is_empty():
			p.clear_request()
	for sr in cabin.seat_rows:
		for e in sr.lost:
			if is_instance_valid(e.item):
				e.item.queue_free()
		sr.lost.clear()
	Audio.voice("pa_evacuate")
	Audio.play("alarm", -4.0, 0.0)
	flight.hud.banner(tr("EVACUATE!"), tr("Hold USE on the door to blow the slide!"))


func _update_evac(dt: float) -> void:
	if flight.phase != "deplane":
		return
	if not cabin.door.is_open:
		_wait_t += dt
		if _wait_t > 3.0:
			flight.add_anger(dt * 0.6)
		_alarm_t -= dt
		if _alarm_t <= 0.0:
			_alarm_t = 1.7
			Audio.play("alarm", -12.0, 0.0)
		return
	if _evac_t < 0.0:
		_evac_t = 0.0
		_inflate_slide()
		for p in flight.passengers:
			p.rig._stoop = float(p.rig.look.get("stoop", 0.0))
			p.rig.look_camera = 0.6
	_evac_t += dt
	flight.events._deplane_t = minf(flight.events._deplane_t, 0.16)
	for p in flight.passengers:
		match p.state:
			"deplane_up", "deplane_walk":
				p.speed = maxf(p.speed, 2.6)
			"deplane_bag":
				if not p.has_meta("bag_grab"):
					# "I'm not leaving without my duty-free!"
					p.set_meta("bag_grab", true)
					p.timer = 3.2
					p.mech_owner = self
					set_req(p, "bag", {"title": tr("Grabbing their bag!"), "hint": tr("Hold USE: LEAVE IT!"), "cat": "trouble"}, true)
					popup(tr("My bag!"), head(p, 2.0), Color("ffd76a"))
			"deplane_walk":
				pass
		if p.mech_owner == self and p.state != "deplane_bag":
			p.mech_owner = null
			if not p.request.is_empty() and p.request.type == "bag":
				p.clear_request()
	_whee_t -= dt
	if _whee_t <= 0.0 and flight.events.gone > 0:
		_whee_t = randf_range(0.8, 1.6)
		popup(tr("Wheee!"), flight.events.door_inside() + Vector3(0, 1.4, -1.2), Color("ffd76a"))
		Audio.play("whee", -10.0, 0.15, 0.3)


## Runs before Flight._process (process_priority), so the bonus is in before the final score.
func _process(_dt: float) -> void:
	if not evac or _evac_done or _evac_t < 0.0 or flight.phase != "deplane":
		return
	if flight.events.remaining() == 0:
		_evac_done = true
		var bonus := clampi(int(170.0 - _evac_t * 4.0), 20, 150)
		flight.add_tips(bonus, flight.events.door_inside() + Vector3(0, 2.0, 0), "Evacuation speed")
		popup(tr("Evacuated in %.0fs!") % _evac_t, flight.events.door_inside() + Vector3(0, 2.6, 0), Color("7fe08a"))
		Audio.play("applause", -2.0)


func _inflate_slide() -> void:
	slide = MeshInstance3D.new()
	slide.mesh = S2Models.slide()
	slide.position = Vector3(cabin.door_x, -0.05, -cabin.hw - 0.2)
	slide.rotation.y = PI
	slide.scale = Vector3(1, 1, 0.05)
	flight.world.add_child(slide)
	var tw := slide.create_tween()
	tw.tween_property(slide, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	Audio.play("slide_inflate", 0.0, 0.0)
	flight.shake(0.2)
	popup(tr("SLIDE!"), cabin.door.global_position + Vector3(0, 2.0, 0), Color("ffd76a"))


func pax_can_target(p: Passenger, att) -> bool:
	return p.state == "deplane_bag" and att.held == null


func pax_use(p: Passenger, att, dt: float) -> float:
	if p.state != "deplane_bag":
		return -1.0
	var v: float = float(p.get_meta("leave", 0.0)) + dt
	p.set_meta("leave", v)
	att.rig.working = true
	if v >= 0.35:
		p.clear_request()
		p.mech_owner = null
		p.rig.working = false
		p._go_exit()
		popup(tr("LEAVE IT! GO GO GO!"), head(p, 2.0), Color("7fe08a"))
		flight.add_tips(3, head(p, 1.8), "Evacuation speed")
		return 1.0
	return v / 0.35


func pax_prompts(p: Passenger, att) -> Array:
	if pax_can_target(p, att):
		return [["hold", tr("Leave the bag! GO!")]]
	return []


func tags() -> Array:
	return []


func coach_trigger(id: String) -> Variant:
	match id:
		"brace":
			if active:
				for p in flight.passengers:
					if not p.request.is_empty() and p.request.type == "brace":
						return p.row_node
		"evacuate":
			if evac and flight.phase == "deplane":
				if not cabin.door.is_open:
					return cabin.door
				for p in flight.passengers:
					if p.state == "deplane_bag" and p.mech_owner == self:
						return p
	return null


func request_rate() -> float:
	return 0.0 if active else 1.0


func bot_think(bot: Node) -> bool:
	if not evac or bot.a.held or flight.phase != "deplane" or not cabin.door.is_open:
		return false
	for p in flight.passengers:
		if p.state == "deplane_bag" and p.mech_owner == self:
			bot._plan = [func(): bot._go(p); return p.state != "deplane_bag" or p.use(bot.a, 0.25) >= 1.0]
			return true
	return false


func ai_job(ai: Node, c) -> Dictionary:
	if c.a.held or c.a.pushing:
		return {}
	if active and flight.phase == "cruise":
		# every crew member helps brace: nearest row with brace calls
		var best: SeatRow = null
		var bd := INF
		for sr in cabin.seat_rows:
			if sr.best(["brace"]) != null and not ai.claims.has("brace%d" % sr.get_instance_id()):
				var d: float = c.a.global_position.distance_to(sr.global_position)
				if d < bd:
					bd = d
					best = sr
		var t: Trolley = flight.trolleys[0]
		if not t.docked and t.pusher == null and ai._claim("dock", c):
			return {"name": "dock", "run": func(): await ai._dock_trolley(c)}
		for fb in flight.floor_bags:
			if is_instance_valid(fb) and fb.slot_item and ai._claim("fb%d" % fb.get_instance_id(), c):
				return {"name": "floorbag", "run": func(): await ai._use_grab(c, fb)}
		if best and ai._claim("brace%d" % best.get_instance_id(), c):
			return {"name": "brace", "run": func(): await ai._hold_use(c, best, func(): return best.best(["brace"]) == null, 3.0)}
	if evac and flight.phase == "deplane" and cabin.door.is_open:
		for p in flight.passengers:
			if p.state == "deplane_bag" and p.mech_owner == self and ai._claim("leave%d" % p.get_instance_id(), c):
				return {"name": "leave_bag", "run": func(): await ai._hold_use(c, p, func(): return p.state != "deplane_bag", 2.0)}
	return {}

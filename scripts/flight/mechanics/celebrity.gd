extends Mech
## Celebrity on board: a pop star in the front rows. Fans leave their seats and crowd
## the aisle around the star for selfies (camera flashes!), clogging it for everyone.
## Hold USE on a fan to send them back. The star has diva requests that tip big, and
## loses patience faster with every fan in their face.

# i18n-const: DIVA, FAN_LINES
# i18n: "Celebrity"
const DIVA := {
	"wine": "Champagne. Chilled. Now.", "water": "Sparkling water, NO ice", "coffee": "Oat-milk latte",
	"blanket": "Cashmere blanket", "snack": "Caviar popcorn",
}
const FAN_LINES := ["OMG it's really you!", "Can I get a selfie?!", "Sign my boarding pass!", "I LOVE YOU!!", "Just one photo!"]
const SLOTS := [-0.6, 0.6, -1.2, 1.2, -1.8, 1.8, -2.4, 2.4]

var celeb: Passenger = null
var fans: Array = []
var _fan_t := 10.0
var _diva_t := 6.0
var _aura: CPUParticles3D


func _ready() -> void:
	set_physics_process(true)


func on_spawn(p: Passenger, info: Dictionary) -> void:
	if celeb != null:
		return
	if info.seat.get("class", "eco") == "biz" or info.seat.row == 0:
		_make_celeb(p, true)


func _make_celeb(p: Passenger, restyle: bool) -> void:
	celeb = p
	p.is_vip = true
	p.set_meta("celeb", true)
	p.is_kid = false
	if restyle:
		p.look_override = {"accessory": "gold_shades", "hat": "sun_hat", "hat_color": Color("f4f0e6"),
			"body_kind": "dress", "shirt": Color("f2f2f6"), "body_extra": Color("d8b24a"), "pants": Color("1c1c22"),
			"hair": Color("e8c66a"), "hair_style": 10, "facial": "earrings", "build": "", "size": 1.04}
	if restyle:
		p.ready.connect(_add_aura.bind(p), CONNECT_ONE_SHOT)
	else:
		_add_aura(p)


func _add_aura(p: Passenger) -> void:
	_aura = CPUParticles3D.new()
	_aura.amount = 10
	_aura.lifetime = 1.4
	_aura.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_aura.emission_sphere_radius = 0.5
	_aura.gravity = Vector3(0, 0.5, 0)
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.04
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = Color(2.6, 2.2, 1.2)
	bm.material = mm
	_aura.mesh = bm
	_aura.position.y = 0.9
	p.add_child(_aura)


func on_phase(ph: String) -> void:
	if ph == "cruise" and celeb == null:
		var front := flight.passengers.filter(func(q): return q.state == "seated" and not q.is_kid)
		front.sort_custom(func(a, b): return a.seat.row < b.seat.row)
		if not front.is_empty():
			_make_celeb(front[0], false)
	if ph == "cruise" and celeb:
		popup(tr("Is that... THE Starla Vex?!"), head(celeb, 2.3), Color("ffd76a"))
		Audio.play("fan_squeal", -4.0, 0.05)
		Audio.voice("pa_celebrity")
	if ph in ["descent", "landing_seats"]:
		for f in fans.duplicate():
			_send_back(f)


func _physics_process(dt: float) -> void:
	if celeb == null or not is_instance_valid(celeb) or flight.phase in ["done", "failed"]:
		return
	if not cruising():
		return
	_fan_t -= dt * flight.player_mult
	if _fan_t <= 0.0:
		_fan_t = randf_range(8.0, 13.0)
		if fans.size() < 2 + flight.attendants.size() and flight.phase_time < flight.lvl.cruise_time * 0.88:
			_new_fan()
	_diva_t -= dt
	if _diva_t <= 0.0 and celeb.state == "seated" and celeb.request.is_empty():
		_diva_t = randf_range(9.0, 14.0)
		var t: String = DIVA.keys().pick_random()
		if not flight.meals_available() and t == "meal":
			t = "water"
		set_req(celeb, t, {"title": "★ " + tr(DIVA[t]), "on_fulfill": _diva_served.bind(celeb)})
		celeb.request.total *= 0.85
		celeb.request.time = celeb.request.total
	var at_slot := 0
	for f in fans.duplicate():
		if not is_instance_valid(f) or f.mech_owner != self:
			fans.erase(f)
			continue
		match f.state:
			"mech_walk":
				var tgt: Vector3 = f.get_meta("slot")
				if f.walk_to(tgt, dt) or f.global_position.distance_to(tgt) < 0.12:
					f.state = "mech_stand"
					f.set_meta("snap", randf_range(0.4, 1.2))
			"mech_stand":
				at_slot += 1
				f.rig.speed = 0.0
				f.face(celeb.global_position - f.global_position, dt)
				var s: float = f.get_meta("snap") - dt
				if s <= 0.0:
					s = randf_range(1.4, 2.8)
					_flash(f)
				f.set_meta("snap", s)
	if at_slot > 0:
		flight.add_anger(dt * 0.06 * at_slot)
		if not celeb.request.is_empty():
			celeb.request.time -= dt * 0.2 * at_slot


func _new_fan() -> void:
	var cand := seated(func(q): return q != celeb and absi(q.seat.row - celeb.seat.row) >= 1 and not q.is_vip)
	if cand.is_empty():
		return
	var slot := _free_slot()
	if slot == Vector3.INF:
		return
	var p: Passenger = cand.pick_random()
	p.mech_owner = self
	p.state = "mech_walk"
	p.rig.seated = false
	p.rig.position.y = 0.0
	p.collider.disabled = false
	p.global_position = p.aisle_point() if flight.blocker_at(p.aisle_point(), 0.42, p) == null else p.seat.pos
	p.set_meta("slot", slot)
	fans.append(p)
	set_req(p, "fan", {"on_expire": _fan_gave_up.bind(p), "title": tr("Selfie hunter!")})
	var ph := MeshInstance3D.new()
	ph.mesh = Models.idle_prop("phone")
	ph.name = "FanPhone"
	ph.position = Vector3(-0.2, 0.25, 0.05)
	p.rig.hold_point.add_child(ph)
	p.rig.carrying = true
	popup(tr(FAN_LINES.pick_random()), head(p, 2.1), Color("ff9ac8"))
	Audio.play("fan_squeal", -8.0, 0.15, 0.5)


func _free_slot() -> Vector3:
	var base := celeb.aisle_point()
	for dx in SLOTS:
		var pos := Vector3(clampf(base.x + dx, cabin.row_x(0) - 0.3, cabin.row_x(cabin.rows - 1) + 0.3), 0, 0)
		var taken := false
		for f in fans:
			if is_instance_valid(f) and Vector3(f.get_meta("slot")).distance_to(pos) < 0.3:
				taken = true
		if not taken:
			return pos
	return Vector3.INF


func _flash(f: Passenger) -> void:
	Audio.play("camera", -8.0, 0.1, 0.2)
	var l := OmniLight3D.new()
	l.light_color = Color(1, 1, 1)
	l.light_energy = 6.0 * float(Game.settings.get("flash", 1.0))
	l.omni_range = 2.4
	l.position = Vector3(0, 1.3, -0.3)
	f.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.18)
	tw.tween_callback(l.queue_free)
	FX.burst(flight.world, celeb.global_position + Vector3.UP * 1.2, "sparkle", 4)
	celeb.rig.poke(0.6)
	if randf() < 0.3:
		celeb._emote("angry", 1.0)


func _diva_served(_with: String, p: Passenger) -> bool:
	flight.add_tips(10, head(p, 2.2), "Celebrity")
	popup(tr("Darling, you're a STAR!"), head(p, 2.4), Color("ffd76a"))
	_flash_burst(p)
	return false


func _flash_burst(p: Passenger) -> void:
	FX.burst(flight.world, p.global_position + Vector3.UP * 1.3, "stars", 8)
	Audio.play("camera", -6.0, 0.1)


func _fan_gave_up(p: Passenger) -> bool:
	flight.request_failed(p, "fan")
	popup(tr("The star looks VERY annoyed"), head(celeb, 2.2), Color("e8433f"))
	_send_back(p)
	return true


func _send_back(p: Passenger) -> void:
	if not is_instance_valid(p):
		return
	p.clear_request()
	fans.erase(p)
	var ph := p.rig.hold_point.get_node_or_null("FanPhone")
	if ph:
		ph.queue_free()
	p.rig.carrying = false
	p.mech_owner = null
	p.state = "return"
	p.path = [p.aisle_point()]


func pax_can_target(p: Passenger, att) -> bool:
	return fans.has(p) and att.held == null and att.pushing == null


func pax_use(p: Passenger, att, dt: float) -> float:
	if not fans.has(p):
		return -1.0
	var v: float = float(p.get_meta("shoo", 0.0)) + dt
	p.set_meta("shoo", v)
	att.rig.working = true
	if v >= 0.6:
		p.set_meta("shoo", 0.0)
		var frac: float = clampf(p.request.time / p.request.total, 0.0, 1.0) if not p.request.is_empty() else 0.5
		p.clear_request()
		flight.served(p, "fan", frac)
		popup(tr("Back to your seat, please!"), head(p, 2.1), Color("7fe08a"))
		p._emote("angry", 1.0)
		_send_back(p)
		return 1.0
	return v / 0.6


func pax_prompts(p: Passenger, att) -> Array:
	if pax_can_target(p, att):
		return [["hold", tr("Back to your seat, please!")]]
	return []


func coach_trigger(id: String) -> Variant:
	if id == "celebrity":
		for f in fans:
			if is_instance_valid(f) and f.state == "mech_stand":
				return f
	return null


func bot_think(bot: Node) -> bool:
	if bot.a.held or flight.phase != "cruise":
		return false
	for f in fans:
		if is_instance_valid(f) and f.state == "mech_stand":
			bot._plan = [func(): bot._go(f); return not fans.has(f) or f.use(bot.a, 0.25) >= 1.0]
			bot._note("fan_shooed")
			return true
	return false


func ai_job(ai: Node, c) -> Dictionary:
	if c.a.held or c.a.pushing or flight.phase != "cruise":
		return {}
	for f in fans:
		if is_instance_valid(f) and f.state == "mech_stand" and ai._claim("fan%d" % f.get_instance_id(), c):
			return {"name": "shoo_fan", "run": func(): await ai._hold_use(c, f, func(): return not fans.has(f), 3.0)}
	return {}

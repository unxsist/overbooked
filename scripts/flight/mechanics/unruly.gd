extends Mech
## Unruly passenger: starts shouting in their seat (hold USE at the row to calm them;
## two crew holding together is twice as fast). Left alone, they get up and rage in the
## aisle: they shove crew who come close, the neighbours get angry, and it takes a
## proper co-op hold to talk them down (solo works, just slower).

const NEED := 4.0          # calm-down work in the aisle (seconds of one crew holding)
# i18n-const: LABEL
# i18n: "UNACCEPTABLE!", "I WANT TO SPEAK TO THE PILOT!", "DO YOU KNOW WHO I AM?!", "THIS IS AN OUTRAGE!"
# i18n: "Teamwork"
const LABEL := "Calm the unruly passenger: hold USE together!"
const GRAWLIX := ["#@%&!", "UNACCEPTABLE!", "I WANT TO SPEAK TO THE PILOT!", "$%#@!!", "DO YOU KNOW WHO I AM?!", "THIS IS AN OUTRAGE!"]

var ragers: Array = []
var _coop := {}        # passenger -> true if two crew calmed them together
var _shove_cd := {}
var _yell_t := 0.0


func _ready() -> void:
	set_physics_process(true)


func start_big(kind: String) -> bool:
	if kind != "unruly":
		return false
	var p := _start(true)
	return p != null


func start_small(kind: String) -> bool:
	if kind != "unruly":
		return false
	return _start(false) != null


func _active() -> bool:
	return flight.passengers.any(func(p): return not p.request.is_empty() and p.request.type in ["unruly", "unruly2"])


func _start(big: bool) -> Passenger:
	if _active() or not cruising():
		return null
	var cand := seated(func(p): return not p.is_kid and not p.has_baby and not p.has_meta("celeb") and not p.has_meta("royal"))
	if cand.is_empty():
		return null
	var p: Passenger = cand.pick_random()
	set_req(p, "unruly", {"on_fulfill": _calmed_seated.bind(p), "on_expire": _escalate.bind(p)})
	_coop.erase(p)
	p.rig.react("angry", 2.0, "flail", true, 1.4)
	p.rig.puff_steam()
	Audio.play("shout", -2.0, 0.1)
	popup(tr(GRAWLIX.pick_random()), head(p, 2.2), Color("ff7a6a"))
	flight.juice.ripple(p.global_position, 2.6, "whoa", 6.0, 0.8, 5, 1)
	if big:
		Audio.voice("pa_unruly")
		flight.events.event_label = LABEL
		flight.hud.banner(tr("AIR RAGE!"), tr("Calm them down: hold USE together!"))
	return p


func _calmed_seated(_with: String, p: Passenger) -> bool:
	if _coop.has(p):
		flight.add_tips(12, head(p, 2.0), "Teamwork")
		popup(tr("TEAMWORK!"), head(p, 2.5), Color("7fd0ff"))
	popup(tr("...fine. FINE. Sorry."), head(p, 2.2), Color("7fe08a"))
	_clear_label()
	return false   # default fulfill: tips + heart


func _escalate(p: Passenger) -> bool:
	flight.request_failed(p, "unruly")
	p.clear_request()
	if flight.phase != "cruise" or p.state != "seated":
		_clear_label()
		return true
	# up into the aisle, raging
	p.mech_owner = self
	p.state = "mech_stand"
	p.rig.seated = false
	p.rig.position.y = 0.0
	p.collider.disabled = false
	if flight.blocker_at(p.aisle_point(), 0.42, p) == null:
		p.global_position = p.aisle_point()
	p.set_meta("calm", 0.0)
	p.set_meta("pace", 1.0)
	ragers.append(p)
	set_req(p, "unruly2", {"on_expire": _gave_up.bind(p)})
	p.rig.react("angry", 2.0, "flail", true, 1.8)
	Audio.play("shout", 0.0, 0.05)
	Audio.play("gasp", -6.0, 0.1)
	flight.shake(0.2)
	flight.hud.banner(tr("HE'S UP!"), tr("Two crew: hold USE on him together!"))
	flight.events.event_label = LABEL
	return true


func _gave_up(p: Passenger) -> bool:
	flight.request_failed(p, "unruly2")
	flight.add_anger(6.0)
	popup(tr("Sir, the police will meet you on arrival."), head(p, 2.3), Color("e8433f"))
	_send_back(p)
	return true


func _send_back(p: Passenger) -> void:
	p.clear_request()
	ragers.erase(p)
	p.mech_owner = null
	p.state = "return"
	p.path = [p.aisle_point()]
	_clear_label()


func _clear_label() -> void:
	if flight.events.event_label == LABEL:
		flight.events.event_label = ""


func _physics_process(dt: float) -> void:
	if flight == null or flight.phase in ["done", "failed"]:
		return
	# co-op detection for the seated stage: two crew working the same row
	for p in flight.passengers:
		if not p.request.is_empty() and p.request.type == "unruly":
			var n := 0
			for a in flight.attendants:
				if a.target == p.row_node and a.rig.working:
					n += 1
			if n >= 2:
				_coop[p] = true
	_yell_t -= dt
	for p in ragers.duplicate():
		if not is_instance_valid(p) or p.mech_owner != self:
			ragers.erase(p)
			continue
		if flight.phase != "cruise" and flight.phase != "descent":
			_send_back(p)
			continue
		var holding := holder_count(p) > 0
		if not holding:
			# pace up and down the aisle around their row
			var lo: float = p.seat.pos.x - 0.9
			var hi: float = p.seat.pos.x + 0.9
			var tx: float = hi if p.get_meta("pace") > 0.0 else lo
			var tgt := Vector3(clampf(tx, cabin.row_x(0) - 0.3, cabin.row_x(cabin.rows - 1) + 0.3), 0, 0)
			var spd: float = p.speed
			p.speed = 1.1
			if p.walk_to(tgt, dt) or p.blocked_time > 1.2:
				p.set_meta("pace", -float(p.get_meta("pace")))
				p.blocked_time = 0.0
			p.speed = spd
		else:
			p.rig.speed = 0.0
		p.rig.wobble = 0.8
		# shove crew who get in the way without calming them
		for a in flight.attendants:
			var d: Vector3 = a.global_position - p.global_position
			d.y = 0
			# (crew facing him to talk him down are safe; squeezing past him is not)
			if d.length() < 0.6 and a.target != p and _shove_cd.get(a, 0.0) <= 0.0:
				_shove_cd[a] = 1.6
				a.stumble = d.normalized() * 4.0
				a.rig.pratfall(-0.6, 0.5)
				a.rig.dizzy(0.6)
				Audio.play("bonk", -6.0, 0.1)
				popup(tr("SHOVE!"), a.global_position + Vector3.UP * 1.6, Color("ff7a6a"))
				flight.shake(0.1)
		# the neighbours get angry
		for q in flight.passengers:
			if q.state == "seated" and absf(q.seat.pos.x - p.global_position.x) < 1.6 and randf() < dt * 0.5:
				q._emote("angry", 1.2)
				flight.add_anger(0.15)
		if _yell_t <= 0.0:
			_yell_t = randf_range(2.2, 3.4)
			popup(tr(GRAWLIX.pick_random()), head(p, 2.1), Color("ff7a6a"))
			p.rig.puff_steam()
			p.rig.react("angry", 1.0, "flail", false, 1.0)
	for a in _shove_cd.keys():
		_shove_cd[a] -= dt


func pax_can_target(p: Passenger, att) -> bool:
	return p.state == "mech_stand" and att.held == null and att.pushing == null


func pax_use(p: Passenger, att, dt: float) -> float:
	if p.state != "mech_stand":
		return -1.0
	var n := note_holder(p, att)
	var rate := 1.0 if n <= 1 else 1.6   # each of two crew counts for more: real teamwork
	if n >= 2:
		_coop[p] = true
	var v: float = float(p.get_meta("calm", 0.0)) + dt * rate
	p.set_meta("calm", v)
	att.rig.working = true
	if v >= NEED:
		_calm_standing(p)
		return 1.0
	return v / NEED


func _calm_standing(p: Passenger) -> void:
	var pos := head(p, 2.0)
	var frac: float = clampf(p.request.time / p.request.total, 0.0, 1.0) if not p.request.is_empty() else 0.5
	p.clear_request()
	flight.served(p, "unruly2", frac)
	if _coop.has(p):
		flight.add_tips(18, pos, "Teamwork")
		popup(tr("TEAMWORK!"), pos + Vector3.UP * 0.5, Color("7fd0ff"))
	flight.anger = maxf(0.0, flight.anger - 8.0)
	Audio.play("applause", -6.0)
	popup(tr("I'm sorry. It's been a long day."), pos + Vector3.UP * 0.25, Color("7fe08a"))
	flight.juice.ripple(p.global_position, 4.0, "cheer", 6.0, 0.7, 8, 1)
	_send_back(p)


func pax_prompts(p: Passenger, att) -> Array:
	if pax_can_target(p, att):
		return [["hold", tr("Calm him down (2 crew = faster!)")]]
	return []


func coach_trigger(id: String) -> Variant:
	if id == "unruly":
		for p in flight.passengers:
			if not p.request.is_empty() and p.request.type in ["unruly", "unruly2"]:
				return p
	return null


func bot_think(bot: Node) -> bool:
	if bot.a.held or flight.phase != "cruise":
		return false
	for p in ragers:
		if is_instance_valid(p) and p.state == "mech_stand":
			bot._plan = [func(): bot._go(p); return not is_instance_valid(p) or p.state != "mech_stand" or p.use(bot.a, 0.25) >= 1.0]
			bot._note("unruly_calmed")
			return true
	return false


func ai_job(ai: Node, c) -> Dictionary:
	if c.a.held or c.a.pushing or flight.phase != "cruise":
		return {}
	for p in flight.passengers:
		if p.request.is_empty() or not p.request.type in ["unruly", "unruly2"]:
			continue
		# two crew pile in together (claims "unruly_a" / "unruly_b")
		for slot in ["unruly_a", "unruly_b"]:
			if ai._claim(slot, c):
				ai.claims["req%d" % p.get_instance_id()] = c.i
				var done := func(): return not is_instance_valid(p) or p.request.is_empty() or not p.request.type in ["unruly", "unruly2"]
				if p.request.type == "unruly":
					return {"name": "unruly", "run": func(): await ai._hold_use(c, p.row_node, done, 6.0)}
				return {"name": "unruly2", "run": func(): await ai._hold_use(c, p, done, 8.0)}
	return {}

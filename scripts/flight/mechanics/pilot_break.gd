extends Mech
## Pilot loo break: the captain needs the lavatory. A crew member must stand on the red
## guard spot at the cockpit door the whole time he's out, and a lavatory must be clean
## and free when he gets to the back. He walks the aisle like everyone else (and gets
## stuck behind the trolley, of course).

const GUARD_R := 0.6
# i18n-const: LABEL
# i18n: "Captain's gratitude"
const LABEL := "Captain's loo break: guard the cockpit (red spot)!"

var captain: Passenger = null
var stage := ""              # wait_guard | to_loo | wait_loo | in_loo | back
var guard_pos := Vector3.ZERO
var guard_ring: MeshInstance3D
var guard_icon: Billboard
var _t := 0.0
var _unguarded := 0.0
var _warn_t := 0.0
var _complained := false
var _loo_clean := true
var _toilet: Toilet = null
var _path: Array = []


func _ready() -> void:
	set_physics_process(true)


func _setup() -> void:
	guard_pos = Vector3(0.78, 0, 0.0)


func start_big(kind: String) -> bool:
	return kind == "pilot" and _start()


func start_small(kind: String) -> bool:
	return kind == "pilot" and _start()


func _start() -> bool:
	if captain != null or not cruising():
		return false
	stage = "wait_guard"
	_t = 0.0
	_unguarded = 0.0
	_complained = false
	_loo_clean = true
	guard_ring = ring_node(Color("ff4a4a"), "guard", guard_pos)
	guard_icon = Billboard.make(Icons.bubble("guardspot", Color("ffd7d2")), 0.03)
	guard_icon.position = guard_pos + Vector3(0, 1.3, 0)
	guard_icon.modulate.a = 0.0  # HUD chip instead
	flight.world.add_child(guard_icon)
	Audio.voice("pa_pilot_break")
	Audio.play("call_bell", -2.0, 0.0)
	flight.hud.banner(tr("CAPTAIN'S LOO BREAK!"), tr("Guard the cockpit door + keep a loo free"))
	flight.events.event_label = LABEL
	return true


func guarded() -> bool:
	for a in flight.attendants:
		if not a.strapped and Vector2(a.global_position.x - guard_pos.x, a.global_position.z - guard_pos.z).length() < GUARD_R:
			return true
	return false


func _spawn_captain() -> void:
	var p := Passenger.new()
	p.flight = flight
	p.seat = {"row": 0, "side": -1, "idx": 0, "pos": Vector3(0.5, 0, 0), "passenger": null, "row_node": cabin.seat_rows[0]}
	p.row_node = cabin.seat_rows[0]
	p.look_override = {"skin": Models.SKIN[0], "hair": Color("d8d8d8"), "hair_style": 3, "shirt": Color("f4f4f0"),
		"pants": Color("1b2440"), "body_kind": "suit", "body_extra": Color("1b2440"), "accessory": "pilot_hat",
		"acc_color": Color("f2c230"), "hat": "", "facial": "moustache", "build": "", "size": 1.04}
	p.mech_owner = self
	p.state = "mech_walk"
	p.speed = 1.9
	p.position = Vector3(-0.6, 0, 0)
	flight.world.add_child(p)
	p.remove_from_group("interactable")
	p.collider.disabled = false
	captain = p
	if cabin.pilots.size() > 0:
		cabin.pilots[0].visible = false
	Audio.play("door", -8.0)
	popup(tr("Back in five!"), head(p, 2.1), Color("ffd76a"))
	# around the docked trolley, then down the aisle
	_path = [Vector3(1.15, 0, 0.8), Vector3(cabin.galley - 1.0, 0, 0.8), Vector3(cabin.row_x(0) - 0.5, 0, 0), Vector3(cabin.rear0 + 0.15, 0, 0)]


func _physics_process(dt: float) -> void:
	if stage == "" or flight.phase in ["done", "failed"]:
		return
	_t += dt
	var g := guarded()
	if guard_ring:
		guard_ring.visible = true
		guard_ring.scale = Vector3(1, 0.2, 1) * (1.0 + (0.08 * sin(_t * 8.0) if not g else 0.0))
	match stage:
		"wait_guard":
			if g or _t > 14.0:
				if not g:
					popup(tr("I can't hold it any longer!"), guard_pos + Vector3(0, 2.2, 0), Color("ff7a6a"))
				_spawn_captain()
				stage = "to_loo"
		"to_loo", "back":
			_walk(dt)
		"wait_loo":
			var t := _free_toilet()
			captain.face(Vector3(1, 0, 0), dt)
			if t:
				_enter(t)
			elif not _complained and cabin.toilets.any(func(x): return x.dirty):
				_complained = true
				_loo_clean = false
				flight.add_anger(5.0)
				Audio.play("hmph", -2.0, 0.0)
				popup(tr("This lavatory is a DISGRACE!"), head(captain, 2.2), Color("e8433f"))
		"in_loo":
			if _t > 3.6:
				_toilet.leave()
				captain.rig.seated = false
				captain.global_position = _toilet.door_pos()
				captain.visible = true
				stage = "back"
				_path = [Vector3(cabin.rear0 + 0.15, 0, 0), Vector3(cabin.row_x(0) - 0.5, 0, 0), Vector3(cabin.galley - 1.0, 0, 0.8),
					Vector3(1.15, 0, 0.8), Vector3(0.5, 0, 0), Vector3(-0.6, 0, 0)]
				popup(tr("Much better."), head(captain, 2.1), Color("7fe08a"))
	# the cockpit door must be guarded while he's out of the flight deck
	if stage in ["to_loo", "wait_loo", "in_loo", "back"]:
		if not g:
			_unguarded += dt
			flight.add_anger(dt * 0.9)
			_warn_t -= dt
			if _warn_t <= 0.0:
				_warn_t = 3.5
				Audio.play("smoke_alarm", -14.0, 0.0)
				popup(tr("Cockpit unguarded!"), guard_pos + Vector3(0, 2.0, 0), Color("e8433f"))
		# blocked by the trolley: everyone hears about it
		if captain and captain.blocked_time > 2.5 and int(_t * 10) % 40 == 0:
			popup(tr("Excuse me, CAPTAIN coming through!"), head(captain, 2.2), Color("ffd76a"))


func _walk(dt: float) -> void:
	if _path.is_empty():
		if stage == "to_loo":
			stage = "wait_loo"
		elif stage == "back":
			_finish()
		return
	var tgt: Vector3 = _path[0]
	# in the galley he goes around the trolley dock
	if captain.walk_to(tgt, dt) or captain.global_position.distance_to(tgt) < 0.12:
		_path.pop_front()


func _free_toilet() -> Toilet:
	for t in cabin.toilets:
		if t.is_free():
			return t
	return null


func _enter(t: Toilet) -> void:
	_toilet = t
	t.enter(captain)
	stage = "in_loo"
	_t = 0.0
	captain.global_position = t.seat_pos()
	captain.rig.seated = true
	captain.visible = false
	Audio.play("door", -10.0)


func _finish() -> void:
	var g_ok := _unguarded < 0.5
	var pos := guard_pos + Vector3(0, 2.0, 0)
	if g_ok:
		flight.add_tips(30, pos, "Captain's gratitude")
		popup(tr("Thanks for holding the fort, crew!"), pos + Vector3.UP * 0.4, Color("7fe08a"))
	else:
		popup(tr("Who left the cockpit unguarded?!"), pos + Vector3.UP * 0.4, Color("e8433f"))
	if _loo_clean:
		flight.add_tips(10, pos, "Captain's gratitude")
	if cabin.pilots.size() > 0:
		cabin.pilots[0].visible = true
	captain.queue_free()
	captain = null
	stage = ""
	if guard_ring:
		guard_ring.queue_free()
		guard_ring = null
	if guard_icon:
		guard_icon.queue_free()
		guard_icon = null
	if flight.events.event_label == LABEL:
		flight.events.event_label = ""
	Audio.play("door", -8.0)


func on_phase(ph: String) -> void:
	if ph in ["descent", "landing_seats"] and stage != "":
		# the captain sprints back for landing
		if _toilet and stage == "in_loo":
			_toilet.leave()
		if captain:
			captain.visible = true
		_unguarded = maxf(_unguarded, 0.0)
		if captain:
			_finish()
		else:
			stage = ""
			if guard_ring:
				guard_ring.queue_free()
				guard_ring = null
			if flight.events.event_label == LABEL:
				flight.events.event_label = ""


func tags() -> Array:
	if stage == "" or stage == "back" and captain and captain.global_position.x < 0.3:
		return []
	var out: Array = []
	if not guarded():
		out.append({"key": "guardspot", "pos": guard_pos + Vector3.UP * 1.2, "icon": "guardspot",
			"title": tr("Guard the cockpit!"), "hint": tr("Stand here until he's back"), "cat": "trouble",
			"urgent": stage != "wait_guard"})
	if stage in ["to_loo", "wait_loo"]:
		for t in cabin.toilets:
			if t.dirty or t.occupant:
				out.append({"key": "cptloo%d" % t.get_instance_id(), "pos": t.global_position + Vector3.UP * 2.1, "icon": "captain",
					"title": tr("Captain needs this loo!"), "hint": tr("Hold USE to clean") if t.dirty else tr("Occupied..."), "cat": "info"})
				break
	return out


func objective() -> String:
	return tr("Stand on the red guard spot + keep a loo clean for the captain")


func coach_trigger(id: String) -> Variant:
	if id == "pilot" and stage != "":
		return guard_pos
	return null


func request_rate() -> float:
	return 0.75 if stage != "" else 1.0


func bot_think(bot: Node) -> bool:
	if stage == "" or bot.a.held:
		return false
	# the bot parks itself on the guard spot (cleaning loos first if the captain needs one)
	if stage in ["to_loo", "wait_loo"]:
		for t in cabin.toilets:
			if t.dirty and t.occupant == null and not cabin.toilets.any(func(x): return x.is_free()):
				bot._plan = [func(): bot._go(t); return t.use(bot.a, 0.25) >= 1.0 or not t.dirty]
				return true
	bot.a.global_position = guard_pos
	bot._busy_until = bot.t + 0.5
	return true


func ai_job(ai: Node, c) -> Dictionary:
	if stage == "" or c.a.pushing:
		return {}
	if c.a.held == null and stage in ["to_loo", "wait_loo"] and not cabin.toilets.any(func(x): return x.is_free()):
		for t in cabin.toilets:
			if t.dirty and t.occupant == null and ai._claim("toilet%d" % t.get_instance_id(), c):
				return {"name": "clean_for_captain", "run": func(): await ai._hold_use(c, t, func(): return not t.dirty, 4.0)}
	if ai._claim("guard", c):
		return {"name": "guard", "run": func():
			await ai._walk(c, guard_pos, 0.15, 8.0)
			while ai_ok(ai, c) and stage != "" and flight.phase == "cruise":
				await ai._frame()
				var d: Vector3 = c.a.global_position - guard_pos
				d.y = 0
				if d.length() > GUARD_R * 0.7:
					await ai._walk(c, guard_pos, 0.12, 3.0)}
	return {}

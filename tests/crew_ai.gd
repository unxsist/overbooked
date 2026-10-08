extends Node
## AI crew that plays with *real* controls through InputHub virtual devices:
## walks the galley and aisle, squeezes past people, carries items, pushes the
## trolley. Used to record gameplay videos (and a good basis for AI teammates).

var flight: Flight
var crews: Array = []
var claims := {}  # task key -> crew index
var active := true


class Crew:
	var i := 0
	var a: Attendant
	var dev := ""
	var task := ""


func start(f: Flight) -> void:
	flight = f
	for i in f.attendants.size():
		var c := Crew.new()
		c.i = i
		c.a = f.attendants[i]
		c.dev = "bot%d" % i
		c.a.device = c.dev
		InputHub.virtual[c.dev] = {"move": Vector2.ZERO}
		crews.append(c)
	for c in crews:
		_loop(c)


func stop() -> void:
	active = false
	for c in crews:
		InputHub.virtual[c.dev] = {"move": Vector2.ZERO}


# ------------------------------------------------------------------ primitives

func _frame() -> void:
	await get_tree().physics_frame


func _alive() -> bool:
	return active and is_instance_valid(flight) and flight.is_inside_tree()


func _set_move(c: Crew, v: Vector2) -> void:
	InputHub.virtual[c.dev]["move"] = v


func _press(c: Crew, action: String) -> void:
	InputHub.virtual[c.dev][action] = true
	await _frame()
	await _frame()
	InputHub.virtual[c.dev][action] = false
	await _frame()


func _zone(p: Vector3) -> String:
	var cab := flight.cabin
	if p.x < cab.row_x(0) - 0.5:
		return "galley"
	if p.x > cab.row_x(cab.rows - 1) + 0.5:
		return "rear"
	return "cabin"


func _route(from: Vector3, to: Vector3) -> Array:
	var cab := flight.cabin
	var gx := cab.row_x(0) - 0.7
	var rx := cab.rear0 + 0.2
	var zf := _zone(from)
	var zt := _zone(to)
	var pts: Array = []
	if zf == zt and zf != "cabin":
		pts = _avoid_trolley(from, to)
		return pts
	if zf == "galley":
		pts.append_array(_avoid_trolley(from, Vector3(gx, 0, 0)))
	elif zf == "rear":
		pts.append(Vector3(rx, 0, 0))
	else:
		pts.append(Vector3(from.x, 0, 0))
	if zt == "galley":
		pts.append(Vector3(gx, 0, 0))
		pts.append_array(_avoid_trolley(Vector3(gx, 0, 0), to))
	elif zt == "rear":
		pts.append(Vector3(rx, 0, 0))
		pts.append(to)
	else:
		pts.append(Vector3(to.x, 0, 0))
		pts.append(to)
	return pts


func _avoid_trolley(from: Vector3, to: Vector3) -> Array:
	var t: Trolley = flight.trolleys[0]
	if not t.docked:
		return [to]
	var c := t.global_position
	var seg := to - from
	var u := clampf((c - from).dot(seg) / maxf(0.001, seg.length_squared()), 0.0, 1.0)
	var closest := from + seg * u
	if closest.distance_to(c) < 0.75 and u > 0.0 and u < 1.0:
		var side := 1.0 if (from.z + to.z) * 0.5 >= c.z else -1.0
		return [Vector3(c.x, 0, c.z + side * 0.85), to]
	return [to]


func _walk(c: Crew, target: Vector3, tol := 0.14, timeout := 9.0) -> bool:
	var t0 := Time.get_ticks_msec()
	for wp in _route(c.a.global_position, target):
		var last: bool = wp == _route(c.a.global_position, target).back()
		while _alive():
			var d: Vector3 = wp - c.a.global_position
			d.y = 0.0
			if d.length() < (tol if last else 0.28):
				break
			if (Time.get_ticks_msec() - t0) / 1000.0 * Engine.time_scale > timeout:
				_set_move(c, Vector2.ZERO)
				return false
			var spd := clampf(d.length() * 3.0, 0.35, 1.0)
			_set_move(c, Vector2(d.x, d.z).normalized() * spd)
			var before := c.a.global_position
			await _frame()
			# stalled against something solid while close: good enough
			if last and d.length() < 0.45 and c.a.global_position.distance_to(before) < 0.002:
				break
	_set_move(c, Vector2.ZERO)
	await _frame()
	return true


func _face(c: Crew, point: Vector3) -> void:
	var d := point - c.a.global_position
	d.y = 0
	if d.length() < 0.01:
		return
	_set_move(c, Vector2(d.x, d.z).normalized() * 0.18)
	for i in 5:
		await _frame()
	_set_move(c, Vector2.ZERO)
	await _frame()


func _approach(node: Node) -> Vector3:
	var p: Vector3 = node.interact_pos()
	var out: Vector3 = p - node.global_position
	out.y = 0.0
	if out.length() > 0.05 and not (node is Passenger) and not (node is Puddle):
		p += out.normalized() * 0.15
	if _zone(p) == "cabin" and absf(p.z) < 0.6:
		p.z = 0.0
	return Vector3(p.x, 0, p.z)


## Walk to a station, face it, and press grab. Returns whether something happened.
func _use_grab(c: Crew, node: Node) -> bool:
	if not is_instance_valid(node):
		return false
	var ok := await _walk(c, _approach(node))
	if OS.get_cmdline_user_args().has("--ai-debug"):
		print("[ai] crew%d grab %s walked=%s pos=%s ap=%s" % [c.i, node, ok, c.a.global_position, _approach(node)])
	for attempt in 3:
		if not _alive() or not is_instance_valid(node):
			return false
		await _face(c, node.global_position)
		var before: Variant = c.a.held
		var before_kind: String = c.a.held.kind if c.a.held else ""
		var before_push := c.a.pushing
		if c.a.target != node:
			await _walk(c, _approach(node), 0.08, 2.0)
			continue
		await _press(c, "grab")
		if c.a.held != before or (c.a.held and c.a.held.kind != before_kind) or c.a.pushing != before_push:
			return true
		return true
	return false


func _hold_use(c: Crew, node: Node, done: Callable, timeout := 5.0) -> void:
	if not is_instance_valid(node):
		return
	await _walk(c, _approach(node))
	await _face(c, node.global_position)
	if OS.get_cmdline_user_args().has("--ai-debug"):
		print("[ai] crew%d hold_use %s target=%s pos=%s ip=%s" % [c.i, node, c.a.target, c.a.global_position, node.interact_pos()])
	InputHub.virtual[c.dev]["use"] = true
	var t := 0.0
	while _alive() and t < timeout and not done.call():
		await _frame()
		t += get_physics_process_delta_time()
	InputHub.virtual[c.dev]["use"] = false
	await _frame()


func _idle(c: Crew, secs: float) -> void:
	var t := 0.0
	while _alive() and t < secs:
		await _frame()
		t += get_physics_process_delta_time()


# ------------------------------------------------------------------ world lookups

func _dispenser(kind: String) -> Node:
	for s in flight.cabin.stations:
		if s is Dispenser and s.kind == kind:
			return s
	return null


func _stations(cls) -> Array:
	return flight.cabin.stations.filter(func(s): return is_instance_of(s, cls))


func _nearest(c: Crew, list: Array) -> Node:
	var best: Node = null
	var bd := INF
	for n in list:
		var d: float = c.a.global_position.distance_to(n.global_position)
		if d < bd:
			bd = d
			best = n
	return best


func _claim(key: String, c: Crew) -> bool:
	if claims.has(key) and claims[key] != c.i:
		return false
	claims[key] = c.i
	return true


func _release(c: Crew) -> void:
	for k in claims.keys():
		if claims[k] == c.i:
			claims.erase(k)


# ------------------------------------------------------------------ brain

func _loop(c: Crew) -> void:
	await _idle(c, 0.4 + c.i * 0.3)
	while _alive():
		if not flight.controls_enabled():
			await _idle(c, 0.3)
			continue
		var job := _pick(c)
		if job.is_empty():
			await _wander(c)
		else:
			c.task = job.name
			await job.run.call()
			_release(c)
			c.task = ""
		await _frame()


func _wander(c: Crew) -> void:
	# drift toward the galley and wait a moment, like a real player scanning the cabin
	if c.a.held:
		await _dispose(c)
		return
	var spot := Vector3(flight.cabin.galley - 1.0, 0, [-0.7, 0.7, 0.0, 0.5][c.i % 4])
	await _walk(c, spot, 0.3, 4.0)
	await _idle(c, 0.4)


func _fire_pending() -> bool:
	for o in _stations(Oven):
		if o.on_fire and not claims.has("fire"):
			return true
	return false


func _pick(c: Crew) -> Dictionary:
	if flight.seat_phase():
		if c.a.strapped:
			return {}
		for i in flight.cabin.jump_seats.size():
			if _claim("js%d" % i, c):
				var js: Vector3 = flight.cabin.jump_seats[i]
				return {"name": "jumpseat", "run": func(): await _walk(c, js, 0.12, 6.0)}
		return {}
	for o in _stations(Oven):
		if o.on_fire and c.a.pushing == null and _claim("fire", c):
			return {"name": "fire", "run": func(): await _fire(c, o)}
	if c.a.held:
		return {"name": "dispose", "run": func(): await _dispose(c)}
	match flight.phase:
		"boarding", "intro":
			for p in flight.passengers:
				if p.state == "need_bag" and _claim("bag%d" % p.get_instance_id(), c):
					return {"name": "bag", "run": func(): await _bag(c, p)}
		"prep":
			if c.i == 0 and flight.cabin.door.is_open and _claim("door", c):
				return {"name": "door", "run": func(): await _hold_use(c, flight.cabin.door, func(): return not flight.cabin.door.is_open)}
			for b in flight.cabin.bins:
				if b.is_open and _claim("bin%d" % b.get_instance_id(), c):
					return {"name": "bin", "run": func(): await _use_grab(c, b)}
			var t: Trolley = flight.trolleys[0]
			if not t.docked and _claim("dock", c):
				return {"name": "dock", "run": func(): await _dock_trolley(c)}
		"taxi":
			for d in flight.cabin.demo_spots:
				if not d.done and _claim("demo%d" % d.get_instance_id(), c):
					return {"name": "demo", "run": func(): await _hold_use(c, d, func(): return d.done, 6.0)}
			var r := _pick_request(c, ["belt", "tray", "phone"])
			if not r.is_empty():
				return r
		"taxi_in":
			for p in flight.passengers:
				if p.state == "early_stand" and _claim("early%d" % p.get_instance_id(), c):
					return {"name": "sit", "run": func(): await _hold_use(c, p, func(): return p.state != "early_stand", 3.0)}
		"deplane":
			var door := flight.cabin.door
			if not door.is_open:
				if _claim("door", c):
					return {"name": "door", "run": func(): await _hold_use(c, door, func(): return door.is_open, 4.0)}
				return {}
			for sr in flight.cabin.seat_rows:
				if not sr.lost.is_empty() and _claim("lost%d" % sr.get_instance_id(), c):
					return {"name": "lost", "run": func(): await _lost(c, sr)}
			for p in flight.passengers:
				if not p.request.is_empty() and p.request.type == "wake" and _claim("wake", c):
					return {"name": "wake", "run": func(): await _hold_use(c, p.row_node, func(): return p.request.is_empty(), 4.0)}
			if _claim("door_wave", c):
				return {"name": "wave", "run": func(): await _walk(c, flight.events.door_inside() + Vector3(0.7, 0, 0.6), 0.2, 5.0); await _idle(c, 2.0)}
		"cruise", "descent":
			var t2: Trolley = flight.trolleys[0]
			if flight.phase == "descent" and not t2.docked and t2.pusher == null and _claim("dock", c):
				return {"name": "dock", "run": func(): await _dock_trolley(c)}
			var cp: CockpitDoor = flight.cabin.cockpit
			if cp.outage and _claim("reboot", c):
				return {"name": "reboot", "run": func(): await _hold_use(c, cp, func(): return not cp.outage, 6.0)}
			if flight.events.pet and is_instance_valid(flight.events.pet) and _claim("dog", c):
				return {"name": "dog", "run": func(): await _catch(c, flight.events.pet)}
			for p in flight.passengers:
				if p.state == "running" and _claim("kid%d" % p.get_instance_id(), c):
					return {"name": "kid", "run": func(): await _catch(c, p)}
			for p in flight.passengers:
				if p.state == "early_stand" and _claim("early%d" % p.get_instance_id(), c):
					return {"name": "sit", "run": func(): await _hold_use(c, p, func(): return p.state != "early_stand", 3.0)}
			for b in flight.events.balls:
				if is_instance_valid(b) and _claim("ball%d" % b.get_instance_id(), c):
					return {"name": "ball", "run": func(): await _catch(c, b)}
			var doc: Passenger = flight.events.doctor
			if doc and is_instance_valid(doc) and doc.doctor_waiting and _claim("doctor", c):
				return {"name": "doctor", "run": func(): await _escort(c, doc)}
			if cp.wants_coffee and _claim("st_coffee", c):
				return {"name": "captain", "run": func(): await _captain_coffee(c)}
			if c.i == 0 and flight.phase == "cruise" and _trolley_worthy() and t2.docked and _claim("trolley", c):
				return {"name": "trolley", "run": func(): await _trolley_run(c)}
			for pz in flight.puddles:
				if _claim("puddle%d" % pz.get_instance_id(), c):
					return {"name": "mop", "run": func(): await _hold_use(c, pz, func(): return not is_instance_valid(pz) or not flight.puddles.has(pz))}
			for fb in flight.floor_bags:
				if is_instance_valid(fb) and fb.slot_item and _claim("fb%d" % fb.get_instance_id(), c):
					return {"name": "floorbag", "run": func(): await _use_grab(c, fb)}
			for tl in flight.cabin.toilets:
				if tl.dirty and tl.occupant == null and _claim("toilet%d" % tl.get_instance_id(), c):
					return {"name": "clean", "run": func(): await _hold_use(c, tl, func(): return not tl.dirty, 4.0)}
			return _pick_request(c, [])
	return {}


func _pick_request(c: Crew, only: Array) -> Dictionary:
	var reqs := flight.passengers.filter(func(p): return p.state == "seated" and not p.request.is_empty() \
		and not p.request.type in ["toilet", "doctor", "dog", "lost"] and (only.is_empty() or only.has(p.request.type)))
	reqs.sort_custom(func(x, y): return x.request.time < y.request.time)
	for p in reqs:
		var key := "req%d" % p.get_instance_id()
		if claims.has(key) and claims[key] != c.i:
			continue
		# single-use stations: only one crew member at a time
		var station_key: String = {"coffee": "st_coffee", "meal": "st_meal", "wine": "st_bar", "ring": "st_bar"}.get(p.request.type, "")
		if station_key != "" and not _claim(station_key, c):
			continue
		if _claim(key, c):
			var type: String = p.request.type
			return {"name": type, "run": func(): await _serve(c, p, type)}
	return {}


## Chase a moving target (kid or dog), grab it, and bring it back to its row.
func _catch(c: Crew, target: Node) -> void:
	var t := 0.0
	while _alive() and is_instance_valid(target) and t < 12.0 and c.a.held == null:
		var tp: Vector3 = target.global_position
		var d := tp - c.a.global_position
		d.y = 0
		if d.length() < 0.75:
			await _face(c, tp)
			if c.a.target == target:
				await _press(c, "grab")
				continue
		_set_move(c, Vector2(d.x, d.z).normalized())
		await _frame()
		t += get_physics_process_delta_time()
	_set_move(c, Vector2.ZERO)
	if c.a.held and c.a.held.kind in ["kid", "dog", "chicken"]:
		var owner: Passenger = c.a.held.owner_passenger
		await _use_grab(c, owner.row_node)
	elif c.a.held and c.a.held.kind == "beachball":
		await _use_grab(c, _nearest(c, _stations(TrashBin)))


func _escort(c: Crew, doc: Passenger) -> void:
	await _use_grab(c, doc.row_node)
	if c.a.follower == null:
		return
	var pat: Passenger = flight.events.patient
	if pat and is_instance_valid(pat):
		await _use_grab(c, pat.row_node)


func _captain_coffee(c: Crew) -> void:
	var cm: CoffeeMachine = _stations(CoffeeMachine)[0]
	await _walk(c, _approach(cm))
	var t := 0.0
	while _alive() and cm.slot_item == null and t < 6.0:
		if cm.brewing < 0.0:
			await _use_grab(c, cm)
		await _idle(c, 0.25)
		t += 0.25
	await _use_grab(c, cm)
	if c.a.held and c.a.held.kind == "coffee":
		await _use_grab(c, flight.cabin.cockpit)


func _lost(c: Crew, sr: SeatRow) -> void:
	await _use_grab(c, sr)
	if c.a.held == null or c.a.held.owner_passenger == null:
		return
	var owner: Passenger = c.a.held.owner_passenger
	var t := 0.0
	while _alive() and c.a.held and t < 10.0 and is_instance_valid(owner) and owner.state != "gone":
		var d := owner.global_position - c.a.global_position
		d.y = 0
		if d.length() < 0.8:
			await _face(c, owner.global_position)
			if c.a.target == owner:
				await _press(c, "grab")
				continue
		_set_move(c, Vector2(d.x, d.z).normalized())
		await _frame()
		t += get_physics_process_delta_time()
	_set_move(c, Vector2.ZERO)
	if c.a.held:
		c.a.release_item().queue_free()


func _trolley_worthy() -> bool:
	var n := 0
	for p in flight.passengers:
		if not p.request.is_empty() and p.request.type in ["coffee", "water", "meal", "trash"]:
			n += 1
	var aisle_busy := flight.passengers.any(func(p): return p.state in ["standing_up", "to_toilet", "queue", "return"])
	return n >= 4 and flight.phase_time > 12.0 and not aisle_busy and not flight.turbulence_on


# ------------------------------------------------------------------ jobs

func _dispose(c: Crew) -> void:
	if c.a.held == null:
		return
	var kind: String = c.a.held.kind
	if kind == "bag":
		var tag: String = c.a.held.state
		var bins := flight.cabin.bins.filter(func(b): return b.has_space(tag))
		var closet: Dispenser = _dispenser("closet")
		if bins.is_empty() and closet.stock >= closet.capacity:
			flight.drop_on_floor(c.a.release_item(), flight.cabin.dock_pos + Vector3(0, 0, 0.9))
			return
		var dest: Node = _nearest(c, bins) if not bins.is_empty() else closet
		await _use_grab(c, dest)
		return
	if kind == "extinguisher":
		await _use_grab(c, _dispenser("extinguisher"))
		return
	if kind in ["kid", "dog", "chicken"] and c.a.held.owner_passenger:
		await _use_grab(c, c.a.held.owner_passenger.row_node)
		return
	if kind in ["phone", "teddy", "passport"]:
		c.a.release_item().queue_free()
		return
	# hand it to anyone who wants it, otherwise bin it
	var want: String = c.a.held.serves()
	for p in flight.passengers:
		if p.state == "seated" and not p.request.is_empty() and p.request.type == want:
			await _use_grab(c, p.row_node)
			if c.a.held == null:
				return
	await _use_grab(c, _nearest(c, _stations(TrashBin)))


func _bag(c: Crew, p: Passenger) -> void:
	if not is_instance_valid(p) or p.state != "need_bag":
		return
	await _walk(c, p.global_position + Vector3(-0.55, 0, 0), 0.2, 6.0)
	await _face(c, p.global_position)
	if c.a.target == p:
		await _press(c, "grab")
	if c.a.held and c.a.held.kind == "bag":
		await _dispose(c)


func _serve(c: Crew, p: Passenger, type: String) -> void:
	var row: SeatRow = p.row_node
	var still := func(): return is_instance_valid(p) and not p.request.is_empty() and p.request.type == type
	if Passenger.HOLD.has(type):
		await _hold_use(c, row, func(): return not still.call(), 4.0)
		return
	match type:
		"wine", "ring":
			var bar := _dispenser("water")
			await _hold_use(c, bar, func(): return c.a.held != null, 3.0)
		"trash":
			await _use_grab(c, row)
			if c.a.held:
				await _use_grab(c, _nearest(c, _stations(TrashBin)))
			return
		"coffee":
			var cm: CoffeeMachine = _stations(CoffeeMachine)[0]
			await _walk(c, _approach(cm))
			var t := 0.0
			while _alive() and cm.slot_item == null and t < 6.0 and not _fire_pending():
				if cm.brewing < 0.0:
					await _use_grab(c, cm)
				await _idle(c, 0.25)
				t += 0.25
			await _use_grab(c, cm)
		"meal":
			var md := _dispenser("meals")
			var ovens := _stations(Oven).filter(func(o): return o.slot_item == null and not o.on_fire)
			if md == null or ovens.is_empty():
				return
			var ov: Oven = ovens[0]
			await _use_grab(c, md)
			await _use_grab(c, ov)
			var t2 := 0.0
			while _alive() and t2 < 8.0 and not (ov.slot_item and ov.slot_item.state == "hot") and not ov.on_fire:
				await _idle(c, 0.25)
				t2 += 0.25
			if ov.on_fire:
				return
			await _use_grab(c, ov)
		_:
			var kind: String = {"water": "water", "blanket": "blankets", "snack": "snacks"}.get(type, "water")
			await _use_grab(c, _dispenser(kind))
	if c.a.held:
		if still.call():
			await _use_grab(c, row)
		if c.a.held:
			await _dispose(c)


func _fire(c: Crew, o: Oven) -> void:
	if c.a.held:
		await _use_grab(c, _nearest(c, _stations(TrashBin)))
	await _use_grab(c, _dispenser("extinguisher"))
	if OS.get_cmdline_user_args().has("--ai-debug"):
		print("[ai] fire: holding=", c.a.held.kind if c.a.held else "none", " oven=", o.global_position)
	await _hold_use(c, o, func(): return not o.on_fire, 5.0)
	if OS.get_cmdline_user_args().has("--ai-debug"):
		print("[ai] fire: after use on_fire=", o.on_fire, " target=", c.a.target, " oven=", o, " pos=", c.a.global_position, " ext=", o.extinguish)
	await _use_grab(c, _dispenser("extinguisher"))
	await _use_grab(c, o)
	if c.a.held:
		await _use_grab(c, _nearest(c, _stations(TrashBin)))


func _dock_trolley(c: Crew) -> void:
	var t: Trolley = flight.trolleys[0]
	if t.pusher != null and t.pusher != c.a:
		return
	if t.pusher == null:
		var handle := t.global_position - t.heading * 0.7
		if _zone(t.global_position) == "cabin":
			# grab from the galley side so we can pull it home
			handle = t.global_position - Vector3(0.7, 0, 0)
		await _walk(c, handle, 0.15, 10.0)
		await _face(c, t.global_position)
		if c.a.target == t:
			await _press(c, "grab")
	if c.a.pushing == null:
		return
	await _push_to(c, t.dock_pos + Vector3(0.05, 0, 0), 14.0)
	await _press(c, "grab")


## Push the trolley toward dest. Returns false if it got stuck (blocked by people).
func _push_to(c: Crew, dest: Vector3, timeout: float) -> bool:
	var t := 0.0
	var stuck := 0.0
	var tr: Trolley = c.a.pushing
	while _alive() and t < timeout and c.a.pushing:
		var d := dest - tr.global_position
		d.y = 0
		if d.length() < 0.2:
			break
		var mv := Vector2(d.x, d.z).normalized()
		if tr.in_aisle_zone():
			mv = Vector2(signf(d.x), 0)
		_set_move(c, mv)
		var before := tr.global_position
		await _frame()
		t += get_physics_process_delta_time()
		stuck = stuck + get_physics_process_delta_time() if tr.global_position.distance_to(before) < 0.001 else 0.0
		if stuck > 1.2:
			_set_move(c, Vector2.ZERO)
			return false
	_set_move(c, Vector2.ZERO)
	await _frame()
	return true


## The showpiece: wheel the trolley down the aisle serving rows, blocking everyone.
func _trolley_run(c: Crew) -> void:
	var t: Trolley = flight.trolleys[0]
	await _walk(c, t.global_position - Vector3(0.72, 0, 0), 0.12, 6.0)
	await _face(c, t.global_position)
	if c.a.target != t:
		return
	await _press(c, "grab")
	if c.a.pushing == null:
		return
	var cab := flight.cabin
	var row := 0
	var stops := 0
	while _alive() and row < cab.rows and flight.phase == "cruise" and stops < 3:
		stops += 1
		if not await _push_to(c, Vector3(cab.row_x(row) + 0.55, 0, 0), 6.0):
			break  # someone's in the way: back off
		if _fire_pending() or flight.turbulence_on:
			break
		# serve whatever this trolley can serve around here
		var served := true
		var guard := 0
		while served and guard < 4:
			guard += 1
			served = false
			if c.a.target is SeatRow:
				InputHub.virtual[c.dev]["use"] = true
				await _idle(c, 0.5)
				InputHub.virtual[c.dev]["use"] = false
				await _frame()
				served = true
		row += 2
		if t.stock.coffee + t.stock.water + t.stock.meal == 0:
			break
	for attempt in 6:
		if await _push_to(c, t.dock_pos + Vector3(0.05, 0, 0), 16.0):
			break
		await _idle(c, 0.6)
	await _press(c, "grab")

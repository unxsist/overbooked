extends Node
## Dev autopilot: drives attendant 0 by teleporting to targets and calling the
## interaction API directly. Validates the full game loop end-to-end.

var flight: Flight
var a: Attendant
var task: Callable
var log_t := 0.0
var stats := {}
var _busy_until := 0.0
var _plan: Array = []  # list of Callables returning true when step done
var t := 0.0


func _ready() -> void:
	process_priority = 100


func _go(node: Node) -> void:
	var p: Vector3 = node.interact_pos()
	var from_center := Vector3(p.x, 0, 0) - p
	var off := from_center.normalized() * 0.15 if from_center.length() > 0.05 else Vector3(-0.2, 0, 0)
	a.global_position = Vector3(p.x, 0, p.z) + off
	a.facing = (Vector3(p.x, 0, p.z) - a.global_position).normalized() if off.length() > 0.01 else Vector3(1, 0, 0)


func _note(k: String) -> void:
	stats[k] = stats.get(k, 0) + 1


func _process(dt: float) -> void:
	var main := get_tree().root.get_node_or_null("Main")
	if main and main.current is ResultsScreen:
		if _results_shot():
			return
		print("[bot] RESULT ", Game.last_result, " screen=", main.current.get_class(), " ", main.current.get_script().resource_path)
		get_tree().quit()
		return
	if flight == null:
		var m := main
		if m and m.current is Flight:
			flight = m.current
			a = flight.attendants[0]
		return
	t += dt
	log_t += dt
	if log_t > 5.0:
		log_t = 0.0
		var standing := flight.passengers.filter(func(p): return p.state != "seated").size()
		var reqs := flight.passengers.filter(func(p): return not p.request.is_empty()).map(func(p): return p.request.type)
		print("[bot] fps=%d t=%.0f phase=%s tips=%d anger=%.1f pax=%d standing=%d reqs=%s queue=%d stats=%s" % [Engine.get_frames_per_second(), t, flight.phase, flight.tips, flight.anger, flight.passengers.size(), standing, str(reqs), flight.toilet_queue.size(), str(stats)])
	if not flight.controls_enabled():
		return
	if t < _busy_until:
		return
	if not _plan.is_empty():
		var step: Callable = _plan[0]
		if step.call():
			_plan.pop_front()
		return
	_think()


func _station(cls) -> Array:
	return flight.cabin.stations.filter(func(s): return is_instance_of(s, cls))


func _dispenser(kind: String) -> Node:
	for s in flight.cabin.stations:
		if s is Dispenser and s.kind == kind:
			return s
	return null


func _hold(node: Node, done: Callable) -> Array:
	return [func(): _go(node); return node.use(a, 0.25) >= 1.0 or done.call()]


func _think() -> void:
	# season-2 mechanics know how to play themselves
	if flight.mech and not a.strapped and flight.mech.bot_think(self):
		return
	# hands full? put it somewhere sensible
	if a.held:
		var k: String = a.held.kind
		var owner: Node = a.held.owner_passenger
		if k == "bag":
			for b in flight.cabin.bins:
				if b.has_space(a.held.state):
					_go(b)
					if b.grab(a):
						_note("bag_stowed")
						return
			var closet := _dispenser("closet")
			_go(closet)
			if not closet.grab(a):
				flight.drop_on_floor(a.release_item(), a.global_position)
			return
		if k in ["kid", "dog", "chicken"]:
			var r: SeatRow = owner.row_node
			_go(r)
			r.grab(a)
			_note("returned_" + k)
			return
		if k in ["phone", "teddy", "passport"] and is_instance_valid(owner):
			_go(owner)
			owner.grab(a)
			_note("lost_returned")
			if a.held:
				a.release_item().queue_free()
			return
		if k == "extinguisher":
			var ext := _dispenser("extinguisher")
			_go(ext)
			ext.grab(a)
			return
		var bin: Node = _station(TrashBin)[0]
		_go(bin)
		if not bin.grab(a):
			a.release_item().queue_free()
		return
	if a.strapped:
		return
	# fires first
	for o in _station(Oven):
		if o.on_fire:
			var ext2 := _dispenser("extinguisher")
			_plan = [
				func(): _go(ext2); return ext2.grab(a),
				func(): _go(o); return o.use(a, 0.25) >= 1.0 or not o.on_fire,
				func(): _go(ext2); ext2.grab(a); return true,
			]
			_note("fire")
			return
	match flight.phase:
		"boarding":
			for p in flight.passengers:
				if p.state == "need_bag":
					_go(p)
					p.grab(a)
					_note("bag_help")
					return
		"prep":
			for b in flight.cabin.bins:
				if b.is_open:
					_go(b)
					b.grab(a)
					_note("bin_closed")
					return
			if flight.cabin.door.is_open:
				var d := flight.cabin.door
				_plan = [func(): _go(d); return d.use(a, 0.25) >= 1.0 or not d.is_open]
				_note("door")
				return
		"taxi":
			for dsp in flight.cabin.demo_spots:
				if not dsp.done:
					_plan = _hold(dsp, func(): return dsp.done)
					_note("demo")
					return
			_serve_next(["belt", "tray", "phone"])
		"crew_seats", "landing_seats":
			a.global_position = flight.cabin.jump_seats[0]
		"cruise", "descent":
			for pz in flight.puddles:
				_plan = [func(): _go(pz); return not is_instance_valid(pz) or pz.use(a, 0.25) >= 1.0]
				return
			for fb in flight.floor_bags:
				if is_instance_valid(fb) and fb.slot_item:
					_go(fb)
					fb.grab(a)
					_note("floor_bag")
					return
			for tl in flight.cabin.toilets:
				if tl.dirty and tl.occupant == null:
					_plan = [func(): _go(tl); return tl.use(a, 0.25) >= 1.0 or not tl.dirty]
					_note("toilet_clean")
					return
			var cp: CockpitDoor = flight.cabin.cockpit
			if cp.outage:
				_plan = _hold(cp, func(): return not cp.outage)
				_note("reboot")
				return
			if cp.wants_coffee:
				var cm0: CoffeeMachine = _station(CoffeeMachine)[0]
				_plan = [func(): return _coffee_step(cm0), func(): _go(cm0); return cm0.grab(a), func(): _go(cp); cp.grab(a); return true]
				_note("captain_coffee")
				return
			if flight.events.pet and is_instance_valid(flight.events.pet):
				var pet: Pet = flight.events.pet
				_go(pet)
				pet.grab(a)
				_note("dog_caught")
				return
			for b in flight.events.balls:
				if is_instance_valid(b):
					_go(b)
					b.grab(a)
					_note("ball")
					return
			for p in flight.passengers:
				if p.state == "early_stand":
					_plan = [func(): _go(p); return p.use(a, 0.25) >= 1.0 or p.state != "early_stand"]
					_note("sat_down")
					return
			for p in flight.passengers:
				if p.state == "running":
					_go(p)
					p.grab(a)
					_note("kid_caught")
					return
			var doc: Passenger = flight.events.doctor
			if doc and is_instance_valid(doc) and doc.doctor_waiting and a.follower == null:
				_go(doc.row_node)
				doc.row_node.grab(a)
				_note("doctor_escort")
				return
			if a.follower and flight.events.patient:
				var pr: SeatRow = flight.events.patient.row_node
				_go(pr)
				pr.grab(a)
				return
			_serve_next()
		"taxi_in":
			for p in flight.passengers:
				if p.state == "early_stand":
					_plan = [func(): _go(p); return p.use(a, 0.25) >= 1.0 or p.state != "early_stand"]
					_note("sat_down")
					return
		"deplane":
			var door := flight.cabin.door
			if not door.is_open:
				_plan = [func(): _go(door); return door.use(a, 0.25) >= 1.0]
				return
			for sr in flight.cabin.seat_rows:
				if not sr.lost.is_empty():
					_go(sr)
					sr.grab(a)
					_note("lost_found")
					return
			for p in flight.passengers:
				if not p.request.is_empty() and p.request.type == "wake":
					_plan = [func(): _go(p.row_node); return p.row_node.use(a, 0.25) >= 1.0 or p.request.is_empty()]
					_note("woke")
					return
			a.global_position = flight.events.door_inside() + Vector3(0.6, 0, 0.5)


func _serve_next(only: Array = []) -> void:
	if OS.get_cmdline_user_args().has("--lazy"):
		return
	var best: Passenger = null
	for p in flight.passengers:
		if p.state == "seated" and not p.request.is_empty() and not p.request.type in ["toilet", "doctor", "dog", "lost"]:
			if not only.is_empty() and not only.has(p.request.type):
				continue
			if best == null or p.request.time < best.request.time:
				best = p
	if best == null:
		return
	var row: SeatRow = best.row_node
	var type: String = best.request.type
	_note("serve_" + type)
	if Passenger.HOLD.has(type):
		_plan = [func(): _go(row); return row.use(a, 0.2) >= 1.0 or best.request.is_empty() or best.request.type != type]
		return
	match type:
		"trash":
			_plan = [func(): _go(row); return row.grab(a) or true]
		"water", "blanket", "snack":
			var d := _dispenser({"water": "water", "blanket": "blankets", "snack": "snacks"}[type])
			_plan = [func(): _go(d); return d.grab(a), func(): _go(row); row.grab(a); return true]
		"wine", "ring":
			var bar := _dispenser("water")
			_plan = [func(): _go(bar); return bar.use(a, 0.5) >= 1.0 or a.held != null, func(): _go(row); row.grab(a); return true]
		"coffee":
			var cm: CoffeeMachine = _station(CoffeeMachine)[0]
			_plan = [
				func(): return _coffee_step(cm),
				func(): _go(cm); return cm.grab(a),
				func(): _go(row); row.grab(a); return true,
			]
		"meal":
			var md := _dispenser("meals")
			var ov: Oven = null
			for o in _station(Oven):
				if o.slot_item == null and not o.on_fire:
					ov = o
			if ov == null or md == null:
				return
			_plan = [
				func(): _go(md); return md.grab(a),
				func(): _go(ov); return ov.grab(a),
				func(): return ov.slot_item != null and ov.slot_item.state == "hot",
				func(): _go(ov); return ov.grab(a),
				func(): _go(row); row.grab(a); return true,
			]


func _coffee_step(cm: CoffeeMachine) -> bool:
	_go(cm)
	if cm.slot_item == null and cm.brewing < 0:
		cm.grab(a)
	return cm.slot_item != null


func _exit_tree() -> void:
	print("[bot] exit stats=", stats)


## --results-shot=path_prefix: let the results screen play out, save a screenshot, then quit.
var _shot_t := -1.0


func _results_shot() -> bool:
	var prefix := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--results-shot="):
			prefix = arg.substr(15)
	if prefix == "":
		return false
	if _shot_t < 0.0:
		_shot_t = 0.0
		Engine.time_scale = 1.0
	_shot_t += get_process_delta_time()
	if _shot_t < 16.0:
		return true
	if _shot_t < 100.0:
		_shot_t = 1000.0
		get_viewport().get_texture().get_image().save_png(prefix + ".png")
		print("[bot] results shot ", prefix)
	return false

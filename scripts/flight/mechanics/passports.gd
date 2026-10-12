extends Mech
## Lost passports at the gate: during boarding a passenger turns up at the door
## without their passport ("it was RIGHT here!"). It's somewhere on board: on the
## galley floor, the rear galley or by a seat (it glints). GRAB it and bring it to
## them in the doorway before they're offloaded. Boarding can't finish while they wait.

var _targets: Array = []     # spawn numbers that lose their passport
var _spawned := 0
var waiters: Array = []      # passengers waiting at the door
var _items := {}             # passenger -> Item (their passport)
var _found := {}             # Item -> true once a crew member got close
var _leaving: Array = []
var _glint_t := 0.0


func _ready() -> void:
	set_physics_process(true)


func on_spawn(p: Passenger, _info: Dictionary) -> void:
	_spawned += 1
	if _targets.is_empty() and _spawned == 1:
		var total: int = 1 + flight._spawn_queue.size()
		var n := 1 if flight.attendants.size() <= 1 else 2
		if flight.lvl.get("new", []).has("passport"):
			n += 0 if flight.attendants.size() <= 1 else 0
		var pool := range(2, maxi(3, int(total * 0.72)))
		pool.shuffle()
		_targets = pool.slice(0, mini(n, pool.size()))
	if _targets.has(_spawned) and not p.is_kid and not p.has_baby:
		p.mech_owner = self
		p.state = "mech_walk"
		p.set_meta("pp_target", _wait_spot())


func _wait_spot() -> Vector3:
	return Vector3(cabin.door_x + 0.3, 0, -cabin.hw - 0.3)


func _physics_process(dt: float) -> void:
	if flight == null or flight.phase in ["done", "failed"]:
		return
	for p in flight.passengers:
		if p.mech_owner != self:
			continue
		match p.state:
			"mech_walk":
				var tgt: Vector3 = p.get_meta("pp_target")
				if p.walk_to(tgt, dt) or p.global_position.distance_to(tgt) < 0.1:
					_arrive(p)
			"mech_wait":
				p.rig.speed = 0.0
				p.face(Vector3(0, 0, 1), dt)
				if p.request.is_empty():
					pass
	for p in _leaving.duplicate():
		if not is_instance_valid(p):
			_leaving.erase(p)
			continue
		var out := Vector3(cabin.door_x, 0, -cabin.hw - 2.2)
		var to: Vector3 = out - p.global_position
		to.y = 0
		if to.length() < 0.1:
			_leaving.erase(p)
			p.queue_free()
		else:
			p.face(to, dt)
			p.global_position += to.normalized() * minf(to.length(), 1.4 * dt)
			p.rig.speed = 1.4
	# glints so the passport can be spotted
	_glint_t -= dt
	if _glint_t <= 0.0:
		_glint_t = 1.4
		for k in _items:
			var it: Item = _items[k]
			if is_instance_valid(it) and it.is_inside_tree() and not _held(it):
				FX.burst(flight.world, it.global_position + Vector3.UP * 0.15, "sparkle", 4)
	for k in _items:
		var it2: Item = _items[k]
		if is_instance_valid(it2) and it2.is_inside_tree() and not _found.has(it2) and any_crew_near(it2.global_position, 2.2):
			_found[it2] = true
			Audio.play("ui_confirm", -10.0, 0.1)
			popup(tr("A passport!"), it2.global_position + Vector3.UP * 1.2, Color("ffd76a"))


func _held(it: Item) -> bool:
	for a in flight.attendants:
		if a.held == it:
			return true
	return false


func _arrive(p: Passenger) -> void:
	p.state = "mech_wait"
	p.rig.speed = 0.0
	waiters.append(p)
	set_req(p, "passport", {"on_expire": _offload.bind(p), "title": tr("No passport!"), "hint": tr("It's on board somewhere. Find it!")})
	p.request.total *= 1.0 if flight.attendants.size() > 1 else 1.25
	p.request.time = p.request.total
	p.rig.react("shock", 1.4, "flail", false, 1.0)
	Audio.play("gasp", -6.0, 0.1)
	popup(tr("My passport?! It was RIGHT here!"), head(p, 2.1), Color("ffd76a"))
	if waiters.size() == 1 and _items.is_empty():
		get_tree().create_timer(1.5).timeout.connect(func(): Audio.voice("pa_passport"))
	_hide_passport(p)


func _hide_passport(p: Passenger) -> void:
	var it := Item.make("passport")
	it.owner_passenger = p
	_items[p] = it
	var r := randf()
	if r < 0.5:
		# dropped by a seat in the cabin
		var rows := cabin.seat_rows.filter(func(sr): return sr.lost.is_empty())
		var sr: SeatRow = rows.pick_random()
		sr.add_child(it)
		it.global_position = Vector3(sr.global_position.x - 0.28, 0.03, sr.side * (Cabin.AISLE_HALF + 0.14))
		it.rotation.y = randf() * TAU
		sr.lost.append({"item": it, "owner": p, "verb": "Pick up "})
	elif r < 0.78:
		flight.drop_on_floor(it, Vector3(randf_range(1.0, cabin.galley - 0.7), 0, randf_range(-0.7, 0.7)))
	else:
		flight.drop_on_floor(it, Vector3(cabin.rear0 + randf_range(0.2, 0.6), 0, randf_range(-0.6, 0.6)))


func _offload(p: Passenger) -> bool:
	p.clear_request()
	waiters.erase(p)
	flight.add_anger(6.0)
	flight.failed_count += 1
	flight.request_missed.emit(p, "passport")
	popup(tr("Offloaded! No passport, no flight."), head(p, 2.1), Color("e8433f"))
	Audio.play("hmph", -4.0, 0.1)
	p.rig.react("angry", 1.5, "", true, 1.0)
	_remove_item(p)
	flight.passengers.erase(p)
	if p.seat.get("passenger") == p:
		p.seat.passenger = null
	p.mech_owner = null
	p.state = "gone"
	p.collider.disabled = true
	_leaving.append(p)
	return true


func _remove_item(p: Passenger) -> void:
	var it: Item = _items.get(p)
	_items.erase(p)
	if not is_instance_valid(it):
		return
	for a in flight.attendants:
		if a.held == it:
			a.release_item()
	for sr in cabin.seat_rows:
		sr.lost = sr.lost.filter(func(e): return e.item != it)
	var par := it.get_parent()
	if par is FloorSpot:
		par.queue_free()
	it.queue_free()


# ------------------------------------------------------------------ passenger hooks

func pax_can_target(p: Passenger, att) -> bool:
	return p.state == "mech_wait" and att.held != null and att.held.kind == "passport" and att.held.owner_passenger == p


func pax_grab(p: Passenger, att) -> bool:
	if not pax_can_target(p, att):
		return false
	att.release_item().queue_free()
	_items.erase(p)
	waiters.erase(p)
	var frac: float = clampf(p.request.time / p.request.total, 0.0, 1.0) if not p.request.is_empty() else 0.5
	p.clear_request()
	flight.served(p, "passport", frac)
	popup(tr("My passport! Thank you!"), head(p, 2.1), Color("7fe08a"))
	p.rig.react("love", 1.2, "cheer", false, 1.4)
	p.mech_owner = null
	p.state = "walk_in"
	p.path = [Vector3(cabin.door_x, 0, -cabin.hw + 0.3), Vector3(cabin.door_x, 0, 0), Vector3(p.seat.pos.x, 0, 0)]
	return true


func pax_prompts(p: Passenger, att) -> Array:
	if pax_can_target(p, att):
		return [["grab", tr("Return the passport")]]
	return []


# ------------------------------------------------------------------ HUD / coach

func tags() -> Array:
	var out: Array = []
	for p in _items:
		var it: Item = _items[p]
		if is_instance_valid(it) and it.is_inside_tree() and _found.has(it) and not _held(it):
			out.append({"key": it, "pos": it.global_position + Vector3.UP * 0.55, "icon": "passport",
				"title": tr("Passport!"), "hint": tr("GRAB it, bring it to the door"), "cat": "trouble"})
	return out


func coach_trigger(id: String) -> Variant:
	if id != "passport":
		return null
	for p in waiters:
		var it: Item = _items.get(p)
		if is_instance_valid(it) and it.is_inside_tree():
			return it
	return null


# ------------------------------------------------------------------ test crews

func _where(it: Item) -> Node:
	var par := it.get_parent()
	if par is FloorSpot or par is SeatRow:
		return par
	return null


func bot_think(bot: Node) -> bool:
	var a: Attendant = bot.a
	if a.held and a.held.kind == "passport":
		var owner: Passenger = a.held.owner_passenger
		if is_instance_valid(owner) and owner.mech_owner == self:
			a.global_position = Vector3(cabin.door_x + 0.2, 0, -cabin.hw + 0.25)
			owner.grab(a)
		if a.held and a.held.kind == "passport":
			a.release_item().queue_free()
		return true
	if a.held:
		return false
	for p in waiters:
		var it: Item = _items.get(p)
		if is_instance_valid(it):
			var at := _where(it)
			if at:
				bot._go(at)
				at.grab(a)
				bot._note("passport_found")
				return true
	return false


func ai_job(ai: Node, c) -> Dictionary:
	var a: Attendant = c.a
	if a.held and a.held.kind == "passport":
		return {"name": "passport_return", "run": func(): await _ai_return(ai, c)}
	if a.held or a.pushing:
		return {}
	for p in waiters:
		var it: Item = _items.get(p)
		if is_instance_valid(it) and _where(it) and ai._claim("pp%d" % p.get_instance_id(), c):
			return {"name": "passport", "run": func():
				var at := _where(it)
				if at:
					await ai._use_grab(c, at)
				await _ai_return(ai, c)}
	return {}


func _ai_return(ai: Node, c) -> void:
	if c.a.held == null or c.a.held.kind != "passport":
		return
	var owner: Passenger = c.a.held.owner_passenger
	if not is_instance_valid(owner) or owner.mech_owner != self:
		c.a.release_item().queue_free()
		return
	await ai._walk(c, Vector3(cabin.door_x + 0.15, 0, -cabin.hw + 0.3), 0.15, 8.0)
	await ai._face(c, owner.global_position)
	for i in 3:
		if c.a.held == null:
			break
		await ai._press(c, "grab")
	if c.a.held and c.a.held.kind == "passport":
		owner.grab(c.a)  # fallback so an AI flight never deadlocks on the gate

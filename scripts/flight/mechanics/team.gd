extends Mech
## Sports team after a win (boss): most of the cabin is the team in matching kit.
## Chants roll through the cabin (mood swings: tips x1.5 but misses hurt double, and a
## few climb onto their seats), champagne gets sprayed (slippery!), and the trophy gets
## passed around: carry it from whoever has it to whoever wants it. Never drop it.

const KIT := Color("1f9e4a")
const KIT2 := Color("f7d34a")
const CHANT_TIME := 9.0
# i18n-const: CHANTS
# i18n: "Chant bonus"
const CHANTS := ["CHAMPIONS! CHAMPIONS!", "OLÉ, OLÉ OLÉ OLÉ!", "WE ARE THE CHAMPIONS!", "WHO'S GOT THE CUP? WE'VE GOT THE CUP!"]

var team: Array = []
var captain: Passenger = null
var trophy: Item = null
var holder: Passenger = null       # seated passenger holding the trophy (visual on their rig)
var _holder_vis: MeshInstance3D = null
var _trophy_t := 14.0
var _chant_t := 20.0
var _champ_t := 12.0
var chanting := 0.0
var _beat := 0.0
var _dropped := {}


func _ready() -> void:
	set_physics_process(true)


func _setup() -> void:
	priority = 5
	flight.request_served.connect(_on_served)
	flight.request_missed.connect(_on_missed)


func on_spawn(p: Passenger, _info: Dictionary) -> void:
	if p.is_kid or p.has_baby or randf() > 0.78:
		return
	team.append(p)
	p.set_meta("team", true)
	var o := {"body_kind": "stripe", "shirt": KIT, "body_extra": KIT2, "pants": Color("f4f4f0")}
	var r := randf()
	if r < 0.3:
		o["hat"] = "cap"
		o["hat_color"] = KIT
	elif r < 0.45:
		o["hat"] = "beanie"
		o["hat_color"] = KIT2
	else:
		o["hat"] = ""
	if randf() < 0.2:
		o["hair"] = KIT2
	p.look_override = o


func on_phase(ph: String) -> void:
	match ph:
		"boarding":
			Audio.voice("pa_team")
		"cruise":
			_pick_captain()
		"descent":
			chanting = 0.0
			_return_trophy()


func _pick_captain() -> void:
	var cand := team.filter(func(p): return is_instance_valid(p) and p.state == "seated")
	if cand.is_empty():
		return
	cand.sort_custom(func(a, b): return a.seat.row < b.seat.row)
	captain = cand[0]
	trophy = Item.make("trophy")
	_give(captain)
	popup(tr("Captain's got the cup!"), head(captain, 2.3), Color("ffd76a"))


func _give(p: Passenger) -> void:
	holder = p
	if _holder_vis and is_instance_valid(_holder_vis):
		_holder_vis.queue_free()
	_holder_vis = MeshInstance3D.new()
	_holder_vis.mesh = S2Models.trophy()
	_holder_vis.position = Vector3(0, 0.15, -0.05)
	p.rig.hold_point.add_child(_holder_vis)
	p.rig.carrying = true
	p.rig.react("happy", 1.4, "cheer", true, 1.6)


func _take_from_holder() -> void:
	# the trophy is put down on their row, ready to be picked up
	if holder == null or not is_instance_valid(holder) or trophy == null:
		return
	if _holder_vis and is_instance_valid(_holder_vis):
		_holder_vis.queue_free()
		_holder_vis = null
	holder.rig.carrying = false
	var sr: SeatRow = holder.row_node
	if trophy.get_parent():
		trophy.get_parent().remove_child(trophy)
	sr.add_child(trophy)
	trophy.global_position = holder.seat.pos + Vector3(-0.3, 0.75, 0)
	sr.lost.append({"item": trophy, "owner": holder, "verb": "Take the "})
	holder = null


func _trophy_requests() -> Array:
	return flight.passengers.filter(func(p): return not p.request.is_empty() and p.request.type == "trophy")


func _new_trophy_request() -> void:
	if trophy == null or not is_instance_valid(trophy) or not _trophy_requests().is_empty():
		return
	var hx: float = holder.seat.pos.x if holder and is_instance_valid(holder) else cabin.center().x
	var cand := seated(func(p): return p.has_meta("team") and p != holder and absf(p.seat.pos.x - hx) > 1.8)
	if cand.is_empty():
		return
	var p: Passenger = cand.pick_random()
	if holder:
		_take_from_holder()
	set_req(p, "trophy", {"on_fulfill": _got_trophy.bind(p), "title": tr("My turn with the cup!")})
	popup(tr("Pass the cup!"), head(p, 2.2), Color("ffd76a"))


func _got_trophy(_with: String, p: Passenger) -> bool:
	trophy = Item.make("trophy")   # SeatRow frees the delivered item; the new holder gets a fresh one
	_give(p)
	flight.juice.ripple(p.global_position, 4.0, "cheer", 6.0, 0.8, 10, 2)
	Audio.play("cheer_small", -4.0, 0.05)
	popup(tr("WE'VE GOT THE CUP!"), head(p, 2.5), Color("ffd76a"))
	return false


func _return_trophy() -> void:
	for p in _trophy_requests():
		p.clear_request()
	for a in flight.attendants:
		if a.held and a.held.kind == "trophy":
			a.release_item().queue_free()
	for sr in cabin.seat_rows:
		sr.lost = sr.lost.filter(func(e):
			if is_instance_valid(e.item) and e.item.kind == "trophy":
				e.item.queue_free()
				return false
			return true)
	if captain and is_instance_valid(captain):
		trophy = Item.make("trophy")
		_give(captain)


# ------------------------------------------------------------------ frame

func _physics_process(dt: float) -> void:
	if flight == null or flight.phase in ["done", "failed"] or not cruising():
		return
	_check_trophy(dt)
	_trophy_t -= dt * flight.player_mult
	if _trophy_t <= 0.0:
		_trophy_t = randf_range(16.0, 24.0)
		if flight.phase_time < flight.lvl.cruise_time * 0.88:
			_new_trophy_request()
	_champ_t -= dt * flight.player_mult
	if _champ_t <= 0.0:
		_champ_t = randf_range(20.0, 28.0)
		var cand := seated(func(p): return p.has_meta("team"))
		if not cand.is_empty() and flight.phase_time < flight.lvl.cruise_time * 0.9:
			var p: Passenger = cand.pick_random()
			set_req(p, "wine", {"title": tr("Champagne!"), "on_fulfill": _champagne.bind(p)})
			p.request.total *= 1.4
			p.request.time = p.request.total
	if chanting > 0.0:
		_update_chant(dt)
	else:
		_chant_t -= dt
		if _chant_t <= 0.0:
			_chant_t = randf_range(22.0, 30.0)
			_start_chant()


func _check_trophy(_dt: float) -> void:
	# dropped on the floor?
	for n in get_tree().get_nodes_in_group("interactable"):
		if n is FloorSpot and n.slot_item and n.slot_item.kind == "trophy" and not _dropped.has(n):
			_dropped[n] = true
			trophy = n.slot_item
			flight.add_anger(10.0)
			flight.failed_count += 1
			Audio.play("trophy_clang", 0.0, 0.0)
			Audio.play("gasp", -2.0, 0.0)
			flight.shake(0.25)
			popup(tr("THE TROPHY HIT THE FLOOR!!"), n.global_position + Vector3.UP * 1.6, Color("e8433f"))
			flight.juice.ripple(n.global_position, 99.0, "jump", 8.0, 0.7, 20, 2)
	# carried through turbulence at a run: it slips
	if flight.turbulence_on:
		for a in flight.attendants:
			if a.held and a.held.kind == "trophy" and Vector3(a.velocity.x, 0, a.velocity.z).length() > 2.6 and randf() < 0.01:
				var it: Item = a.release_item()
				flight.drop_on_floor(it, a.global_position + a.facing * 0.4)
	# lost somehow (flung, freed): a replacement appears with the captain, with a fine
	if trophy != null and not is_instance_valid(trophy) and holder == null and not _crew_has_trophy() and _trophy_requests().is_empty():
		if captain and is_instance_valid(captain):
			trophy = Item.make("trophy")
			_give(captain)


func _crew_has_trophy() -> bool:
	for a in flight.attendants:
		if a.held and a.held.kind == "trophy":
			return true
	return false


func _start_chant() -> void:
	chanting = CHANT_TIME
	_beat = 0.0
	Audio.play("chant", -2.0, 0.0)
	flight.hud.banner(tr("CHANT!"), tr("Tips x1.5, but misses hurt double!"))
	popup(tr(CHANTS.pick_random()), cabin.center() + Vector3(0, 2.6, 0), Color("ffd76a"))
	# a few climb on their seats
	var cand := seated(func(p): return p.has_meta("team"))
	cand.shuffle()
	for p in cand.slice(0, 2):
		p.stand_early()


func _update_chant(dt: float) -> void:
	chanting -= dt
	_beat -= dt
	if _beat <= 0.0:
		_beat = 0.75
		for p in team:
			if is_instance_valid(p) and p.state == "seated" and randf() < 0.7:
				p.rig.hop(randf_range(0.8, 1.2))
		flight.shake(0.05)
	# volatile mood: a happy cabin gets happier, a grumpy one boils over
	if flight.anger < 35.0:
		flight.anger = maxf(0.0, flight.anger - dt * 1.2)
	else:
		flight.add_anger(dt * 0.5)
	if chanting <= 0.0:
		popup(tr("...and breathe."), cabin.center() + Vector3(0, 2.4, 0), Color("cfd8ff"))


func _on_served(p: Node, _type: String, _frac: float, amount: int) -> void:
	if chanting > 0.0 and amount > 1:
		flight.add_tips(int(ceil(amount * 0.5)), p.global_position + Vector3.UP * 2.3, "Chant bonus")


func _on_missed(p: Node, _type: String) -> void:
	if chanting > 0.0:
		flight.add_anger(4.0)
		popup(tr("BOOOO!"), p.global_position + Vector3.UP * 2.4, Color("e8433f"))


func _champagne(_with: String, p: Passenger) -> bool:
	if randf() < 0.4:
		Audio.play("champagne", -2.0, 0.05)
		FX.burst(flight.world, p.global_position + Vector3.UP * 1.3, "splash", 14)
		flight.spawn_puddle(p.aisle_point() + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.2, 0.2)))
		popup(tr("CHAMPAGNE SHOWER!"), head(p, 2.4), Color("ffd76a"))
		flight.juice.ripple(p.global_position, 2.5, "cheer", 6.0, 0.8, 5, 1)
	return false


# ------------------------------------------------------------------ hooks

func request_rate() -> float:
	return 1.15 if chanting > 0.0 else 1.0


func tags() -> Array:
	var out: Array = []
	if chanting > 0.0:
		out.append({"key": "chant", "pos": cabin.center() + Vector3(0, 2.4, -1.2), "icon": "chant", "title": tr("CHANT! x1.5"),
			"hint": tr("Misses hurt double"), "cat": "info", "frac": chanting / CHANT_TIME})
	return out


func coach_trigger(id: String) -> Variant:
	match id:
		"chant":
			if chanting > 0.0:
				for p in flight.passengers:
					if p.state == "early_stand":
						return p
				return true
		"trophy":
			var r := _trophy_requests()
			if not r.is_empty():
				for sr in cabin.seat_rows:
					for e in sr.lost:
						if is_instance_valid(e.item) and e.item.kind == "trophy":
							return sr
				return r[0]
		"kitbags":
			for p in flight.passengers:
				if p.state in ["walk_in", "at_row", "stow", "need_bag"] and p.bag_tag == "ski" and p.has_bag:
					return p
	return null


func _trophy_row() -> SeatRow:
	for sr in cabin.seat_rows:
		for e in sr.lost:
			if is_instance_valid(e.item) and e.item.kind == "trophy":
				return sr
	return null


func _trophy_spot() -> Node:
	for n in get_tree().get_nodes_in_group("interactable"):
		if n is FloorSpot and n.slot_item and n.slot_item.kind == "trophy":
			return n
	return _trophy_row()


func ai_reserved() -> Array:
	return _trophy_requests()


func bot_think(bot: Node) -> bool:
	var a: Attendant = bot.a
	if a.held and a.held.kind == "trophy":
		var r := _trophy_requests()
		if not r.is_empty():
			bot._go(r[0].row_node)
			r[0].row_node.grab(a)
		elif captain:
			a.release_item().queue_free()
			trophy = Item.make("trophy")
			_give(captain)
		return true
	if a.held or flight.phase != "cruise" or _trophy_requests().is_empty():
		return false
	var at := _trophy_spot()
	if at:
		bot._go(at)
		at.grab(a)
		bot._note("trophy")
		return true
	return false


func ai_job(ai: Node, c) -> Dictionary:
	if c.a.held and c.a.held.kind == "trophy":
		return {"name": "trophy_deliver", "run": func():
			var r := _trophy_requests()
			if not r.is_empty():
				await ai._use_grab(c, r[0].row_node)}
	if c.a.held or c.a.pushing or flight.phase != "cruise" or _trophy_requests().is_empty():
		return {}
	var at := _trophy_spot()
	if at and ai._claim("trophy", c):
		return {"name": "trophy", "run": func():
			await ai._use_grab(c, at)
			var r := _trophy_requests()
			if c.a.held and c.a.held.kind == "trophy" and not r.is_empty():
				await ai._use_grab(c, r[0].row_node)}
	return {}

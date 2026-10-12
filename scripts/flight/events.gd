class_name FlightEvents
extends Node
## Director for everything that isn't the basic request loop:
## cruise acts, small "wildcard" events, big announced events, taxi-out safety
## tasks, early standers on taxi-in, and the deplaning rush.

var flight: Flight
var cabin: Cabin

# --- acts
var acts: Array = []
var act_name := ""
var _act_i := -1
var _dim := 1.0

# --- events
var big: Array = []            # [{at, kind, done}]
var small_pool: Array = []
var _small_t := 14.0
var _wine_done := false
var pet: Pet = null
var dog_owner: Passenger = null
var patient: Passenger = null
var doctor: Passenger = null
var outage := false
## English id-like label (compared by coach/mechanics); tr() it where shown.
# i18n: "Medical emergency!", "Dog on the loose!", "Chicken on the loose!", "Northern lights!", "Entertainment outage!"
var event_label := ""          # shown in the HUD while a big event runs
var balls: Array = []
var _ball_t := 12.0
var _aurora_t := 0.0

# --- ground phases
var _early_t := 0.0
var _early_left := 0
var deplaning := false
var _deplane_order: Array = []
var _deplane_t := 0.0
var gone := 0


func setup(f: Flight) -> void:
	flight = f
	cabin = f.cabin
	var meals: bool = f.meals_available()
	# act names stay English (act_name); translated where shown
	# i18n: "Drinks & snacks", "Meal service", "Snack round", "Free time", "Quiet time"
	acts = [
		{"at": 0.0, "name": "Drinks & snacks", "pa": "pa_drinks",
			"w": {"water": 4.0, "coffee": 4.0, "snack": 3.0, "blanket": 1.0, "call": 1.5, "trash": 0.5}},
		{"at": 0.3, "name": "Meal service" if meals else "Snack round", "pa": "pa_meals" if meals else "",
			"w": {"meal": 5.0, "water": 2.0, "coffee": 1.5, "snack": 1.5, "trash": 1.5, "call": 1.0} if meals
				else {"snack": 4.0, "water": 2.5, "coffee": 2.5, "trash": 2.0, "call": 1.5}},
		{"at": 0.58, "name": "Free time", "pa": "",
			"w": {"water": 3.0, "coffee": 3.0, "blanket": 2.0, "trash": 2.0, "call": 2.0, "snack": 2.0}},
		{"at": 0.8, "name": "Quiet time", "pa": "pa_quiet", "dim": 0.6,
			"w": {"blanket": 4.0, "water": 2.0, "call": 2.0, "trash": 2.5, "coffee": 1.0}},
	]
	for b in f.lvl.get("big", []):
		big.append({"at": b[0], "kind": b[1], "done": false})
	small_pool = f.lvl.get("small", [])


# ------------------------------------------------------------------ helpers

func _seated(filter := Callable()) -> Array:
	var out := flight.passengers.filter(func(p): return p.state == "seated" and p.request.is_empty() and not p.wine_guy)
	if filter.is_valid():
		out = out.filter(filter)
	return out


func random_floor_point() -> Vector3:
	var r := randf()
	if r < 0.6:
		return Vector3(randf_range(cabin.row_x(0) - 0.3, cabin.row_x(cabin.rows - 1) + 0.3), 0, 0)
	if r < 0.8:
		return Vector3(randf_range(1.1, cabin.galley - 0.4), 0, randf_range(-0.5, 0.5))
	return Vector3(randf_range(cabin.rear0 + 0.05, cabin.rear0 + 0.6), 0, randf_range(-0.5, 0.5))


func walkable(p: Vector3) -> bool:
	if p.x > 0.9 and p.x < cabin.galley + 0.2:
		return absf(p.z) < cabin.hw - 0.85
	if p.x > cabin.rear0 - 0.2 and p.x < cabin.xb - 1.05:
		return absf(p.z) < cabin.hw - 0.4
	var g := cabin.exit_gap_range()
	if p.x > g.x and p.x < g.y:
		return absf(p.z) < cabin.hw - 0.3
	return p.x >= 0.9 and p.x <= cabin.xb - 1.05 and absf(p.z) < Cabin.AISLE_HALF - 0.15


func door_inside() -> Vector3:
	return Vector3(cabin.door_x, 0, -cabin.hw + 0.35)


func weights() -> Dictionary:
	if outage:
		return {"screen": 4.0, "call": 3.0, "water": 1.0}
	if _act_i >= 0:
		return acts[_act_i].w
	return {"water": 3.0, "coffee": 3.0, "snack": 2.0, "blanket": 2.0, "trash": 1.5, "call": 2.0}


## Regular requests slow down while a big event is keeping the crew busy.
func request_rate() -> float:
	if outage:
		return 1.2
	return (0.6 if event_label != "" else 1.0) * (flight.mech.request_rate() if flight.mech else 1.0)


# ------------------------------------------------------------------ cruise

func update_cruise(dt: float) -> void:
	var frac: float = flight.phase_time / flight.lvl.cruise_time
	while _act_i + 1 < acts.size() and frac >= acts[_act_i + 1].at:
		_act_i += 1
		var a: Dictionary = acts[_act_i]
		act_name = a.name
		if a.pa != "":
			Audio.voice(a.pa)
		flight.hud.banner(tr(a.name).to_upper(), "")
		_dim = a.get("dim", 1.0)
		cabin.set_cabin_dim(_dim)
	for b in big:
		if not b.done and frac >= b.at:
			b.done = true
			_start_big(b.kind)
	if flight.lvl.get("mods", []).has("party"):
		_ball_t -= dt
		if _ball_t <= 0.0 and balls.size() < 2:
			_ball_t = randf_range(16.0, 26.0)
			var b := BeachBall.new()
			b.flight = flight
			b.position = Vector3(randf_range(cabin.row_x(0), cabin.row_x(cabin.rows - 1)), 0.5, 0)
			flight.world.add_child(b)
			balls.append(b)
			Audio.play("party", -4.0, 0.1)
			flight.popup(tr("Beach ball!"), b.position + Vector3.UP * 1.8, Color("ff9ac8"))
	if _aurora_t > 0.0:
		_aurora_t -= dt
		if _aurora_t <= 0.0:
			flight.atmo.show_aurora(false)
			event_label = ""
	if flight.tutorial and flight.tutorial.holding_requests:
		return
	_small_t -= dt * flight.player_mult
	if _small_t <= 0.0 and not small_pool.is_empty():
		_small_t = randf_range(15.0, 24.0)
		var options := small_pool.duplicate()
		options.shuffle()
		for k in options:
			if _start_small(k):
				break


func dim() -> float:
	return _dim


func _start_small(kind: String) -> bool:
	var ok := _start_small_inner(kind)
	if ok:
		flight.event_started.emit(kind)
	return ok


func _start_small_inner(kind: String) -> bool:
	match kind:
		"coffee":
			if cabin.cockpit.wants_coffee:
				return false
			cabin.cockpit.request_coffee()
			return true
		"recline":
			var cand := _seated(func(p): return p.seat.row < cabin.rows - 1 and not p.is_kid)
			cand.shuffle()
			for a in cand:
				var b := _neighbor(a, randf() < 0.6)
				if b:
					a.partner = b
					b.partner = a
					a.set_request("fight")
					b.set_request("fight")
					if b.seat.row != a.seat.row:
						cabin.set_recline(a.seat, true)
						flight.popup(tr("Recline war!"), a.global_position + Vector3.UP * 2.1, Color("ff9a7a"))
					else:
						flight.popup(tr("Armrest battle!"), a.global_position + Vector3.UP * 2.1, Color("ff9a7a"))
					Audio.play("fight", -2.0)
					return true
			return false
		"kid":
			var kids := _seated(func(p): return p.is_kid)
			if kids.is_empty():
				return false
			var k: Passenger = kids.pick_random()
			k.start_running()
			flight.popup(tr("Kid on the loose!"), k.global_position + Vector3.UP * 1.6, Color("ffd76a"))
			return true
		"wine":
			if _wine_done:
				return false
			var adults := _seated(func(p): return not p.is_kid and not p.has_baby)
			if adults.is_empty():
				return false
			_wine_done = true
			var w: Passenger = adults.pick_random()
			w.wine_guy = true
			w.wine_t = 0.5
			flight.popup(tr("Someone's thirsty..."), w.global_position + Vector3.UP * 2.0, Color("ffd76a"))
			return true
		"snore":
			var c := _seated(func(p): return not p.is_kid)
			if c.is_empty():
				return false
			var s: Passenger = c.pick_random()
			s.set_request("snore" if randf() < 0.55 else "chatter")
			return true
		"proposal":
			var cand2 := _seated(func(p): return not p.is_kid and _neighbor(p, false) != null)
			if cand2.is_empty():
				return false
			var pr: Passenger = cand2.pick_random()
			pr.set_request("ring")
			Audio.voice("pa_proposal")
			flight.popup(tr("A proposal! Bring bubbly (hold USE at the bar)"), pr.global_position + Vector3.UP * 2.1, Color("ff9ac8"))
			return true
	return flight.mech.start_small(kind) if flight.mech else false


## A seated neighbour: directly behind (same column) or beside in the same row.
func _neighbor(p: Passenger, behind: bool) -> Passenger:
	for q in flight.passengers:
		if q == p or q.state != "seated" or not q.request.is_empty() or q.is_kid:
			continue
		if q.seat.side != p.seat.side:
			continue
		if behind and q.seat.row == p.seat.row + 1 and q.seat.idx == p.seat.idx:
			return q
		if not behind and q.seat.row == p.seat.row and absi(q.seat.idx - p.seat.idx) == 1:
			return q
	return null


func on_turbulence() -> void:
	if not small_pool.has("bins"):
		return
	get_tree().create_timer(1.5).timeout.connect(func():
		var bins := cabin.bins.filter(func(b): return b.bags > 0)
		bins.shuffle()
		for b in bins.slice(0, 2):
			var n: int = b.burst()
			for i in n:
				var it := Item.make("bag", str(randi() % 1000))
				flight.drop_on_floor(it, Vector3(b.global_position.x + randf_range(-0.6, 0.6), 0, randf_range(-0.22, 0.22)))
		if not bins.is_empty():
			flight.popup(tr("Bags everywhere!"), cabin.center() + Vector3(0, 2.4, -1.0), Color("ffd76a")))


# ------------------------------------------------------------------ big events

func _start_big(kind: String) -> void:
	flight.event_started.emit(kind)
	match kind:
		"doctor":
			var cand := _seated(func(p): return not p.is_kid)
			if cand.size() < 2:
				return
			patient = cand.pick_random()
			patient.set_request("doctor")
			patient.patient_stage = 1
			cand.erase(patient)
			cand.sort_custom(func(a, b): return absi(a.seat.row - patient.seat.row) > absi(b.seat.row - patient.seat.row))
			doctor = cand[0]
			doctor.is_doctor = true
			Audio.play("gasp")
			Audio.voice("pa_doctor")
			event_label = "Medical emergency!"
			flight.hud.banner(tr("MEDICAL EMERGENCY"), tr("Find the doctor and bring them to the patient"))
			get_tree().create_timer(2.5).timeout.connect(func():
				if is_instance_valid(doctor):
					doctor.doctor_waiting = true
					doctor.bubble.texture = Icons.bubble("doctor", Color("d8ffd8"))
					doctor.bubble.visible = true
					doctor.emote_time = 999.0
					flight.popup(tr("I'm a doctor!"), doctor.global_position + Vector3.UP * 2.0, Color("7fe08a")))
		"pet", "chicken":
			var animal := "dog" if kind == "pet" else "chicken"
			var cand2 := _seated(func(p): return not p.is_kid)
			if cand2.is_empty():
				return
			dog_owner = cand2.pick_random()
			dog_owner.set_request(animal)
			pet = Pet.new()
			pet.flight = flight
			pet.kind = animal
			pet.owner_p = dog_owner
			pet.position = dog_owner.aisle_point()
			flight.world.add_child(pet)
			if animal == "dog":
				Audio.play("bark")
				Audio.voice("pa_pet")
				event_label = "Dog on the loose!"
				flight.hud.banner(tr("A DOG ESCAPED!"), tr("Catch it and bring it back to its owner"))
			else:
				Audio.play("chicken")
				Audio.voice("pa_chicken")
				event_label = "Chicken on the loose!"
				flight.hud.banner(tr("THERE'S A CHICKEN!"), tr("Catch it (dash!) and return it to its owner"))
		"aurora":
			flight.atmo.show_aurora(true)
			_aurora_t = 32.0
			Audio.play("crowd_ooh")
			Audio.voice("pa_aurora")
			event_label = "Northern lights!"
			flight.hud.banner(tr("THE NORTHERN LIGHTS!"), tr("Everyone's standing up to look. Sit them down!"))
			var lookers := _seated()
			lookers.shuffle()
			var k := 0
			for p in lookers.slice(0, mini(8, lookers.size())):
				k += 1
				get_tree().create_timer(0.6 * k).timeout.connect(func():
					if is_instance_valid(p) and p.state == "seated" and p.request.is_empty():
						p.stand_early())
			for p2 in lookers.slice(8, 12):
				p2.set_request("coffee")
		"wifi":
			outage = true
			cabin.set_screens(false)
			cabin.cockpit.start_outage()
			Audio.play("wifi_down")
			Audio.voice("pa_wifi")
			event_label = "Entertainment outage!"
			flight.hud.banner(tr("SCREENS ARE DOWN!"), tr("Reboot the system at the cockpit door (hold USE)"))
			var cand3 := _seated()
			cand3.shuffle()
			for p in cand3.slice(0, 7):
				p.set_request("screen")
		_:
			if flight.mech:
				flight.mech.start_big(kind)


func doctor_done(p: Passenger) -> void:
	if p.request.is_empty() or p.request.type != "doctor":
		return
	p.clear_request()
	p.patient_stage = 2
	p.set_request("water")
	flight.add_tips(15, p.global_position + Vector3.UP * 1.8)
	flight.popup(tr("Water, quickly!"), p.global_position + Vector3.UP * 2.1, Color("7fd0ff"))
	if doctor:
		doctor.is_doctor = false
		doctor.emote_time = 0.0


func patient_recovered(p: Passenger) -> void:
	p.rig.rotation.z = 0.0
	flight.add_tips(25, p.global_position + Vector3.UP * 2.0)
	flight.anger = maxf(0.0, flight.anger - 15.0)
	Audio.play("applause")
	flight.popup(tr("Saved! The cabin cheers"), p.global_position + Vector3.UP * 2.2, Color("7fe08a"))
	event_label = ""


func patient_failed(p: Passenger) -> void:
	p.rig.rotation.z = 0.0
	p.patient_stage = 0
	flight.add_anger(12.0)
	flight.popup(tr("...I'm fine. No thanks to you."), p.global_position + Vector3.UP * 2.1, Color("e8433f"))
	if doctor and is_instance_valid(doctor):
		doctor.doctor_waiting = false
		doctor.is_doctor = false
		doctor.emote_time = 0.0
		if doctor.state == "following":
			doctor.following = null
	for a in flight.attendants:
		a.follower = null
	event_label = ""


func dog_caught() -> void:
	pet = null


func dog_returned(owner: Passenger) -> void:
	Audio.play("aww")
	flight.anger = maxf(0.0, flight.anger - 8.0)
	flight.popup(tr("Good boy!"), owner.global_position + Vector3.UP * 2.1, Color("7fe08a"))
	event_label = ""


func dog_owner_gave_up(_owner: Passenger) -> void:
	if pet and is_instance_valid(pet):
		pet.queue_free()
		flight.popup(tr("The dog found its own way back..."), cabin.center() + Vector3(0, 2.4, 0), Color("ffd76a"))
	pet = null
	for a in flight.attendants:
		if a.held and a.held.kind in ["dog", "chicken"]:
			a.release_item().queue_free()
	event_label = ""


func end_outage() -> void:
	outage = false
	cabin.set_screens(true)
	Audio.play("reboot")
	flight.add_tips(10, cabin.cockpit.global_position + Vector3(0.6, 2.0, 0))
	for p in flight.passengers:
		if not p.request.is_empty() and p.request.type == "screen":
			p.fulfill()
	flight.popup(tr("Screens are back!"), cabin.center() + Vector3(0, 2.4, 0), Color("7fe08a"))
	event_label = ""


# ------------------------------------------------------------------ taxi out / in

func start_taxi() -> void:
	for d in cabin.demo_spots:
		d.activate(true)
	# a handful of cabin checks, revealed one by one so they don't all pop at once;
	# they don't time out: the plane simply holds at the runway until the cabin is secure
	var seated := _seated()
	seated.shuffle()
	var n := mini(seated.size(), clampi(2 + flight.attendants.size(), 3, 6))
	var kinds := ["belt", "tray", "phone"]
	kinds.shuffle()
	for i in n:
		var p: Passenger = seated[i]
		get_tree().create_timer(1.0 + i * 1.6).timeout.connect(func():
			if is_instance_valid(p) and flight.phase == "taxi" and p.state == "seated" and p.request.is_empty():
				p.set_request(kinds[i % kinds.size()], true))


func taxi_checklist() -> Array:
	var demo := cabin.demo_spots.all(func(d): return d.done)
	var left := flight.passengers.filter(func(p): return not p.request.is_empty() and p.request.type in ["belt", "tray", "phone"]).size()
	var belts: String = tr("Seatbelts, trays, phones: %d left") % left if left > 0 else tr("Seatbelts, trays, phones")
	return [[tr("Safety demo"), demo], [belts, left == 0 and flight.phase_time > 9.0]]


func end_taxi() -> void:
	for d in cabin.demo_spots:
		if not d.done:
			flight.add_anger(6.0)
			flight.popup(tr("Skipped the safety demo!"), d.global_position + Vector3.UP * 1.6, Color("e8433f"))
		d.activate(false)
	for p in flight.passengers:
		if not p.request.is_empty() and p.request.type in ["belt", "tray", "phone"]:
			p.clear_request()
			flight.add_anger(3.0)
			p._emote("angry", 1.5)


func start_taxi_in() -> void:
	_early_left = 3 + flight.attendants.size()
	_early_t = 1.5


func update_taxi_in(dt: float) -> void:
	_early_t -= dt
	if _early_left > 0 and _early_t <= 0.0:
		_early_t = randf_range(1.0, 2.5)
		var c := _seated()
		if not c.is_empty():
			c.pick_random().stand_early()
			_early_left -= 1


# ------------------------------------------------------------------ deplaning

func start_deplane() -> void:
	# a few forgetful passengers and one deep sleeper
	var seated := flight.passengers.filter(func(p): return p.state in ["seated", "early_stand"])
	seated.shuffle()
	for i in mini(3, seated.size()):
		# i18n: "phone", "teddy", "passport"
		seated[i].lost_item = ["phone", "teddy", "passport"][i % 3]
	for p in flight.passengers:
		if p.state == "early_stand":
			p.clear_request()
			p.state = "seated"
			p.global_position = p.seat.pos
			p.rig.seated = true
			p.collider.disabled = true
		if not p.request.is_empty():
			p.clear_request()
		if p.state == "seated":
			p.state = "deplane_wait"
	if seated.size() > 4:
		var sleeper: Passenger = seated[4]
		sleeper.set_request("wake")
	# front rows first, with some impatience
	_deplane_order = flight.passengers.filter(func(p): return p.state == "deplane_wait")
	var keys := {}
	for p in _deplane_order:
		keys[p] = p.seat.row + randf_range(-1.5, 1.5)
	_deplane_order.sort_custom(func(a, b): return keys[a] < keys[b])


func begin_exit() -> void:
	deplaning = true
	_deplane_t = 0.0
	Audio.voice("pa_deplane")
	Audio.play("seatbelt_chime")
	cabin.set_seatbelt(false)


func update_deplane(dt: float) -> void:
	if OS.get_cmdline_user_args().has("--trace"):
		print("[trace] deplane t=%.2f order=%d remaining=%d" % [flight.phase_time, _deplane_order.size(), remaining()])
	if not deplaning:
		return
	_deplane_t -= dt
	if _deplane_t <= 0.0 and not _deplane_order.is_empty():
		_deplane_t = randf_range(0.25, 0.6)
		var p: Passenger = _deplane_order.pop_front()
		if not p.request.is_empty() and p.request.type == "wake":
			_deplane_order.append(p)  # still asleep: try again later
			if _deplane_order.size() == 1:
				_deplane_t = 1.0
		else:
			p.start_deplane()


func remaining() -> int:
	return flight.passengers.filter(func(p): return p.state != "gone").size()


func goodbye(p: Passenger) -> void:
	for a in flight.attendants:
		if a.global_position.distance_to(door_inside()) < 1.5:
			flight.add_tips(2, p.global_position + Vector3.UP * 1.8, "Goodbye tips")
			Audio.play("bye", -6.0, 0.2, 0.2)
			a.rig.working = true
			return


func passenger_left(p: Passenger) -> void:
	gone += 1
	if not p.request.is_empty() and p.request.type == "lost":
		flight.add_anger(4.0)
		flight.popup(tr("Lost forever: %s") % tr(p.lost_item), door_inside() + Vector3.UP * 1.8, Color("e8433f"))


func proposal_moment(p: Passenger) -> void:
	Audio.play("champagne")
	get_tree().create_timer(0.6).timeout.connect(func(): Audio.play("aww"))
	get_tree().create_timer(1.8).timeout.connect(func(): Audio.play("applause"))
	cabin.set_cabin_dim(0.45)
	get_tree().create_timer(4.0).timeout.connect(func(): cabin.set_cabin_dim(_dim))
	flight.anger = maxf(0.0, flight.anger - 20.0)
	flight.popup(tr("SHE SAID YES!"), p.global_position + Vector3.UP * 2.3, Color("ff9ac8"))
	var partner := _neighbor_any(p)
	for q in [p, partner]:
		if q:
			q._emote("heart", 4.0)
			q.rig.poke(1.0)
	for q2 in flight.passengers:
		if q2.state == "seated" and q2.request.is_empty() and randf() < 0.5:
			q2._emote("heart", 2.5)


func _neighbor_any(p: Passenger) -> Passenger:
	for q in flight.passengers:
		if q != p and q.state == "seated" and q.seat.row == p.seat.row and q.seat.side == p.seat.side and absi(q.seat.idx - p.seat.idx) == 1:
			return q
	return null

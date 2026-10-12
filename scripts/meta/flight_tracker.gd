class_name FlightTracker
extends Node
## Lives inside every Flight (added by the Meta autoload on Game.flight_started).
## Listens to the flight event bus and lightly polls flight state to:
##  - count lifetime stats (spills, slips, VIPs, coffees, fires, bags, ...),
##  - track the flight's three challenges live (toast when one completes mid-flight),
##  - apply hangar upgrades (stat tweaks at start + small per-frame station boosts).

var flight: Node
var campaign := true
var crew := 1
var challenges: Array = []      # Challenges.for_level() dicts + "done"
var s := {
	"served": 0, "missed": 0, "vip": 0, "fast": 0, "spills": 0, "slips": 0, "trips": 0, "flung": 0,
	"fires": 0, "loos": 0, "bags": 0, "dashes": 0, "captain": 0, "trick": 0, "playtime": 0.0,
}
var types := {}                 # request type -> served count
var max_combo := 0
var vip_streak := 0
var max_vip_streak := 0
var max_loo_wait := 0.0
var on_time := false
var _left_gate := false
var _loo_wait := {}
var _prev := {}                 # polled values from last frame
var _check_t := 0.0
# upgrades (values from Meta)
var _u := {}


func setup(f: Node) -> void:
	flight = f
	name = "MetaTracker"
	campaign = Game.custom_level.is_empty()
	crew = maxi(1, Game.players.size())
	if campaign:
		for c in Challenges.for_level(f.lvl):
			c["done"] = false
			challenges.append(c)
	for k in ["sneakers", "seats", "espresso", "coffee_pot", "oven", "trolley", "bins", "mop"]:
		_u[k] = Meta.upgrade_value(k)
	f.request_served.connect(_on_served)
	f.request_missed.connect(_on_missed)
	f.tips_added.connect(_on_tips)
	f.phase_changed.connect(_on_phase)
	f.world.child_entered_tree.connect(_on_world_child)
	_apply_upgrades()


# ------------------------------------------------------------------ upgrades

func _apply_upgrades() -> void:
	if _u.sneakers > 0.0:
		for a in flight.attendants:
			if "speed_mult" in a:
				a.speed_mult = 1.0 + _u.sneakers
	if _u.trolley > 0.0:
		for t in flight.trolleys:
			if "max_stock" in t:
				t.max_stock = Trolley.MAX_STOCK + int(_u.trolley)
				for k in t.stock:
					if k != "meal" or t.meals_enabled:
						t.stock[k] = t.max_stock
				t._last_ratio = -1
				t._refresh()
	if _u.bins > 0.0:
		for st in flight.cabin.stations:
			if st is Dispenser and st.kind == "closet" and st.capacity >= 0:
				st.capacity += 2
		if _u.bins >= 2.0:
			for b in flight.cabin.bins:
				b.capacity += 1


func _on_world_child(n: Node) -> void:
	if n is Puddle:
		s.spills += 1
	elif n is Passenger and _u.seats > 0.0:
		n.patience_mult *= 1.0 + _u.seats


func _tick_upgrades(dt: float) -> void:
	for st in flight.cabin.stations:
		if st is CoffeeMachine:
			if _u.espresso > 0.0 and st.brewing >= 0.0:
				st.brewing += dt * (1.0 / (1.0 - _u.espresso) - 1.0)
			if _u.coffee_pot > 0.0:
				var had: bool = _prev.get(st, false)
				if had and st.slot_item == null and st.brewing < 0.0:
					st.brewing = 0.0
					Audio.play("coffee_pour", -10.0)
				_prev[st] = st.slot_item != null
		elif st is Oven and _u.oven > 0.0:
			if st.slot_item == null or st.on_fire:
				_prev[st] = 0.0
				continue
			var state: String = st.slot_item.state
			var window := Oven.BURN_TIME - Oven.HEAT_TIME
			if state == "hot":
				st.cook -= dt * (1.0 - window / (window + _u.oven))
				# tier 2+: a chime two seconds before it burns
				var warn := Oven.BURN_TIME - 2.0
				var was: float = _prev.get(st, 0.0)
				if _u.oven >= 1.2 and was < warn and st.cook >= warn:
					Audio.play("monitor_beep", -2.0, 0.0)
					flight.popup(I18n.t("Burger's burning!"), st.global_position + Vector3.UP * 1.9, Color("ff8a5a"))
				_prev[st] = st.cook
			elif state == "cold" and _u.oven >= 1.8:
				st.cook += dt * 0.11
	if _u.mop > 0.0:
		for t in flight.cabin.toilets:
			var was2: float = _prev.get(t, 0.0)
			if t.dirty and t.clean_progress > was2:
				t.clean_progress += (t.clean_progress - was2) * _u.mop
			_prev[t] = t.clean_progress
		for p in flight.puddles:
			var was3: float = _prev.get(p, 0.0)
			if p.mop > was3:
				p.mop += (p.mop - was3) * _u.mop
			_prev[p] = p.mop


# ------------------------------------------------------------------ events

func _on_served(p: Node, type: String, frac: float, _amount: int) -> void:
	s.served += 1
	types[type] = types.get(type, 0) + 1
	if frac >= 0.6:
		s.fast += 1
	if p and p.get("is_vip"):
		s.vip += 1
		vip_streak += 1
		max_vip_streak = maxi(max_vip_streak, vip_streak)
	_check_live()


func _on_missed(p: Node, _type: String) -> void:
	s.missed += 1
	if p and p.get("is_vip"):
		vip_streak = 0


func _on_tips(_amount: int, category: String) -> void:
	if category == "Trick shots":
		s.trick += 1


func _on_phase(ph: String) -> void:
	if not _left_gate and ph in ["taxi", "crew_seats", "takeoff", "cruise"]:
		_left_gate = true
		var slot = flight.get("departure_slot")
		on_time = slot == null or float(flight.flight_time) <= float(slot) + 0.5
		_check_live()


# ------------------------------------------------------------------ polling

func _process(dt: float) -> void:
	if flight == null or not flight.ticking():
		return
	s.playtime += dt
	max_combo = maxi(max_combo, int(flight.combo))
	for a in flight.attendants:
		var sc = a.get("_slip_cd")
		if sc != null:
			var k: String = "slip_%d" % a.get_instance_id()
			if float(sc) > float(_prev.get(k, 0.0)) + 0.5:
				if float(sc) >= 1.3:
					s.slips += 1
				else:
					s.trips += 1
			_prev[k] = sc
		var dc = a.get("dash_cd")
		if dc != null:
			var k2: String = "dash_%d" % a.get_instance_id()
			if float(dc) > float(_prev.get(k2, 0.0)) + 0.2:
				s.dashes += 1
			_prev[k2] = dc
	var ouch = flight.get("_ouch")
	if ouch is Dictionary:
		var was: int = _prev.get("ouch", 0)
		if ouch.size() > was:
			s.flung += ouch.size() - was
		_prev["ouch"] = ouch.size()
	var cabin: Node = flight.cabin
	for st in cabin.stations:
		if st is Oven:
			var key := "fire_%d" % st.get_instance_id()
			if st.on_fire and not _prev.get(key, false):
				s.fires += 1
			_prev[key] = st.on_fire
	for t in cabin.toilets:
		var key2 := "dirty_%d" % t.get_instance_id()
		if _prev.get(key2, false) and not t.dirty:
			s.loos += 1
		_prev[key2] = t.dirty
	var bags := 0
	for b in cabin.bins:
		bags += int(b.bags)
	if bags > int(_prev.get("bags", bags)):
		s.bags += bags - int(_prev.get("bags", bags))
	_prev["bags"] = bags
	var cp: Node = cabin.get("cockpit")
	if cp and "wants_coffee" in cp:
		if _prev.get("coffee", false) and not cp.wants_coffee and float(cp.get("coffee_time")) > 0.0:
			s.captain += 1
		_prev["coffee"] = cp.wants_coffee
	# loo queue waiting times
	var q: Array = flight.toilet_queue
	for p in _loo_wait.keys():
		if not q.has(p):
			_loo_wait.erase(p)
	for p in q:
		_loo_wait[p] = _loo_wait.get(p, 0.0) + dt
		max_loo_wait = maxf(max_loo_wait, _loo_wait[p])
	_tick_upgrades(dt)
	_check_t -= dt
	if _check_t <= 0.0:
		_check_t = 0.3
		_check_live()


# ------------------------------------------------------------------ challenges

func _check_live() -> void:
	for c in challenges:
		if c.done or not Challenges.LIVE.has(c.kind):
			continue
		if eval(c, false):
			c.done = true
			Meta.toast_challenge(c, crew, not Meta.challenge_done(flight.lvl.id, c.id))


## Is this challenge met? final: the flight is over (and wasn't diverted).
func eval(c: Dictionary, final: bool) -> bool:
	var n := Challenges.goal(c, crew)
	match c.kind:
		"served": return s.served >= n
		"combo": return max_combo >= n
		"vip": return s.vip >= n
		"vip_streak": return max_vip_streak >= n
		"type": return int(types.get(c.get("t", ""), 0)) >= n
		"on_time": return on_time
		"captain": return s.captain >= n
		"fast": return s.fast >= n
	if not final:
		return false
	match c.kind:
		"no_miss": return s.missed == 0 and s.served > 0
		"max_miss": return s.missed <= n
		"mood": return float(flight.anger) < n
		"seated": return bool(flight.get("_landing_clean"))
		"no_fire": return s.fires == 0
		"loo_wait": return max_loo_wait < n
		"no_spill": return s.spills == 0
		"no_slip": return s.slips + s.trips == 0
		"no_flung": return s.flung == 0
	return false


## Final tally for Meta: challenge outcomes + stats of this flight.
func summary(failed: bool) -> Dictionary:
	var out: Array = []
	for c in challenges:
		var ok: bool = not failed and (c.done or eval(c, true))
		out.append({"id": c.id, "text": Challenges.text(c, crew), "icon": Challenges.icon(c), "done": ok})
	return {
		"challenges": out, "stats": s.duplicate(), "types": types.duplicate(), "max_combo": max_combo,
		"landing_clean": bool(flight.get("_landing_clean")), "crew": crew,
	}

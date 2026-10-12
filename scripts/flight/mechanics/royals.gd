extends Mech
## The royal family (boss flight). Four royals in the front cabin wear their rank
## (1 King, 2 Queen, 3 Prince, 4 Princess) and must be served strictly in order: serving
## a royal while a higher-ranked one is still waiting is a scandal. The Queen's corgis
## keep escaping, and two guards stand in the aisle (hold USE to ask one to step aside).

# i18n: "King", "Queen", "Prince", "Princess", "Royal protocol"
# i18n-const: MENU
const NAMES := ["", "The King", "The Queen", "The Prince", "The Princess"]
const MENU := {
	"coffee": "Earl Grey, milk first", "water": "Still water, room temperature", "snack": "Cucumber sandwiches",
	"wine": "Champagne", "blanket": "The royal blanket", "meal": "A proper roast",
}
const CORGI_SCRIPT := "res://scripts/flight/mechanics/corgi.gd"

var royals: Array = []        # index = rank - 1
var corgis: Array = []
var guards: Array = []
var _req_t := 6.0
var _corgi_t := 18.0
var _guard_t := 30.0
var _scan_t := 0.0
var _badges := {}


func _ready() -> void:
	set_physics_process(true)


func on_spawn(p: Passenger, info: Dictionary) -> void:
	if royals.size() >= 4 or info.seat.get("class", "eco") != "biz" or p.is_kid:
		return
	var rank := royals.size() + 1
	royals.append(p)
	p.is_vip = true
	p.is_kid = false
	p.has_baby = false
	p.set_meta("royal", rank)
	p.patience_mult *= 1.1
	var gold := Color("d8b24a")
	match rank:
		1:
			p.look_override = {"skin": Models.SKIN[0], "hair": Color("d8d8d8"), "hair_style": 0, "body_kind": "suit",
				"shirt": Color("5a1f7a"), "body_extra": gold, "pants": Color("1c1c22"), "hat": "crown", "accessory": "",
				"facial": "beard", "build": "wide", "size": 1.06}
		2:
			p.look_override = {"skin": Models.SKIN[5], "hair": Color("f0efe9"), "hair_style": 2, "body_kind": "dress",
				"shirt": Color("3a6fb8"), "body_extra": gold, "pants": Color("1c1c22"), "hat": "crown", "accessory": "glasses",
				"facial": "earrings", "build": "", "size": 0.98}
		3:
			p.look_override = {"skin": Models.SKIN[1], "hair": Color("b5752e"), "hair_style": 11, "body_kind": "suit",
				"shirt": Color("1f2a4d"), "body_extra": Color("c8202a"), "pants": Color("1f2a4d"), "hat": "tiara", "hat_color": gold,
				"accessory": "", "facial": "", "build": "slim", "size": 1.0}
		4:
			p.look_override = {"skin": Models.SKIN[2], "hair": Color("2b1d14"), "hair_style": 10, "body_kind": "dress",
				"shirt": Color("f28cb1"), "body_extra": Color("f4f4f0"), "pants": Color("1c1c22"), "hat": "tiara",
				"hat_color": Color("e6e6f0"), "accessory": "", "facial": "earrings", "build": "", "size": 0.96}
	p.ready.connect(_add_badge.bind(p, rank), CONNECT_ONE_SHOT)


func _add_badge(p: Passenger, rank: int) -> void:
	var b := Billboard.make(Icons.tex("rank%d" % rank), 0.02)
	b.position = Vector3(-0.27, 1.14, 0)
	b.render_priority = 11
	p.add_child(b)
	_badges[p] = b


func queen() -> Passenger:
	return royals[1] if royals.size() >= 2 and is_instance_valid(royals[1]) else (royals[0] if not royals.is_empty() else null)


func on_phase(ph: String) -> void:
	match ph:
		"boarding":
			Audio.voice("pa_royal")
		"cruise":
			Audio.play("fanfare", -4.0, 0.0)
			_spawn_guards()
		"descent":
			for g in guards:
				if is_instance_valid(g):
					g.queue_free()
			guards.clear()
			for c in corgis.duplicate():
				_corgi_home(c, false)


# ------------------------------------------------------------------ etiquette

func _royal_title(p: Passenger, type: String) -> String:
	var rank: int = p.get_meta("royal")
	return "#%d %s: %s" % [rank, tr(NAMES[rank].replace("The ", "")), tr(MENU.get(type, type.capitalize()))]


func _wrap(p: Passenger) -> void:
	# every service request a royal makes goes through the etiquette check
	if p.request.is_empty() or p.request.has("on_fulfill") or p.request.type in ["toilet", "corgi", "call"]:
		return
	p.request["on_fulfill"] = _royal_served.bind(p)
	p.request["title"] = _royal_title(p, p.request.type)


func _waiting_higher(p: Passenger) -> Passenger:
	var rank: int = p.get_meta("royal")
	for r in royals:
		if not is_instance_valid(r) or r == p:
			continue
		if int(r.get_meta("royal")) < rank and r.state == "seated" and not r.request.is_empty() and r.request.has("on_fulfill") \
				and r.request.type != "corgi":
			return r
	return null


func _royal_served(_with: String, p: Passenger) -> bool:
	var higher := _waiting_higher(p)
	if higher:
		var type: String = p.request.type
		p.clear_request()
		flight.served(p, type, 0.0)
		flight.add_anger(5.0)
		Audio.play("gasp", -2.0, 0.0)
		popup(tr("BREACH OF ETIQUETTE!"), head(p, 2.4), Color("e8433f"))
		popup(tr("We are NOT amused."), head(higher, 2.2), Color("ff9a7a"))
		higher.rig.react("angry", 1.6, "", true, 1.0)
		flight.juice.ripple(p.global_position, 3.5, "whoa", 6.0, 0.8, 6, 1)
		return true
	flight.add_tips(8, head(p, 2.3), "Royal protocol")
	popup(tr("Splendid."), head(p, 2.4), Color("ffd76a"))
	return false


# ------------------------------------------------------------------ corgis

func _release_corgi() -> void:
	var q := queen()
	if q == null or q.state != "seated":
		return
	var c: CharacterBody3D = load(CORGI_SCRIPT).new()
	c.flight = flight
	c.owner_p = q
	c.mod = self
	c.position = q.aisle_point()
	flight.world.add_child(c)
	corgis.append(c)
	Audio.play("bark", 0.0, 0.1, 0.0, 1.35)
	popup(tr("WINSTON! COME BACK!"), head(q, 2.2), Color("ffd76a"))
	flight.hud.banner(tr("A ROYAL CORGI ESCAPED!"), tr("Catch it and return it to the Queen"))
	_ask_for_corgi(q)


func _ask_for_corgi(q: Passenger) -> void:
	if not q.request.is_empty():
		if q.request.type == "corgi":
			return
		q.clear_request()
	set_req(q, "corgi", {"title": tr("#2 Queen: My corgi!"), "on_fulfill": _corgi_back.bind(q), "on_expire": _corgi_lost.bind(q)})


func corgi_caught(c: Node) -> void:
	corgis.erase(c)


func _corgi_back(_with: String, q: Passenger) -> bool:
	Audio.play("aww", -2.0)
	popup(tr("Good boy, Winston!"), head(q, 2.3), Color("7fe08a"))
	FX.burst(flight.world, q.global_position + Vector3.UP * 1.3, "hearts", 10)
	if not corgis.is_empty() or _corgi_in_hands():
		# another one's still out there
		var frac: float = clampf(q.request.time / q.request.total, 0.0, 1.0)
		q.clear_request()
		flight.served(q, "corgi", frac)
		_ask_for_corgi.call_deferred(q)
		return true
	return false


func _corgi_in_hands() -> bool:
	for a in flight.attendants:
		if a.held and a.held.kind == "corgi":
			return true
	return false


func _corgi_lost(q: Passenger) -> bool:
	for c in corgis.duplicate():
		_corgi_home(c, true)
	for a in flight.attendants:
		if a.held and a.held.kind == "corgi":
			a.release_item().queue_free()
	popup(tr("Her Majesty is most displeased."), head(q, 2.3), Color("e8433f"))
	return false


func _corgi_home(c: Node, said: bool) -> void:
	corgis.erase(c)
	if is_instance_valid(c):
		if said:
			popup(tr("*trots back on its own*"), c.global_position + Vector3.UP * 1.0, Color("cfd8ff"))
		c.queue_free()


## Dropped or badly thrown corgis don't stay put.
func _scan_floor() -> void:
	for n in get_tree().get_nodes_in_group("interactable"):
		if n is FloorSpot and n.slot_item and n.slot_item.kind == "corgi":
			var pos: Vector3 = n.global_position
			n.slot_item.queue_free()
			n.queue_free()
			var q := queen()
			if q:
				var c: CharacterBody3D = load(CORGI_SCRIPT).new()
				c.flight = flight
				c.owner_p = q
				c.mod = self
				c.position = pos
				flight.world.add_child(c)
				corgis.append(c)
				popup(tr("The corgi escaped again!"), pos + Vector3.UP * 1.0, Color("ffd76a"))


# ------------------------------------------------------------------ guards

func _posts() -> Array:
	var b: int = maxi(1, cabin.biz_rows)
	return [Vector3(cabin.row_x(b - 1) + 0.5, 0, 0), Vector3(cabin.row_x(mini(cabin.rows - 2, b + 2)) + 0.5, 0, 0)]


func _spawn_guards() -> void:
	if not guards.is_empty():
		return
	var posts := _posts()
	for i in 2:
		var g := Passenger.new()
		g.flight = flight
		g.seat = {"row": 0, "side": 1, "idx": 0, "pos": posts[i], "passenger": null, "row_node": cabin.seat_rows[0]}
		g.row_node = cabin.seat_rows[0]
		g.look_override = {"skin": Models.SKIN[i * 3], "hair": Color("2b1d14"), "hair_style": 11, "body_kind": "suit",
			"shirt": Color("c8202a"), "body_extra": Color("d8b24a"), "pants": Color("1c1c22"), "hat": "bearskin",
			"accessory": "", "facial": "", "build": "", "size": 1.08}
		g.mech_owner = self
		g.state = "mech_walk"
		g.position = Vector3(cabin.galley - 0.8, 0, 0)
		g.set_meta("post", posts[i])
		g.set_meta("aside", 0.0)
		g.speed = 1.6
		flight.world.add_child(g)
		g.collider.disabled = false
		guards.append(g)


func _update_guards(dt: float) -> void:
	_guard_t -= dt
	if _guard_t <= 0.0 and guards.size() == 2:
		_guard_t = randf_range(28.0, 36.0)
		# changing of the guard: they swap posts, marching
		var a: Vector3 = guards[0].get_meta("post")
		guards[0].set_meta("post", guards[1].get_meta("post"))
		guards[1].set_meta("post", a)
		for g in guards:
			g.state = "mech_walk"
		popup(tr("Changing of the guard!"), cabin.center() + Vector3(0, 2.4, 0), Color("ffd76a"))
		Audio.play("fanfare", -10.0, 0.0)
	for g in guards:
		if not is_instance_valid(g):
			continue
		var aside: float = g.get_meta("aside")
		var post: Vector3 = g.get_meta("post")
		var want := post
		if aside > 0.0:
			g.set_meta("aside", aside - dt)
			want = post + Vector3(0, 0, 0.44 * (1.0 if int(post.x * 10) % 2 == 0 else -1.0))
		var to: Vector3 = want - g.global_position
		to.y = 0
		if to.length() > 0.05:
			var step := minf(to.length(), (g.speed if g.state == "mech_walk" else 2.0) * dt)
			g.global_position += to.normalized() * step
			g.face(to, dt)
			g.rig.speed = g.speed
		else:
			g.state = "mech_stand"
			g.rig.speed = 0.0
			g.face(Vector3(0, 0, 1), dt)


# ------------------------------------------------------------------ frame

func _physics_process(dt: float) -> void:
	if flight == null or flight.phase in ["done", "failed"]:
		return
	for r in royals:
		if is_instance_valid(r):
			_wrap(r)
	if not cruising():
		return
	_update_guards(dt)
	_scan_t -= dt
	if _scan_t <= 0.0:
		_scan_t = 0.4
		_scan_floor()
	# royal requests on their own clock, on top of the regular service
	_req_t -= dt * flight.player_mult
	if _req_t <= 0.0:
		_req_t = randf_range(10.0, 15.0)
		var free := royals.filter(func(r): return is_instance_valid(r) and r.state == "seated" and r.request.is_empty())
		if not free.is_empty() and flight.phase_time < flight.lvl.cruise_time * 0.9:
			var p: Passenger = free.pick_random()
			var t: String = MENU.keys().pick_random()
			if t == "meal" and not flight.meals_available():
				t = "coffee"
			set_req(p, t, {"on_fulfill": _royal_served.bind(p), "title": _royal_title(p, t)})
	_corgi_t -= dt * flight.player_mult
	if _corgi_t <= 0.0:
		_corgi_t = randf_range(30.0, 40.0)
		if corgis.size() < 2 and flight.phase_time < flight.lvl.cruise_time * 0.82:
			_release_corgi()


# ------------------------------------------------------------------ guard interaction

func pax_can_target(p: Passenger, att) -> bool:
	return guards.has(p) and att.held == null and att.pushing == null and float(p.get_meta("aside")) <= 0.0


func pax_use(p: Passenger, att, dt: float) -> float:
	if not guards.has(p):
		return -1.0
	var v: float = float(p.get_meta("ask", 0.0)) + dt
	p.set_meta("ask", v)
	att.rig.working = true
	if v >= 0.45:
		p.set_meta("ask", 0.0)
		p.set_meta("aside", 7.0)
		popup(tr("*steps aside smartly*"), head(p, 2.4), Color("cfd8ff"))
		Audio.play("stamp", -10.0, 0.1)
		return 1.0
	return v / 0.45


func pax_prompts(p: Passenger, att) -> Array:
	if pax_can_target(p, att):
		return [["hold", tr("Excuse me, sir!")]]
	return []


func tags() -> Array:
	var out: Array = []
	for c in corgis:
		if is_instance_valid(c):
			out.append({"key": c, "pos": c.global_position + Vector3.UP * 0.8, "icon": "corgi",
				"title": tr("Royal corgi!"), "hint": tr("Dash + GRAB, back to the Queen"), "cat": "trouble"})
	return out


func coach_trigger(id: String) -> Variant:
	match id:
		"royals":
			for r in royals:
				if is_instance_valid(r) and not r.request.is_empty() and r.request.has("on_fulfill") and r.request.type != "corgi":
					return r
		"corgi":
			for c in corgis:
				if is_instance_valid(c):
					return c
		"guards":
			for g in guards:
				if is_instance_valid(g) and g.state == "mech_stand" and any_crew_near(g.global_position, 1.4):
					return g
	return null


# ------------------------------------------------------------------ test crews

func _top_royal() -> Passenger:
	for r in royals:
		if is_instance_valid(r) and r.state == "seated" and not r.request.is_empty() and r.request.has("on_fulfill") and r.request.type != "corgi":
			return r
	return null


func bot_think(bot: Node) -> bool:
	var a: Attendant = bot.a
	if a.held and a.held.kind == "corgi":
		var q: Passenger = a.held.owner_passenger
		if is_instance_valid(q):
			bot._go(q.row_node)
			if not q.row_node.grab(a):
				a.release_item().queue_free()
		else:
			a.release_item().queue_free()
		return true
	if a.held or flight.phase != "cruise":
		return false
	for c in corgis:
		if is_instance_valid(c):
			bot._go(c)
			c.grab(a)
			bot._note("corgi")
			return true
	return false


## Requests the generic AI must leave alone: lower-ranked royals wait until the top one
## is served (keeps the AI crew polite), and the Queen's corgi call (handled below).
func ai_reserved() -> Array:
	var out: Array = []
	var top := _top_royal()
	for r in royals:
		if is_instance_valid(r) and r != top and not r.request.is_empty() and r.request.has("on_fulfill"):
			out.append(r)
	var qn := queen()
	if qn and not qn.request.is_empty() and qn.request.type == "corgi":
		out.append(qn)
	return out


func ai_job(ai: Node, c) -> Dictionary:
	if c.a.held and c.a.held.kind == "corgi":
		var q: Passenger = c.a.held.owner_passenger
		return {"name": "corgi_home", "run": func():
			if is_instance_valid(q):
				await ai._use_grab(c, q.row_node)
			if c.a.held and c.a.held.kind == "corgi":
				c.a.release_item().queue_free()}
	if c.a.held or c.a.pushing or flight.phase != "cruise":
		return {}
	for cg in corgis:
		if is_instance_valid(cg) and ai._claim("corgi%d" % cg.get_instance_id(), c):
			return {"name": "corgi", "run": func():
				await ai._catch(c, cg)
				if c.a.held and c.a.held.kind == "corgi" and is_instance_valid(c.a.held.owner_passenger):
					await ai._use_grab(c, c.a.held.owner_passenger.row_node)}
	# a guard in the way of this crew member: ask him to step aside
	for g in guards:
		if is_instance_valid(g) and float(g.get_meta("aside")) <= 0.0 and c.a.global_position.distance_to(g.global_position) < 0.8 \
				and ai._claim("guard%d" % g.get_instance_id(), c):
			return {"name": "guard_aside", "run": func(): await ai._hold_use(c, g, func(): return float(g.get_meta("aside")) > 0.0, 1.5)}
	return {}

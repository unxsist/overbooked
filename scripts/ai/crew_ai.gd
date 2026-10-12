class_name CrewAI
extends Node
## AI flight attendants that play with *real* controls through InputHub virtual
## devices ("ai0".. for AI crew members, "bot0".. in tests and videos): they walk the
## galley and aisle, squeeze past people, carry items and push the trolley.
##
## Built to play next to humans: an AI never takes a task a human is already on
## (standing at it, carrying the item for it, pushing the trolley), steps out of the
## way when idle, prefers urgent and nearby work, and recovers when it gets stuck.
## Skills: Rookie (slow reactions, dawdles), Pro, Ace (quick, dashes on long runs).
##
## Started automatically for players with "ai": true via Game.flight_started.

const SKILLS := ["rookie", "pro", "ace"]
# i18n-keys: name, desc
const SKILL_INFO := {
	"rookie": {"name": "Rookie", "desc": "Still learning. Takes it slow.", "react": Vector2(0.6, 1.2),
		"speed": 0.82, "dawdle": 0.12, "trolley": false, "dash": false, "pips": 1, "color": Color("7fd0ff")},
	"pro": {"name": "Pro", "desc": "Reliable. Keeps up with the cabin.", "react": Vector2(0.18, 0.4),
		"speed": 0.95, "dawdle": 0.02, "trolley": true, "dash": false, "pips": 2, "color": Color("7fe08a")},
	"ace": {"name": "Ace", "desc": "Lightning quick. Never misses a call.", "react": Vector2(0.04, 0.14),
		"speed": 1.0, "dawdle": 0.0, "trolley": true, "dash": true, "pips": 3, "color": Color("f7c843")},
}
const DEFAULT_SKILL := "pro"
## Request types the AI knows how to handle (plus every hold-USE type in Passenger.HOLD).
const SERVABLE := ["water", "coffee", "snack", "blanket", "meal", "trash", "wine", "ring"]
const JOB_LIMIT := 32.0  # seconds before a job is considered stuck and abandoned

var flight: Flight
var crews: Array = []
var claims := {}  # task key -> crew index
var active := true
var _by_att := {}  # attendant -> Crew
var _debug := OS.get_cmdline_user_args().has("--ai-debug")
## Yield to the humans (off for test stand-ins that play like a selfish human).
var polite := true
var _active := {}  # human attendant -> msec of their last move / button press
var _trolley_idle := 0.0  # seconds the trolley has stood abandoned out of its dock


class Crew:
	var i := 0
	var a: Attendant
	var dev := ""
	var task := ""
	var key := ""
	var skill := "pro"
	var abort := false
	var job_t := 0.0
	var watch := Callable()
	var refs: Array = []
	var cooldown := {}  # claim key -> msec when it may be retried
	var dash_cd := 0.0
	var oven: Oven = null  # a burger of ours is heating in here
	var last_pos := Vector3.ZERO
	var wedged := 0.0  # seconds trying to move without getting anywhere


# ------------------------------------------------------------------ public helpers

static func skill_info(skill: String) -> Dictionary:
	return SKILL_INFO.get(skill, SKILL_INFO[DEFAULT_SKILL])


static func next_skill(skill: String, dir := 1) -> String:
	var i := SKILLS.find(skill)
	return SKILLS[wrapi((i if i >= 0 else 1) + dir, 0, SKILLS.size())]


## True for attendants driven by an AI crew member (not test bots).
static func is_ai(a: Node) -> bool:
	return a != null and str(a.get("device")).begins_with("ai")


## Human-controlled attendants (falls back to everyone when the whole crew is AI).
static func humans(f: Node) -> Array:
	var out: Array = f.attendants.filter(func(a): return not is_ai(a))
	return out if not out.is_empty() else f.attendants


## The attendant tutorials and coach tips talk to: the first human.
static func lead(f: Node) -> Node:
	var h := humans(f)
	return h[0] if not h.is_empty() else null


static func skill_of(device: String) -> String:
	for p in Game.players:
		if p.device == device:
			return p.get("skill", DEFAULT_SKILL)
	return DEFAULT_SKILL


## Game.flight_started hook: give every AI crew member a brain.
static func on_flight_started(f: Node) -> void:
	if not f is Flight:
		return
	var members: Array = f.attendants.filter(func(a): return is_ai(a))
	if members.is_empty():
		return
	var ai := CrewAI.new()
	ai.name = "CrewAI"
	Game.add_child(ai)
	ai.start(f, members)


## Small "AI" tag that floats over an AI attendant's head (colour + pips = skill).
static func badge_texture(skill: String) -> ImageTexture:
	var info := skill_info(skill)
	var w := 13
	var h := 11
	var img := Image.create(w, h + 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var k := Color("1c1c24")
	var bg: Color = info.color
	for y in h:
		for x in w:
			var corner := (x == 0 or x == w - 1) and (y == 0 or y == h - 1)
			if corner:
				continue
			var edge := x == 0 or y == 0 or x == w - 1 or y == h - 1
			img.set_pixel(x, y, k if edge else bg)
	# little pointer under the tag
	img.set_pixel(5, h, k)
	img.set_pixel(6, h, bg)
	img.set_pixel(7, h, k)
	img.set_pixel(6, h + 1, k)
	img.set_pixel(6, h - 1, bg)
	var A := ["010", "101", "111", "101", "101"]
	var I := ["111", "010", "010", "010", "111"]
	for y in 5:
		for x in 3:
			if A[y][x] == "1":
				img.set_pixel(3 + x, 2 + y, k)
			if I[y][x] == "1":
				img.set_pixel(7 + x, 2 + y, k)
	var pips: int = info.pips
	var px: Array = [[6], [5, 7], [4, 6, 8]][clampi(pips, 1, 3) - 1]
	for x in px:
		img.set_pixel(x, 8, Color.WHITE)
	return ImageTexture.create_from_image(img)


static func attach_badge(a: Attendant, skill: String) -> void:
	var old := a.get_node_or_null("AiBadge")
	if old:
		old.queue_free()
	var b := Billboard.make(badge_texture(skill), 0.028)
	b.name = "AiBadge"
	b.position = Vector3(0, 1.82, 0)
	a.add_child(b)


## HUD / menu pill: [AI] PRO in the skill colour.
static func ui_tag(skill: String, size := 20) -> PanelContainer:
	var info := skill_info(skill)
	var col: Color = info.color
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiKit.box(Color(0.05, 0.06, 0.12, 0.9), maxi(5, size / 3), col, 2, size * 0.35)
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	pc.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", int(size * 0.35))
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(h)
	var ai := PanelContainer.new()
	var asb := UiKit.box(col, maxi(4, size / 4), Color(0, 0, 0, 0), 0, size * 0.2)
	asb.content_margin_top = 0
	asb.content_margin_bottom = 0
	ai.add_theme_stylebox_override("panel", asb)
	ai.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ai.add_child(UiKit.label(I18n.t("AI"), size, UiKit.INK, 0, true))
	ai.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ai)
	var l := UiKit.label(I18n.t(String(info.name)).to_upper(), size, col.lightened(0.25), 4, true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	return pc


# ------------------------------------------------------------------ lifecycle

## Drive `members` (default: every attendant, as test bots).
func start(f: Flight, members: Array = [], default_skill := "ace") -> void:
	flight = f
	if members.is_empty():
		members = f.attendants
	for a in members:
		var c := Crew.new()
		c.i = crews.size()
		c.a = a
		c.dev = a.device
		if not (c.dev.begins_with("ai") or c.dev.begins_with("bot")):
			c.dev = "bot%d" % c.i
			a.device = c.dev
		c.skill = skill_of(c.dev) if c.dev.begins_with("ai") else default_skill
		InputHub.virtual[c.dev] = {"move": Vector2.ZERO}
		crews.append(c)
		_by_att[a] = c
		if c.dev.begins_with("ai"):
			attach_badge(a, c.skill)
	for c in crews:
		_loop(c)


func stop() -> void:
	active = false
	_clear_inputs()


func _clear_inputs() -> void:
	for c in crews:
		InputHub.virtual[c.dev] = {"move": Vector2.ZERO}


func _exit_tree() -> void:
	for c in crews:
		if c.dev.begins_with("ai"):
			InputHub.virtual.erase(c.dev)


func _physics_process(dt: float) -> void:
	if not active:
		return
	if not _alive():
		# the flight ended or was left: release the controls, then go away
		active = false
		_clear_inputs()
		if get_parent() == Game:
			queue_free()
		return
	var now := Time.get_ticks_msec()
	for h in _humans():
		if Vector3(h.velocity.x, 0, h.velocity.z).length() > 0.3 or InputHub.move(h.device).length() > 0.2 \
				or InputHub.held(h.device, "use") or InputHub.held(h.device, "grab") or h.held != null or h.pushing != null:
			_active[h] = now
	var tr := _trolley()
	_trolley_idle = _trolley_idle + dt if tr and not tr.docked and tr.pusher == null else 0.0
	var fire := _fire_pending()
	for c in crews:
		c.dash_cd = maxf(0.0, c.dash_cd - dt)
		if c.task == "" or c.abort:
			continue
		c.job_t += dt
		var mv: Vector2 = InputHub.virtual.get(c.dev, {}).get("move", Vector2.ZERO)
		var pos: Vector3 = c.a.global_position
		c.wedged = c.wedged + dt if mv.length() > 0.2 and pos.distance_to(c.last_pos) < 0.004 and c.a.pushing == null else 0.0
		c.last_pos = pos
		if c.wedged > 4.0:
			c.wedged = 0.0
			if _debug:
				var hits := []
				for k in c.a.get_slide_collision_count():
					var col: Object = c.a.get_slide_collision(k).get_collider()
					hits.append(str(col.get_class()) + ":" + str(col.get_script().get_global_name() if col.get_script() else ""))
				print("%swedged at %s move=%s hits=%s trolley=%s docked=%s" % [_tag(c), pos, mv, hits,
					_trolley().global_position if _trolley() else "-", _trolley().docked if _trolley() else "-"])
			_abort(c, "wedged")
			continue
		if flight.seat_phase() and not c.a.strapped and c.task != "jumpseat":
			_abort(c, "seats")
		elif c.job_t > JOB_LIMIT and c.task != "trolley":
			_abort(c, "timeout")
		elif fire and c.task != "fire" and c.task != "trolley" and c.task != "jumpseat" and c.a.pushing == null \
				and _nearest_free_crew_to_fire() == c:
			_abort(c, "fire")
		elif c.refs.any(func(r): return not is_instance_valid(r)):
			_abort(c, "gone")
		elif c.watch.is_valid() and c.watch.call():
			_abort(c, "watch")
		elif _meal_ready(c) and not c.task in ["unload", "fire", "jumpseat", "dispose", "trolley"] \
				and c.a.held == null and c.a.pushing == null:
			_abort(c, "burger")  # our burger is done: go get it before it burns


func _tag(c: Crew) -> String:
	return ("[H%d] " if not polite else "[crew%d] ") % c.i


func _abort(c: Crew, why := "") -> void:
	c.abort = true
	if _debug:
		print("%sabort %s (%s)" % [_tag(c), c.task, why])
	if c.key != "":
		c.cooldown[c.key] = Time.get_ticks_msec() + 2500
	InputHub.virtual[c.dev] = {"move": Vector2.ZERO}


# ------------------------------------------------------------------ primitives

## Never emitted: once the flight is gone every brain coroutine parks on it forever
## (and is dropped when this node frees), so none of them touches freed actors.
signal _halt


func _frame() -> void:
	await get_tree().physics_frame
	while is_inside_tree() and get_tree().paused and _alive():
		await get_tree().physics_frame
	if not _alive():
		await _halt


func _alive() -> bool:
	return active and is_instance_valid(flight) and flight.is_inside_tree() and not flight.phase in ["done", "failed"]


func _ok(c: Crew) -> bool:
	return _alive() and not c.abort and is_instance_valid(c.a)


func _set_move(c: Crew, v: Vector2) -> void:
	if v.length() > 0.01:
		v *= float(skill_info(c.skill).speed)
	InputHub.virtual[c.dev]["move"] = v


func _press(c: Crew, action: String) -> void:
	if not _ok(c):
		return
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


func _trolley() -> Trolley:
	return flight.trolleys[0] if not flight.trolleys.is_empty() else null


func _route(from: Vector3, to: Vector3) -> Array:
	var cab := flight.cabin
	var gx := cab.row_x(0) - 0.7
	var rx := cab.rear0 + 0.2
	var zf := _zone(from)
	var zt := _zone(to)
	var pts: Array = []
	if zf == zt and zf != "cabin":
		return _avoid_trolley(from, to)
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
	var t := _trolley()
	if t == null or not t.docked:
		return [to]
	var c := t.global_position
	var seg := to - from
	var u := clampf((c - from).dot(seg) / maxf(0.001, seg.length_squared()), 0.0, 1.0)
	var closest := from + seg * u
	if closest.distance_to(c) < 0.75 and u > 0.0 and u < 1.0:
		var side := 1.0 if (from.z + to.z) * 0.5 >= c.z else -1.0
		return [Vector3(c.x, 0, c.z + side * 0.85), to]
	return [to]


## Walk to a point along the galley/aisle route. Sidesteps when wedged; gives up
## (returns false) after `timeout` seconds.
func _walk(c: Crew, target: Vector3, tol := 0.14, timeout := 9.0) -> bool:
	var t := 0.0
	var route := _route(c.a.global_position, target)
	for k in route.size():
		var wp: Vector3 = route[k]
		var last: bool = k == route.size() - 1
		var best := INF
		var still := 0.0
		var side := 1.0 if c.i % 2 == 0 else -1.0
		var sidestep := 0.0
		while _ok(c):
			var d: Vector3 = wp - c.a.global_position
			d.y = 0.0
			var dist := d.length()
			if dist < (tol if last else 0.28) or c.a.strapped:
				break
			if t > timeout:
				_set_move(c, Vector2.ZERO)
				return false
			var dir := Vector2(d.x, d.z).normalized()
			var mv := dir * clampf(dist * 3.0, 0.35, 1.0)
			if sidestep > 0.0:
				sidestep -= get_physics_process_delta_time()
				mv = (dir.orthogonal() * side + dir * 0.25).normalized()
			elif c.dash_cd <= 0.0 and skill_info(c.skill).dash and dist > 2.6 and _clear_ahead(c, Vector3(dir.x, 0, dir.y), 2.4):
				InputHub.virtual[c.dev]["dash"] = true
				c.dash_cd = 1.6
			_set_move(c, mv)
			var before := c.a.global_position
			await _frame()
			InputHub.virtual[c.dev]["dash"] = false
			t += get_physics_process_delta_time()
			var moved := c.a.global_position.distance_to(before)
			# stalled against something solid while close: good enough
			if last and dist < 0.45 and moved < 0.002:
				break
			if dist < best - 0.04:
				best = dist
				still = 0.0
			else:
				still += get_physics_process_delta_time()
			if still > 0.9 and sidestep <= 0.0:
				# wedged against a person, a bag or the trolley: shuffle sideways and retry
				still = 0.3
				sidestep = 0.28
				side = -side
	_set_move(c, Vector2.ZERO)
	await _frame()
	return _ok(c)


## Nobody (passenger, crew) standing in the way for a dash.
func _clear_ahead(c: Crew, dir: Vector3, dist: float) -> bool:
	if c.a.held and c.a.held.kind == "bag":
		return false
	var me := c.a.global_position
	for n in flight.attendants + flight.passengers:
		if n == c.a or not is_instance_valid(n):
			continue
		if n is Passenger and n.state == "seated":
			continue
		var to: Vector3 = n.global_position - me
		to.y = 0
		if to.length() < dist and to.normalized().dot(dir) > 0.6:
			return false
	return true


func _face(c: Crew, point: Vector3) -> void:
	if not _ok(c):
		return
	var d := point - c.a.global_position
	d.y = 0
	if d.length() < 0.01:
		return
	InputHub.virtual[c.dev]["move"] = Vector2(d.x, d.z).normalized() * 0.18
	for i in 5:
		await _frame()
	if _ok(c):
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


## Walk to a station, face it, and press grab. Returns whether we got to press it.
func _use_grab(c: Crew, node: Node) -> bool:
	if not is_instance_valid(node) or not _ok(c):
		return false
	await _walk(c, _approach(node))
	for attempt in 3:
		if not _ok(c) or not is_instance_valid(node):
			return false
		await _face(c, node.global_position)
		if not is_instance_valid(node):
			return false
		if c.a.target != node:
			await _walk(c, _approach(node), 0.08, 2.0)
			continue
		if not _would_accept(c, node):
			return false  # pressing now would just drop what we carry on the floor
		await _press(c, "grab")
		return true
	return false


## Will this take what we're holding? (A refused grab drops the item on the floor.)
func _would_accept(c: Crew, node: Node) -> bool:
	var it: Item = c.a.held
	if it == null:
		return true
	if node is SeatRow:
		if it.kind in ["kid", "dog", "chicken"]:
			return it.owner_passenger != null and it.owner_passenger.row_node == node
		return it.serves() != "" and node.best_accepting(it.serves()) != null
	if node is Oven:
		return node.slot_item == null and it.kind == "meal" and it.state != "burnt" and not node.on_fire
	if node is CoffeeMachine:
		return false
	return true


func _hold_use(c: Crew, node: Node, done: Callable, timeout := 5.0) -> void:
	if not is_instance_valid(node) or not _ok(c):
		return
	await _walk(c, _approach(node))
	if not is_instance_valid(node):
		return
	await _face(c, node.global_position)
	if not _ok(c) or not is_instance_valid(node):
		return
	InputHub.virtual[c.dev]["use"] = true
	var t := 0.0
	while _ok(c) and t < timeout and not done.call():
		await _frame()
		t += get_physics_process_delta_time()
		if t > 1.2 and c.a.target != node and is_instance_valid(node):
			# drifted off target (shoved, turbulence): step back in
			InputHub.virtual[c.dev]["use"] = false
			await _walk(c, _approach(node), 0.08, 1.5)
			if not is_instance_valid(node):
				break
			await _face(c, node.global_position)
			if _ok(c):
				InputHub.virtual[c.dev]["use"] = true
	if _ok(c):
		InputHub.virtual[c.dev]["use"] = false
	await _frame()


func _idle(c: Crew, secs: float) -> void:
	var t := 0.0
	while _ok(c) and t < secs:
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
	if c.cooldown.get(key, 0) > Time.get_ticks_msec():
		return false
	claims[key] = c.i
	return true


func _free(key: String, c: Crew) -> bool:
	return not (claims.has(key) and claims[key] != c.i) and c.cooldown.get(key, 0) <= Time.get_ticks_msec()


func _release(c: Crew) -> void:
	for k in claims.keys():
		if claims[k] == c.i:
			claims.erase(k)


# ------------------------------------------------------------------ humans

func _humans() -> Array:
	if not polite:
		return []
	return flight.attendants.filter(func(a): return not _by_att.has(a) and is_instance_valid(a))


## A human is standing at / working on this thing right now (an AFK human parked
## next to something doesn't count).
func _human_on(node: Node) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	var now := Time.get_ticks_msec()
	for h in _humans():
		if h.strapped:
			continue
		if h.follower == node or h.pushing == node:
			return true
		if h.target == node and Vector3(h.velocity.x, 0, h.velocity.z).length() < 1.6 \
				and now - int(_active.get(h, -100000)) < int(2500.0 / maxf(0.1, Engine.time_scale)):
			return true
	return false


## Requests a human is about to serve: the closest matching passenger to each human
## carrying something that serves a request type.
func _human_reserved() -> Dictionary:
	var out := {}
	for h in _humans():
		if h.held == null:
			continue
		var want: String = h.held.serves()
		if want == "":
			continue
		var best: Node = null
		var bd := INF
		for p in flight.passengers:
			if p.request.is_empty() or p.request.type != want or out.has(p):
				continue
			var d: float = h.global_position.distance_to(p.global_position)
			if d < bd:
				bd = d
				best = p
		if best:
			out[best] = true
	return out


func _human_near(pos: Vector3, r: float) -> bool:
	for h in _humans():
		var d: Vector3 = h.global_position - pos
		d.y = 0
		if d.length() < r:
			return true
	return false


## A human standing in the aisle (the trolley would box them in).
func _human_in_aisle() -> bool:
	return _humans().any(func(h): return _zone(h.global_position) == "cabin")


## Passengers queueing behind the trolley (they get grumpy fast).
func _pax_blocked_by(t: Trolley) -> bool:
	for p in flight.passengers:
		if p.blocked_time > 0.4 and p.state != "seated" and p.global_position.distance_to(t.global_position) < 1.8:
			return true
	return false


## A human is stuck against the trolley we're pushing.
func _human_blocked_by(t: Trolley) -> bool:
	for h in _humans():
		var d: Vector3 = h.global_position - t.global_position
		if absf(d.z) < 0.6 and absf(d.x) < 1.3 and h.velocity.length() < 0.5 and InputHub.move(h.device).length() > 0.3:
			return true
	return false


# ------------------------------------------------------------------ brain

func _loop(c: Crew) -> void:
	await _idle(c, 0.4 + c.i * 0.3)
	while _alive() and is_instance_valid(c.a):
		c.abort = false
		if not flight.controls_enabled():
			await _idle(c, 0.3)
			continue
		var job := _pick(c)
		if job.is_empty():
			await _park(c)
		else:
			c.task = job.name
			c.key = job.get("key", "")
			c.watch = job.get("watch", Callable())
			c.refs = job.get("refs", [])
			c.job_t = 0.0
			var info := skill_info(c.skill)
			var react: Vector2 = info.react
			if job.get("react", true):
				await _idle(c, randf_range(react.x, react.y))
			if _ok(c) and not c.refs.any(func(r): return not is_instance_valid(r)) and not (c.watch.is_valid() and c.watch.call()):
				var t0 := Time.get_ticks_msec()
				await job.run.call()
				if _debug:
					print("%s%s %s took %.1fs%s held=%s" % [_tag(c), job.name, c.key, c.job_t, " ABORTED" if c.abort else "",
						c.a.held.kind if is_instance_valid(c.a) and c.a.held else "-"])
				# a job that did nothing at all: don't retry it straight away
				if Time.get_ticks_msec() - t0 < 120 and c.key != "":
					c.cooldown[c.key] = Time.get_ticks_msec() + 1500
			_release(c)
			c.task = ""
			c.key = ""
			c.watch = Callable()
			c.refs = []
			if is_instance_valid(c.a) and _alive():
				InputHub.virtual[c.dev] = {"move": Vector2.ZERO}
			if randf() < float(info.dawdle) and _alive() and is_instance_valid(c.a) and not flight.seat_phase():
				c.abort = false
				await _park(c, randf_range(1.0, 2.6))
		await _frame()
	if is_instance_valid(c.a) and InputHub.virtual.has(c.dev):
		InputHub.virtual[c.dev] = {"move": Vector2.ZERO}


## refs: nodes the job's lambdas capture; the job is dropped as soon as one is freed
## (calling a lambda with a freed capture spams errors).
func _job(job_name: String, key: String, run: Callable, watch := Callable(), react := true, refs: Array = []) -> Dictionary:
	return {"name": job_name, "key": key, "run": run, "watch": watch, "react": react, "refs": refs}


## Idle somewhere out of the way: a jump seat when one will be needed soon,
## otherwise a galley corner away from the humans.
func _park(c: Crew, secs := 0.4) -> void:
	if c.a.strapped:
		await _idle(c, secs)
		return
	if c.a.held:
		await _dispose(c)
		return
	if c.a.pushing:
		await _dock_trolley(c)
		return
	var spot := Vector3.INF
	if flight.phase in ["taxi", "descent"]:
		var js := _pick_jump_seat(c)
		if js >= 0:
			spot = flight.cabin.jump_seats[js]
	if spot == Vector3.INF:
		var g: float = flight.cabin.galley
		var spots := [Vector3(g - 1.0, 0, -0.75), Vector3(g - 1.0, 0, 0.75), Vector3(g - 1.7, 0, -0.6), Vector3(g - 1.7, 0, 0.6)]
		var best := -INF
		for k in spots.size():
			var s: Vector3 = spots[k]
			if not _free("park%d" % k, c):
				continue
			var score := 0.0
			for h in _humans():
				score += minf(3.0, s.distance_to(h.global_position))
			score -= s.distance_to(c.a.global_position) * 0.2
			if score > best:
				best = score
				spot = s
				claims["park%d" % k] = c.i
	if spot == Vector3.INF:
		await _idle(c, secs)
		return
	if c.a.global_position.distance_to(spot) > 0.3:
		await _walk(c, spot, 0.2, 5.0)
	var t := 0.0
	while _ok(c) and t < secs:
		await _frame()
		t += get_physics_process_delta_time()
		# a human needs to get past: make room
		if _human_near(c.a.global_position, 0.6) and flight.phase not in ["taxi", "descent"]:
			break
	for k in claims.keys():
		if str(k).begins_with("park") and claims[k] == c.i:
			claims.erase(k)


func _fire_pending() -> bool:
	for o in _stations(Oven):
		if o.on_fire and not claims.has("fire"):
			if not _humans().any(func(h): return h.held and h.held.kind == "extinguisher"):
				return true
	return false


func _nearest_free_crew_to_fire() -> Crew:
	var best: Crew = null
	var bd := INF
	for c in crews:
		if c.a.strapped or c.a.pushing:
			continue
		var d: float = c.a.global_position.x
		if d < bd:
			bd = d
			best = c
	return best


func _pick_jump_seat(c: Crew) -> int:
	var seats: Array = flight.cabin.jump_seats
	var order: Array = range(seats.size())
	order.sort_custom(func(x, y): return c.a.global_position.distance_to(seats[x]) < c.a.global_position.distance_to(seats[y]))
	var fallback := -1
	for i in order:
		var js: Vector3 = seats[i]
		if flight.attendants.any(func(o): return o != c.a and o.strapped and o.global_position.distance_to(js) < 0.1):
			continue
		if not _free("js%d" % i, c):
			continue
		if fallback < 0:
			fallback = i
		# leave the seat to a human who is closer to it
		var mine := c.a.global_position.distance_to(js)
		if _humans().any(func(h): return not h.strapped and h.global_position.distance_to(js) < mine - 0.2):
			continue
		claims["js%d" % i] = c.i
		return i
	if fallback >= 0:
		claims["js%d" % fallback] = c.i
	return fallback


func _pick(c: Crew) -> Dictionary:
	if flight.seat_phase():
		if c.a.strapped:
			return {}
		var i := _pick_jump_seat(c)
		if i < 0:
			return {}
		var js: Vector3 = flight.cabin.jump_seats[i]
		return _job("jumpseat", "js%d" % i, func(): await _walk(c, js, 0.12, 8.0), Callable(), false)
	for o in _stations(Oven):
		if o.on_fire and c.a.pushing == null and not _humans().any(func(h): return h.held and h.held.kind == "extinguisher") \
				and _claim("fire", c):
			# a human with an extinguisher who's closer gets it; we stand down
			var beaten := func(): return _humans().any(func(h): return h.held and h.held.kind == "extinguisher" \
				and h.global_position.distance_to(o.global_position) < c.a.global_position.distance_to(o.global_position))
			return _job("fire", "fire", func(): await _fire(c, o), beaten, false)
	# season-2 mechanics (duty-free, passports, unruly, boss flights...) bring their own jobs
	if flight.mech and c.a.pushing == null:
		var mj: Dictionary = flight.mech.ai_job(self, c)
		if not mj.is_empty():
			return mj
	if c.a.pushing:
		return _job("dock", "dock", func(): await _dock_trolley(c), Callable(), false)
	if c.a.held:
		return _job("dispose", "", func(): await _dispose(c), Callable(), false)
	match flight.phase:
		"boarding", "intro":
			for p in _by_distance(c, flight.passengers.filter(func(p): return p.state == "need_bag")):
				if _human_on(p):
					continue
				if _claim("bag%d" % p.get_instance_id(), c):
					return _job("bag", "bag%d" % p.get_instance_id(), func(): await _bag(c, p),
						func(): return (p.state != "need_bag" and c.a.held == null) or (_human_on(p) and c.a.held == null), true, [p])
		"prep":
			var door := flight.cabin.door
			if door.is_open and not _human_on(door) and _claim("door", c):
				return _job("door", "door", func(): await _hold_use(c, door, func(): return not door.is_open),
					func(): return not door.is_open or _human_on(door))
			for b in _by_distance(c, flight.cabin.bins.filter(func(b): return b.is_open)):
				if not _human_on(b) and _claim("bin%d" % b.get_instance_id(), c):
					return _job("bin", "bin%d" % b.get_instance_id(), func(): await _use_grab(c, b),
						func(): return not b.is_open or _human_on(b))
			var t := _trolley()
			if t and not t.docked and t.pusher == null and _claim("dock", c):
				return _job("dock", "dock", func(): await _dock_trolley(c), func(): return t.pusher != null and t.pusher != c.a)
		"taxi":
			for d in _by_distance(c, flight.cabin.demo_spots.filter(func(d): return not d.done)):
				if not _human_on(d) and _claim("demo%d" % d.get_instance_id(), c):
					return _job("demo", "demo%d" % d.get_instance_id(), func(): await _hold_use(c, d, func(): return d.done, 7.0),
						func(): return d.done)
			var r := _pick_request(c, ["belt", "tray", "phone"])
			if not r.is_empty():
				return r
		"taxi_in":
			var r2 := _pick_early_stand(c)
			if not r2.is_empty():
				return r2
		"deplane":
			var door := flight.cabin.door
			if not door.is_open:
				if not _human_on(door) and _claim("door", c):
					return _job("door", "door", func(): await _hold_use(c, door, func(): return door.is_open, 4.0),
						func(): return door.is_open or _human_on(door))
				return {}
			for sr in flight.cabin.seat_rows:
				if not sr.lost.is_empty() and not _human_on(sr) and _claim("lost%d" % sr.get_instance_id(), c):
					return _job("lost", "lost%d" % sr.get_instance_id(), func(): await _lost(c, sr))
			for p in flight.passengers:
				if not p.request.is_empty() and p.request.type == "wake" and not _human_on(p.row_node) and _claim("wake", c):
					return _job("wake", "wake", func(): await _hold_use(c, p.row_node, func(): return p.request.is_empty(), 4.0),
						func(): return p.request.is_empty(), true, [p])
			if not _humans().any(func(h): return h.global_position.distance_to(flight.events.door_inside()) < 1.6) and _claim("door_wave", c):
				var wave := func():
					await _walk(c, flight.events.door_inside() + Vector3(0.7, 0, 0.6), 0.2, 5.0)
					await _idle(c, 2.0)
				return _job("wave", "door_wave", wave, Callable(), false)
		"cruise", "descent":
			return _pick_cruise(c)
	return {}


func _by_distance(c: Crew, list: Array) -> Array:
	var me := c.a.global_position
	list.sort_custom(func(x, y): return me.distance_to(x.global_position) < me.distance_to(y.global_position))
	return list


func _pick_early_stand(c: Crew) -> Dictionary:
	for p in _by_distance(c, flight.passengers.filter(func(p): return p.state == "early_stand")):
		if not _human_on(p) and _claim("early%d" % p.get_instance_id(), c):
			return _job("sit", "early%d" % p.get_instance_id(), func(): await _hold_use(c, p, func(): return p.state != "early_stand", 3.0),
				func(): return p.state != "early_stand", true, [p])
	return {}


func _pick_cruise(c: Crew) -> Dictionary:
	if c.oven:
		var ov := c.oven
		if not is_instance_valid(ov) or ov.slot_item == null or ov.slot_item.state == "burnt":
			c.oven = null
		elif ov.cook >= Oven.HEAT_TIME - 1.2 - c.a.global_position.distance_to(ov.global_position) / 3.0:
			return _job("unload", "", func(): await _unload(c, ov), Callable(), false)
	var t2 := _trolley()
	# park an abandoned trolley (always in descent; in cruise once it's been left for a while)
	if t2 and not t2.docked and t2.pusher == null and (flight.phase == "descent" or _trolley_idle > 7.0 or _pax_blocked_by(t2)) \
			and _claim("dock", c):
		return _job("dock", "dock", func(): await _dock_trolley(c), func(): return t2.pusher != null and t2.pusher != c.a, false)
	# a dirty loo with people waiting for it makes the whole cabin furious: drop everything
	if not flight.toilet_queue.is_empty() or flight.passengers.any(func(p): return p.state == "to_toilet"):
		var loo := _pick_toilet(c)
		if not loo.is_empty():
			return loo
	var cp: CockpitDoor = flight.cabin.cockpit
	if cp.outage and not _human_on(cp) and _claim("reboot", c):
		return _job("reboot", "reboot", func(): await _hold_use(c, cp, func(): return not cp.outage, 6.0), func(): return not cp.outage)
	var ev := flight.events
	if ev.pet and is_instance_valid(ev.pet) and not _human_near(ev.pet.global_position, 0.9) and _claim("dog", c):
		var pet: Node = ev.pet
		return _job("dog", "dog", func(): await _catch(c, pet), func(): return c.a.held == null and _human_near(pet.global_position, 0.7), true, [pet])
	for p in flight.passengers:
		if p.state == "running" and not _human_near(p.global_position, 0.9) and _claim("kid%d" % p.get_instance_id(), c):
			return _job("kid", "kid%d" % p.get_instance_id(), func(): await _catch(c, p),
				func(): return c.a.held == null and (p.state != "running" or _human_near(p.global_position, 0.7)), true, [p])
	var es := _pick_early_stand(c)
	if not es.is_empty():
		return es
	for b in ev.balls:
		if is_instance_valid(b) and not _human_near(b.global_position, 0.9) and _claim("ball%d" % b.get_instance_id(), c):
			return _job("ball", "ball%d" % b.get_instance_id(), func(): await _catch(c, b),
				func(): return c.a.held == null and _human_near(b.global_position, 0.7), true, [b])
	var doc: Passenger = ev.doctor
	if doc and is_instance_valid(doc) and doc.doctor_waiting and not _human_on(doc.row_node) \
			and not _humans().any(func(h): return h.follower == doc) and _claim("doctor", c):
		return _job("doctor", "doctor", func(): await _escort(c, doc), Callable(), true, [doc])
	var cm := _coffee_machine()
	if cp.wants_coffee and cm and _coffee_free(c) and not _humans().any(func(h): return h.held and h.held.kind == "coffee") \
			and _claim("st_coffee", c):
		return _job("captain", "st_coffee", func(): await _captain_coffee(c), func(): return not cp.wants_coffee and c.a.held == null)
	# the most urgent request first when it's about to run out
	var urgent := _pick_request(c, [], true)
	if not urgent.is_empty():
		return urgent
	if c.i == _trolley_crew() and c.oven == null and flight.phase == "cruise" and t2 and t2.docked and t2.pusher == null and _trolley_worthy() \
			and skill_info(c.skill).trolley and not _human_in_aisle() and _claim("trolley", c):
		return _job("trolley", "trolley", func(): await _trolley_run(c), Callable(), false)
	for pz in _by_distance(c, flight.puddles.duplicate()):
		if not _human_on(pz) and _claim("puddle%d" % pz.get_instance_id(), c):
			return _job("mop", "puddle%d" % pz.get_instance_id(), func(): await _hold_use(c, pz, func(): return not is_instance_valid(pz) or not flight.puddles.has(pz)),
				func(): return _human_on(pz), true, [pz])
	for fb in flight.floor_bags:
		if is_instance_valid(fb) and fb.slot_item and not _human_on(fb) and _claim("fb%d" % fb.get_instance_id(), c):
			return _job("floorbag", "fb%d" % fb.get_instance_id(), func(): await _use_grab(c, fb),
				func(): return c.a.held == null and fb.slot_item == null, true, [fb])
	var loo2 := _pick_toilet(c)
	if not loo2.is_empty():
		return loo2
	return _pick_request(c, [])


func _pick_toilet(c: Crew) -> Dictionary:
	for tl in _by_distance(c, flight.cabin.toilets.duplicate()):
		if tl.dirty and tl.occupant == null and not _human_on(tl) and _claim("toilet%d" % tl.get_instance_id(), c):
			return _job("clean", "toilet%d" % tl.get_instance_id(), func(): await _hold_use(c, tl, func(): return not tl.dirty, 4.0),
				func(): return not tl.dirty or _human_on(tl))
	return {}


## The AI crew member that may take the trolley out (the first one with the skill for it).
func _trolley_crew() -> int:
	for c in crews:
		if skill_info(c.skill).trolley:
			return c.i
	return -1


func _coffee_machine() -> CoffeeMachine:
	var list := _stations(CoffeeMachine)
	return list[0] if not list.is_empty() else null


## The coffee machine isn't busy with someone else's cup.
func _coffee_free(c: Crew) -> bool:
	var cm := _coffee_machine()
	if cm == null or not _free("st_coffee", c):
		return false
	if claims.get("st_coffee", -1) == c.i:
		return true
	# a human brewing (or about to take their cup): hands off
	return not _human_on(cm) and not _human_near(cm.interact_pos(), 1.6) and cm.brewing < 0.0


func _can_handle(type: String) -> bool:
	return Passenger.HOLD.has(type) or SERVABLE.has(type)


func _pick_request(c: Crew, only: Array, urgent_only := false) -> Dictionary:
	var reserved := _human_reserved()
	var cands: Array = []
	var me := c.a.global_position
	for p in flight.passengers:
		if p.state != "seated" or p.request.is_empty():
			continue
		var type: String = p.request.type
		if not _can_handle(type) or (not only.is_empty() and not only.has(type)):
			continue
		if reserved.has(p) or _human_on(p.row_node) or _human_on(p):
			continue
		var left: float = p.request.time
		var total: float = maxf(1.0, p.request.get("total", 30.0))
		if p.request.get("calm", false):
			left = 40.0
		if urgent_only and (p.request.get("calm", false) or (left / total > 0.4 and left > 9.0)):
			continue
		var dist := me.distance_to(p.global_position)
		var score := left + dist * 0.9
		if p.get("is_vip"):
			score -= 5.0
		# leave it to an empty-handed human standing right next to it
		if _humans().any(func(h): return h.held == null and h.global_position.distance_to(p.global_position) < 1.3):
			score += 8.0
		cands.append([score, p])
	cands.sort_custom(func(x, y): return x[0] < y[0])
	for e in cands:
		var p: Passenger = e[1]
		var key := "req%d" % p.get_instance_id()
		if not _free(key, c):
			continue
		var type: String = p.request.type
		# single-use stations: only one crew member at a time
		var station_key: String = {"coffee": "st_coffee", "wine": "st_bar", "ring": "st_bar"}.get(type, "")
		if type == "coffee" and not _coffee_free(c):
			continue
		if type == "meal":
			var ov := _free_oven(c)
			if ov == null or _dispenser("meals") == null or flight.phase != "cruise" or c.oven != null:
				continue
			if _meals_in_progress() >= _meal_requests(reserved):
				continue  # enough burgers on the way already
			station_key = "oven%d" % ov.get_instance_id()
		if type == "snack" and _dispenser("snacks") == null:
			continue
		if type == "blanket" and _dispenser("blankets") == null:
			continue
		if station_key != "" and not _claim(station_key, c):
			continue
		if _claim(key, c):
			var still := func(): return is_instance_valid(p) and not p.request.is_empty() and p.request.type == type
			var row: Node = p.row_node
			return _job(type, key, func(): await _serve(c, p, type),
				func(): return c.a.held == null and c.task != "meal" and (not still.call() or _human_on(row)), true, [p, row])
	return {}


func _free_oven(c: Crew) -> Oven:
	for o in _stations(Oven):
		if o.slot_item == null and not o.on_fire and not _human_on(o) and _free("oven%d" % o.get_instance_id(), c) \
				and not crews.any(func(o2): return o2.oven == o):
			return o
	return null


func _meal_ready(c: Crew) -> bool:
	return c.oven != null and is_instance_valid(c.oven) and c.oven.slot_item != null \
		and c.oven.slot_item.state != "burnt" and c.oven.cook > Oven.HEAT_TIME + 0.6


## Burgers on the way (anyone's): heating in an oven or carried around.
func _meals_in_progress() -> int:
	var n := 0
	for o in _stations(Oven):
		if o.slot_item and o.slot_item.kind == "meal" and o.slot_item.state != "burnt":
			n += 1
	for a in flight.attendants:
		if a.held and a.held.kind == "meal" and a.held.state != "burnt":
			n += 1
	return n


func _meal_requests(reserved: Dictionary) -> int:
	return flight.passengers.filter(func(p): return not p.request.is_empty() and p.request.type == "meal" and not reserved.has(p)).size()


## Take our hot burger out of the oven and serve it to whoever's been waiting longest.
func _unload(c: Crew, ov: Oven) -> void:
	await _walk(c, _approach(ov))
	if _debug:
		print("%sunload at %s oven=%s cook=%.1f ok=%s" % [_tag(c), c.a.global_position, ov.global_position, ov.cook, _ok(c)])
	var t := 0.0
	while _ok(c) and t < 6.0 and ov.slot_item and ov.slot_item.state == "cold" and not ov.on_fire:
		await _idle(c, 0.2)
		t += 0.2
	# keep at it until the burger is out (someone in the way? shuffle and retry)
	var tries := 0
	while _ok(c) and tries < 5 and c.a.held == null and ov.slot_item and ov.slot_item.state != "burnt" and not ov.on_fire:
		tries += 1
		if _debug:
			print("%sunload try %d pos=%s oven=%s target=%s cook=%.1f" % [_tag(c), tries, c.a.global_position, ov.global_position, c.a.target, ov.cook])
		if not await _use_grab(c, ov):
			await _walk(c, _approach(ov) + Vector3(0.25 * (1 if tries % 2 else -1), 0, 0), 0.1, 1.0)
	if ov.slot_item == null or ov.on_fire or (ov.slot_item and ov.slot_item.state == "burnt") or c.a.held:
		c.oven = null
	if c.a.held == null or c.a.held.serves() != "meal":
		return
	var reserved := _human_reserved()
	var takers: Array = flight.passengers.filter(func(p): return p.state == "seated" and not p.request.is_empty() \
		and p.request.type == "meal" and not reserved.has(p))
	takers.sort_custom(func(x, y): return x.request.time < y.request.time)
	for p in takers:
		await _use_grab(c, p.row_node)
		if c.a.held == null or not _ok(c):
			return


## Chase a moving target (kid, dog, beach ball), grab it, and bring it back.
func _catch(c: Crew, target: Node) -> void:
	var t := 0.0
	while _ok(c) and is_instance_valid(target) and t < 12.0 and c.a.held == null:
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
	if _ok(c):
		_set_move(c, Vector2.ZERO)
	if c.a.held and c.a.held.kind in ["kid", "dog", "chicken"] and c.a.held.owner_passenger:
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


func _brew(c: Crew) -> void:
	var cm := _coffee_machine()
	if cm == null:
		return
	await _walk(c, _approach(cm))
	var t := 0.0
	while _ok(c) and cm.slot_item == null and t < 6.0:
		if cm.brewing < 0.0:
			await _use_grab(c, cm)
		await _idle(c, 0.25)
		t += 0.25
	await _use_grab(c, cm)


func _captain_coffee(c: Crew) -> void:
	await _brew(c)
	if c.a.held and c.a.held.kind == "coffee":
		await _use_grab(c, flight.cabin.cockpit)


func _lost(c: Crew, sr: SeatRow) -> void:
	await _use_grab(c, sr)
	if c.a.held == null or c.a.held.owner_passenger == null:
		return
	var owner: Passenger = c.a.held.owner_passenger
	var t := 0.0
	while _ok(c) and c.a.held and t < 10.0 and is_instance_valid(owner) and owner.state != "gone":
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
	if _ok(c):
		_set_move(c, Vector2.ZERO)
	if c.a.held and c.a.held.kind in ["phone", "teddy", "passport"]:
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
		if bins.is_empty() and (closet == null or closet.stock >= closet.capacity):
			flight.drop_on_floor(c.a.release_item(), flight.cabin.dock_pos + Vector3(0, 0, 0.9))
			return
		var dest: Node = _nearest(c, bins) if not bins.is_empty() else closet
		await _use_grab(c, dest)
		return
	if kind == "extinguisher":
		await _use_grab(c, _dispenser("extinguisher"))
		return
	if kind in ["kid", "dog", "chicken"]:
		if c.a.held.owner_passenger:
			await _use_grab(c, c.a.held.owner_passenger.row_node)
		return
	if kind in ["phone", "teddy", "passport"]:
		c.a.release_item().queue_free()
		return
	# hand it to whoever wants it (not someone a human is serving), otherwise bin it
	var want: String = c.a.held.serves()
	var reserved := _human_reserved()
	var takers: Array = flight.passengers.filter(func(p): return p.state == "seated" and not p.request.is_empty() \
		and p.request.type == want and not reserved.has(p))
	for p in _by_distance(c, takers):
		await _use_grab(c, p.row_node)
		if c.a.held == null or not _ok(c):
			return
	var bins2 := _stations(TrashBin)
	if _debug:
		print("%sbinning a spare %s" % [_tag(c), kind])
	if not bins2.is_empty():
		await _use_grab(c, _nearest(c, bins2))
	if c.a.held and _ok(c) and c.job_t > 12.0:
		# couldn't get rid of it: let it go rather than carry it forever
		c.a.release_item().queue_free()


func _bag(c: Crew, p: Passenger) -> void:
	if not is_instance_valid(p) or p.state != "need_bag":
		return
	await _walk(c, p.global_position + Vector3(-0.55, 0, 0), 0.2, 6.0)
	if not is_instance_valid(p):
		return
	await _face(c, p.global_position)
	if _ok(c) and c.a.target == p:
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
			await _brew(c)
		"meal":
			# into the oven, then off to other jobs while it heats (picked up by _unload)
			var md := _dispenser("meals")
			var ov := _free_oven(c)
			if md == null or ov == null:
				return
			await _use_grab(c, md)
			if c.a.held and c.a.held.kind == "meal":
				if ov.slot_item != null:
					ov = _free_oven(c)  # someone beat us to it
				if ov:
					await _use_grab(c, ov)
					if c.a.held == null and ov.slot_item:
						c.oven = ov
			return
		_:
			var kind: String = {"water": "water", "blanket": "blankets", "snack": "snacks"}.get(type, "water")
			await _use_grab(c, _dispenser(kind))
	if c.a.held and _ok(c):
		if still.call():
			await _use_grab(c, row)


func _fire(c: Crew, o: Oven) -> void:
	if c.a.held:
		await _use_grab(c, _nearest(c, _stations(TrashBin)))
	await _use_grab(c, _dispenser("extinguisher"))
	await _hold_use(c, o, func(): return not o.on_fire, 5.0)
	await _use_grab(c, _dispenser("extinguisher"))
	# take the burnt burger out and bin it
	if o.slot_item and c.a.held == null:
		await _use_grab(c, o)
		if c.a.held:
			await _use_grab(c, _nearest(c, _stations(TrashBin)))


func _dock_trolley(c: Crew) -> void:
	var t := _trolley()
	if t == null or (t.pusher != null and t.pusher != c.a):
		return
	if t.pusher == null:
		var handle := t.global_position - t.heading * 0.7
		if _zone(t.global_position) == "cabin":
			# grab from the galley side so we can pull it home
			handle = t.global_position - Vector3(0.7, 0, 0)
		await _walk(c, handle, 0.15, 10.0)
		await _face(c, t.global_position)
		if _ok(c) and c.a.target == t:
			await _press(c, "grab")
	if c.a.pushing == null:
		return
	await _return_trolley(c, t)


## Wheel the trolley home. When someone's stuck behind it, let go for a moment so
## they can squeeze past (nobody gets past a trolley that's being pushed), then retake it.
func _return_trolley(c: Crew, t: Trolley) -> void:
	for attempt in 6:
		if c.a.pushing == null:
			await _face(c, t.global_position)
			if _ok(c) and c.a.target == t:
				await _press(c, "grab")
			if c.a.pushing == null:
				return
		if await _push_to(c, t.dock_pos + Vector3(0.05, 0, 0), 14.0):
			break
		if not _ok(c):
			return
		await _press(c, "grab")
		await _idle(c, 1.2)
	if c.a.pushing:
		await _press(c, "grab")


## Push the trolley toward dest. Returns false if it got stuck (blocked by people).
func _push_to(c: Crew, dest: Vector3, timeout: float) -> bool:
	var t := 0.0
	var stuck := 0.0
	var tr: Trolley = c.a.pushing
	while _ok(c) and t < timeout and c.a.pushing:
		var d := dest - tr.global_position
		d.y = 0
		if d.length() < 0.2:
			break
		var mv := Vector2(d.x, d.z).normalized()
		if tr.in_aisle_zone():
			mv = Vector2(signf(d.x), 0)
		InputHub.virtual[c.dev]["move"] = mv
		var before := tr.global_position
		await _frame()
		t += get_physics_process_delta_time()
		stuck = stuck + get_physics_process_delta_time() if tr.global_position.distance_to(before) < 0.001 else 0.0
		if stuck > 1.2:
			if _ok(c):
				_set_move(c, Vector2.ZERO)
			return false
	if _ok(c):
		_set_move(c, Vector2.ZERO)
	await _frame()
	return _ok(c)


## Wheel the trolley down the aisle serving rows. Turns back as soon as a human
## gets boxed in behind it.
func _trolley_run(c: Crew) -> void:
	var t := _trolley()
	await _walk(c, t.global_position - Vector3(0.72, 0, 0), 0.12, 6.0)
	await _face(c, t.global_position)
	if not _ok(c) or c.a.target != t:
		return
	await _press(c, "grab")
	if c.a.pushing == null:
		return
	var cab := flight.cabin
	var row := 0
	var stops := 0
	var max_stops := 2 if not _humans().is_empty() else 3  # keep the aisle free for the humans
	while _ok(c) and row < cab.rows and flight.phase == "cruise" and stops < max_stops:
		stops += 1
		if not await _push_to(c, Vector3(cab.row_x(row) + 0.55, 0, 0), 6.0):
			break  # someone's in the way: back off
		if _fire_pending() or flight.turbulence_on or _human_blocked_by(t) or _pax_blocked_by(t):
			break
		var guard := 0
		while guard < 4 and _ok(c) and c.a.target is SeatRow:
			guard += 1
			InputHub.virtual[c.dev]["use"] = true
			await _idle(c, 0.5)
			InputHub.virtual[c.dev]["use"] = false
			await _frame()
			if _human_blocked_by(t) or _pax_blocked_by(t):
				break
		row += 2
		if t.stock.coffee + t.stock.water + t.stock.meal == 0:
			break
	c.abort = false
	await _return_trolley(c, t)

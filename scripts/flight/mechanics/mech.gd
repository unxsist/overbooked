class_name Mech
extends Node
## Base class for a season-2 mechanic module (duty-free, passports, unruly passengers,
## boss flights...). The MechDirector creates the modules a flight needs and forwards
## hooks to them. Every hook has a harmless default, so a module only overrides what
## it uses.
##
## Passengers can be "owned" by a module (Passenger.mech_owner = module): their
## can_target / grab / use / prompts then come from pax_* below. Requests can carry
## "on_fulfill" (Callable(item) -> bool) and "on_expire" (Callable() -> bool) hooks,
## plus "title" / "hint" / "icon" / "cat" overrides for the request card.

var flight: Flight
var cabin: Cabin
var dir: MechDirector
## Higher goes first when several modules offer an AI / bot job (urgent trouble > errands).
var priority := 10


func setup(d: MechDirector) -> void:
	dir = d
	flight = d.flight
	cabin = flight.cabin
	_setup()


func _setup() -> void:
	pass


# ------------------------------------------------------------------ hooks (override)

## A big / small event from the level's event lists. Return true if this module ran it.
func start_big(_kind: String) -> bool:
	return false


func start_small(_kind: String) -> bool:
	return false


## Extra HUD request chips: [{key, pos, icon, title, hint, cat, frac?, urgent?}]
func tags() -> Array:
	return []


## Coach tip trigger for a mechanic id: a Node / Vector3 / true when it's happening, else null.
func coach_trigger(_id: String) -> Variant:
	return null


## A passenger is about to enter the world (before _ready): adjust looks / flags here.
func on_spawn(_p: Passenger, _info: Dictionary) -> void:
	pass


func on_phase(_phase: String) -> void:
	pass


## Multiplier on the regular request spawner while this module keeps the crew busy.
func request_rate() -> float:
	return 1.0


func pax_can_target(_p: Passenger, _att) -> bool:
	return false


func pax_grab(_p: Passenger, _att) -> bool:
	return false


func pax_use(_p: Passenger, _att, _dt: float) -> float:
	return -1.0


func pax_prompts(_p: Passenger, _att) -> Array:
	return []


## Dev autopilot (tests/bot.gd): do one step for this mechanic. Return true if handled.
func bot_think(_bot: Node) -> bool:
	return false


## Passengers whose requests the generic AI crew must not serve itself (this module
## handles them, or they have to wait their turn).
func ai_reserved() -> Array:
	return []


## AI crew (crew_ai.gd): a job {"name", "run": Callable} for crew member c, or {}.
func ai_job(_ai: Node, _c) -> Dictionary:
	return {}


# ------------------------------------------------------------------ helpers

func seated(filter := Callable()) -> Array:
	var out := flight.passengers.filter(func(p): return is_instance_valid(p) and p.state == "seated" \
		and p.request.is_empty() and not p.wine_guy and p.mech_owner == null and p.patient_stage == 0 and not p.is_doctor)
	if filter.is_valid():
		out = out.filter(filter)
	return out


func cruising() -> bool:
	return flight.phase == "cruise"


func popup(text: String, pos: Vector3, col := Color.WHITE) -> void:
	flight.popup(text, pos, col)


func head(p: Node3D, up := 2.0) -> Vector3:
	return p.global_position + Vector3.UP * up


## Seconds scaled for crew size: more crew, things come a bit faster.
func paced(a: float, b: float) -> float:
	return randf_range(a, b) / flight.player_mult


func set_req(p: Passenger, type: String, extra := {}, calm := false) -> void:
	p.set_request(type, calm)
	for k in extra:
		p.request[k] = extra[k]


## Number of crew holding USE on `node` right now (co-op holds).
var _holders := {}   # node -> {att: frame}


func note_holder(node: Object, att) -> int:
	var f := Engine.get_physics_frames()
	var d: Dictionary = _holders.get(node, {})
	d[att] = f
	for k in d.keys():
		if f - int(d[k]) > 2 or not is_instance_valid(k):
			d.erase(k)
	_holders[node] = d
	return d.size()


func holder_count(node: Object) -> int:
	var f := Engine.get_physics_frames()
	var d: Dictionary = _holders.get(node, {})
	var n := 0
	for k in d:
		if f - int(d[k]) <= 2:
			n += 1
	return n


## AI crew member still running its job (not aborted, flight still on).
static func ai_ok(ai: Node, c) -> bool:
	return ai._ok(c) if ai.has_method("_ok") else ai._alive()


func any_crew_near(pos: Vector3, r: float) -> Node:
	for a in flight.attendants:
		if not a.strapped and Vector2(a.global_position.x - pos.x, a.global_position.z - pos.z).length() < r:
			return a
	return null


## A floor ring marker mesh (guard spot, PA spot...).
static func ring_mesh(col: Color, key: String) -> Mesh:
	return Vox.cached("s2ring_" + key + col.to_html(), func():
		var v := Vox.new()
		for x in range(-7, 8):
			for z in range(-7, 8):
				var r := Vector2(x, z).length()
				if r < 7.4 and r > 5.6:
					v.put(x, 0, z, col if (x + z) % 3 != 0 else col.darkened(0.25))
		return v.build(Models.S, "bottom", 0.0))


func ring_node(col: Color, key: String, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = ring_mesh(col, key)
	mi.scale.y = 0.2
	mi.position = pos + Vector3(0, 0.012, 0)
	flight.world.add_child(mi)
	return mi

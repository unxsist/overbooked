extends Node
## Exercises rarer systems once the flight reaches cruise: oven fire + extinguisher,
## spills + mopping, turbulence with an undocked trolley, toilet cancel, and fail state.

var flight: Flight
var a: Attendant
var done := false


func _process(_dt: float) -> void:
	if done:
		return
	var main := get_tree().root.get_node_or_null("Main")
	if main == null or not (main.current is Flight):
		return
	flight = main.current
	if flight.phase != "cruise" or flight.phase_time < 1.0:
		return
	done = true
	_run()


func _go(n: Node) -> void:
	a.global_position = n.interact_pos()


func _run() -> void:
	a = flight.attendants[0]
	print("[sys] cruise reached")
	var oven: Oven = null
	var ext: Dispenser = null
	var meals: Dispenser = null
	for s in flight.cabin.stations:
		if s is Oven and oven == null:
			oven = s
		if s is Dispenser and s.kind == "extinguisher":
			ext = s
		if s is Dispenser and s.kind == "meals":
			meals = s
	_go(meals)
	meals.grab(a)
	_go(oven)
	print("[sys] oven accepts cold meal: ", oven.grab(a))
	await get_tree().create_timer(2.0).timeout
	print("[sys] after 2s: slot=", oven.slot_item.state if oven.slot_item else "EMPTY", " cook=", oven.cook, " held=", a.held.kind if a.held else "none")
	await get_tree().create_timer(Oven.BURN_TIME + 0.5).timeout
	print("[sys] oven on fire: ", oven.on_fire, " anger=", flight.anger, " slot=", oven.slot_item.state if oven.slot_item else "EMPTY", " cook=", oven.cook, " phase=", flight.phase)
	_go(ext)
	ext.grab(a)
	_go(oven)
	var p := 0.0
	for i in 20:
		p = oven.use(a, 0.1)
		if p >= 1.0:
			break
	await get_tree().create_timer(1.0).timeout
	print("[sys] fire out (and stays out): ", not oven.on_fire)
	_go(ext)
	print("[sys] extinguisher returned: ", ext.grab(a))
	_go(oven)
	oven.grab(a)
	print("[sys] took burnt meal: ", a.held.state if a.held else "none")
	var tb: TrashBin = null
	for s in flight.cabin.stations:
		if s is TrashBin:
			tb = s
	_go(tb)
	print("[sys] trashed burnt meal: ", tb.grab(a))
	# spills
	flight.spawn_puddle(Vector3(8, 0, 0))
	print("[sys] puddle under (8,0,0): ", flight.puddle_at(Vector3(8, 0, 0.1)) != null)
	var pz: Puddle = flight.puddles[0]
	for i in 20:
		if pz.use(a, 0.1) >= 1.0:
			break
	print("[sys] puddles left: ", flight.puddles.size())
	# trolley loose in the aisle during turbulence
	var t: Trolley = flight.trolleys[0]
	t.docked = false
	t.global_position = Vector3(flight.cabin.row_x(2), 0, 0)
	var before := t.global_position
	flight.start_turbulence(4.0)
	await get_tree().create_timer(4.5).timeout
	print("[sys] turbulence over: ", not flight.turbulence_on, " trolley drifted: ", before.distance_to(t.global_position))
	# toilet trip then cancel
	var seated := flight.passengers.filter(func(q): return q.state == "seated")
	var pax: Passenger = seated[0]
	pax.stand_for_toilet()
	await get_tree().create_timer(1.5).timeout
	print("[sys] toilet state: ", pax.state)
	# force fail
	flight.add_anger(200.0)
	await get_tree().create_timer(0.5).timeout
	print("[sys] phase after max anger: ", flight.phase)
	await get_tree().create_timer(4.0).timeout
	print("[sys] screen: ", main_screen())
	get_tree().quit()


func main_screen() -> String:
	var main := get_tree().root.get_node_or_null("Main")
	return main.current.get_script().resource_path.get_file() if main and main.current else "none"

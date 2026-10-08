extends Node
## Drives attendant 0 with virtual stick input to test real movement/physics.

var flight: Flight
var a: Attendant
const DEV := "bot0"


func _ready() -> void:
	await get_tree().create_timer(0.5).timeout
	flight = get_parent().current
	a = flight.attendants[0]
	a.device = DEV
	InputHub.virtual[DEV] = {"move": Vector2.ZERO}
	await get_tree().create_timer(2.6).timeout
	var t: Trolley = flight.trolleys[0]
	print("[ctl] start att=", a.global_position, " trolley=", t.global_position)
	await walk_to(t.global_position - Vector3(0.75, 0, 0), 4.0)
	print("[ctl] at handle att=", a.global_position)
	await face(Vector2(1, 0))
	print("[ctl] target=", a.target, " facing=", a.facing)
	await press("grab")
	print("[ctl] pushing=", a.pushing != null, " heading=", t.heading)
	await hold_move(Vector2(1, 0), 3.0)
	print("[ctl] after push trolley=", t.global_position, " aisle=", t.in_aisle_zone(), " att=", a.global_position)
	await hold_move(Vector2(1, 0), 2.0)
	print("[ctl] further trolley=", t.global_position)
	await hold_move(Vector2(-1, 0), 1.0)
	print("[ctl] pulled back trolley=", t.global_position)
	await press("grab")
	print("[ctl] released pushing=", a.pushing != null)
	# walk forward past the trolley (should squeeze)
	await hold_move(Vector2(1, 0), 2.5)
	print("[ctl] walked into trolley att=", a.global_position, " trolley=", t.global_position)
	# walk to galley water dispenser and grab
	var water: Node = null
	for s in flight.cabin.stations:
		if s is Dispenser and s.kind == "water":
			water = s
	await walk_to(water.interact_pos(), 8.0)
	await face(Vector2(water.global_position.x - a.global_position.x, water.global_position.z - a.global_position.z).normalized())
	print("[ctl] at water att=", a.global_position, " target=", a.target)
	await press("grab")
	print("[ctl] held=", a.held.kind if a.held else "none")
	await hold_move(Vector2(0, 0), 0.2)
	await press("dash")
	print("[ctl] done phase=", flight.phase)
	get_tree().quit()


func walk_to(p: Vector3, timeout: float) -> void:
	var t := 0.0
	while t < timeout:
		var d := p - a.global_position
		d.y = 0
		if d.length() < 0.12:
			break
		InputHub.virtual[DEV].move = Vector2(d.x, d.z).normalized() * clampf(d.length() * 2.0, 0.3, 1.0)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	InputHub.virtual[DEV].move = Vector2.ZERO
	await get_tree().physics_frame


func face(dir: Vector2) -> void:
	InputHub.virtual[DEV].move = dir * 0.2
	for i in 6:
		await get_tree().physics_frame
	InputHub.virtual[DEV].move = Vector2.ZERO
	await get_tree().physics_frame


func hold_move(dir: Vector2, dur: float) -> void:
	InputHub.virtual[DEV].move = dir
	await get_tree().create_timer(dur).timeout
	InputHub.virtual[DEV].move = Vector2.ZERO


func press(action: String) -> void:
	InputHub.virtual[DEV][action] = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	InputHub.virtual[DEV][action] = false
	await get_tree().physics_frame
	await get_tree().physics_frame

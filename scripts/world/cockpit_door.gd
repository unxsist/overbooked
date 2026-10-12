class_name CockpitDoor
extends Station
## The cockpit doorway. The captain sometimes wants coffee (deliver with GRAB),
## and the entertainment system rack lives here (hold USE to reboot during an outage).

var wants_coffee := false
var coffee_time := 0.0
var outage := false
var reboot := 0.0
var bubble: Billboard
var pbar: Billboard
const COFFEE_PATIENCE := 32.0


func _ready() -> void:
	super()
	label = "Cockpit"
	interact_offset = Vector3(0, 0, -0.55)
	bubble = Billboard.make(Icons.bubble("captain"))
	bubble.modulate.a = 0.0  # shown as a HUD card instead
	bubble.position = Vector3(0, 1.75, -0.2)
	bubble.visible = false
	add_child(bubble)
	pbar = Billboard.make(Icons.bar(1.0, Color("5ccb6b")))
	pbar.modulate.a = 0.0  # shown as a HUD card instead
	pbar.position = Vector3(0, 1.45, -0.2)
	pbar.visible = false
	add_child(pbar)
	var rack := MeshInstance3D.new()
	var v := Vox.new()
	v.box(0, 0, 0, 3, 12, 3, Color("2a2d35"))
	for y in [2, 5, 8]:
		v.put(1, y, -1, Color("5cff9a"), 2.0).put(2, y + 1, -1, Color("4fb6ff"), 2.0)
	rack.mesh = v.build(Models.S)
	rack.position = Vector3(0.38, 0, 0.05)
	add_child(rack)


func request_coffee() -> void:
	wants_coffee = true
	coffee_time = COFFEE_PATIENCE
	_refresh()
	Audio.play("call_bell", -2.0, 0.0)
	flight.popup(tr("Captain wants coffee!"), global_position + Vector3(0.6, 2.2, 0), Color("ffd76a"))


func start_outage() -> void:
	outage = true
	reboot = 0.0
	_refresh()


func _refresh() -> void:
	bubble.visible = wants_coffee or outage
	pbar.visible = wants_coffee
	if outage:
		bubble.texture = Icons.bubble("screen", Color("ffd7d2"))
	elif wants_coffee:
		bubble.texture = Icons.bubble("captain", Color("d9efff"))


func can_target(att) -> bool:
	return (wants_coffee and att.held and att.held.kind == "coffee") or (outage and att.held == null)


func grab(att) -> bool:
	if wants_coffee and att.held and att.held.kind == "coffee":
		att.release_item().queue_free()
		wants_coffee = false
		Audio.play("knock", -2.0, 0.0)
		var frac := coffee_time / COFFEE_PATIENCE
		flight.add_tips(int(10 + 15 * frac), global_position + Vector3(0.6, 2.0, 0))
		flight.popup(tr("Cheers, crew!"), global_position + Vector3(0.6, 2.4, 0), Color("7fe08a"))
		_refresh()
		return true
	return false


func use(_att, dt: float) -> float:
	if not outage:
		return -1.0
	reboot += dt
	if Engine.get_process_frames() % 30 == 0:
		Audio.play("ui_move", -10.0, 0.3, 0.2)
	if reboot >= 3.5:
		outage = false
		_refresh()
		flight.events.end_outage()
		return 1.0
	return reboot / 3.5


func _process(dt: float) -> void:
	if not wants_coffee or not flight.ticking():
		return
	coffee_time -= dt
	var f := coffee_time / COFFEE_PATIENCE
	pbar.texture = Icons.bar(f, Color("5ccb6b") if f > 0.5 else (Color("f7c843") if f > 0.25 else Color("e8433f")))
	if coffee_time <= 0.0:
		wants_coffee = false
		_refresh()
		Audio.voice("pa_coffee")
		flight.add_anger(6.0)
		flight.popup(tr("The captain is NOT amused"), global_position + Vector3(0.6, 2.2, 0), Color("e8433f"))

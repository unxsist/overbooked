extends Node
## Records a gameplay session: menus driven by virtual controllers, then a full
## flight played by the AI crew. Run with Godot's movie maker:
##   godot --fullscreen --write-movie out.avi --fixed-fps 30 -- --video

var main: Node
var ai: Node


func _ready() -> void:
	main = get_parent()
	main.fade.color.a = 0.0
	Game.progress = {"ams_lhr": 3, "ams_bcn": 3, "lhr_nce": 2, "bcn_jfk": 2}
	Game.best_tips = {"ams_lhr": 352, "ams_bcn": 612, "lhr_nce": 590, "bcn_jfk": 701}
	Game.current_level = 4
	await get_tree().process_frame
	main._show("title")
	await _wait(4.5)
	await _press("bot0", "grab")          # Play
	await _wait(2.0)
	await _press("bot1", "grab")          # second crew joins
	await _wait(0.9)
	await _press("bot2", "grab")          # third crew joins
	await _wait(2.2)
	await _press("bot0", "grab")          # continue to the map
	await _wait(2.0)
	await _wait(1.5)                      # "Spring Break" is the next open route
	await _press("bot0", "grab")          # fly!
	await _wait(1.0)
	var f: Flight = main.current
	ai = load("res://tests/crew_ai.gd").new()
	add_child(ai)
	ai.start(f)
	_stage_fire(f)
	var log_t := 0.0
	while is_instance_valid(f) and not (f.phase in ["done", "failed"]):
		await get_tree().process_frame
		log_t += get_process_delta_time()
		if log_t > 10.0:
			log_t = 0.0
			var tasks: Array = ai.crews.map(func(c): return c.task)
			print("[video] phase=%s t=%.0f tips=%d anger=%.0f served=%d missed=%d tasks=%s" % [f.phase, f.phase_time, f.tips, f.anger, f.served_count, f.failed_count, str(tasks)])
	ai.stop()
	print("[video] END ", f.phase, " tips=", f.tips, " served=", f.served_count, " missed=", f.failed_count)
	while main.current == f:
		await get_tree().process_frame
	await _wait(8.0)
	Game.progress = {}
	Game.best_tips = {}
	Game.save_progress()
	get_tree().quit()


func _stage_fire(f: Flight) -> void:
	# let one forgotten burger burn mid-flight so the crew has to grab the extinguisher
	while is_instance_valid(f) and not (f.phase == "cruise" and f.phase_time > 30.0):
		await get_tree().process_frame
	if not is_instance_valid(f):
		return
	for o in f.cabin.stations:
		if o is Oven and o.slot_item == null:
			o.place(Item.make("meal", "cold"))
			o.cook = 3.0
			return


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _press(dev: String, action: String) -> void:
	InputHub.virtual[dev] = InputHub.virtual.get(dev, {"move": Vector2.ZERO})
	InputHub.virtual[dev][action] = true
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().physics_frame
	InputHub.virtual[dev][action] = false
	await get_tree().process_frame


func _nav(dev: String, dir: Vector2) -> void:
	InputHub.virtual[dev] = InputHub.virtual.get(dev, {"move": Vector2.ZERO})
	InputHub.virtual[dev]["move"] = dir
	await get_tree().process_frame
	await get_tree().process_frame
	InputHub.virtual[dev]["move"] = Vector2.ZERO
	await get_tree().process_frame

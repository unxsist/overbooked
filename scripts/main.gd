extends Node
## Screen manager: title -> join -> map -> flight -> results.

var current: Node = null
var fade: ColorRect
var _busy := false


func _ready() -> void:
	name = "Main"
	var cl := CanvasLayer.new()
	cl.layer = 100
	add_child(cl)
	fade = ColorRect.new()
	fade.color = Color("0b0d18")
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(fade)
	var args := OS.get_cmdline_user_args()
	var sd := _arg_value(args, "--seed", "")
	if sd != "":
		seed(int(sd))
	if args.has("--video"):
		add_child(load("res://tests/video.gd").new())
		return
	if args.has("--night-probe"):
		add_child(load("res://tests/night_probe.gd").new())
		return
	if args.has("--ai-flight"):
		add_child(load("res://tests/ai_flight.gd").new())
		return
	if args.has("--scene-shot"):
		add_child(load("res://tests/scene_shot.gd").new())
		return
	if args.has("--showcase"):
		add_child(load("res://tests/showcase.gd").new())
		return
	if args.has("--test-flight"):
		Game.players = [{"device": "kb0", "color": 0}]
		Game.current_level = int(_arg_value(args, "--level", "0"))
		_show("flight")
		if args.has("--skip-cruise"):
			get_tree().create_timer(0.4).timeout.connect(func(): current.debug_skip_to_cruise())
		if args.has("--phase-shots"):
			add_child(load("res://tests/phase_shots.gd").new())
		if args.has("--systems"):
			add_child(load("res://tests/systems_test.gd").new())
		if args.has("--control-test"):
			add_child(load("res://tests/control_test.gd").new())
		if args.has("--bot"):
			add_child(load("res://tests/bot.gd").new())
			Engine.time_scale = float(_arg_value(args, "--speed", "1"))
	else:
		_show("title")
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 0.0, 0.5)
	# --shots=path_prefix --at=2,5,9  -> saves screenshots then quits (dev tooling)
	var shots := _arg_value(args, "--shots", "")
	if shots != "":
		_take_shots(shots, _arg_value(args, "--at", "3").split(","), _arg_value(args, "--screen", ""))


func _take_shots(prefix: String, times: PackedStringArray, screen: String) -> void:
	if screen != "":
		await get_tree().create_timer(0.1).timeout
		_show(screen)
	var elapsed := 0.0
	for i in times.size():
		var at := float(times[i])
		await get_tree().create_timer(at - elapsed).timeout
		elapsed = at
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s_%02d.png" % [prefix, i])
		print("shot ", prefix, " ", i)
	get_tree().quit()


func _arg_value(args: PackedStringArray, key: String, def: String) -> String:
	for a in args:
		if a.begins_with(key + "="):
			return a.substr(key.length() + 1)
	return def


func goto(screen: String) -> void:
	if _busy:
		return
	_busy = true
	get_tree().paused = false
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.3)
	tw.tween_callback(func():
		_show(screen)
		_busy = false)
	tw.tween_property(fade, "color:a", 0.0, 0.4)


func _show(screen: String) -> void:
	if OS.get_cmdline_user_args().has("--trace"):
		print("[trace] show ", screen)
	if current:
		current.queue_free()
		current = null
	match screen:
		"title":
			current = TitleScreen.new()
		"join":
			current = JoinScreen.new()
		"map":
			current = MapScreen.new()
		"flight":
			var f := Flight.new()
			f.finished.connect(func(_r): goto("results"))
			current = f
		"results":
			current = ResultsScreen.new()
		"settings":
			current = SettingsScreen.new()
	if current is Control:
		current.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(current)

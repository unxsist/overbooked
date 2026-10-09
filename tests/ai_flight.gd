extends Node
## Balance check: a full flight played by the AI crew with real (virtual) controls.
## Run: godot -- --ai-flight --level=4 --players=2 [--speed=2]

var main: Node


func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return a.substr(key.length() + 1)
	return def


func _ready() -> void:
	main = get_parent()
	main.fade.color.a = 0.0
	await get_tree().process_frame
	var players := int(_arg("--players", "2"))
	Game.current_level = int(_arg("--level", "1"))
	Game.players = []
	for i in players:
		Game.players.append({"device": "bot%d" % i, "color": i})
	main._show("flight")
	var f: Flight = main.current
	Engine.time_scale = float(_arg("--speed", "1"))
	var ai: Node = load("res://tests/crew_ai.gd").new()
	add_child(ai)
	ai.start(f)
	var log_t := 0.0
	while is_instance_valid(f) and not (f.phase in ["done", "failed"]):
		await get_tree().process_frame
		log_t += get_process_delta_time()
		if log_t > float(_arg("--log-every", "15")):
			log_t = 0.0
			var open := f.passengers.filter(func(p): return not p.request.is_empty()).size()
			print("[ai] phase=%s t=%.0f tips=%d anger=%.0f served=%d missed=%d open=%d tasks=%s" % [f.phase, f.phase_time, f.tips, f.anger, f.served_count, f.failed_count, open, str(ai.crews.map(func(c): return c.task))])
			if OS.get_cmdline_user_args().has("--ai-shots"):
				DirAccess.make_dir_recursive_absolute("res://video_tmp/ai")
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("res://video_tmp/ai/%s_%03d.png" % [f.phase, int(f.phase_time)])
	ai.stop()
	print("[ai] RESULT level=%d players=%d phase=%s tips=%d served=%d missed=%d anger=%.0f stars=%s" % [
		Game.current_level, players, f.phase, f.tips, f.served_count, f.failed_count, f.anger, str(Game.last_result.get("stars", -1))])
	print("[ai] thresholds ", Game.last_result.get("thresholds", []), " breakdown ", Game.last_result.get("breakdown", []))
	get_tree().quit()

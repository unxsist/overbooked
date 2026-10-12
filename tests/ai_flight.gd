extends Node
## Balance check: a full flight played by the AI crew with real (virtual) controls.
## Run: godot -- --ai-flight --level=4 --players=2 [--speed=2]
## Real AI crew members (as added on the check-in screen) next to idle humans:
##   godot -- --ai-flight --level=1 --players=2 --humans=1 --real-ai --skill=pro
## (--humans=N: the first N seats are humans who never touch the controls, unless
##  --human-bots plays them with a separate bot brain that shares no claims with the AI)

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
	var humans := int(_arg("--humans", "0"))
	var real_ai := OS.get_cmdline_user_args().has("--real-ai")
	for i in players:
		if i < humans:
			Game.players.append({"device": ["kb0", "kb1", "pad0", "pad1"][i], "color": i})
		elif real_ai:
			Game.add_ai_player(_arg("--skill", "pro"))
		else:
			Game.players.append({"device": "bot%d" % i, "color": i})
	if _arg("--mode", "") != "":
		Modes.prepare(_arg("--mode", ""))  # --mode=endless|daily
	main._show("flight")
	var f: Flight = main.current
	Engine.time_scale = float(_arg("--speed", "1"))
	var ai: CrewAI = Game.get_node_or_null("CrewAI")  # started by Game.flight_started
	if humans > 0 and OS.get_cmdline_user_args().has("--human-bots"):
		# stand-in humans: an independent bot brain that doesn't share claims with the AI crew
		var hb := CrewAI.new()
		hb.polite = false  # plays like a human who never waits for the AI
		add_child(hb)
		hb.start(f, f.attendants.slice(0, humans), _arg("--human-skill", "pro"))
	if not real_ai:
		ai = CrewAI.new()
		add_child(ai)
		ai.start(f, f.attendants.slice(humans), _arg("--skill", "ace"))
	if OS.get_cmdline_user_args().has("--stage-fire"):
		_stage_fire(f)
	var log_t := 0.0
	var leave_at := float(_arg("--leave-at", "-1"))  # leave mid-flight via the route map (cleanup check)
	if leave_at > 0.0:
		await get_tree().create_timer(leave_at).timeout
		main.goto("map")
		await get_tree().create_timer(2.0).timeout
		print("[ai] RESULT left mid-flight; CrewAI nodes left: ", Game.get_children().filter(func(n): return n is CrewAI).size(),
			" ai devices: ", InputHub.virtual.keys().filter(func(d): return str(d).begins_with("ai")))
		get_tree().quit()
		return
	while is_instance_valid(f) and not (f.phase in ["done", "failed"]):
		await get_tree().process_frame
		log_t += get_process_delta_time()
		if log_t > float(_arg("--log-every", "15")):
			log_t = 0.0
			var open := f.passengers.filter(func(p): return not p.request.is_empty()).size()
			if OS.get_cmdline_user_args().has("--ai-debug"):
				print("[ai] open: ", f.passengers.filter(func(p): return not p.request.is_empty()).map(func(p): return "%s:%s:%.0f" % [p.request.type, p.state, p.request.time]),
					" loos: ", f.cabin.toilets.map(func(t): return "%s%s" % ["dirty" if t.dirty else "ok", "+occ" if t.occupant else ""]), " queue=", f.toilet_queue.size())
			print("[ai] phase=%s t=%.0f tips=%d anger=%.0f served=%d missed=%d open=%d tasks=%s" % [f.phase, f.phase_time, f.tips, f.anger, f.served_count, f.failed_count, open, str(ai.crews.map(func(c): return c.task)) if is_instance_valid(ai) else "-"])
			if OS.get_cmdline_user_args().has("--ai-shots"):
				DirAccess.make_dir_recursive_absolute("res://video_tmp/ai")
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("res://video_tmp/ai/%s_%03d.png" % [f.phase, int(f.phase_time)])
	if is_instance_valid(ai):
		ai.stop()
	print("[ai] RESULT level=%d players=%d phase=%s tips=%d served=%d missed=%d anger=%.0f stars=%s" % [
		Game.current_level, players, f.phase, f.tips, f.served_count, f.failed_count, f.anger, str(Game.last_result.get("stars", -1))])
	print("[ai] thresholds ", Game.last_result.get("thresholds", []), " breakdown ", Game.last_result.get("breakdown", []))
	get_tree().quit()


## --stage-fire: a forgotten burger catches fire 10 s into cruise.
func _stage_fire(f: Flight) -> void:
	while is_instance_valid(f) and not (f.phase == "cruise" and f.phase_time > 10.0):
		await get_tree().process_frame
	if not is_instance_valid(f):
		return
	for o in f.cabin.stations:
		if o is Oven and o.slot_item == null:
			o.place(Item.make("meal", "cold"))
			o.cook = Oven.BURN_TIME - 0.2
			print("[ai] staged a fire at ", o.global_position)
			return

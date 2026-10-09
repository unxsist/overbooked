extends Node
## Stages key moments of real gameplay and saves full-resolution screenshots.
## Run: godot --fullscreen -- --showcase

const OUT := "res://video_tmp/show"
var main: Node
var n := 0


func _ready() -> void:
	main = get_parent()
	main.fade.color.a = 0.0
	DirAccess.make_dir_recursive_absolute(OUT)
	await get_tree().process_frame
	await _run()
	Game.progress = {}
	Game.best_tips = {}
	Game.save_progress()
	get_tree().quit()


func _wait(t: float) -> void:
	await get_tree().create_timer(t, true, false, true).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	n += 1
	var path := "%s/%02d_%s.png" % [OUT, n, name]
	img.save_png(path)
	print("[show] ", path, " ", img.get_size())


func _players(k: int) -> void:
	Game.players = []
	for i in k:
		Game.players.append({"device": ["kb0", "kb1", "pad0", "pad1"][i], "color": i})


func _flight(level: int, players: int, cruise := true) -> Flight:
	Game.current_level = level
	_players(players)
	main._show("flight")
	var f: Flight = main.current
	if cruise:
		await _wait(0.3)
		f.debug_skip_to_cruise()
	return f


func _place(a: Attendant, pos: Vector3, facing: Vector3) -> void:
	a.global_position = pos
	a.facing = facing.normalized()
	a.rig.rotation.y = atan2(-a.facing.x, -a.facing.z)


func _requests(f: Flight, count: int, types: Array) -> void:
	var seated := f.passengers.filter(func(p): return p.state == "seated" and p.request.is_empty())
	seated.shuffle()
	for i in mini(count, seated.size()):
		seated[i].set_request(types[i % types.size()])
		seated[i].request.time *= randf_range(0.3, 1.0)


func _trolley_in_aisle(f: Flight, a: Attendant, row: int) -> void:
	var t: Trolley = f.trolleys[0]
	a.global_position = t.global_position - Vector3(0.7, 0, 0)
	t.grab(a)
	t.heading = Vector3(1, 0, 0)
	t._apply_heading()
	t.global_position = Vector3(f.cabin.row_x(row), 0, 0)
	t._snap_pusher()


func _run() -> void:
	# progress so the map shows a campaign in flight
	Game.progress = {"ams_lhr": 3, "ams_bcn": 3, "lhr_nce": 2, "bcn_jfk": 2, "jfk_mia": 1}
	Game.best_tips = {"ams_lhr": 352, "ams_bcn": 612, "lhr_nce": 590, "bcn_jfk": 701, "jfk_mia": 520}

	main._show("title")
	await _wait(3.0)
	await _shot("title")

	_players(4)
	main._show("join")
	await _wait(2.5)
	await _shot("crew_checkin")

	Game.current_level = 5
	main._show("map")
	await _wait(3.5)
	await _shot("route_map")

	# Spring Break: boarding at a tropical gate
	var f := await _flight(4, 3, false)
	Engine.time_scale = 2.0
	await _wait(16.0)
	Engine.time_scale = 1.0
	await _shot("spring_break_boarding")

	# Spring Break cruise: beach balls, wine guy, trolley
	f = await _flight(4, 3)
	await _wait(2.5)
	for i in 2:
		f.events._ball_t = 0.0
		f.events.update_cruise(0.01)
	_trolley_in_aisle(f, f.attendants[0], 6)
	_requests(f, 9, ["coffee", "meal", "snack", "water", "call", "meal", "trash", "wine"])
	f.attendants[1].hold_item(Item.make("meal", "hot"))
	_place(f.attendants[1], Vector3(f.cabin.row_x(2), 0, 0), Vector3(1, 0, 0))
	await _wait(2.5)
	await _shot("spring_break_party")

	# Riviera Club at sunset: VIPs, proposal
	f = await _flight(2, 2)
	await _wait(2.5)
	f.events._start_small("proposal")
	_requests(f, 7, ["wine", "coffee", "meal", "blanket", "snack", "call"])
	f.attendants[0].hold_item(Item.make("wine"))
	_place(f.attendants[0], Vector3(f.cabin.row_x(1), 0, 0), Vector3(1, 0, 0))
	await _wait(2.5)
	await _shot("riviera_sunset_vip")

	# Island Hopper: tilt + chicken
	f = await _flight(5, 2)
	await _wait(2.0)
	f.events._start_big("chicken")
	f._gust = 0.18
	_requests(f, 5, ["water", "coffee", "snack", "blanket"])
	await _wait(2.5)
	await _shot("island_hopper_chicken")

	# Red-eye storm with outage
	f = await _flight(3, 4)
	await _wait(2.0)
	f.events._start_big("wifi")
	f.atmo._lightning_t = 0.0
	await _wait(0.25)
	await _shot("redeye_storm_outage")

	# Northern lights
	f = await _flight(7, 2)
	await _wait(2.0)
	f.events._start_big("aurora")
	await _wait(5.0)
	await _shot("northern_lights")

	# Private jet
	f = await _flight(6, 2)
	await _wait(2.0)
	_requests(f, 6, ["wine", "coffee", "meal", "ring", "blanket"])
	await _wait(2.0)
	await _shot("high_roller_jet")

	# pushback with tug at a city gate
	f = await _flight(1, 2, false)
	await _wait(0.3)
	for p in f._spawn_queue:
		p.bag = false
	f.debug_skip_to_cruise()
	await _wait(0.1)
	f.airport.visible = true
	f.cabin.clouds.visible = false
	f.cabin.terrain.visible = false
	f._set_phase("taxi")
	await _wait(6.0)
	await _shot("pushback")

	# results
	Game.current_level = 4
	Game.last_result = {"failed": false, "tips": 1110, "stars": 3, "thresholds": [460, 740, 1020], "served": 48,
		"missed": 2, "anger": 12.0, "level_id": "jfk_mia", "first_clear": true,
		"breakdown": [["Service tips", 520], ["VIP service", 96], ["Combo bonus", 141], ["Extras & events", 180],
			["Goodbye tips", 34], ["Happy cabin bonus", 70], ["Flawless service", 0], ["Crew seated for landing", 25]]}
	main._show("results")
	await _wait(8.0)
	await _shot("results")

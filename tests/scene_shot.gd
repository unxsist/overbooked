extends Node
## Dev: stage a busy cruise moment and save screenshots (UI / art checks).
## Run: godot -- --scene-shot --level=4 --out=video_tmp/s/scene [--players=2] [--phase=cruise|boarding|taxi]

var main: Node


func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return a.substr(key.length() + 1)
	return def


func _ready() -> void:
	main = get_parent()
	await get_tree().process_frame
	var out := _arg("--out", "video_tmp/s/scene")
	var lvl := int(_arg("--level", "4"))
	var players := int(_arg("--players", "2"))
	var phase := _arg("--phase", "cruise")
	Game.current_level = lvl
	Game.players = []
	for i in players:
		Game.players.append({"device": ["kb0", "kb1", "pad0", "pad1"][i], "color": i})
	main._show("flight")
	var f: Flight = main.current
	main.fade.color.a = 0.0
	if phase == "boarding":
		Engine.time_scale = 3.0
		await _wait(16.0)
		Engine.time_scale = 1.0
		await _shot(out + "_0.png")
		await _wait(1.5)
		await _shot(out + "_1.png")
		get_tree().quit()
		return
	await _wait(0.3)
	f.debug_skip_to_cruise()
	if phase == "taxi":
		f._set_phase("taxi")
		f.airport.visible = true
		f.cabin.clouds.visible = false
		f.cabin.terrain.visible = false
		await _wait(9.0)
		await _shot(out + "_0.png")
		await _wait(4.0)
		await _shot(out + "_1.png")
		get_tree().quit()
		return
	await _wait(1.0)
	var seated := f.passengers.filter(func(p): return p.state == "seated" and p.request.is_empty())
	seated.shuffle()
	var types := ["coffee", "meal", "water", "call", "snack", "blanket", "trash", "baby", "wine"]
	for i in mini(9, seated.size()):
		seated[i].set_request(types[i % types.size()])
		seated[i].request.time *= randf_range(0.2, 1.0)
	# crew 0 carries a coffee to a row that wants one; crew 1 stands at a call bell
	var a0: Attendant = f.attendants[0]
	a0.hold_item(Item.make("coffee"))
	var cof: Passenger = seated[0]
	a0.global_position = Vector3(cof.seat.pos.x - 0.1, 0, 0.0)
	a0.facing = Vector3(0, 0, signf(cof.seat.pos.z))
	if f.attendants.size() > 1:
		var a1: Attendant = f.attendants[1]
		var cb: Passenger = seated[3]
		a1.global_position = Vector3(cb.seat.pos.x + 0.1, 0, 0.0)
		a1.facing = Vector3(0, 0, signf(cb.seat.pos.z))
	await _wait(1.2)
	await _shot(out + "_0.png")
	await _wait(2.0)
	await _shot(out + "_1.png")
	get_tree().quit()


func _wait(t: float) -> void:
	await get_tree().create_timer(t, true, false, true).timeout


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("shot ", path)

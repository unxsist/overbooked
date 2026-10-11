extends Node
## Dev: stage a busy cruise moment and save screenshots (UI / art checks).
## Run: godot -- --scene-shot --level=4 --out=video_tmp/s/scene [--players=2] [--phase=cruise|boarding|taxi]

var main: Node
var _world: SubViewport = null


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
	if OS.get_cmdline_user_args().has("--world-shot"):
		# render the world at a fixed 960x540 (= 1920x1080 at pixel scale 2), whatever the window size
		_world = f.viewport
		f.container.stretch = false
		f.viewport.size = Vector2i(960, 540)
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
	if OS.get_cmdline_user_args().has("--pause-settings"):
		# pause, open Settings from the pause menu, flip a few graphics options live
		f.hud.toggle_pause()
		f.hud.pause_sel = 1
		InputHub.virtual["bot9"] = {"grab": true, "move": Vector2.ZERO}
		await get_tree().process_frame
		await get_tree().process_frame
		InputHub.virtual["bot9"] = {"move": Vector2.ZERO}
		await _wait(1.0)
		await _shot(out + "_pause_settings.png")
		Game.set_setting("pixel", 3)
		Game.set_setting("outline", false)
		Game.set_setting("hud_scale", 1.3)
		await _wait(0.6)
		await _shot(out + "_live.png")
		Game.settings = Game.DEFAULT_SETTINGS.duplicate(true)
		get_tree().quit()
		return
	var fx := _arg("--fx", "")
	if fx != "":
		await _stage_fx(f, fx, out)
		get_tree().quit()
		return
	await _shot(out + "_0.png")
	await _wait(2.0)
	await _shot(out + "_1.png")
	get_tree().quit()


## --fx=storm|turb|cheer|slip|land : trigger a juice moment and grab a short burst of shots.
func _stage_fx(f: Flight, fx: String, out: String) -> void:
	match fx:
		"storm":
			f.atmo.strike(true)
			if OS.get_cmdline_user_args().has("--debug-bolt"):
				for z in [-12.0, -16.0, -24.0, -30.0]:
					for y in [5.0, 0.0, -5.0, -10.0, -20.0]:
						print("bolt z=%s y=%s -> %s" % [z, y, f.camera.unproject_position(Vector3(8, y, z))])
		"turb":
			f.start_turbulence(30.0)
			await _wait(1.6)
			f.juice.bump(1.0)
		"cheer":
			f.combo = 4
			f.juice.ripple(f.cabin.center(), 99.0, "cheer", 10.0, 0.8, 99, 2)
		"slip":
			var a: Attendant = f.attendants[0]
			a._pratfall()
			if f.attendants.size() > 1:
				var b: Attendant = f.attendants[1]
				b.rig.pratfall(-1.15, 0.85)
				b.rig.dizzy(1.0)
		"land":
			f.juice._on_segment("approach")
		"fail":
			var p: Passenger = f.passengers.filter(func(q): return q.state == "seated").pick_random()
			f.juice.on_failed(p)
	var dt := float(_arg("--fx-dt", "0.12"))
	for i in int(_arg("--fx-n", "6")):
		await _shot(out + "_fx%d.png" % i)
		await _wait(dt)


func _wait(t: float) -> void:
	await get_tree().create_timer(t, true, false, true).timeout


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var vp: Viewport = _world if _world else get_viewport()
	vp.get_texture().get_image().save_png(path)
	print("shot ", path)

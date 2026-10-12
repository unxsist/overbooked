extends Node
## Dev: stage a season-2 mechanic and save screenshots.
## Run: godot -- --mech-shot --what=dutyfree [--players=2] [--out=video_tmp/content/dutyfree]
## what: dutyfree | passport | unruly | pilot | celebrity | emergency | evac | royals | toddlers |
##       team | boss_toddlers | boss_royals | boss_team | map

var main: Node
const LEVEL := {"dutyfree": 9, "passport": 10, "unruly": 11, "pilot": 12, "toddlers": 13, "boss_toddlers": 13,
	"celebrity": 14, "royals": 15, "boss_royals": 15, "emergency": 16, "evac": 16, "team": 17, "boss_team": 17}


func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return a.substr(key.length() + 1)
	return def


func _ready() -> void:
	main = get_parent()
	await get_tree().process_frame
	var what := _arg("--what", "dutyfree")
	if what == "loadcheck":
		for fn in DirAccess.get_files_at("res://scripts/flight/mechanics"):
			if fn.ends_with(".gd"):
				var sc: GDScript = load("res://scripts/flight/mechanics/" + fn)
				print("[load] ", fn, " ", sc != null and sc.can_instantiate())
		get_tree().quit()
		return
	var out := _arg("--out", "video_tmp/content/" + what)
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	# render at a fixed 1600x900 whatever size the (tiled) window has
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	get_window().content_scale_size = Vector2i(int(_arg("--w", "1600")), int(_arg("--h", "900")))
	await get_tree().process_frame
	var players := int(_arg("--players", "2"))
	Game.players = []
	for i in players:
		Game.players.append({"device": "bot%d" % i, "color": i})
		InputHub.virtual["bot%d" % i] = {"move": Vector2.ZERO}
	if what.begins_with("map"):
		Game.current_level = int(_arg("--level", "9"))
		main._show("map")
		main.fade.color.a = 0.0
		await _wait(3.5)
		await _shot(out + "_0.png")
		if main.current.has_method("_switch_season"):
			main.current._switch_season(-1)
			await _wait(2.5)
			await _shot(out + "_1.png")
		get_tree().quit()
		return
	Game.current_level = LEVEL.get(what, 9)
	main._show("flight")
	var f: Flight = main.current
	main.fade.color.a = 0.0
	if what.begins_with("boss_"):
		await _wait(1.6)
		await _shot(out + "_0.png")
		get_tree().quit()
		return
	if what == "passport":
		Engine.time_scale = 3.0
		var pm: Node = f.mech.get_module("passports")
		var t := 0.0
		while pm.waiters.is_empty() and t < 40.0:
			await _wait(0.2)
			t += 0.2
		await _wait(1.0)
		Engine.time_scale = 1.0
		var w: Passenger = pm.waiters[0] if not pm.waiters.is_empty() else null
		if w:
			var a0: Attendant = f.attendants[0]
			var it: Item = pm._items.get(w)
			if it and it.get_parent() is FloorSpot:
				a0.global_position = it.global_position + Vector3(-0.5, 0, 0.3)
			elif it and it.get_parent() is SeatRow:
				a0.global_position = Vector3(it.global_position.x, 0, 0.0)
		await _wait(0.5)
		await _shot(out + "_0.png")
		await _wait(1.5)
		await _shot(out + "_1.png")
		get_tree().quit()
		return
	await _wait(0.3)
	f.debug_skip_to_cruise()
	await _wait(1.0)
	var a0: Attendant = f.attendants[0]
	var a1: Attendant = f.attendants[1] if f.attendants.size() > 1 else null
	match what:
		"dutyfree":
			var df: Node = f.mech.get_module("dutyfree")
			for i in 3:
				df._new_shopper()
			var cart: Node = df.cart
			a0.global_position = cart.interact_pos() + Vector3(0, 0, -0.35)
			a0.facing = Vector3(0, 0, 1)
			a0.hold_item(Item.make("perfume"))
			var shopper: Passenger = df.open_requests()[0]
			# a haggle in progress for crew 1
			shopper.fulfill(shopper.request.type)
			if a1:
				a1.global_position = Vector3(shopper.seat.pos.x + 0.05, 0, 0)
				a1.facing = Vector3(0, 0, signf(shopper.seat.pos.z))
				await _wait(0.4)
				InputHub.virtual["bot1"]["use"] = true
				await _wait(1.55)
		"unruly":
			var um: Node = f.mech.get_module("unruly")
			var p: Passenger = um._start(true)
			await _wait(1.0)
			um._escalate(p)
			await _wait(2.5)
			a0.global_position = p.global_position + Vector3(-0.55, 0, 0)
			a0.facing = Vector3(1, 0, 0)
			if a1:
				a1.global_position = p.global_position + Vector3(0.55, 0, 0)
				a1.facing = Vector3(-1, 0, 0)
			await _wait(0.3)
			InputHub.virtual["bot0"]["use"] = true
			InputHub.virtual["bot1"]["use"] = true
			await _wait(1.2)
		"pilot":
			var pb: Node = f.mech.get_module("pilot")
			pb.start_big("pilot")
			a0.global_position = pb.guard_pos
			for k in 10:
				await _wait(0.5)
				if pb.captain:
					print("[pilot] stage=%s pos=%s blocked=%.1f vis=%s" % [pb.stage, pb.captain.global_position, pb.captain.blocked_time, pb.captain.visible])
		"celebrity":
			var cm: Node = f.mech.get_module("celebrity")
			for i in 4:
				cm._new_fan()
			await _wait(4.0)
			if a0 and not cm.fans.is_empty():
				a0.global_position = cm.fans[0].global_position + Vector3(0.6, 0, 0)
				a0.facing = Vector3(-1, 0, 0)
		"emergency", "evac":
			var em: Node = f.mech.get_module("emergency")
			em.start_big("emergency")
			await _wait(3.0)
			if what == "evac":
				Engine.time_scale = 4.0
				em._left = 0.5
				var t2 := 0.0
				while f.phase != "deplane" and t2 < 60.0:
					await _wait(0.25)
					t2 += 0.25
					for a in f.attendants:
						if f.seat_phase() and not a.strapped:
							a.global_position = f.cabin.jump_seats[a.index % 4]
				Engine.time_scale = 1.0
				await _wait(0.5)
				f.cabin.door.progress = 1.0
				f.cabin.door.use(a0, 0.1)
				await _wait(2.5)
		"royals":
			var rm: Node = f.mech.get_module("royals")
			rm._release_corgi()
			for r in rm.royals:
				if is_instance_valid(r) and r.request.is_empty() and r != rm.queen():
					r.set_request(["coffee", "wine", "snack"].pick_random())
			await _wait(2.5)
		"toddlers":
			var tm: Node = f.mech.get_module("toddlers")
			tm.start_big("naptime")
			await _wait(1.5)
			a0.global_position = tm.mic.interact_pos() + Vector3(-0.3, 0, 0)
			a0.facing = Vector3(1, 0, 0)
			await _wait(0.3)
			InputHub.virtual["bot0"]["use"] = true
			await _wait(1.5)
		"team":
			var team: Node = f.mech.get_module("team")
			team._start_chant()
			team._new_trophy_request()
			await _wait(1.5)
	await _shot(out + "_0.png")
	await _wait(1.0)
	await _shot(out + "_1.png")
	get_tree().quit()


func _wait(t: float) -> void:
	await get_tree().create_timer(t, true, false, true).timeout


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("shot ", path)

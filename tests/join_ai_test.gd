extends Node
## Crew check-in with AI crew, driven by real keyboard events (no gamepad):
## one human on WASD adds AI crew, changes their skill, moves the cursor and removes one.
## Run: godot -- --join-ai-test [--out=video_tmp/join_ai]

var main: Node
var out := "res://video_tmp/join_ai"
var fails := 0


func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return a.substr(key.length() + 1)
	return def


func _ready() -> void:
	main = get_parent()
	out = _arg("--out", out)
	DirAccess.make_dir_recursive_absolute(out)
	main.fade.color.a = 0.0
	await get_tree().process_frame
	Game.players = []
	Game.add_player("kb0")
	main._show("join")
	await _wait(1.2)
	await _shot("01_solo")
	await _key(KEY_E)  # add AI crew to the open seat
	await _wait(0.6)
	_check(Game.players.size() == 2 and Game.players[1].get("ai", false), "E adds an AI crew member")
	_check(Game.players[1].get("skill", "") == "pro", "default skill is Pro")
	await _key(KEY_W)  # skill up
	await _wait(0.3)
	_check(Game.players[1].get("skill", "") == "ace", "W raises the skill to Ace")
	await _wait(0.8)
	await _shot("02_ai_ace")
	await _key(KEY_D)  # cursor to the next open seat
	await _key(KEY_E)  # second AI
	await _wait(0.3)
	_check(Game.players.size() == 3 and Game.players[2].get("ai", false), "D then E adds a second AI")
	await _key(KEY_S)  # ace -> pro (new ones copy the last skill)
	await _key(KEY_S)  # pro -> rookie
	await _wait(0.3)
	_check(Game.players[2].get("skill", "") == "rookie", "S lowers the skill to Rookie")
	await _key(KEY_D)  # to the open seat
	await _wait(0.8)
	await _shot("03_two_ai")
	await _key(KEY_A)
	await _key(KEY_A)  # back to the first AI
	await _key(KEY_E)  # remove it
	await _wait(0.3)
	_check(Game.players.size() == 2 and Game.players[1].get("skill", "") == "rookie", "A A E removes the first AI")
	# mouse: click an open seat, a skill chip, then the remove button
	var js: JoinScreen = main.current
	await _click(js.slots[2].get_global_rect().get_center())
	await _wait(0.3)
	_check(Game.players.size() == 3 and Game.players[2].get("ai", false), "clicking an open seat adds an AI")
	await _click(_find_label(js.slots[2], "ACE").get_global_rect().get_center())
	await _wait(0.3)
	_check(Game.players[2].get("skill", "") == "ace", "clicking the ACE chip sets the skill")
	await _click(_find_label(js.slots[2], "X").get_global_rect().get_center())
	await _wait(0.3)
	_check(Game.players.size() == 2, "clicking X removes the AI")
	# the human leaves: the AI crew can't fly alone, back to the title
	var any_ai := InputHub.devices().any(func(d): return d.begins_with("ai"))
	_check(not any_ai, "no AI virtual devices on the check-in screen")
	await _key(KEY_SPACE)  # continue to the map
	await _wait(1.2)
	_check(main.current is Node and main.current.get_script() != JoinScreen, "SPACE continues with an AI crew member")
	print("[join] RESULT fails=%d players=%s" % [fails, str(Game.players)])
	get_tree().quit()


func _check(ok: bool, what: String) -> void:
	print("[join] %s: %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		fails += 1


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _key(code: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		for i in 3:
			await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])


func _click(canvas_pos: Vector2) -> void:
	var pos: Vector2 = get_viewport().get_final_transform() * canvas_pos  # content scale -> window pixels
	var m := InputEventMouseMotion.new()
	m.position = pos
	m.global_position = pos
	Input.parse_input_event(m)
	await get_tree().process_frame
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = pos
		e.global_position = pos
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
	await get_tree().process_frame


func _find_label(n: Node, text: String) -> Control:
	for c in n.get_children():
		if c is Label and c.text == text:
			return c
		var r := _find_label(c, text)
		if r:
			return r
	return null

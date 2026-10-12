extends Node
## Unified per-device input for local co-op.
## Devices: "kb0" (WASD), "kb1" (arrows), "pad0".."pad7" (gamepads).
## Actions: grab, use, dash, pause, back.

const ACTIONS := ["grab", "use", "dash", "pause", "back"]
const DEADZONE := 0.28

## Keyboard layouts use physical key positions and avoid keys missing on laptop / Mac
## keyboards (no right Ctrl, no numpad needed). Two players can share one keyboard:
## kb0 = left hand on WASD, kb1 = right hand on the arrows (or IJKL) + left hand on , . /
const KB_LAYOUTS := {
	"kb0": {
		"up": [[KEY_W, 0]], "down": [[KEY_S, 0]], "left": [[KEY_A, 0]], "right": [[KEY_D, 0]],
		"grab": [[KEY_SPACE, 0]],
		"use": [[KEY_E, 0], [KEY_F, 0]],
		"dash": [[KEY_SHIFT, KEY_LOCATION_LEFT], [KEY_C, 0]],
		"pause": [[KEY_ESCAPE, 0]],
		"back": [[KEY_ESCAPE, 0], [KEY_Q, 0]],
	},
	"kb1": {
		"up": [[KEY_UP, 0], [KEY_I, 0]], "down": [[KEY_DOWN, 0], [KEY_K, 0]],
		"left": [[KEY_LEFT, 0], [KEY_J, 0]], "right": [[KEY_RIGHT, 0], [KEY_L, 0]],
		"grab": [[KEY_PERIOD, 0], [KEY_ENTER, 0], [KEY_KP_ENTER, 0], [KEY_KP_0, 0]],
		"use": [[KEY_SLASH, 0], [KEY_SHIFT, KEY_LOCATION_RIGHT], [KEY_KP_1, 0]],
		"dash": [[KEY_COMMA, 0], [KEY_CTRL, KEY_LOCATION_RIGHT], [KEY_KP_2, 0]],
		"pause": [[KEY_BACKSPACE, 0], [KEY_P, 0]],
		"back": [[KEY_BACKSPACE, 0]],
	},
}

const PAD_BUTTONS := {
	"grab": [JOY_BUTTON_A],
	"use": [JOY_BUTTON_X],
	"dash": [JOY_BUTTON_B, JOY_BUTTON_RIGHT_SHOULDER],
	"pause": [JOY_BUTTON_START],
	"back": [JOY_BUTTON_B],
}

## Key states keyed by "keycode:location". Unspecified-location keys store both.
var _keys := {}
var _cur := {}   # device -> {action: bool} (render-frame edges)
var _prev := {}
var _pcur := {}  # physics-tick edges
var _pprev := {}
var _move := {}  # device -> Vector2
var _move_prev := {}
var _move_nav := {}  # move as seen by render frames (menu navigation edges)
## Virtual input injected by tests/bots: device -> {action: bool, "move": Vector2}
var virtual := {}


func _ready() -> void:
	process_priority = -1000
	process_physics_priority = -1000
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		var loc: int = event.location
		if loc == KEY_LOCATION_UNSPECIFIED and code in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]:
			loc = KEY_LOCATION_LEFT  # platforms that don't report a side: assume the common left key
		_keys["%d:%d" % [code, loc]] = event.pressed
		_keys["%d:0" % code] = event.pressed or _any_location_pressed(code, loc)


func _any_location_pressed(code: int, except_loc: int) -> bool:
	for loc in [KEY_LOCATION_LEFT, KEY_LOCATION_RIGHT]:
		if loc != except_loc and _keys.get("%d:%d" % [code, loc], false):
			return true
	return false


func _key(code: int, loc: int) -> bool:
	return _keys.get("%d:%d" % [code, loc], false)


func devices() -> Array:
	var out := ["kb0", "kb1"]
	for j in Input.get_connected_joypads():
		out.append("pad%d" % j)
	for d in virtual.keys():
		if not out.has(d):
			out.append(d)
	return out


func _process(_dt: float) -> void:
	_poll(false)


func _physics_process(_dt: float) -> void:
	_poll(true)


## Input edges are tracked separately for render frames and physics ticks so
## presses are never lost or doubled regardless of frame rate.
func _poll(physics: bool) -> void:
	var cur: Dictionary = _pcur if physics else _cur
	var prev: Dictionary = _pprev if physics else _prev
	for d in devices():
		prev[d] = cur.get(d, {})
		if not physics:
			_move_prev[d] = _move_nav.get(d, Vector2.ZERO)
		var st := {}
		var mv := Vector2.ZERO
		if virtual.has(d):
			var v: Dictionary = virtual[d]
			for a in ACTIONS:
				st[a] = v.get(a, false)
			mv = v.get("move", Vector2.ZERO)
		elif d.begins_with("kb"):
			var lay: Dictionary = layout(d)
			for a in ACTIONS:
				st[a] = _any(lay[a])
			mv = Vector2(
				float(_any(lay["right"])) - float(_any(lay["left"])),
				float(_any(lay["down"])) - float(_any(lay["up"])))
		else:
			var j := int(d.substr(3))
			for a in ACTIONS:
				var on := false
				for b in PAD_BUTTONS[a]:
					on = on or Input.is_joy_button_pressed(j, b)
				st[a] = on
			mv = Vector2(Input.get_joy_axis(j, JOY_AXIS_LEFT_X), Input.get_joy_axis(j, JOY_AXIS_LEFT_Y))
			if mv.length() < DEADZONE:
				mv = Vector2.ZERO
			var dp := Vector2(
				float(Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_LEFT)),
				float(Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_UP)))
			if dp != Vector2.ZERO:
				mv = dp
		if mv.length() > 1.0:
			mv = mv.normalized()
		cur[d] = st
		_move[d] = mv
		if not physics:
			_move_nav[d] = mv


func _any(list: Array) -> bool:
	for k in list:
		if _key(k[0], k[1]):
			return true
	return false


func held(device: String, action: String) -> bool:
	var cur: Dictionary = _pcur if Engine.is_in_physics_frame() else _cur
	return cur.get(device, {}).get(action, false)


func pressed(device: String, action: String) -> bool:
	var prev: Dictionary = _pprev if Engine.is_in_physics_frame() else _prev
	return held(device, action) and not prev.get(device, {}).get(action, false)


func released(device: String, action: String) -> bool:
	var prev: Dictionary = _pprev if Engine.is_in_physics_frame() else _prev
	return not held(device, action) and prev.get(device, {}).get(action, false)


func move(device: String) -> Vector2:
	return _move.get(device, Vector2.ZERO)


## Edge-triggered menu navigation: returns a cardinal direction or ZERO.
func nav(device: String) -> Vector2i:
	var m: Vector2 = _move_nav.get(device, Vector2.ZERO)
	var p: Vector2 = _move_prev.get(device, Vector2.ZERO)
	var dir := _cardinal(m)
	if dir != Vector2i.ZERO and dir != _cardinal(p):
		return dir
	return Vector2i.ZERO


func _cardinal(v: Vector2) -> Vector2i:
	if v.length() < 0.5:
		return Vector2i.ZERO
	if absf(v.x) > absf(v.y):
		return Vector2i(int(signf(v.x)), 0)
	return Vector2i(0, int(signf(v.y)))


## Any device pressed this action; returns the device or "".
func any_pressed(action: String) -> String:
	for d in devices():
		if pressed(d, action):
			return d
	return ""


func any_nav() -> Vector2i:
	for d in devices():
		var n := nav(d)
		if n != Vector2i.ZERO:
			return n
	return Vector2i.ZERO


func rumble(device: String, weak: float, strong: float, dur: float) -> void:
	if device.begins_with("pad"):
		Input.start_joy_vibration(int(device.substr(3)), weak, strong, dur)


func device_label(device: String) -> String:
	match device:
		"kb0": return tr("Keyboard (WASD)")
		"kb1": return tr("Keyboard (Arrows / IJKL)")
	if device.begins_with("bot"):
		return tr("Gamepad %d") % (int(device.substr(3)) + 1)
	if device.begins_with("ai"):
		return tr("AI crew member")
	if device.begins_with("pad"):
		var j := int(device.substr(3))
		var n := Input.get_joy_name(j)
		return n if n != "" else tr("Gamepad %d") % (j + 1)
	return device


# ------------------------------------------------------------------ rebinding

const REBINDABLE := ["up", "down", "left", "right", "grab", "use", "dash"]


## Effective keyboard layout: the defaults with the player's overrides on top.
func layout(dev: String) -> Dictionary:
	var lay: Dictionary = KB_LAYOUTS[dev]
	var ov: Dictionary = Game.settings.get("binds", {}).get(dev, {})
	if ov.is_empty():
		return lay
	var out := lay.duplicate()
	for a in ov:
		var list: Array = []
		for k in ov[a]:
			list.append([int(k[0]), int(k[1])])
		out[a] = list
	return out


## Bind a key to an action. If the key was used elsewhere on either keyboard
## layout, that action gets this action's old key instead (a swap).
func rebind(dev: String, action: String, code: int, loc: int) -> void:
	var binds: Dictionary = Game.settings.get("binds", {}).duplicate(true)
	var old_primary: Array = layout(dev)[action][0]
	for d in ["kb0", "kb1"]:
		var lay := layout(d)
		for a in REBINDABLE:
			if d == dev and a == action:
				continue
			var list: Array = lay[a]
			var kept: Array = list.filter(func(k): return not (k[0] == code and (k[1] == loc or k[1] == 0 or loc == 0)))
			if kept.size() != list.size():
				if kept.is_empty():
					kept = [old_primary]
				if not binds.has(d):
					binds[d] = {}
				binds[d][a] = kept
	if not binds.has(dev):
		binds[dev] = {}
	binds[dev][action] = [[code, loc]]
	Game.settings["binds"] = binds
	_keys.clear()


func reset_binds() -> void:
	Game.settings["binds"] = {}
	_keys.clear()


## Readable name for a physical key, e.g. "." or "L-SHIFT".
static func key_label(code: int, loc := 0) -> String:
	var special := {
		KEY_PERIOD: ".", KEY_COMMA: ",", KEY_SLASH: "/", KEY_SEMICOLON: ";", KEY_APOSTROPHE: "'",
		KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]", KEY_BACKSLASH: "\\", KEY_MINUS: "-", KEY_EQUAL: "=",
		KEY_QUOTELEFT: "`", KEY_ESCAPE: "ESC", KEY_BACKSPACE: "BKSP", KEY_ENTER: "ENTER", KEY_KP_ENTER: "ENTER",
		KEY_UP: "UP", KEY_DOWN: "DOWN", KEY_LEFT: "LEFT", KEY_RIGHT: "RIGHT", KEY_SPACE: "SPACE", KEY_TAB: "TAB",
		KEY_CAPSLOCK: "CAPS",
	}
	if special.has(code):
		return special[code]
	var n := OS.get_keycode_string(code).to_upper()
	if code in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]:
		n = {KEY_SHIFT: "SHIFT", KEY_CTRL: "CTRL", KEY_ALT: "ALT", KEY_META: "CMD"}[code]
		if loc == KEY_LOCATION_LEFT:
			n = "L-" + n
		elif loc == KEY_LOCATION_RIGHT:
			n = "R-" + n
	return n


func hint(device: String, action: String) -> String:
	if device.begins_with("kb"):
		var ov: Dictionary = Game.settings.get("binds", {}).get(device, {})
		if ov.has(action):
			var k: Array = ov[action][0]
			return key_label(int(k[0]), int(k[1]))
	if device == "kb0":
		return {"grab": "SPACE", "use": "E", "dash": "SHIFT", "pause": "ESC", "back": "ESC"}.get(action, "?")
	if device == "kb1":
		return {"grab": ".", "use": "/", "dash": ",", "pause": "P", "back": "BKSP"}.get(action, "?")
	return {"grab": "A", "use": "X", "dash": "B", "pause": "START", "back": "B"}.get(action, "?")

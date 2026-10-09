class_name Rig
extends Node3D
## Voxel character built from parts with procedural animation
## (walk cycle, carrying pose, sitting, squash & stretch, wobble, blinking,
## breathing, expressions with little reactions: hop, fist shake, arms-up panic).

const S := Models.S
## Expressions with open eyes (these blink now and then).
const _BLINKS := {"neutral": true, "worried": true, "shock": true, "angry": true}

var bob: Node3D
var torso: Node3D
var head: MeshInstance3D
var face: MeshInstance3D   # thin expression decal on the front of the head
var body: MeshInstance3D
var arm_l: MeshInstance3D
var arm_r: MeshInstance3D
var leg_l: MeshInstance3D
var leg_r: MeshInstance3D
var hold_point: Node3D
var look: Dictionary = {}
var expression := "neutral"

var phase := 0.0
var speed := 0.0          # current horizontal speed (m/s)
var carrying := false
var pushing := false
var seated := false
var working := false      # hand animation (using a station)
var squash := 0.0         # >0 squashes, decays
var wobble := 0.0         # angry shaking
var lean := 0.0
var look_camera := 0.6
var doze := false
var _t := 0.0
var _seed := randf() * 10.0
var _shown := ""
var _tint: Material = null
var _blink_t := randf_range(0.5, 4.0)
var _blinking := 0.0
var _hop := 0.0
var _hop_v := 0.0
var _yaw := 0.0
var _stoop := 0.0
var _body_scale := Vector3.ONE
var _head_y := 5 * S
var _arm_spread := 0.0


func setup(look_in: Dictionary) -> void:
	look = look_in
	bob = Node3D.new()
	add_child(bob)
	var skin: Color = look.get("skin", Models.SKIN[0])
	var shirt: Color = look.get("shirt", Models.SHIRTS[0])
	var pants: Color = look.get("pants", Models.PANTS[0])
	var shoe: Color = look.get("shoe", Color("2a2a2a"))
	var kind: String = look.get("body_kind", "plain")
	var build: String = look.get("build", "")
	var w := 1.18 if build == "wide" else (0.9 if build == "slim" else 1.0)
	_stoop = float(look.get("stoop", 0.0))
	leg_l = _part(Models.shoe_leg(pants, shoe), bob, Vector3(-1.5 * S * w, 4 * S, 0))
	leg_r = _part(Models.shoe_leg(pants, shoe), bob, Vector3(1.5 * S * w, 4 * S, 0))
	torso = Node3D.new()
	torso.position = Vector3(0, 4 * S, 0)
	bob.add_child(torso)
	body = _part(Models.body(shirt, kind, look.get("body_extra", Color.WHITE)), torso, Vector3.ZERO)
	_body_scale = Vector3(w, 1.0, lerpf(1.0, w, 0.7))
	body.scale = _body_scale
	var sleeve: Color = look.get("sleeve", shirt)
	var cuff: Color = look.get("cuff", Color.TRANSPARENT)
	var cuff_rows: int = look.get("cuff_rows", 1)
	if cuff.a == 0.0 and kind in ["tee", "hawaii", "dress", "overalls"]:
		cuff = skin
		cuff_rows = 2
	var arm := Models.limb(sleeve, 4, skin, cuff, cuff_rows)
	arm_l = _part(arm, torso, Vector3(-(3.0 * w + 1.0) * S, 5 * S, 0))
	arm_r = _part(arm, torso, Vector3((3.0 * w + 1.0) * S, 5 * S, 0))
	head = _part(Models.head(skin, look.get("hair", Models.HAIR[0]), look.get("hair_style", 0), _accessories(),
		look.get("acc_color", Color.WHITE), "none", look.get("hat_color", Color.TRANSPARENT)), torso, Vector3(0, 5 * S, 0))
	face = MeshInstance3D.new()
	face.position = Vector3(0, 0, -3.5 * S)
	face.scale = Vector3(1.0, 1.0, 0.2)
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(face)
	_apply_face()
	hold_point = Node3D.new()
	hold_point.position = Vector3(0, 3 * S, -5 * S)
	torso.add_child(hold_point)


## look.accessory (eyewear etc.), look.hat and look.facial joined for Models.head().
func _accessories() -> String:
	var parts: PackedStringArray = []
	for k in ["accessory", "hat", "facial"]:
		var s := str(look.get(k, ""))
		if s != "":
			parts.append(s)
	return "+".join(parts)


func _part(mesh: Mesh, parent: Node3D, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


## Replace the head mesh (the face decal stays; pass a blank-faced head).
func set_head_mesh(mesh: Mesh) -> void:
	head.mesh = mesh
	_tint = null
	_shown = ""
	_apply_face()


## Change facial expression (see Models.EXPRESSIONS). Cheap: only swaps cached
## meshes when the expression actually changes.
func set_expression(e: String) -> void:
	if e == expression:
		return
	var was := expression
	expression = e
	if (e == "happy" or e == "love") and was != "happy" and was != "love":
		hop(1.0 if e == "love" else 0.8)
	elif e == "shock":
		hop(0.6)
		poke(-0.5)
	elif e == "angry":
		poke(0.4)
	_apply_face()


## Little jump (happy reactions).
func hop(strength := 1.0) -> void:
	_hop_v = maxf(_hop_v, 1.7 * strength)


func _apply_face() -> void:
	if face == null:
		return
	var shown := "blink" if _blinking > 0.0 and _BLINKS.has(expression) else expression
	if shown != _shown:
		_shown = shown
		face.mesh = Models.face(shown)
	var tm := Models.tint_material(expression)
	if tm != _tint:
		_tint = tm
		var m := head.mesh
		for i in m.get_surface_count():
			if m.surface_get_material(i) == Vox.opaque_material():
				head.set_surface_override_material(i, tm)


func poke(amount := 1.0) -> void:
	squash = amount


func _process(dt: float) -> void:
	_t += dt
	# blinking (face decal swap only on open/close)
	if _blinking > 0.0:
		_blinking -= dt
		if _blinking <= 0.0:
			_apply_face()
	else:
		_blink_t -= dt
		if _blink_t <= 0.0:
			_blink_t = 0.28 if randf() < 0.2 else randf_range(2.2, 5.5)
			_blinking = 0.12
			if _BLINKS.has(expression):
				_apply_face()
	var moving := speed > 0.15 and not seated
	if moving:
		phase += dt * (6.0 + speed * 3.2)
	else:
		phase = lerpf(phase, roundf(phase / PI) * PI, minf(1.0, dt * 10.0))
	var swing := sin(phase) * clampf(speed / 3.0, 0.0, 1.0) * 0.75
	# legs
	if seated:
		leg_l.rotation.x = PI * 0.5
		leg_r.rotation.x = PI * 0.5
	else:
		leg_l.rotation.x = swing
		leg_r.rotation.x = -swing
	# arms
	var arm_target_l := -swing * 0.8
	var arm_target_r := swing * 0.8
	var spread := 0.0
	var head_shake := 0.0
	var free_hands := not (carrying or pushing or working)
	match expression:
		"angry":
			# bursts of fist shaking and head shaking
			if sin(_t * 1.9 + _seed * 3.0) > -0.1:
				head_shake = sin(_t * 15.0) * 0.22
				if free_hands:
					arm_target_r = PI * 0.82 + sin(_t * 21.0) * 0.32
					spread = 0.15
		"shock":
			if free_hands:
				arm_target_l = PI * 0.9 + sin(_t * 26.0) * 0.12
				arm_target_r = PI * 0.9 - sin(_t * 26.0) * 0.12
				spread = 0.45
		"love", "happy":
			if free_hands and seated:
				arm_target_l = 0.35 + sin(_t * 5.0 + _seed) * 0.15
				arm_target_r = 0.35 - sin(_t * 5.0 + _seed) * 0.15
		"sick":
			head_shake = sin(_t * 1.7 + _seed) * 0.1
	if carrying or pushing:
		arm_target_l = PI * 0.45
		arm_target_r = PI * 0.45
	if working:
		arm_target_l = PI * 0.35 + sin(_t * 22.0) * 0.35
		arm_target_r = PI * 0.35 - sin(_t * 22.0) * 0.35
	var k := minf(1.0, dt * 18.0)
	arm_l.rotation.x = lerpf(arm_l.rotation.x, arm_target_l, k)
	arm_r.rotation.x = lerpf(arm_r.rotation.x, arm_target_r, k)
	_arm_spread = lerpf(_arm_spread, spread, k)
	arm_l.rotation.z = -0.12 - _arm_spread
	arm_r.rotation.z = 0.12 + _arm_spread
	# hop
	if _hop_v != 0.0 or _hop > 0.0:
		_hop_v -= 22.0 * dt
		_hop += _hop_v * dt
		if _hop <= 0.0:
			if _hop_v < -1.0:
				squash = maxf(squash, 0.45)
			_hop = 0.0
			_hop_v = 0.0
	# bob, lean, squash
	var b := absf(sin(phase)) * 0.035 * clampf(speed / 2.0, 0.0, 1.0)
	bob.position.y = b + _hop
	lean = lerpf(lean, clampf(speed * 0.04, 0.0, 0.18) + (0.15 if pushing else 0.0) + _stoop, minf(1.0, dt * 8.0))
	torso.rotation.x = -lean
	squash = move_toward(squash, 0.0, dt * 4.0)
	var sq := sin(squash * PI) * 0.18 * signf(squash)
	bob.scale = Vector3(1.0 + sq, 1.0 - sq, 1.0 + sq)
	# breathing + idle sway while not walking
	var idle := 0.0 if moving else 1.0
	var br := sin(_t * 2.2 + _seed) * idle
	body.scale = Vector3(_body_scale.x * (1.0 + br * 0.025), _body_scale.y * (1.0 + br * 0.04), _body_scale.z * (1.0 + br * 0.025))
	head.position.y = _head_y + br * 0.18 * S
	wobble = move_toward(wobble, 0.0, dt)
	var sway := sin(_t * 0.9 + _seed * 2.0) * 0.05 * idle * (1.0 if seated else 0.5)
	head.rotation.z = sin(_t * 30.0) * 0.12 * wobble + sway
	# chibi heads glance toward the camera (+Z) so faces stay readable from above
	var rel := wrapf(PI - global_rotation.y, -PI, PI)
	var target := clampf(rel, -1.2, 1.2) * look_camera + sin(_t * 1.3 + _seed) * 0.1
	_yaw = lerp_angle(_yaw, target, minf(1.0, dt * 6.0))
	head.rotation.y = _yaw + head_shake
	var hx := -0.4 + sin(_t * 0.9) * 0.06 if doze else (0.42 if seated else 0.22) * look_camera / 0.6
	head.rotation.x = lerpf(head.rotation.x, hx, minf(1.0, dt * (2.0 if doze else 6.0)))

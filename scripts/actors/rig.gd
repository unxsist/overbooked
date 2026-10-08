class_name Rig
extends Node3D
## Voxel character built from parts with procedural animation
## (walk cycle, carrying pose, sitting, squash & stretch, wobble).

const S := Models.S

var bob: Node3D
var torso: Node3D
var head: MeshInstance3D
var body: MeshInstance3D
var arm_l: MeshInstance3D
var arm_r: MeshInstance3D
var leg_l: MeshInstance3D
var leg_r: MeshInstance3D
var hold_point: Node3D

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


func setup(look: Dictionary) -> void:
	bob = Node3D.new()
	add_child(bob)
	var skin: Color = look.get("skin", Models.SKIN[0])
	var shirt: Color = look.get("shirt", Models.SHIRTS[0])
	var pants: Color = look.get("pants", Models.PANTS[0])
	var shoe: Color = look.get("shoe", Color("2a2a2a"))
	leg_l = _part(Models.shoe_leg(pants, shoe), bob, Vector3(-1.5 * S, 4 * S, 0))
	leg_r = _part(Models.shoe_leg(pants, shoe), bob, Vector3(1.5 * S, 4 * S, 0))
	torso = Node3D.new()
	torso.position = Vector3(0, 4 * S, 0)
	bob.add_child(torso)
	body = _part(Models.body(shirt, look.get("body_kind", "plain"), look.get("body_extra", Color.WHITE)), torso, Vector3.ZERO)
	var sleeve: Color = look.get("sleeve", shirt)
	arm_l = _part(Models.limb(sleeve, 4, skin), torso, Vector3(-4 * S, 5 * S, 0))
	arm_r = _part(Models.limb(sleeve, 4, skin), torso, Vector3(4 * S, 5 * S, 0))
	head = _part(Models.head(skin, look.get("hair", Models.HAIR[0]), look.get("hair_style", 0), look.get("accessory", ""), look.get("acc_color", Color.WHITE)), torso, Vector3(0, 5 * S, 0))
	hold_point = Node3D.new()
	hold_point.position = Vector3(0, 3 * S, -5 * S)
	torso.add_child(hold_point)


func _part(mesh: Mesh, parent: Node3D, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


func set_head_mesh(mesh: Mesh) -> void:
	head.mesh = mesh


func poke(amount := 1.0) -> void:
	squash = amount


func _process(dt: float) -> void:
	_t += dt
	var moving := speed > 0.15 and not seated
	if moving:
		phase += dt * (6.0 + speed * 3.2)
	else:
		phase = lerpf(phase, roundf(phase / PI) * PI, dt * 10.0)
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
	if carrying or pushing:
		arm_target_l = PI * 0.45
		arm_target_r = PI * 0.45
	if working:
		arm_target_l = PI * 0.35 + sin(_t * 22.0) * 0.35
		arm_target_r = PI * 0.35 - sin(_t * 22.0) * 0.35
	arm_l.rotation.x = lerpf(arm_l.rotation.x, arm_target_l, minf(1.0, dt * 18.0))
	arm_r.rotation.x = lerpf(arm_r.rotation.x, arm_target_r, minf(1.0, dt * 18.0))
	arm_l.rotation.z = -0.12
	arm_r.rotation.z = 0.12
	# bob, lean, squash
	var b := absf(sin(phase)) * 0.035 * clampf(speed / 2.0, 0.0, 1.0)
	bob.position.y = b
	lean = lerpf(lean, clampf(speed * 0.04, 0.0, 0.18) + (0.15 if pushing else 0.0), dt * 8.0)
	torso.rotation.x = -lean
	squash = move_toward(squash, 0.0, dt * 4.0)
	var sq := sin(squash * PI) * 0.18 * signf(squash)
	bob.scale = Vector3(1.0 + sq, 1.0 - sq, 1.0 + sq)
	wobble = move_toward(wobble, 0.0, dt)
	head.rotation.z = sin(_t * 30.0) * 0.12 * wobble
	# chibi heads glance toward the camera (+Z) so faces stay readable from above
	var rel := wrapf(PI - global_rotation.y, -PI, PI)
	var look := clampf(rel, -1.2, 1.2) * look_camera + sin(_t * 1.3 + _seed) * 0.1
	head.rotation.y = lerp_angle(head.rotation.y, look, minf(1.0, dt * 6.0))
	var hx := -0.4 + sin(_t * 0.9) * 0.06 if doze else (0.42 if seated else 0.22) * look_camera / 0.6
	head.rotation.x = lerpf(head.rotation.x, hx, minf(1.0, dt * (2.0 if doze else 6.0)))

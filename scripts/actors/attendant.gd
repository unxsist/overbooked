class_name Attendant
extends CharacterBody3D
## Player-controlled flight attendant.

const SPEED := 4.0
const ACCEL := 45.0
const ICE_ACCEL := 3.5
const DASH_SPEED := 10.0
const DASH_TIME := 0.16
const DASH_COOLDOWN := 0.55
const REACH := 1.05

var flight: Node
var device := "kb0"
var index := 0
var color := Color.RED
var rig: Rig
var held: Item = null
var pushing: Trolley = null
var facing := Vector3(1, 0, 0)
var target: Node = null
var marker: Billboard
var dash_t := 0.0
var speed_mult := 1.0           # Hangar "Crew Sneakers" upgrade
var dash_cd := 0.0
var push_block := 0.0
var push_against: Node = null
var squeeze_t := 0.0
var squeeze_with: Node = null
var stumble := Vector3.ZERO
var slipping := false
var use_progress := -1.0
var bar: Billboard
var _turb_cd := 0.0
var dust: CPUParticles3D
var follower: Node = null       # passenger being escorted (doctor)
var strapped := false
var prompt_lines: Array = []           # sitting in a jump seat for takeoff/landing
var _last_good := Vector3.ZERO
var _slip_cd := 0.0             # slapstick cooldowns (pratfall / trip / bonk)
var _was_slipping := false
var _bonk_cd := 0.0
var _probe: PhysicsShapeQueryParameters3D


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 2 | 4 | 8
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.21
	cap.height = 0.95
	cs.shape = cap
	cs.position.y = 0.48
	add_child(cs)
	rig = Rig.new()
	add_child(rig)
	rig.scale = Vector3.ONE * 1.1
	rig.setup(MetaCosmetics.dress(index, {
		"skin": [Models.SKIN[0], Models.SKIN[2], Models.SKIN[3], Models.SKIN[1]][index % 4],
		"hair": [Color("2b1d14"), Color("e8c66a"), Color("1a1a1a"), Color("a33a2a")][index % 4],
		"hair_style": [2, 0, 1, 4][index % 4],
		"shirt": Models.NAVY,
		"pants": Models.NAVY.darkened(0.25),
		"shoe": Color("15151a"),
		"body_kind": "crew",
		"body_extra": color,
		"accessory": "crew_hat",
		"acc_color": color,
		"cuff": color,
	}))
	MetaCosmetics.decorate(rig, index)  # Crew Locker hats / neckwear
	marker = Billboard.make(_marker_tex(), 0.03)
	marker.visible = false
	marker.top_level = true
	add_child(marker)
	bar = Billboard.make(Icons.bar(0, color))
	bar.position = Vector3(0, 1.45, 0)
	bar.visible = false
	add_child(bar)
	# player color ring on the floor
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.24
	tm.outer_radius = 0.3
	tm.rings = 16
	tm.ring_segments = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color * 1.6
	tm.material = m
	ring.mesh = tm
	ring.scale.y = 0.1
	ring.position.y = 0.02
	add_child(ring)
	dust = CPUParticles3D.new()
	dust.amount = 12
	dust.lifetime = 0.4
	dust.one_shot = true
	dust.emitting = false
	dust.explosiveness = 0.9
	dust.direction = Vector3.UP
	dust.spread = 80
	dust.initial_velocity_min = 0.5
	dust.initial_velocity_max = 1.2
	dust.gravity = Vector3(0, -2, 0)
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.05
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color(1, 1, 1, 0.8)
	bm.material = dm
	dust.mesh = bm
	dust.position.y = 0.05
	add_child(dust)


func _marker_tex() -> ImageTexture:
	var img := Image.create(9, 6, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var k := Color("1c1c24")
	for y in 5:
		for x in range(y, 9 - y):
			img.set_pixel(x, y, k if (x == y or x == 8 - y or y == 0) else color.lightened(0.2))
	img.set_pixel(4, 5, k)
	return ImageTexture.create_from_image(img)


## Context hint lines ("[KEY] action") drawn by the HUD above this attendant.
func _update_prompt() -> void:
	var lines: Array = []
	if device.begins_with("ai"):
		prompt_lines = lines  # AI crew members don't need key hints
		return
	# preferred lines: target actions (throw/drop only show up without a target, so this
	# doesn't depend on the (translated) prompt text)
	var prefer: Array = []
	for pr in Prompts.for_target(self, target):
		match pr[0]:
			"grab": lines.append([InputHub.hint(device, "grab"), pr[1]])
			"use": lines.append([InputHub.hint(device, "use"), pr[1]])
			"hold": lines.append([tr("Hold %s") % InputHub.hint(device, "use"), pr[1]])
			_: lines.append(["", pr[1]])
		prefer.append(pr[0] == "hold" or (pr[0] in ["grab", "use"] and target != null))
	# keep it to the single most useful line: target actions beat throw/drop
	if lines.size() > 1:
		var pick: Array = lines[0]
		for i in lines.size():
			if prefer[i]:
				pick = lines[i]
				break
		lines = [pick]
	prompt_lines = lines


func strap(seat_pos: Vector3) -> void:
	strapped = true
	if pushing:
		pushing.release(self)
	global_position = seat_pos
	facing = Vector3(-1, 0, 0)
	rig.seated = true
	rig.position.y = 0.32
	Audio.play("pickup", -10.0, 0.0)


func unstrap() -> void:
	if not strapped:
		return
	strapped = false
	rig.seated = false
	rig.position.y = 0.0


func hold_item(it: Item) -> void:
	if it == null:
		return
	held = it
	if it.get_parent():
		it.get_parent().remove_child(it)
	rig.hold_point.add_child(it)
	it.position = Vector3(0, -0.05, 0)
	it.rotation = Vector3.ZERO
	rig.carrying = true
	rig.poke(0.5)
	Audio.play("pickup", -8.0)


func release_item() -> Item:
	var it := held
	held = null
	rig.carrying = false
	if it and it.get_parent():
		it.get_parent().remove_child(it)
	return it


func _physics_process(dt: float) -> void:
	if not flight.controls_enabled():
		velocity = Vector3.ZERO
		rig.speed = 0.0
		marker.visible = false
		return
	if strapped:
		velocity = Vector3.ZERO
		rig.speed = 0.0
		rig.seated = true
		marker.visible = false
		bar.visible = false
		return
	var mv := InputHub.move(device)
	var input := Vector3(mv.x, 0, mv.y)
	dash_cd = maxf(0.0, dash_cd - dt)
	_turbulence(dt)

	if pushing:
		_push_physics(input, dt)
	else:
		_walk_physics(input, dt)

	_unstick()
	_select_target()
	_handle_actions(dt)
	_update_prompt()
	rig.pushing = pushing != null
	rig.rotation.y = lerp_angle(rig.rotation.y, atan2(-facing.x, -facing.z), minf(1.0, dt * 16.0))


## If something shoved us into solid geometry (trolley, crowd), snap back to the last free spot.
func _unstick() -> void:
	if _probe == null:
		_probe = PhysicsShapeQueryParameters3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.17
		cap.height = 0.8
		_probe.shape = cap
		_probe.collision_mask = 1
	_probe.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, 0.5, 0))
	var hits := get_world_3d().direct_space_state.intersect_shape(_probe, 1)
	if hits.is_empty():
		_last_good = global_position
	elif _last_good != Vector3.ZERO and pushing == null:
		global_position = _last_good
		velocity = Vector3.ZERO


func _walk_physics(input: Vector3, dt: float) -> void:
	slipping = flight.puddle_at(global_position) != null
	_slip_cd = maxf(0.0, _slip_cd - dt)
	_bonk_cd = maxf(0.0, _bonk_cd - dt)
	if slipping and not _was_slipping and Vector3(velocity.x, 0, velocity.z).length() > 2.2 and _slip_cd <= 0.0:
		_pratfall()
	_was_slipping = slipping
	var want := input * SPEED * speed_mult
	if held and held.kind == "bag":
		want *= 0.62 if held.state == "ski" else 0.85
	if squeeze_t > 0.0:
		want *= 0.75 if not squeeze_with is Trolley else 0.5
	var accel := ICE_ACCEL if slipping else ACCEL
	if dash_t > 0.0:
		dash_t -= dt
	else:
		var hv := Vector3(velocity.x, 0, velocity.z)
		hv = hv.move_toward(want, accel * dt)
		velocity.x = hv.x
		velocity.z = hv.z
	if InputHub.pressed(device, "dash") and dash_cd <= 0.0:
		var d := input.normalized() if input.length() > 0.1 else facing
		velocity.x = d.x * DASH_SPEED
		velocity.z = d.z * DASH_SPEED
		dash_t = DASH_TIME
		dash_cd = DASH_COOLDOWN
		Audio.play("dash", -6.0)
		dust.restart()
		rig.poke(-0.6)
	velocity += stumble
	stumble = stumble.move_toward(Vector3.ZERO, dt * 12.0)
	velocity.y = 0.0
	if input.length() > 0.1:
		facing = Util.turn_toward(facing, input.normalized(), dt * 20.0)
	# the plane accelerating / braking / tilting shoves unseated crew around
	# (but not while they're busy doing something on the spot, like the safety demo)
	var push: Vector3 = Vector3.ZERO if rig.working else flight.inertia_push()
	velocity += push
	move_and_slide()
	velocity -= push
	# tripping over bags in the aisle
	if Vector3(velocity.x, 0, velocity.z).length() > 2.6 and flight.floor_bag_at(global_position) and stumble.length() < 0.3:
		stumble = -velocity.normalized() * 2.5
		Audio.play("slip", -6.0, 0.2, 0.6)
		rig.poke(0.9)
		if _slip_cd <= 0.0:
			# trip over the bag: face-plant, see stars
			_slip_cd = 1.2
			rig.pratfall(-1.15, 0.85)
			rig.dizzy(1.0)
			Audio.play("splat", -6.0, 0.1, 0.5)
			Audio.play("dizzy", -14.0, 0.1, 1.0)
			FX.burst(flight.world, global_position + Vector3.UP * 0.5 + facing * 0.4, "stars", 3)
			flight.shake(0.08)
	global_position.y = 0.0
	rig.speed = Vector3(velocity.x, 0, velocity.z).length()
	if slipping and rig.speed > 2.0 and randf() < dt * 1.5:
		Audio.play("slip", -6.0, 0.2, 0.6)
		rig.poke(0.8)
	_check_squeeze(input, dt)
	_check_bonk()


## Slipped on a spill at speed: legs out, a spin, flat on the back, stars.
func _pratfall() -> void:
	_slip_cd = 1.4
	rig.pratfall(1.2, 0.9)
	rig.spin(1.0 if randf() < 0.5 else -1.0, 0.55)
	rig.dizzy(1.1)
	Audio.play("pratfall", -4.0, 0.1, 0.5)
	Audio.play("dizzy", -14.0, 0.1, 1.0)
	FX.burst(flight.world, global_position + Vector3.UP * 0.15, "splash", 10)
	flight.shake(0.12)
	InputHub.rumble(device, 0.4, 0.3, 0.2)


## Dashing head-first into someone: bonk!
func _check_bonk() -> void:
	if dash_t <= 0.0 or _bonk_cd > 0.0:
		return
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var other := c.get_collider()
		if other is Passenger or other is Attendant or other is Trolley:
			_bonk_cd = 0.6
			dash_t = 0.0
			rig.poke(1.0)
			rig.dizzy(0.7)
			flight.juice.bonk(c.get_position(), other, 1.0 if not other is Trolley else 0.7)
			InputHub.rumble(device, 0.5, 0.2, 0.12)
			return


## Hold a direction into a person to squeeze past them.
func _check_squeeze(input: Vector3, dt: float) -> void:
	if squeeze_t > 0.0:
		squeeze_t -= dt
		if squeeze_t <= 0.0 and squeeze_with and is_instance_valid(squeeze_with):
			remove_collision_exception_with(squeeze_with)
			squeeze_with = null
		return
	if input.length() < 0.5:
		push_block = 0.0
		return
	var hit: Node = null
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var other := c.get_collider()
		if (other is Passenger or other is Attendant or other is Trolley) and c.get_normal().dot(input.normalized()) < -0.5:
			hit = other
	if hit == null or (hit is Trolley and hit.pusher != null):
		push_block = 0.0
		return
	push_block += dt
	if push_block > (0.45 if hit is Trolley else 0.12):
		push_block = 0.0
		squeeze_with = hit
		squeeze_t = 0.6 if not hit is Trolley else 1.0
		add_collision_exception_with(hit)
		Audio.play("squeeze", -6.0, 0.2, 0.3)
		rig.poke(0.7)
		if hit is Passenger:
			hit.rig.poke(0.7)


func _push_physics(input: Vector3, dt: float) -> void:
	slipping = false
	var mv := pushing.push_move(self, input, dt)
	rig.speed = mv
	if InputHub.pressed(device, "dash"):
		pushing.shove(self)


func _turbulence(dt: float) -> void:
	if not flight.turbulence_on:
		return
	_turb_cd -= dt
	if _turb_cd <= 0.0:
		_turb_cd = randf_range(0.5, 1.2)
		stumble = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(1.0, 2.5)
		InputHub.rumble(device, 0.3, 0.2, 0.15)
		if held and held.is_drink() and Vector3(velocity.x, 0, velocity.z).length() > 1.5 and randf() < 0.35:
			var it := release_item()
			it.queue_free()
			flight.spawn_puddle(global_position + facing * 0.4)
			Audio.play("splash")
			FX.burst(flight.world, global_position + Vector3.UP * 1.0 + facing * 0.3, "splash", 12)
			rig.react("shock", 0.7, "flail", false, 0.5)
			flight.popup(tr("Whoops!"), global_position + Vector3.UP * 1.5, Color("7fd0ff"))


func _select_target() -> void:
	var best: Node = null
	var best_score := INF
	var origin := global_position
	var reach := REACH + (0.5 if pushing else 0.0)
	for n in flight.interactables():
		if n == pushing or n == self:
			continue
		if not n.can_target(self):
			continue
		var p: Vector3 = n.interact_pos()
		var to := p - origin
		to.y = 0.0
		var d := to.length()
		if d > reach:
			continue
		var score := d - (facing.dot(to / d) if d > 0.01 else 1.0) * 0.55
		if score < best_score:
			best_score = score
			best = n
	target = best
	if target:
		var tp: Vector3 = target.interact_pos()
		var h := 1.95
		if target is OverheadBin:
			h = 2.35
		elif target is Passenger:
			h = 2.0
		marker.global_position = Vector3(tp.x, h + sin(Time.get_ticks_msec() * 0.008) * 0.05, tp.z)
		marker.visible = true
	else:
		marker.visible = false


func _handle_actions(dt: float) -> void:
	if InputHub.pressed(device, "grab"):
		var done := false
		if pushing:
			pushing.release(self)
			done = true
		elif target and target.grab(self):
			done = true
			rig.poke(0.5)
		elif held and not held.kind in ["kid", "dog", "chicken"]:
			flight.drop_on_floor(release_item(), global_position + facing * 0.45)
			Audio.play("drop", -6.0)
		if done:
			InputHub.rumble(device, 0.2, 0.0, 0.08)
	# tap USE while carrying something (and nothing to use it on) to throw it
	if InputHub.pressed(device, "use") and held and not held.kind in ["kid", "dog", "chicken", "extinguisher"]:
		var usable: bool = Prompts.has_use(self, target)
		if not usable:
			var it := release_item()
			Thrown.launch(flight, it, global_position + Vector3.UP * 1.0 + facing * 0.3, facing, self)
			rig.poke(-0.8)
			return
	var using := false
	if _use_down() and target:
		var p: float = target.use(self, dt)
		if p >= 0.0:
			using = true
			bar.visible = p < 1.0
			bar.texture = Icons.bar(p, color.lightened(0.2))
			if p >= 1.0:
				_use_latched = false
	if not using:
		bar.visible = false
		if _use_latched and (target == null or target != _latch_target):
			_use_latched = false
	rig.working = using and not pushing


var _use_latched := false
var _latch_target: Node = null


## Is USE being "held"? With the accessibility option "toggle instead of hold",
## one tap starts the action and it keeps going until done (or tapped again).
func _use_down() -> bool:
	if not Game.settings.get("toggle_hold", false) or device.begins_with("bot") or device.begins_with("ai"):
		return InputHub.held(device, "use")
	if InputHub.pressed(device, "use"):
		_use_latched = not _use_latched
		_latch_target = target
	return _use_latched

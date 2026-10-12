class_name Pet
extends CharacterBody3D
## An escaped dog zooming around the cabin. Catch it with GRAB and bring it back
## to its owner's row. Runs away from nearby crew.

var flight: Node
var owner_p: Passenger
var kind := "dog"
var mesh: MeshInstance3D
var target := Vector3.ZERO
var retarget := 0.0
var bark_cd := 1.0
var speed := 3.1
var phase := 0.0
var bubble: Billboard


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	sh.radius = 0.16
	sh.height = 0.4
	cs.shape = sh
	cs.position.y = 0.2
	add_child(cs)
	mesh = MeshInstance3D.new()
	mesh.mesh = Models.dog() if kind == "dog" else Models.chicken()
	mesh.scale = Vector3.ONE * 1.3
	add_child(mesh)
	bubble = Billboard.make(Icons.bubble(kind, Color("ffe4ec")), 0.028)
	if kind == "chicken":
		speed = 3.4
	bubble.position = Vector3(0, 0.95, 0)
	add_child(bubble)
	add_to_group("interactable")
	target = flight.events.random_floor_point()


func interact_pos() -> Vector3:
	return global_position


func can_target(att) -> bool:
	return att.held == null


func grab(att) -> bool:
	if att.held:
		return false
	var it := Item.make(kind)
	it.owner_passenger = owner_p
	att.hold_item(it)
	Audio.play("bark" if kind == "dog" else "chicken", -2.0)
	FX.burst(flight.world, global_position + Vector3.UP * 0.5, "sparkle" if kind == "dog" else "smoke")
	flight.popup(tr("Gotcha!"), global_position + Vector3.UP * 1.0, Color("7fe08a"))
	flight.events.dog_caught()
	remove_from_group("interactable")
	queue_free()
	return true


func use(_att, _dt: float) -> float:
	return -1.0


func _physics_process(dt: float) -> void:
	retarget -= dt
	# flee from the nearest crew member
	var flee := Vector3.ZERO
	for a in flight.attendants:
		var d: Vector3 = global_position - a.global_position
		d.y = 0
		if d.length() < 1.4:
			flee += d.normalized() * (1.4 - d.length())
	if retarget <= 0.0 or global_position.distance_to(target) < 0.3:
		retarget = randf_range(0.8, 2.0)
		target = flight.events.random_floor_point()
	var dir := (target - global_position)
	dir.y = 0
	dir = dir.normalized() + flee * 1.5
	if dir.length() > 0.01:
		dir = dir.normalized()
		var step := dir * speed * dt
		var next := global_position + step
		if flight.events.walkable(next):
			global_position = next
		else:
			retarget = 0.0
		mesh.rotation.y = lerp_angle(mesh.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, dt * 14.0))
	phase += dt * 18.0
	mesh.position.y = absf(sin(phase)) * (0.06 if kind == "dog" else 0.16)
	bark_cd -= dt
	if bark_cd <= 0.0:
		bark_cd = randf_range(1.5, 3.0)
		Audio.play("bark" if kind == "dog" else "chicken", -6.0, 0.15, 0.5)
		if kind == "chicken":
			FX.burst(flight.world, global_position + Vector3.UP * 0.4, "smoke", 4)
		for p in flight.passengers:
			if p.state == "seated" and absf(p.global_position.x - global_position.x) < 1.2 and randf() < 0.5:
				p._emote(kind, 1.0)
	flight.add_anger(dt * 0.15)

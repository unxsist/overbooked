extends CharacterBody3D
## A royal corgi on the loose (like the escaped dog, but faster on short legs and very
## proud). Catch it with GRAB and bring it back to the Queen's row.

var flight: Flight
var owner_p: Passenger
var mod: Node
var mesh: MeshInstance3D
var target := Vector3.ZERO
var retarget := 0.0
var bark_cd := 1.0
var speed := 3.3
var phase := 0.0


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
	mesh.mesh = S2Models.corgi()
	mesh.scale = Vector3.ONE * 1.25
	add_child(mesh)
	add_to_group("interactable")
	target = flight.events.random_floor_point()


func interact_pos() -> Vector3:
	return global_position


func can_target(att) -> bool:
	return att.held == null and att.pushing == null


func custom_prompts(_att) -> Variant:
	return [["grab", tr("Catch the royal corgi")]]


func grab(att) -> bool:
	if att.held:
		return false
	var it := Item.make("corgi")
	it.owner_passenger = owner_p
	att.hold_item(it)
	Audio.play("bark", -2.0, 0.1, 0.0, 1.35)
	FX.burst(flight.world, global_position + Vector3.UP * 0.5, "sparkle")
	flight.popup(tr("Gotcha, Winston!"), global_position + Vector3.UP * 1.0, Color("7fe08a"))
	mod.corgi_caught(self)
	remove_from_group("interactable")
	queue_free()
	return true


func use(_att, _dt: float) -> float:
	return -1.0


func _physics_process(dt: float) -> void:
	if not flight.ticking():
		return
	retarget -= dt
	var flee := Vector3.ZERO
	for a in flight.attendants:
		var d: Vector3 = global_position - a.global_position
		d.y = 0
		if d.length() < 1.3:
			flee += d.normalized() * (1.3 - d.length())
	if retarget <= 0.0 or global_position.distance_to(target) < 0.3:
		retarget = randf_range(0.7, 1.8)
		target = flight.events.random_floor_point()
	var dir := target - global_position
	dir.y = 0
	dir = dir.normalized() + flee * 1.4
	if dir.length() > 0.01:
		dir = dir.normalized()
		var next := global_position + dir * speed * dt
		if flight.events.walkable(next):
			global_position = next
		else:
			retarget = 0.0
		mesh.rotation.y = lerp_angle(mesh.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, dt * 14.0))
	phase += dt * 22.0
	mesh.position.y = absf(sin(phase)) * 0.05
	bark_cd -= dt
	if bark_cd <= 0.0:
		bark_cd = randf_range(1.6, 3.2)
		Audio.play("bark", -8.0, 0.15, 0.5, 1.35)
		for p in flight.passengers:
			if p.state == "seated" and absf(p.global_position.x - global_position.x) < 1.2 and randf() < 0.5:
				p._emote("heart" if randf() < 0.5 else "angry", 1.0)
	flight.add_anger(dt * 0.12)

class_name BeachBall
extends Node3D
## Spring-break beach ball bouncing around the cabin. Passengers it bonks get
## grumpy (or cheer). Grab it, then bin it, or throw it somewhere harmless.

var flight: Node
var vel := Vector3.ZERO
var mesh: MeshInstance3D
var hop := 0.0
var _bonk_cd := 0.0


func _ready() -> void:
	mesh = MeshInstance3D.new()
	mesh.mesh = Models.beachball()
	mesh.scale = Vector3.ONE * 1.6
	add_child(mesh)
	add_to_group("interactable")
	var a := randf() * TAU
	vel = Vector3(cos(a), 0, sin(a)) * 2.4


func interact_pos() -> Vector3:
	return Vector3(global_position.x, 0, global_position.z)


func can_target(att) -> bool:
	return att.held == null and att.pushing == null


func grab(att) -> bool:
	if att.held:
		return false
	att.hold_item(Item.make("beachball"))
	Audio.play("beachball", -4.0)
	flight.events.balls.erase(self)
	queue_free()
	return true


func use(_att, _dt: float) -> float:
	return -1.0


func _physics_process(dt: float) -> void:
	_bonk_cd -= dt
	var cab: Cabin = flight.cabin
	var p := global_position + vel * dt
	var lim := cab.hw - 0.3
	if absf(p.z) > lim:
		vel.z = -vel.z
		p.z = clampf(p.z, -lim, lim)
	if p.x < 1.0 or p.x > cab.xb - 1.1:
		vel.x = -vel.x
		p.x = clampf(p.x, 1.0, cab.xb - 1.1)
	hop += dt * 5.0
	p.y = 0.35 + absf(sin(hop)) * 1.1
	global_position = p
	mesh.rotation += Vector3(dt * 3.0, dt * 2.0, 0)
	if absf(sin(hop)) < 0.06 and _bonk_cd <= 0.0:
		_bonk_cd = 0.3
		Audio.play("beachball", -12.0, 0.2, 0.15)
		for q in flight.passengers:
			if q.state == "seated" and q.global_position.distance_to(Vector3(p.x, 0, p.z)) < 0.45:
				if randf() < 0.5:
					q._emote("angry", 1.2)
					flight.add_anger(1.2)
				else:
					q._emote("heart", 1.0)
				vel = Vector3(-vel.x, 0, -vel.z).rotated(Vector3.UP, randf_range(-0.6, 0.6))

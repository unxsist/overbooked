class_name Thrown
extends Node3D
## A tossed item in flight. Caught by empty-handed crew, by a passenger who wants
## it ("Nice throw!"), dropped on the floor otherwise. Drinks splash when they land.

var flight: Node
var item: Item
var vel := Vector3.ZERO
var thrower: Node = null
var age := 0.0
const GRAVITY := 13.0


static func launch(f: Node, it: Item, from: Vector3, dir: Vector3, by: Node) -> Thrown:
	var t := Thrown.new()
	t.flight = f
	t.item = it
	t.thrower = by
	t.position = from
	t.vel = dir.normalized() * 7.0 + Vector3.UP * 3.0
	f.world.add_child(t)
	if it.get_parent():
		it.get_parent().remove_child(it)
	t.add_child(it)
	it.position = Vector3.ZERO
	Audio.play("throw", -6.0, 0.15)
	return t


func _physics_process(dt: float) -> void:
	age += dt
	vel.y -= GRAVITY * dt
	var next := global_position + vel * dt
	item.rotation.y += dt * 12.0
	# stay inside the cabin; bounce off the walls
	var hw: float = flight.cabin.hw - 0.15
	if absf(next.z) > hw:
		vel.z = -vel.z * 0.4
		next.z = clampf(next.z, -hw, hw)
	next.x = clampf(next.x, 0.3, flight.cabin.xb - 0.3)
	global_position = next
	if age > 0.12:
		for a in flight.attendants:
			if a != thrower and a.held == null and a.pushing == null and not a.strapped \
					and a.global_position.distance_to(Vector3(next.x, 0, next.z)) < 0.55 and next.y < 1.6:
				_caught_by(a)
				return
		var t: String = item.serves()
		if t != "":
			for sr in flight.cabin.seat_rows:
				if sr.interact_pos().distance_to(Vector3(next.x, 0, next.z)) < 0.6:
					var p: Node = sr.best_accepting(t)
					if p:
						p.fulfill(item.kind)
						flight.add_tips(3, p.global_position + Vector3.UP * 2.2, "Trick shots")
						flight.popup(tr("Nice throw!"), p.global_position + Vector3.UP * 2.4, Color("7fd0ff"))
						FX.burst(flight.world, p.global_position + Vector3.UP * 1.3, "stars", 6)
						item.queue_free()
						queue_free()
						return
	if next.y <= 0.05:
		_land()


func _caught_by(a: Node) -> void:
	remove_child(item)
	a.hold_item(item)
	Audio.play("catch", -4.0, 0.1)
	FX.burst(flight.world, a.global_position + Vector3.UP * 1.0, "sparkle")
	flight.popup(tr("Catch!"), a.global_position + Vector3.UP * 1.8, Color("7fe08a"))
	queue_free()


func _land() -> void:
	var pos := Vector3(global_position.x, 0, global_position.z)
	if item.is_drink():
		flight.spawn_puddle(pos)
		FX.burst(flight.world, pos + Vector3.UP * 0.1, "splash")
		Audio.play("splash", -4.0)
		item.queue_free()
	else:
		remove_child(item)
		flight.drop_on_floor(item, pos)
		Audio.play("drop", -6.0)
	queue_free()

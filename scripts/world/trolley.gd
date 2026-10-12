class_name Trolley
extends CharacterBody3D
## Service trolley: a mobile serving station that blocks the aisle.
## Grab to push/release. Use on an adjacent row to serve from its stock.
## Park it on the galley dock to restock and empty its trash.

const MAX_STOCK := 6
const MAX_TRASH := 8
const PUSH_SPEED := 2.6

var flight: Node
var livery := Color.RED
var pusher: Attendant = null
var heading := Vector3(1, 0, 0)  # direction the trolley front points
var stock := {"coffee": MAX_STOCK, "water": MAX_STOCK, "meal": 0}
var max_stock := MAX_STOCK      # raised by the Hangar "Bigger Trolley" upgrade
var trash := 0
var meals_enabled := false
var visual: MeshInstance3D
var dock_pos := Vector3.ZERO
var docked := true
var _restock_t := 0.0
var _last_ratio := -1
var stock_label: Label3D
var drift := Vector3.ZERO
var _shape: CollisionShape3D


func _ready() -> void:
	collision_layer = 8
	collision_mask = 1 | 2 | 4 | 8
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.56, 0.9, 0.82)  # wide enough that nobody slips past it in the aisle
	_shape.shape = box
	_shape.position.y = 0.45
	add_child(_shape)
	visual = MeshInstance3D.new()
	visual.scale = Vector3(1.25, 1.0, 1.0)
	add_child(visual)
	stock_label = Label3D.new()
	stock_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	stock_label.no_depth_test = true
	stock_label.pixel_size = 0.012
	stock_label.font_size = 24
	stock_label.outline_size = 8
	stock_label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	stock_label.position = Vector3(0, 1.45, 0)
	stock_label.render_priority = 9
	add_child(stock_label)
	if meals_enabled:
		stock.meal = MAX_STOCK
	_refresh()
	add_to_group("interactable")
	_apply_heading()


func _apply_heading() -> void:
	rotation.y = atan2(-heading.x, -heading.z)


func _refresh() -> void:
	var total := 0
	var maxt := max_stock * (3 if meals_enabled else 2)
	for k in stock:
		total += stock[k]
	var r := int(round(4.0 * total / float(maxt)))
	if r != _last_ratio:
		_last_ratio = r
		visual.mesh = MetaCosmetics.trolley_mesh(livery, _accent(), clampf(r / 4.0, 0.0, 1.0))  # Crew Locker skin
	var txt := "C%d W%d" % [stock.coffee, stock.water]
	if meals_enabled:
		txt += " M%d" % stock.meal
	if trash > 0:
		txt += " T%d" % trash
	stock_label.text = tr("EMPTY - restock at dock") if total == 0 else ""
	stock_label.modulate = Color("ffe9a8") if total > 0 else Color("ff8a7a")
	stock_label.visible = not docked


func _accent() -> Color:
	if flight and "plane" in flight:
		var p: Dictionary = flight.plane
		return p.get("accent", Color("f2c230"))
	return Color("f2c230")


func can_serve(type: String) -> bool:
	if type == "trash":
		return trash < MAX_TRASH
	return stock.get(type, 0) > 0


func take_stock(type: String) -> void:
	if type == "trash":
		trash += 1
	else:
		stock[type] = maxi(0, stock[type] - 1)
	_refresh()


# ------------------------------------------------------------------ interaction

func interact_pos() -> Vector3:
	return global_position


func can_target(att) -> bool:
	return pusher == null and att.held == null or (att.held and att.held.kind == "trash" and trash < MAX_TRASH)


func grab(att) -> bool:
	if att.held and att.held.kind == "trash":
		att.release_item().queue_free()
		trash += 1
		_refresh()
		Audio.play("drop", -6.0)
		return true
	if pusher == null and att.held == null:
		pusher = att
		att.pushing = self
		att.add_collision_exception_with(self)
		add_collision_exception_with(att)
		docked = false
		stock_label.visible = true
		# attach at the end closest to the attendant
		var to: Vector3 = att.global_position - global_position
		to.y = 0
		if to.dot(heading) > 0.0:
			heading = -heading
		_apply_heading()
		_snap_pusher()
		Audio.play("pickup", -8.0)
		return true
	return false


func use(_att, _dt: float) -> float:
	return -1.0


func release(att) -> void:
	if pusher != att:
		return
	att.pushing = null
	att.remove_collision_exception_with(self)
	remove_collision_exception_with(att)
	pusher = null
	Audio.loop("trolley", "trolley_loop", false)
	if global_position.distance_to(dock_pos) < 0.7:
		dock()


func dock() -> void:
	docked = true
	global_position = dock_pos
	heading = Vector3(1, 0, 0)
	_apply_heading()
	stock_label.visible = false
	flight.popup(tr("Docked"), global_position + Vector3.UP * 1.3, Color("f7c843"))


func _snap_pusher() -> void:
	if pusher:
		pusher.global_position = global_position - heading * 0.62
		pusher.facing = heading


func in_aisle_zone() -> bool:
	return flight.in_aisle_zone(global_position)


## Move trolley + pusher together. Returns movement speed for animation.
func push_move(att: Attendant, input: Vector3, dt: float) -> float:
	if input.length() < 0.15:
		Audio.loop("trolley", "trolley_loop", false)
		_snap_pusher()
		return 0.0
	var dir := input.normalized()
	var aisle := in_aisle_zone()
	if aisle:
		# locked to the aisle axis
		dir = Vector3(signf(dir.x) if absf(dir.x) > 0.2 else 0.0, 0, 0)
		if dir == Vector3.ZERO:
			return 0.0
		var want_heading := Vector3(signf(heading.x), 0, 0)
		heading = want_heading
	else:
		if dir.dot(heading) > -0.3:
			heading = Util.turn_toward(heading, dir, dt * 7.0)
	_apply_heading()
	var spd := PUSH_SPEED * (0.55 if flight.turbulence_on else 1.0)
	var motion := dir * spd * dt
	if aisle:
		motion.z = -global_position.z * minf(1.0, dt * 10.0)
	var moved := _try_move(motion)
	if not moved:
		moved = _try_move(Vector3(motion.x, 0, 0)) or _try_move(Vector3(0, 0, motion.z))
	_snap_pusher()
	Audio.loop("trolley", "trolley_loop", moved, -10.0)
	if moved:
		var d := global_position.distance_to(dock_pos)
		if d < 0.5:
			flight.dock_hint(self)
	return spd if moved else 0.0


func _try_move(motion: Vector3) -> bool:
	if motion.length() < 0.0001:
		return false
	var xf := global_transform
	if test_move(xf, motion):
		return false
	var pxf := pusher.global_transform
	pxf.origin = global_position + motion - heading * 0.62
	if pusher.test_move(pxf, Vector3(0, 0.001, 0)):
		return false
	global_position += motion
	return true


## Dash while pushing: quick shove forward.
func shove(att) -> void:
	if att.dash_cd > 0.0:
		return
	att.dash_cd = 0.8
	for i in 6:
		if not _try_move(heading * 0.07):
			break
	_snap_pusher()
	Audio.play("dash", -8.0)


func _physics_process(dt: float) -> void:
	if docked:
		_restock_t += dt
		if _restock_t > 0.35:
			_restock_t = 0.0
			var changed := false
			if trash > 0:
				trash -= 1
				changed = true
			else:
				for k in ["coffee", "water", "meal"]:
					if k == "meal" and not meals_enabled:
						continue
					if stock[k] < max_stock:
						stock[k] += 1
						changed = true
						break
			if changed:
				_refresh()
	elif pusher == null and flight.inertia_push().length() > 0.5:
		# loose trolley careens down the cabin when the plane accelerates or brakes
		var col0 := move_and_collide(flight.inertia_push() * dt * 0.8)
		if col0 and col0.get_collider() is Passenger:
			flight.add_anger(0.5)
	elif pusher == null and flight.turbulence_on:
		# unsecured trolley rolls around during turbulence
		if randf() < dt * 1.2:
			drift = Vector3(randf_range(-1, 1), 0, 0) * 1.6
		var m := drift * dt
		if in_aisle_zone():
			m.z = -global_position.z * minf(1.0, dt * 10.0)
		var col := move_and_collide(m)
		if col:
			var c := col.get_collider()
			if c is Passenger or c is Attendant:
				flight.add_anger(0.8)
				if c is Passenger:
					c.rig.wobble = 1.0
				Audio.play("squeeze", -6.0, 0.3, 0.5)
				if flight.get("juice"):
					flight.juice.bonk(col.get_position(), c, 0.6)
			drift = -drift * 0.5
		drift = drift.move_toward(Vector3.ZERO, dt * 0.6)
	global_position.y = 0.0

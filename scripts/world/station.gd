class_name Station
extends Node3D
## Base interactable. Default behavior is a counter with a single item slot.
## Interaction protocol (duck-typed, also used by Trolley/Passenger/SeatRow):
##   interact_pos() -> Vector3, can_target(att) -> bool,
##   grab(att) -> bool, use(att, dt) -> float (progress 0..1, or -1 if not usable)

var flight: Node = null
var slot_item: Item = null
var slot_pos := Vector3(0, 0.95, 0)
var interact_offset := Vector3.ZERO
var accepts_items := true
var bar: Billboard
var label := ""
## Airline colours (set by the cabin before the station enters the tree).
var livery := Color("e8433f")
var accent := Color("f2c230")


func _ready() -> void:
	add_to_group("interactable")


func interact_pos() -> Vector3:
	return global_position + global_transform.basis * interact_offset


func can_target(_att) -> bool:
	return true


func grab(att) -> bool:
	if att.held and slot_item == null and accepts_items:
		place(att.release_item())
		Audio.play("drop", -4.0)
		return true
	if att.held == null and slot_item:
		att.hold_item(take())
		return true
	return false


func use(_att, _dt: float) -> float:
	return -1.0


func place(it: Item) -> void:
	slot_item = it
	if it.get_parent():
		it.get_parent().remove_child(it)
	add_child(it)
	it.position = slot_pos
	it.rotation = Vector3.ZERO


func take() -> Item:
	var it := slot_item
	slot_item = null
	if it and it.get_parent() == self:
		remove_child(it)
	return it


func show_progress(f: float, col := Color("5ccb6b")) -> void:
	if bar == null:
		bar = Billboard.make(Icons.bar(0, col))
		bar.position = Vector3(0, 1.55, 0)
		add_child(bar)
	bar.visible = f >= 0.0
	if f >= 0.0:
		bar.texture = Icons.bar(f, col)


## Small floating pixel icon that tells players what a station is.
func add_icon(name: String) -> void:
	var b := Billboard.make(Icons.tex(name), 0.022)
	b.position = Vector3(0, 1.75, -0.1)
	b.modulate = Color(1, 1, 1, 0.85)
	b.render_priority = 5
	add_child(b)


func mesh_node(mesh: Mesh, pos := Vector3.ZERO, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = rot_y
	add_child(mi)
	return mi

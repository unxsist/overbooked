class_name OverheadBin
extends Station
## Luggage bin above two rows. Passengers stow bags here; must be closed for takeoff.

var capacity := 3
var bags := 0
var is_open := false
var visual: MeshInstance3D
var bag_meshes: Array[MeshInstance3D] = []
var full_icon: Billboard
var mount_height := 1.6
var side := -1


func _ready() -> void:
	super()
	visual = mesh_node(CabinModels.overhead_bin(false, accent), Vector3(0, mount_height, 0))
	label = "Bin"
	full_icon = Billboard.make(Icons.tex("bag"), 0.025)
	full_icon.modulate = Color(1, 1, 1, 0.0)
	add_child(full_icon)


func has_space(tag := "") -> bool:
	return bags + (2 if tag == "ski" else 1) <= capacity


func add_bag(seed_tag := "") -> void:
	bags += 2 if seed_tag == "ski" else 1
	set_open(true)
	var mi := MeshInstance3D.new()
	mi.mesh = Models.item("bag", seed_tag)
	mi.rotation.y = PI * 0.5
	mi.position = Vector3(-0.75 + (bags - 1) * (1.5 / maxf(1.0, capacity - 1.0)), mount_height + 0.07, 0.0)
	mi.scale = Vector3.ONE * 0.9
	add_child(mi)
	bag_meshes.append(mi)
	Audio.play("luggage", -3.0)


func take_bag() -> void:
	if bags <= 0:
		return
	bags -= 1
	set_open(true)
	if not bag_meshes.is_empty():
		bag_meshes.pop_back().queue_free()
	Audio.play("luggage", -8.0, 0.2, 0.3)


## Turbulence: the lid pops and some bags tumble into the aisle.
func burst() -> int:
	if bags <= 0:
		return 0
	var n := mini(bags, randi_range(1, 2))
	for i in n:
		take_bag()
	set_open(true)
	Audio.play("bags_fall")
	return n


func set_open(o: bool) -> void:
	if is_open == o:
		return
	is_open = o
	visual.mesh = CabinModels.overhead_bin(o, accent)
	for b in bag_meshes:
		b.visible = o
	if not o:
		Audio.play("bin_close", -2.0)


func can_target(att) -> bool:
	return (att.held and att.held.kind == "bag") or (att.held == null and is_open)


func grab(att) -> bool:
	if att.held and att.held.kind == "bag":
		if not has_space(att.held.state):
			flight.popup(tr("Full!"), global_position + Vector3.UP * 2.2, Color("e8433f"))
			Audio.play("fail", -10.0)
			return true
		var it: Item = att.release_item()
		if it.owner_passenger and is_instance_valid(it.owner_passenger):
			it.owner_passenger.bag_stowed(self)
		else:
			flight.add_tips(4, global_position + Vector3.UP * 2.2)
		add_bag(it.state)
		it.queue_free()
		return true
	if att.held == null and is_open:
		set_open(false)
		return true
	return false


func use(att, _dt: float) -> float:
	if att.held == null and is_open:
		set_open(false)
		return 1.0
	return -1.0

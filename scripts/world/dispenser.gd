class_name Dispenser
extends Station
## Infinite source of an item kind. Returning the same kind puts it back.

var kind := "water"
var item_state := ""
var capacity := -1  # -1 infinite; >=0 limited stock that can be returned (e.g. crew closet bags)
var stock := 0
var pour := 0.0


func _init(k := "water") -> void:
	kind = k


func _ready() -> void:
	super()
	var variant := {"meals": "cart", "blankets": "doors", "closet": "doors", "extinguisher": "doors"}
	mesh_node(CabinModels.counter(variant.get(kind, "drawers"), livery))
	var vis := {"water": "water", "meals": "meals", "blankets": "blankets", "extinguisher": "extinguisher", "closet": "bags", "snacks": "snacks"}
	if vis.has(kind):
		mesh_node(CabinModels.dispenser(vis[kind]), Vector3(0, 15 * Models.S, 0.05))
	interact_offset = Vector3(0, 0, -0.55)
	label = kind.capitalize()
	var icons := {"water": "water", "meals": "meal", "blankets": "blanket", "extinguisher": "fire", "closet": "bag", "snacks": "snack"}
	if icons.has(kind):
		add_icon(icons[kind])
	if kind == "water":
		# the bar: hold USE to pour a glass of wine
		var b := Billboard.make(Icons.tex("wine"), 0.022)
		b.position = Vector3(0.28, 1.75, -0.1)
		b.modulate = Color(1, 1, 1, 0.85)
		b.render_priority = 5
		add_child(b)
		var bottle := Vox.new()
		bottle.box(0, 0, 0, 2, 5, 2, Color("3a1a22")).box(0, 5, 0, 2, 7, 2, Color("2a2a2a")).box(0, 2, -1, 2, 4, 0, Color("f2e6c8"))
		bottle.box(3, 0, 0, 5, 5, 2, Color("2f5a2a")).box(3, 5, 0, 5, 7, 2, Color("d8b24a"))
		mesh_node(bottle.build(Models.S), Vector3(0.3, 15 * Models.S, -0.15))


func item_kind() -> String:
	match kind:
		"meals": return "meal"
		"blankets": return "blanket"
		"snacks": return "snack"
	return kind


func use(att, dt: float) -> float:
	if kind != "water" or att.held != null:
		return -1.0
	pour += dt
	if pour >= 0.9:
		pour = 0.0
		att.hold_item(Item.make("wine"))
		Audio.play("coffee_pour", -8.0, 0.2)
		return 1.0
	return pour / 0.9


func grab(att) -> bool:
	if kind == "closet":
		# accepts passenger bags up to capacity; hands them back out
		if att.held and att.held.kind == "bag" and stock < capacity:
			var it: Item = att.release_item()
			if it.owner_passenger and is_instance_valid(it.owner_passenger):
				it.owner_passenger.bag_stowed(null)
			it.queue_free()
			stock += 1
			Audio.play("luggage")
			flight.popup(tr("Stowed"), global_position + Vector3.UP * 1.4, Color("9a6be0"))
			return true
		return false
	if att.held == null:
		var st := "cold" if kind == "meals" else item_state
		att.hold_item(Item.make(item_kind(), st))
		Audio.play("pickup", -6.0)
		return true
	if att.held.kind == item_kind() and (kind != "meals" or att.held.state == "cold"):
		att.release_item().queue_free()
		Audio.play("drop", -6.0)
		return true
	return false

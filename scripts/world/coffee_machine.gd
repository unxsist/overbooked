class_name CoffeeMachine
extends Station
## Press grab to start brewing; grab again once ready to take the coffee.

const BREW_TIME := 2.2
var brewing := -1.0
var light: OmniLight3D


func _ready() -> void:
	super()
	mesh_node(Models.counter())
	mesh_node(Models.coffee_machine(), Vector3(0, 15 * Models.S, 0.1))
	interact_offset = Vector3(0, 0, -0.55)
	slot_pos = Vector3(0, 15 * Models.S, -0.15)
	accepts_items = false
	label = "Coffee"
	add_icon("coffee")
	light = OmniLight3D.new()
	light.light_color = Color("ff9a4a")
	light.omni_range = 1.4
	light.light_energy = 0.0
	light.position = Vector3(0, 1.3, -0.3)
	add_child(light)


func grab(att) -> bool:
	if att.held == null and slot_item:
		att.hold_item(take())
		Audio.play("pickup", -6.0)
		return true
	if att.held == null and brewing < 0.0 and slot_item == null:
		brewing = 0.0
		Audio.play("coffee_pour", -4.0)
		return true
	if att.held and att.held.kind == "coffee" and slot_item == null and brewing < 0.0:
		place(att.release_item())
		return true
	return false


func _process(dt: float) -> void:
	if brewing >= 0.0:
		brewing += dt
		show_progress(brewing / BREW_TIME, Color("a0663a"))
		light.light_energy = 0.6 + sin(brewing * 12.0) * 0.2
		if brewing >= BREW_TIME:
			brewing = -1.0
			show_progress(-1.0)
			light.light_energy = 0.0
			place(Item.make("coffee"))
			Audio.play("oven_ding", -10.0, 0.0)

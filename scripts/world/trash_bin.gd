class_name TrashBin
extends Station
## Destroys trash and burnt food.


func _ready() -> void:
	super()
	mesh_node(CabinModels.counter("trash", livery))
	mesh_node(CabinModels.dispenser("trash"), Vector3(0, 15 * Models.S, 0.05))
	interact_offset = Vector3(0, 0, -0.55)
	label = "Trash"
	add_icon("trash")


func grab(att) -> bool:
	if att.held and att.held.kind in ["trash", "meal", "coffee", "water", "blanket", "snack", "wine", "beachball"]:
		att.release_item().queue_free()
		Audio.play("drop", -2.0)
		return true
	return false

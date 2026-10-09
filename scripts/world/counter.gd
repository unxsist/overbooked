class_name Counter
extends Station
## Plain galley counter that holds one item.


func _ready() -> void:
	super()
	mesh_node(CabinModels.counter("drawers", livery))
	interact_offset = Vector3(0, 0, -0.55)
	label = "Counter"

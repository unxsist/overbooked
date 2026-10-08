class_name FloorSpot
extends Station
## Temporary spot holding an item dropped on the floor.


func _ready() -> void:
	super()
	slot_pos = Vector3(0, 0.02, 0)
	label = "Floor"


func grab(att) -> bool:
	if att.held == null and slot_item:
		att.hold_item(take())
		queue_free()
		return true
	return false

class_name SeatRow
extends Station
## One side of one seat row, interacted with from the aisle.
## Serves held items, collects trash, handles hold-USE fixes (call bells, babies,
## seatbelts, fights, snorers...), serves from an adjacent trolley, returns runaway
## kids and dogs, escorts the doctor, and holds items left behind when deplaning.

const TROLLEY_TYPES := ["coffee", "water", "meal", "trash"]

var row := 0
var side := 1
var seats: Array = []  # [{idx, pos, passenger}]
var bin: OverheadBin
var lost: Array = []   # [{item: Item, owner: Passenger}]


func _ready() -> void:
	super()
	label = "Row %d" % (row + 1)


func passengers() -> Array:
	var out := []
	for s in seats:
		var p = s.passenger
		if p and is_instance_valid(p) and p.state in ["seated", "deplane_wait"]:
			out.append(p)
	return out


func best(types: Array) -> Node:
	var bestp: Node = null
	var bt := INF
	for p in passengers():
		if p.request.is_empty() or not types.has(p.request.type):
			continue
		if p.request.time < bt:
			bt = p.request.time
			bestp = p
	return bestp


func best_accepting(t: String) -> Node:
	var bestp: Node = null
	var bt := INF
	for p in passengers():
		if p.accepts(t) and p.request.time < bt:
			bt = p.request.time
			bestp = p
	return bestp


func _doctor() -> Passenger:
	for p in passengers():
		if p.doctor_waiting:
			return p
	return null


func _patient() -> Passenger:
	for p in passengers():
		if not p.request.is_empty() and p.request.type == "doctor":
			return p
	return null


func _owns_kid(att) -> bool:
	return att.held and att.held.kind == "kid" and att.held.owner_passenger \
		and is_instance_valid(att.held.owner_passenger) and att.held.owner_passenger.row_node == self


func add_lost(kind: String, owner: Passenger) -> void:
	var it := Item.make(kind)
	it.owner_passenger = owner
	add_child(it)
	it.global_position = owner.seat.pos + Vector3(0, 0.46, 0)
	lost.append({"item": it, "owner": owner})
	flight.popup(tr("Left their %s!") % tr(Prompts.ITEM_NAMES.get(kind, kind)), it.global_position + Vector3.UP * 1.2, Color("ffd76a"))


func can_target(att) -> bool:
	if att.held == null:
		if not lost.is_empty() or _doctor() != null and att.get("follower") == null:
			return true
		if att.get("follower") and _patient():
			return true
		for p in passengers():
			if not p.request.is_empty():
				return true
		return false
	if _owns_kid(att):
		return true
	var t: String = att.held.serves()
	for p in passengers():
		if p.accepts(t):
			return true
	return false


func grab(att) -> bool:
	if att.held:
		if _owns_kid(att):
			var kid: Passenger = att.held.owner_passenger
			att.release_item().queue_free()
			kid.return_from_carry()
			flight.add_tips(12, kid.global_position + Vector3.UP * 1.6)
			flight.popup(tr("Back to your seat!"), kid.global_position + Vector3.UP * 1.9, Color("7fe08a"))
			return true
		var t: String = att.held.serves()
		if t == "":
			if att.held.kind == "meal":
				flight.popup(tr("Burnt food?!") if att.held.state == "burnt" else tr("Cold food?!"), interact_pos() + Vector3.UP * 1.4, Color("e8433f"))
				Audio.play("grumble", -4.0)
			return false
		var p := best_accepting(t)
		if p == null:
			return false
		var kind: String = att.held.kind
		att.release_item().queue_free()
		p.fulfill(kind)
		return true
	# empty hands
	if att.get("follower") and is_instance_valid(att.follower):
		var patient := _patient()
		if patient:
			att.follower.start_treating(patient)
			att.follower = null
			return true
	var doc := _doctor()
	if doc and att.get("follower") == null:
		doc.start_following(att)
		att.follower = doc
		flight.popup(tr("Lead the way!"), doc.global_position + Vector3.UP * 1.9, Color("7fe08a"))
		return true
	if not lost.is_empty():
		var entry: Dictionary = lost.pop_front()
		var it: Item = entry.item
		remove_child(it)
		att.hold_item(it)
		return true
	var tp := best(["trash"])
	if tp:
		tp.fulfill()
		att.hold_item(Item.make("trash"))
		Audio.play("pickup", -6.0)
		return true
	return false


func use(att, dt: float) -> float:
	var p := best(Passenger.HOLD.keys())
	var trolley = flight.trolley_near(att, 1.5)
	var from_trolley := false
	if p == null and trolley and att.held == null:
		var types := []
		for t in TROLLEY_TYPES:
			if trolley.can_serve(t):
				types.append(t)
		p = best(types)
		from_trolley = p != null
	if p == null:
		return -1.0
	var need: float = Passenger.HOLD.get(p.request.type, 0.35)
	var f: float = p.add_work(dt) / need
	if f >= 1.0:
		if from_trolley:
			trolley.take_stock(p.request.type)
			if p.request.type == "trash":
				Audio.play("drop", -6.0)
		p.complete_work()
		return 1.0
	return f

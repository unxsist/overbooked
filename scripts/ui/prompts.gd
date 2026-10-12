class_name Prompts
extends RefCounted
## Context prompts: what GRAB / USE will do right now for an attendant.
## Pure inspection (never mutates game state). Returns [[action, text], ...]
## where action is "grab", "use", "hold" (hold USE) or "" (status text only).

const ITEM_NAMES := {
	"water": "water", "coffee": "coffee", "meal": "burger", "snack": "popcorn", "blanket": "blanket",
	"wine": "wine", "trash": "trash", "bag": "bag", "extinguisher": "extinguisher", "kid": "kid",
	"dog": "dog", "chicken": "chicken", "beachball": "beach ball", "phone": "phone", "teddy": "teddy",
	"passport": "passport", "perfume": "perfume", "chocolate": "chocolate", "shades": "shades",
	"plushie": "plushie", "trophy": "trophy", "corgi": "corgi",
}
const HOLD_VERBS := {
	"call": "Answer call bell", "baby": "Soothe the baby", "belt": "Buckle seatbelt", "tray": "Stow tray table",
	"phone": "Flight mode, please!", "fight": "Break up the fight", "snore": "Nudge the snorer",
	"chatter": "Shush the chatterbox", "music": "Cut him off", "screen": "Calm them down", "wake": "Wake them up",
	"haggle": "Haggle (let go in the gold zone!)", "unruly": "Calm them down", "brace": "Brace! Heads down!",
	"cranky": "Tuck them in",
}


static func item_name(it: Item) -> String:
	if it == null:
		return ""
	if it.kind == "meal":
		return {"cold": "cold burger", "hot": "hot burger", "burnt": "burnt burger"}.get(it.state, "burger")
	if it.kind == "bag" and it.state == "ski":
		return "ski bag"
	return ITEM_NAMES.get(it.kind, it.kind)


static func for_target(att: Attendant, t: Node) -> Array:
	var out: Array = []
	var held: Item = att.held
	if att.strapped:
		return [["", "Strapped in"]]
	# season-2 stations and passengers owned by a mechanic describe themselves
	if t != null and t.has_method("custom_prompts"):
		var cp: Variant = t.custom_prompts(att)
		if cp != null:
			return cp
	if att.pushing:
		out.append(["grab", "Let go of trolley"])
		if t is SeatRow and _trolley_serves(att, t):
			out.append(["hold", "Serve from trolley"])
		return out
	if t == null:
		if held:
			if not held.kind in ["kid", "dog", "chicken", "extinguisher"]:
				out.append(["use", "Throw " + item_name(held)])
			if not held.kind in ["kid", "dog", "chicken"]:
				out.append(["grab", "Drop " + item_name(held)])
		return out
	if t is SeatRow:
		return _seat_row(att, t)
	if t is Passenger:
		var p: Passenger = t
		if held and held.owner_passenger == p:
			return [["grab", "Return " + item_name(held)]]
		match p.state:
			"need_bag": out.append(["grab", "Take their bag"])
			"running": out.append(["grab", "Catch the kid"])
			"early_stand": out.append(["hold", "Sit them down"])
		return out
	if t is Pet:
		return [["grab", "Catch the " + t.kind]]
	if t is BeachBall:
		return [["grab", "Grab the beach ball"]]
	if t is Trolley:
		if held and held.kind == "trash":
			return [["grab", "Trash into trolley"]]
		return [["grab", "Push trolley"]]
	if t is OverheadBin:
		if held and held.kind == "bag":
			return [["grab", "Stow bag" if t.has_space(held.state) else "Bin is full!"]]
		return [["grab", "Close bin"]]
	if t is CoffeeMachine:
		if t.slot_item:
			return [["grab", "Take coffee"]] if held == null else [["", "Coffee ready!"]]
		if t.brewing >= 0.0:
			return [["", "Brewing..."]]
		return [["grab", "Brew coffee"]] if held == null else []
	if t is Oven:
		if t.on_fire:
			if held and held.kind == "extinguisher":
				return [["hold", "Put out the fire!"]]
			return [["", "FIRE! Grab the extinguisher"]]
		if t.slot_item == null:
			if held and held.kind == "meal" and held.state != "burnt":
				return [["grab", "Heat " + item_name(held)]]
			return [["", "Oven: needs a cold burger tray"]]
		if held:
			return []
		match t.slot_item.state:
			"cold": return [["", "Heating..."]]
			"hot": return [["grab", "Take hot burger"]]
			"burnt": return [["grab", "Take burnt tray"]]
		return []
	if t is TrashBin:
		if held and held.kind in ["trash", "meal", "coffee", "water", "blanket", "snack", "wine", "beachball"]:
			return [["grab", "Throw away " + item_name(held)]]
		return []
	if t is Dispenser:
		var d: Dispenser = t
		if d.kind == "closet":
			if held and held.kind == "bag":
				return [["grab", "Stow in crew closet" if d.stock < d.capacity else "Closet is full!"]]
			return []
		if held == null:
			out.append(["grab", "Take " + ITEM_NAMES.get(d.item_kind(), d.item_kind())])
			if d.kind == "water":
				out.append(["hold", "Pour wine"])
		elif held.kind == d.item_kind():
			out.append(["grab", "Put back"])
		return out
	if t is Toilet:
		if t.dirty and t.occupant == null:
			return [["hold", "Clean the lavatory"]]
		return []
	if t is Puddle:
		return [["hold", "Mop up the spill"]]
	if t is BoardingDoor:
		if t.flight.phase == "deplane":
			return [["hold", "Open the door"]]
		return [["hold", "Close the door"]]
	if t is DemoSpot:
		return [["hold", "Safety demonstration"]]
	if t is CockpitDoor:
		if t.wants_coffee and held and held.kind == "coffee":
			return [["grab", "Give the captain his coffee"]]
		if t.outage:
			return [["hold", "Reboot the screens"]]
		return []
	if t is FloorSpot:
		if held == null and t.slot_item:
			return [["grab", "Pick up " + item_name(t.slot_item)]]
		return []
	if t is Station:
		if held and t.slot_item == null and t.accepts_items:
			return [["grab", "Put down " + item_name(held)]]
		if held == null and t.slot_item:
			return [["grab", "Take " + item_name(t.slot_item)]]
	return out


static func _trolley_serves(att: Attendant, row: SeatRow) -> bool:
	var tr = att.flight.trolley_near(att, 1.5)
	if tr == null:
		return false
	for p in row.passengers():
		if not p.request.is_empty() and p.request.type in SeatRow.TROLLEY_TYPES and tr.can_serve(p.request.type):
			return true
	return false


static func _seat_row(att: Attendant, row: SeatRow) -> Array:
	var out: Array = []
	var held: Item = att.held
	if held:
		if held.kind == "kid" and held.owner_passenger and held.owner_passenger.row_node == row:
			return [["grab", "Return the kid"]]
		var t := held.serves()
		if t != "" and row.best_accepting(t):
			var p: Passenger = row.best_accepting(t)
			if p.request.type == "ring":
				return [["grab", "Give bubbly to the couple"]]
			if p.wine_guy and t == "water":
				return [["grab", "Water instead of wine"]]
			return [["grab", "Serve " + item_name(held)]]
		return out
	if att.follower and is_instance_valid(att.follower) and row._patient():
		return [["grab", "Doctor, this way!"]]
	if row._doctor() and att.follower == null:
		return [["grab", "Escort the doctor"]]
	if not row.lost.is_empty():
		return [["grab", row.lost[0].get("verb", "Pick up lost ") + ITEM_NAMES.get(row.lost[0].item.kind, "item")]]
	if row.best(["trash"]):
		out.append(["grab", "Collect trash"])
	var h := row.best(Passenger.HOLD.keys())
	if h:
		out.append(["hold", HOLD_VERBS.get(h.request.type, "Help")])
	elif _trolley_serves(att, row):
		out.append(["hold", "Serve from trolley"])
	if out.is_empty():
		# show what they want so the icon is never a mystery
		for p in row.passengers():
			if not p.request.is_empty():
				return [["", "Wants: " + _want_text(p.request.type)]]
	return out


static func _want_text(type: String) -> String:
	match type:
		"meal": return "a hot burger (oven)"
		"wine": return "wine (hold USE at the bar)"
		"ring": return "bubbly (hold USE at the bar)"
		"coffee": return "coffee (coffee machine)"
		"doctor": return "a doctor! Find the green cross"
		"dog", "chicken": return "their %s back!" % type
		"lost": return "their lost item"
		"toilet": return "the lavatory"
	return ITEM_NAMES.get(type, type)


## True if one of the prompts uses the USE button (so tapping USE shouldn't throw).
static func has_use(att: Attendant, t: Node) -> bool:
	if t == null:
		return false
	for p in for_target(att, t):
		if p[0] == "hold" or (p[0] == "use" and not p[1].begins_with("Throw")):
			return true
	return false

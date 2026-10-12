class_name Prompts
extends RefCounted
## Context prompts: what GRAB / USE will do right now for an attendant.
## Pure inspection (never mutates game state). Returns [[action, text], ...]
## where action is "grab", "use", "hold" (hold USE) or "" (status text only).
## The texts come back translated. Item names are bare nouns slotted into "Take %s" etc.

# i18n: "water", "coffee", "burger", "popcorn", "blanket", "wine", "trash", "bag", "extinguisher"
# i18n: "kid", "dog", "chicken", "phone", "teddy", "passport", "perfume", "chocolate", "shades"
# i18n: "plushie", "trophy", "corgi", "cold burger", "hot burger", "burnt burger", "ski bag", "item"
# i18n-const: ITEM_NAMES
const ITEM_NAMES := {
	"water": "water", "coffee": "coffee", "meal": "burger", "snack": "popcorn", "blanket": "blanket",
	"wine": "wine", "trash": "trash", "bag": "bag", "extinguisher": "extinguisher", "kid": "kid",
	"dog": "dog", "chicken": "chicken", "beachball": "beach ball", "phone": "phone", "teddy": "teddy",
	"passport": "passport", "perfume": "perfume", "chocolate": "chocolate", "shades": "shades",
	"plushie": "plushie", "trophy": "trophy", "corgi": "corgi",
}
# i18n-const: HOLD_VERBS
# i18n: "Help"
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
		return I18n.t({"cold": "cold burger", "hot": "hot burger", "burnt": "burnt burger"}.get(it.state, "burger"))
	if it.kind == "bag" and it.state == "ski":
		return I18n.t("ski bag")
	return I18n.t(ITEM_NAMES.get(it.kind, it.kind))


## The "throw what you're holding" prompt (also how has_use() recognises it).
static func _throw_text(held: Item) -> String:
	return I18n.t("Throw %s") % item_name(held)


static func for_target(att: Attendant, t: Node) -> Array:
	var out: Array = []
	var held: Item = att.held
	if att.strapped:
		return [["", I18n.t("Strapped in")]]
	# season-2 stations and passengers owned by a mechanic describe themselves
	if t != null and t.has_method("custom_prompts"):
		var cp: Variant = t.custom_prompts(att)
		if cp != null:
			return cp
	if att.pushing:
		out.append(["grab", I18n.t("Let go of trolley")])
		if t is SeatRow and _trolley_serves(att, t):
			out.append(["hold", I18n.t("Serve from trolley")])
		return out
	if t == null:
		if held:
			if not held.kind in ["kid", "dog", "chicken", "extinguisher"]:
				out.append(["use", _throw_text(held)])
			if not held.kind in ["kid", "dog", "chicken"]:
				out.append(["grab", I18n.t("Drop %s") % item_name(held)])
		return out
	if t is SeatRow:
		return _seat_row(att, t)
	if t is Passenger:
		var p: Passenger = t
		if held and held.owner_passenger == p:
			return [["grab", I18n.t("Return %s") % item_name(held)]]
		match p.state:
			"need_bag": out.append(["grab", I18n.t("Take their bag")])
			"running": out.append(["grab", I18n.t("Catch the kid")])
			"early_stand": out.append(["hold", I18n.t("Sit them down")])
		return out
	if t is Pet:
		return [["grab", I18n.t("Catch the chicken") if t.kind == "chicken" else I18n.t("Catch the dog")]]
	if t is BeachBall:
		return [["grab", I18n.t("Grab the beach ball")]]
	if t is Trolley:
		if held and held.kind == "trash":
			return [["grab", I18n.t("Trash into trolley")]]
		return [["grab", I18n.t("Push trolley")]]
	if t is OverheadBin:
		if held and held.kind == "bag":
			return [["grab", I18n.t("Stow bag") if t.has_space(held.state) else I18n.t("Bin is full!")]]
		return [["grab", I18n.t("Close bin")]]
	if t is CoffeeMachine:
		if t.slot_item:
			return [["grab", I18n.t("Take coffee")]] if held == null else [["", I18n.t("Coffee ready!")]]
		if t.brewing >= 0.0:
			return [["", I18n.t("Brewing...")]]
		return [["grab", I18n.t("Brew coffee")]] if held == null else []
	if t is Oven:
		if t.on_fire:
			if held and held.kind == "extinguisher":
				return [["hold", I18n.t("Put out the fire!")]]
			return [["", I18n.t("FIRE! Grab the extinguisher")]]
		if t.slot_item == null:
			if held and held.kind == "meal" and held.state != "burnt":
				return [["grab", I18n.t("Heat %s") % item_name(held)]]
			return [["", I18n.t("Oven: needs a cold burger tray")]]
		if held:
			return []
		match t.slot_item.state:
			"cold": return [["", I18n.t("Heating...")]]
			"hot": return [["grab", I18n.t("Take hot burger")]]
			"burnt": return [["grab", I18n.t("Take burnt tray")]]
		return []
	if t is TrashBin:
		if held and held.kind in ["trash", "meal", "coffee", "water", "blanket", "snack", "wine", "beachball"]:
			return [["grab", I18n.t("Throw away %s") % item_name(held)]]
		return []
	if t is Dispenser:
		var d: Dispenser = t
		if d.kind == "closet":
			if held and held.kind == "bag":
				return [["grab", I18n.t("Stow in crew closet") if d.stock < d.capacity else I18n.t("Closet is full!")]]
			return []
		if held == null:
			out.append(["grab", I18n.t("Take %s") % I18n.t(ITEM_NAMES.get(d.item_kind(), d.item_kind()))])
			if d.kind == "water":
				out.append(["hold", I18n.t("Pour wine")])
		elif held.kind == d.item_kind():
			out.append(["grab", I18n.t("Put back")])
		return out
	if t is Toilet:
		if t.dirty and t.occupant == null:
			return [["hold", I18n.t("Clean the lavatory")]]
		return []
	if t is Puddle:
		return [["hold", I18n.t("Mop up the spill")]]
	if t is BoardingDoor:
		if t.flight.phase == "deplane":
			return [["hold", I18n.t("Open the door")]]
		return [["hold", I18n.t("Close the door")]]
	if t is DemoSpot:
		return [["hold", I18n.t("Safety demonstration")]]
	if t is CockpitDoor:
		if t.wants_coffee and held and held.kind == "coffee":
			return [["grab", I18n.t("Give the captain his coffee")]]
		if t.outage:
			return [["hold", I18n.t("Reboot the screens")]]
		return []
	if t is FloorSpot:
		if held == null and t.slot_item:
			return [["grab", I18n.t("Pick up %s") % item_name(t.slot_item)]]
		return []
	if t is Station:
		if held and t.slot_item == null and t.accepts_items:
			return [["grab", I18n.t("Put down %s") % item_name(held)]]
		if held == null and t.slot_item:
			return [["grab", I18n.t("Take %s") % item_name(t.slot_item)]]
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
			return [["grab", I18n.t("Return the kid")]]
		var t := held.serves()
		if t != "" and row.best_accepting(t):
			var p: Passenger = row.best_accepting(t)
			if p.request.type == "ring":
				return [["grab", I18n.t("Give bubbly to the couple")]]
			if p.wine_guy and t == "water":
				return [["grab", I18n.t("Water instead of wine")]]
			return [["grab", I18n.t("Serve %s") % item_name(held)]]
		return out
	if att.follower and is_instance_valid(att.follower) and row._patient():
		return [["grab", I18n.t("Doctor, this way!")]]
	if row._doctor() and att.follower == null:
		return [["grab", I18n.t("Escort the doctor")]]
	if not row.lost.is_empty():
		return [["grab", _lost_text(row.lost[0].get("verb", "Pick up lost "), ITEM_NAMES.get(row.lost[0].item.kind, "item"))]]
	if row.best(["trash"]):
		out.append(["grab", I18n.t("Collect trash")])
	var h := row.best(Passenger.HOLD.keys())
	if h:
		out.append(["hold", I18n.t(HOLD_VERBS.get(h.request.type, "Help"))])
	elif _trolley_serves(att, row):
		out.append(["hold", I18n.t("Serve from trolley")])
	if out.is_empty():
		# show what they want so the icon is never a mystery
		for p in row.passengers():
			if not p.request.is_empty():
				return [["", I18n.t("Wants: %s") % _want_text(p.request.type)]]
	return out


## Lost-property prompt. `verb` is the English prefix the mechanic stored
## ("Pick up lost ", "Pick up ", "Take the "); `noun` an ITEM_NAMES value.
static func _lost_text(verb: String, noun: String) -> String:
	var tpl: String
	match verb:
		"Pick up ": tpl = I18n.t("Pick up %s")
		"Take the ": tpl = I18n.t("Take the %s")
		_: tpl = I18n.t("Pick up lost %s")
	return tpl % I18n.t(noun)


static func _want_text(type: String) -> String:
	match type:
		"meal": return I18n.t("a hot burger (oven)")
		"wine": return I18n.t("wine (hold USE at the bar)")
		"ring": return I18n.t("bubbly (hold USE at the bar)")
		"coffee": return I18n.t("coffee (coffee machine)")
		"doctor": return I18n.t("a doctor! Find the green cross")
		"dog": return I18n.t("their dog back!")
		"chicken": return I18n.t("their chicken back!")
		"lost": return I18n.t("their lost item")
		"toilet": return I18n.t("the lavatory")
	return I18n.t(ITEM_NAMES.get(type, type))


## True if one of the prompts uses the USE button (so tapping USE shouldn't throw).
static func has_use(att: Attendant, t: Node) -> bool:
	if t == null:
		return false
	for p in for_target(att, t):
		if p[0] == "hold" or (p[0] == "use" and p[1] != _throw_text(att.held)):
			return true
	return false

class_name RequestCards
extends Control
## Crisp, readable "speech cards" drawn in the HUD over passengers and stations:
## big icon + plain-language title, a patience bar, and a "how to fix it" hint
## that appears when a crew member is close. Cards nudge apart when they overlap.

const CAT := {
	"drink": Color("5aa9ff"), "food": Color("ff9a3a"), "comfort": Color("d77be8"),
	"chore": Color("4fc56a"), "trouble": Color("ff4a4a"), "info": Color("ffd23a"),
}
const REQ := {
	# type: [title, hint, category]
	"coffee": ["Coffee", "From the coffee machine", "drink"],
	"water": ["Water", "From the water station", "drink"],
	"wine": ["Wine", "Bar: hold USE at the water station", "drink"],
	"meal": ["Hot burger", "Heat a tray in the oven", "food"],
	"snack": ["Popcorn", "From the popcorn cart", "food"],
	"blanket": ["Blanket", "From the blanket shelf", "comfort"],
	"call": ["Call bell", "Hold USE to ask what they need", "comfort"],
	"baby": ["Crying baby", "Hold USE to soothe", "comfort"],
	"snore": ["Snoring!", "Hold USE to nudge them", "comfort"],
	"chatter": ["Chatterbox", "Hold USE to shush", "comfort"],
	"wake": ["Fast asleep", "Hold USE to wake them", "comfort"],
	"ring": ["Proposal!", "Bring bubbly from the bar", "comfort"],
	"trash": ["Trash", "Grab it, bin it", "chore"],
	"bag": ["Bag won't fit", "Take it to a bin with space", "chore"],
	"toilet": ["Needs the loo", "Keep the aisle clear!", "chore"],
	"belt": ["Seatbelt open", "Hold USE to buckle", "chore"],
	"tray": ["Tray table down", "Hold USE to stow", "chore"],
	"phone": ["On the phone", "Hold USE: flight mode", "chore"],
	"sit": ["Standing up", "Hold USE to seat them", "chore"],
	"lost": ["Lost item!", "Bring it back from their seat", "chore"],
	"fight": ["Seat fight!", "Hold USE to calm them", "trouble"],
	"music": ["Drunk singing", "Hold USE to cut him off", "trouble"],
	"screen": ["Screen broken", "Reboot at the cockpit door", "trouble"],
	"doctor": ["Fainted!", "Find the doctor on board", "trouble"],
	"dog": ["Lost dog!", "Catch it, bring it here", "trouble"],
	"chicken": ["Lost chicken!", "Catch it, bring it here", "trouble"],
}
const NEAR := 3.2

var flight: Node
var _cards := {}   # key -> {panel, icon, title, hint, bar_bg, bar, pos}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Collect everything that deserves a card this frame.
func _tags() -> Array:
	var out: Array = []
	var f = flight
	var cab: Cabin = f.cabin
	for p in f.passengers:
		if p.state == "gone" or not p.visible:
			continue
		if not p.request.is_empty():
			p.bubble.modulate.a = 0.0
			var t: String = p.request.type
			var d: Array = REQ.get(t, [t.capitalize(), "", "info"])
			var title: String = d[0]
			var hint: String = d[1]
			if t == "wine" and p.wine_guy and p.tipsy >= 1:
				title = "More wine! (%d)" % p.tipsy
				hint = "Or serve water to sober him up"
			out.append({"key": p, "pos": p.global_position + Vector3.UP * 1.25, "icon": Passenger.ICON.get(t, t),
				"title": title, "hint": hint, "cat": d[2], "frac": p.request.time / p.request.total,
				"vip": p.is_vip, "wanted": f.is_wanted(t) or (t == "ring" and f.is_wanted("wine"))})
		else:
			p.bubble.modulate.a = 1.0
			if p.doctor_waiting:
				out.append({"key": p, "pos": p.global_position + Vector3.UP * 1.25, "icon": "doctor",
					"title": "I'm a doctor!", "hint": "GRAB their row to escort them", "cat": "chore"})
			elif p.state == "running":
				out.append({"key": p, "pos": p.global_position + Vector3.UP * 1.0, "icon": "baby",
					"title": "Runaway kid!", "hint": "GRAB them, return to their seat", "cat": "trouble"})
	var ev = f.events
	if ev.pet and is_instance_valid(ev.pet):
		out.append({"key": ev.pet, "pos": ev.pet.global_position + Vector3.UP * 0.9, "icon": ev.pet.kind,
			"title": "Escaped %s!" % ev.pet.kind, "hint": "Dash + GRAB to catch it", "cat": "trouble"})
	for b in ev.balls:
		if is_instance_valid(b):
			out.append({"key": b, "pos": b.global_position + Vector3.UP * 0.6, "icon": "beachball",
				"title": "Beach ball!", "hint": "GRAB it and bin it", "cat": "chore"})
	var cp: CockpitDoor = cab.cockpit
	if cp.wants_coffee:
		out.append({"key": cp, "pos": cp.global_position + Vector3(0.6, 1.5, 0), "icon": "captain",
			"title": "Captain's coffee", "hint": "Bring a coffee to the cockpit", "cat": "info",
			"frac": cp.coffee_time / CockpitDoor.COFFEE_PATIENCE, "wanted": f.is_wanted("coffee")})
	elif cp.outage:
		out.append({"key": cp, "pos": cp.global_position + Vector3(0.6, 1.5, 0), "icon": "screen",
			"title": "Screens down!", "hint": "Hold USE here to reboot", "cat": "trouble"})
	for st in cab.stations:
		if st is Oven:
			if st.on_fire:
				out.append({"key": st, "pos": st.global_position + Vector3.UP * 1.6, "icon": "fire",
					"title": "FIRE!", "hint": "Grab the extinguisher, hold USE", "cat": "trouble", "urgent": true})
			elif st.slot_item and st.slot_item.state == "hot":
				out.append({"key": st, "pos": st.global_position + Vector3.UP * 1.6, "icon": "meal",
					"title": "Burger ready", "hint": "Take it before it burns!", "cat": "food"})
			elif st.slot_item and st.slot_item.state == "burnt":
				out.append({"key": st, "pos": st.global_position + Vector3.UP * 1.6, "icon": "trash",
					"title": "Burnt tray", "hint": "Take it to the trash", "cat": "chore"})
		elif st is CoffeeMachine and st.slot_item:
			out.append({"key": st, "pos": st.global_position + Vector3.UP * 1.6, "icon": "coffee",
				"title": "Coffee ready", "hint": "GRAB it", "cat": "drink"})
	for tl in cab.toilets:
		if tl.dirty:
			out.append({"key": tl, "pos": tl.global_position + Vector3.UP * 1.6, "icon": "clean",
				"title": "Dirty loo", "hint": "Hold USE to clean", "cat": "chore"})
	for pz in f.puddles:
		out.append({"key": pz, "pos": pz.global_position + Vector3.UP * 0.6, "icon": "clean",
			"title": "Spill!", "hint": "Slippery! Hold USE to mop", "cat": "chore"})
	for fb in f.floor_bags:
		if is_instance_valid(fb) and fb.slot_item:
			out.append({"key": fb, "pos": fb.global_position + Vector3.UP * 0.6, "icon": "bag",
				"title": "Bag in the aisle", "hint": "GRAB it, stow it", "cat": "chore"})
	for d in cab.demo_spots:
		if d.marker.visible:
			out.append({"key": d, "pos": d.global_position + Vector3.UP * 1.2, "icon": "belt",
				"title": "Safety demo", "hint": "Stand here, hold USE", "cat": "info"})
	var door: BoardingDoor = cab.door
	if (f.phase == "prep" and door.is_open) or (f.phase == "deplane" and not door.is_open):
		out.append({"key": door, "pos": door.global_position + Vector3(0, 1.6, 0.5), "icon": "question",
			"title": "Close the door" if door.is_open else "Open the door", "hint": "Hold USE here", "cat": "info"})
	if f.phase == "prep":
		for b in cab.bins:
			if b.is_open:
				out.append({"key": b, "pos": b.global_position + Vector3.UP * 2.1, "icon": "bag",
					"title": "Bin open", "hint": "GRAB to close", "cat": "info"})
	if f.seat_phase():
		for i in cab.jump_seats.size():
			var js: Vector3 = cab.jump_seats[i]
			if not f.attendants.any(func(o): return o.strapped and o.global_position.distance_to(js) < 0.1):
				out.append({"key": "js%d" % i, "pos": js + Vector3.UP * 1.3, "icon": "sit",
					"title": "Jump seat", "hint": "Crew: stand here!", "cat": "info", "urgent": true})
	return out


func _make_card() -> Dictionary:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	pc.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	v.add_child(h)
	var icon := TextureRect.new()
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(44, 44)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(icon)
	var title := Label.new()
	title.label_settings = Hud.font(24, 0)
	title.label_settings.font_color = Color("1c1c24")
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(title)
	var hint := Label.new()
	hint.label_settings = Hud.font(15, 0)
	hint.label_settings.font_color = Color("4a5060")
	v.add_child(hint)
	var bar_bg := ColorRect.new()
	bar_bg.color = Color("d9d4c7")
	bar_bg.custom_minimum_size = Vector2(0, 6)
	v.add_child(bar_bg)
	var bar := ColorRect.new()
	bar_bg.add_child(bar)
	var c := {"panel": pc, "icon": icon, "title": title, "hint": hint, "bar_bg": bar_bg, "bar": bar,
		"pos": Vector2.INF, "style": ""}
	pc.scale = Vector2(0.2, 0.2)
	create_tween().tween_property(pc, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return c


func _style(c: Dictionary, border: Color, vip: bool) -> void:
	var key := border.to_html() + str(vip)
	if c.style == key:
		return
	c.style = key
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("fffaf0") if not vip else Color("fff3c4")
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.border_width_left = 7
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 6
	sb.content_margin_right = 9
	sb.content_margin_top = 3
	sb.content_margin_bottom = 4
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 3)
	c.panel.add_theme_stylebox_override("panel", sb)


func _process(_dt: float) -> void:
	if flight == null or flight.phase in ["intro", "done", "failed"]:
		visible = false
		return
	visible = true
	var tags := _tags()
	var seen := {}
	var placed: Array = []
	var now := Time.get_ticks_msec()
	# draw nearest-to-camera (lower on screen) last so they sit on top
	var items: Array = []
	for tag in tags:
		var sp: Vector2 = flight.world_to_hud(tag.pos)
		if sp == Vector2.ZERO:
			continue
		items.append([sp, tag])
	items.sort_custom(func(a, b): return a[0].y < b[0].y)
	var hinted := {}
	for a in flight.attendants:
		var best = null
		var bd := 2.2
		for tag in tags:
			var d: Vector3 = a.global_position - tag.pos
			d.y = 0
			if d.length() < bd:
				bd = d.length()
				best = tag.key
		if best != null:
			hinted[best] = true
	for it in items:
		var sp: Vector2 = it[0]
		var tag: Dictionary = it[1]
		seen[tag.key] = true
		var c: Dictionary = _cards.get(tag.key, {})
		if c.is_empty():
			c = _make_card()
			_cards[tag.key] = c
		var pc: PanelContainer = c.panel
		move_child(pc, -1)
		var col: Color = CAT.get(tag.cat, CAT.info)
		var frac: float = tag.get("frac", -1.0)
		var urgent: bool = tag.get("urgent", false) or (frac >= 0.0 and frac < 0.25)
		var blink := urgent and int(now / 220) % 2 == 0
		_style(c, Color("ff3030") if blink else col, tag.get("vip", false))
		c.icon.texture = Icons.tex(tag.icon, 3)
		c.title.text = ("★ " if tag.get("vip", false) else "") + tag.title
		c.hint.text = tag.hint
		c.hint.visible = tag.hint != "" and hinted.has(tag.key)
		c.bar_bg.visible = frac >= 0.0
		if frac >= 0.0:
			var bw: float = c.bar_bg.size.x
			c.bar.size = Vector2(bw * clampf(frac, 0.0, 1.0), 6)
			c.bar.color = Color("4fc56a") if frac > 0.5 else (Color("f2b230") if frac > 0.25 else Color("e8433f"))
		# position: centred above the point, nudged up out of overlaps
		var sz := pc.get_combined_minimum_size()
		pc.size = sz
		var r := Rect2(sp - Vector2(sz.x * 0.5, sz.y), sz)
		for _i in 6:
			var hit := false
			for q in placed:
				if r.grow(2).intersects(q):
					r.position.y = q.position.y - sz.y - 4
					hit = true
			if not hit:
				break
		r.position.y = maxf(r.position.y, 128.0)
		placed.append(r)
		if c.pos == Vector2.INF:
			c.pos = r.position
		c.pos = c.pos.lerp(r.position, 0.35)
		var shake := Vector2(sin(now * 0.05) * 2.0, 0) if urgent else Vector2.ZERO
		pc.position = c.pos + shake
		pc.pivot_offset = Vector2(sz.x * 0.5, sz.y)
		var want_scale := 1.0
		if tag.get("wanted", false):
			want_scale = 1.15 + 0.07 * sin(now * 0.012)
		if pc.scale.x > 0.95:
			pc.scale = Vector2.ONE * lerpf(pc.scale.x, want_scale, 0.3)
		pc.modulate.a = 1.0
	for k in _cards.keys():
		if not seen.has(k):
			var pc: PanelContainer = _cards[k].panel
			_cards.erase(k)
			var tw := pc.create_tween()
			tw.tween_property(pc, "modulate:a", 0.0, 0.15)
			tw.tween_callback(pc.queue_free)

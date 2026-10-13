class_name RequestCards
extends Control
## Request bubbles drawn in the HUD over passengers and stations.
## By default each one is a small icon chip with a patience bar, so a busy cabin
## stays readable and the chips never hide what you're trying to pick up.
## The chip a crew member is working on expands to say what it is and which key
## does what. Chips step aside when they overlap and turn see-through when a
## crew member walks behind them.

const CAT := {
	"drink": Color("4a9bff"), "food": Color("ff8a2a"), "comfort": Color("c86be0"),
	"chore": Color("3fb85a"), "trouble": Color("ff3d3d"), "info": Color("ffc61a"), "shop": Color("ff5fa8"),
}
## Colorblind-friendly alternative (Okabe-Ito palette).
const CAT_CB := {
	"drink": Color("56b4e9"), "food": Color("e69f00"), "comfort": Color("cc79a7"),
	"chore": Color("009e73"), "trouble": Color("d55e00"), "info": Color("f0e442"), "shop": Color("0072b2"),
}


static func cat_color(cat: String) -> Color:
	var pal: Dictionary = CAT_CB if Game.settings.get("colorblind", false) else CAT
	return pal.get(cat, pal.info)


## Patience bar colour: green / amber / red (blue / yellow / vermillion when colorblind-friendly).
static func patience_color(f: float) -> Color:
	if Game.settings.get("colorblind", false):
		return Color("56b4e9") if f > 0.5 else (Color("f0e442") if f > 0.25 else Color("d55e00"))
	return Color("3fc45e") if f > 0.5 else (Color("f2b230") if f > 0.25 else Color("e8433f"))


## Titles and hints stay English in the tags (mechanics add their own) and are
## translated when a card is shown.
# i18n-const: REQ
# i18n-keys: title, hint
# i18n: "Open the door", "Escaped dog!", "Escaped chicken!", "Or serve water to sober him up"
const REQ := {
	# type: [title, hint, category]
	"coffee": ["Coffee", "From the coffee machine", "drink"],
	"water": ["Water", "From the water station", "drink"],
	"wine": ["Wine", "Hold USE at the water station", "drink"],
	"meal": ["Hot burger", "Heat a tray in the oven", "food"],
	"snack": ["Popcorn", "From the popcorn cart", "food"],
	"blanket": ["Blanket", "From the blanket shelf", "comfort"],
	"call": ["Call bell", "Hold USE: what do they need?", "comfort"],
	"baby": ["Crying baby", "Hold USE to soothe", "comfort"],
	"snore": ["Snoring!", "Hold USE to nudge them", "comfort"],
	"chatter": ["Chatterbox", "Hold USE to shush", "comfort"],
	"wake": ["Fast asleep", "Hold USE to wake them", "comfort"],
	"ring": ["Proposal!", "Bubbly: hold USE at the water station", "comfort"],
	"trash": ["Trash", "Pick it up (GRAB), bin it", "chore"],
	"bag": ["Bag won't fit", "Take it (GRAB) to a bin with space", "chore"],
	"toilet": ["Needs the loo", "Keep the aisle clear!", "chore"],
	"belt": ["Seatbelt", "Hold USE to buckle up", "chore"],
	"tray": ["Tray table", "Hold USE to stow it", "chore"],
	"phone": ["Phone", "Hold USE: flight mode", "chore"],
	"sit": ["Stood up", "Hold USE to sit them down", "chore"],
	"lost": ["Lost item!", "Bring it from their seat", "chore"],
	"fight": ["Seat fight!", "Hold USE to calm them", "trouble"],
	"music": ["Drunk singing", "Hold USE to cut him off", "trouble"],
	"screen": ["Screen broken", "Reboot at the cockpit door", "trouble"],
	"doctor": ["Fainted!", "Find the doctor on board", "trouble"],
	"dog": ["Lost dog!", "Catch it, bring it here", "trouble"],
	"chicken": ["Lost chicken!", "Catch it, bring it here", "trouble"],
	# season 2 (mechanics can also override title / hint / icon / cat per request)
	"perfume": ["Duty-free: perfume", "Duty-free cart, exit row", "shop"],
	"chocolate": ["Duty-free: chocolate", "Duty-free cart, exit row", "shop"],
	"shades": ["Duty-free: shades", "Duty-free cart, exit row", "shop"],
	"plushie": ["Duty-free: plushie", "Duty-free cart, exit row", "shop"],
	"haggle": ["Haggle!", "Hold USE, let go in the gold zone", "shop"],
	"passport": ["Lost passport!", "Find it, bring it here", "trouble"],
	"unruly": ["Unruly passenger!", "Hold USE (2 crew = faster)", "trouble"],
	"unruly2": ["RAGING!", "Hold USE together to calm", "trouble"],
	"fan": ["Selfie hunter", "Hold USE: back to your seat", "trouble"],
	"brace": ["Brace!", "Hold USE: brace position", "trouble"],
	"cranky": ["Cranky toddler", "Hold USE to tuck in", "comfort"],
	"corgi": ["My corgi!", "Catch it, bring it here", "trouble"],
	"trophy": ["Pass the trophy!", "Bring the trophy here", "info"],
}
const ICON_PX := 40
const NEAR := 1.5

var flight: Node
var _cards := {}      # key -> card dict
var _claimed := {}    # attendant -> true when its prompt is shown inside a card
var _focused := {}    # attendant -> true when a card is open for it


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## True when this attendant's action prompt is being shown inside a request card.
func claims(att: Node) -> bool:
	return _claimed.has(att)


## True when a request card is open for this attendant (it already explains the situation).
func focused(att: Node) -> bool:
	return _focused.has(att)


## Collect everything that deserves a chip this frame.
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
			var title: String = p.request.get("title", d[0])
			var hint: String = p.request.get("hint", d[1])
			if t == "wine" and p.wine_guy and p.tipsy >= 1:
				title = tr("More wine! (%d)") % p.tipsy
				hint = "Or serve water to sober him up"
			var calm: bool = p.request.get("calm", false)
			out.append({"key": p, "pos": p.global_position + Vector3.UP * 1.18, "icon": p.request.get("icon", Passenger.ICON.get(t, t)),
				"title": title, "hint": hint, "cat": p.request.get("cat", d[2]), "frac": p.request.get("meter", -1.0 if calm else p.request.time / p.request.total), "zone": p.request.get("zone"),
				"vip": p.is_vip, "wanted": f.is_wanted(t) or (t == "ring" and f.is_wanted("wine")), "row": p.row_node})
		else:
			p.bubble.modulate.a = 1.0
			if p.doctor_waiting:
				out.append({"key": p, "pos": p.global_position + Vector3.UP * 1.18, "icon": "doctor",
					"title": "I'm a doctor!", "hint": "GRAB at their row to escort them", "cat": "chore", "row": p.row_node})
			elif p.state == "running":
				out.append({"key": p, "pos": p.global_position + Vector3.UP * 0.95, "icon": "baby",
					"title": "Runaway kid!", "hint": "Catch (GRAB), back to their seat", "cat": "trouble"})
	var ev = f.events
	if ev.pet and is_instance_valid(ev.pet):
		out.append({"key": ev.pet, "pos": ev.pet.global_position + Vector3.UP * 0.8, "icon": ev.pet.kind,
			"title": "Escaped chicken!" if ev.pet.kind == "chicken" else "Escaped dog!", "hint": "Dash + GRAB to catch it", "cat": "trouble"})
	for b in ev.balls:
		if is_instance_valid(b):
			out.append({"key": b, "pos": b.global_position + Vector3.UP * 0.55, "icon": "beachball",
				"title": "Beach ball!", "hint": "Catch it (GRAB), bin it", "cat": "chore"})
	var cp: CockpitDoor = cab.cockpit
	if cp.wants_coffee:
		out.append({"key": cp, "pos": cp.global_position + Vector3(0.6, 1.6, 0), "icon": "captain",
			"title": "Captain's coffee", "hint": "Bring a coffee to the cockpit", "cat": "info",
			"frac": cp.coffee_time / CockpitDoor.COFFEE_PATIENCE, "wanted": f.is_wanted("coffee")})
	elif cp.outage:
		out.append({"key": cp, "pos": cp.global_position + Vector3(0.6, 1.6, 0), "icon": "screen",
			"title": "Screens down!", "hint": "Hold USE here to reboot", "cat": "trouble"})
	for st in cab.stations:
		if st is Oven:
			if st.on_fire:
				out.append({"key": st, "pos": st.global_position + Vector3.UP * 1.7, "icon": "fire",
					"title": "FIRE!", "hint": "Extinguisher, then hold USE", "cat": "trouble", "urgent": true})
			elif st.slot_item and st.slot_item.state == "hot":
				out.append({"key": st, "pos": st.global_position + Vector3.UP * 1.7, "icon": "meal",
					"title": "Burger ready", "hint": "Take it before it burns!", "cat": "food"})
			elif st.slot_item and st.slot_item.state == "burnt":
				out.append({"key": st, "pos": st.global_position + Vector3.UP * 1.7, "icon": "trash",
					"title": "Burnt!", "hint": "Take it to the trash", "cat": "chore"})
		elif st is CoffeeMachine and st.slot_item:
			out.append({"key": st, "pos": st.global_position + Vector3.UP * 1.7, "icon": "coffee",
				"title": "Coffee ready", "hint": "Take it (GRAB)", "cat": "drink"})
	for tl in cab.toilets:
		if tl.dirty:
			out.append({"key": tl, "pos": tl.global_position + Vector3.UP * 1.7, "icon": "clean",
				"title": "Dirty loo", "hint": "Hold USE to clean", "cat": "chore"})
	for pz in f.puddles:
		out.append({"key": pz, "pos": pz.global_position + Vector3.UP * 0.5, "icon": "clean",
			"title": "Spill!", "hint": "Slippery! Hold USE to mop", "cat": "chore"})
	for fb in f.floor_bags:
		if is_instance_valid(fb) and fb.slot_item:
			out.append({"key": fb, "pos": fb.global_position + Vector3.UP * 0.55, "icon": "bag",
				"title": "Bag on the floor", "hint": "Pick it up (GRAB), stow it", "cat": "chore"})
	for d in cab.demo_spots:
		if d.marker.visible:
			out.append({"key": d, "pos": d.global_position + Vector3.UP * 1.3, "icon": "belt",
				"title": "Safety demo", "hint": "Stand here, hold USE", "cat": "info"})
	if f.mech:
		out.append_array(f.mech.tags())
	var door: BoardingDoor = cab.door
	if (f.phase == "prep" and door.is_open) or (f.phase == "deplane" and not door.is_open):
		out.append({"key": door, "pos": door.global_position + Vector3(0, 1.7, 0.5), "icon": "question",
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


## Which chip each attendant is "working on": the row / thing they're targeting,
## otherwise the closest chip within reach. Returns key -> attendant.
func _focus(tags: Array) -> Dictionary:
	var out := {}
	for a in flight.attendants:
		if a.strapped or CrewAI.is_ai(a):
			continue  # AI crew members don't open cards (their hints aren't for anyone)
		var t: Node = a.target if is_instance_valid(a.target) else null
		var best = null
		if t is SeatRow:
			# the passenger this crew member's action applies to, else the most urgent one
			var row: SeatRow = t
			var acting: Node = null
			if a.held:
				acting = row.best_accepting(a.held.serves())
			else:
				acting = row.best(Passenger.HOLD.keys())
				if acting == null:
					acting = row.best(["trash"])
			var bf := INF
			for tag in tags:
				if tag.get("row") == t:
					var fr: float = tag.get("frac", 1.0)
					if fr < 0.0:
						fr = 1.0
					if tag.key is Node and tag.key == acting:
						fr = -1.0
					if fr < bf:
						bf = fr
						best = tag.key
		elif t != null:
			for tag in tags:
				if tag.key is Node and tag.key == t:
					best = t
		if best == null:
			var bd := NEAR
			for tag in tags:
				var d: Vector3 = a.global_position - tag.pos
				d.y = 0
				if d.length() < bd:
					bd = d.length()
					best = tag.key
		if best != null and not out.has(best):
			out[best] = a
	return out


func _make_card() -> Dictionary:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var tail := Polygon2D.new()
	tail.polygon = PackedVector2Array([Vector2(-7, 0), Vector2(7, 0), Vector2(0, 8)])
	root.add_child(tail)
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	pc.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	v.add_child(h)
	var icon := TextureRect.new()
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(ICON_PX, ICON_PX)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(icon)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(text)
	var title := Label.new()
	title.label_settings = Hud.font(21, 0)
	title.label_settings.font_color = Color("1c1c24")
	text.add_child(title)
	var act := HBoxContainer.new()
	act.add_theme_constant_override("separation", 5)
	text.add_child(act)
	var keycap := PanelContainer.new()
	var ks := StyleBoxFlat.new()
	ks.bg_color = Color("2a2f45")
	ks.set_corner_radius_all(5)
	ks.content_margin_left = 6
	ks.content_margin_right = 6
	ks.border_width_bottom = 2
	ks.border_color = Color("0f1220")
	keycap.add_theme_stylebox_override("panel", ks)
	act.add_child(keycap)
	var key_l := Label.new()
	key_l.label_settings = Hud.font(16, 0)
	key_l.label_settings.font_color = Color.WHITE
	keycap.add_child(key_l)
	var hint := Label.new()
	hint.label_settings = Hud.font(16, 0)
	hint.label_settings.font_color = Color("4a5060")
	act.add_child(hint)
	var bar_bg := ColorRect.new()
	bar_bg.color = Color("d9d4c7")
	bar_bg.custom_minimum_size = Vector2(0, 6)
	v.add_child(bar_bg)
	var bar := ColorRect.new()
	bar_bg.add_child(bar)
	var c := {"root": root, "panel": pc, "tail": tail, "icon": icon, "text": text, "title": title, "act": act,
		"keycap": keycap, "key": key_l, "hint": hint, "bar_bg": bar_bg, "bar": bar,
		"pos": Vector2.INF, "style": "", "pop": 0.0, "alpha": 1.0}
	root.scale = Vector2(0.3, 0.3)
	return c


func _style(c: Dictionary, border: Color, vip: bool, wanted: bool) -> void:
	var hc: bool = Game.settings.get("high_contrast", false)
	var key := border.to_html() + str(vip) + str(wanted) + str(hc)
	if c.style == key:
		return
	c.style = key
	var sb := StyleBoxFlat.new()
	sb.bg_color = (Color("fffaf0") if not vip else Color("ffe9a0")) if not hc else (Color.WHITE if not vip else Color("ffe066"))
	sb.border_color = border if not hc else border.darkened(0.25)
	sb.set_border_width_all((4 if wanted else 3) + (2 if hc else 0))
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.shadow_color = Color(0, 0, 0, 0.3)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0, 2)
	c.panel.add_theme_stylebox_override("panel", sb)
	c.tail.color = border


## Translate a hint, then swap the words GRAB / USE for the keys of the attendant reading it.
func _keyed(text: String, att: Node) -> String:
	text = tr(text)
	if att == null:
		return text
	return I18n.keyed(text, InputHub.hint(att.device, "grab"), InputHub.hint(att.device, "use"))


func _process(_dt: float) -> void:
	_claimed.clear()
	_focused.clear()
	if flight == null or flight.phase in ["intro", "done", "failed"]:
		visible = false
		return
	visible = true
	var tags := _tags()
	var focus := _focus(tags)
	var now := Time.get_ticks_msec()
	var items: Array = []
	for tag in tags:
		var sp: Vector2 = flight.world_to_hud(tag.pos)
		if sp == Vector2.ZERO:
			continue
		items.append([sp, tag])
	# far (higher on screen) first; focused chips last so they sit on top
	items.sort_custom(func(a, b):
		var fa := focus.has(a[1].key)
		var fb := focus.has(b[1].key)
		if fa != fb:
			return fb
		return a[0].y < b[0].y)
	# where the crew are on screen: chips over them turn see-through
	var crew_rects: Array = []
	for a in flight.attendants:
		var feet: Vector2 = flight.world_to_hud(a.global_position)
		var head: Vector2 = flight.world_to_hud(a.global_position + Vector3.UP * 1.5)
		crew_rects.append([a, Rect2(Vector2(feet.x - 34, head.y), Vector2(68, feet.y - head.y + 8))])
	var seen := {}
	var placed: Array = []
	for it in items:
		var sp: Vector2 = it[0]
		var tag: Dictionary = it[1]
		seen[tag.key] = true
		var c: Dictionary = _cards.get(tag.key, {})
		if c.is_empty():
			c = _make_card()
			_cards[tag.key] = c
		var root: Control = c.root
		move_child(root, -1)
		var att: Node = focus.get(tag.key)
		# bubble modes: cards (the focused one expands with text) | icons (never expand,
		# the focused one just grows) | focus (icons; calm, distant ones fade into the cabin)
		var bmode := str(Game.settings.get("ui_bubbles", "cards"))
		var open := att != null and bmode == "cards"
		var near := att != null
		var col: Color = cat_color(tag.cat)
		var frac: float = tag.get("frac", -1.0)
		var zone: Variant = tag.get("zone")   # skill meter (haggling): a gold target zone instead of patience
		var urgent: bool = tag.get("urgent", false) or (frac >= 0.0 and frac < 0.25 and zone == null)
		var pulse := 0.5 + 0.5 * sin(now * 0.012)
		var border := col.lerp(Color("ff2a2a"), pulse) if urgent else col
		var wanted: bool = tag.get("wanted", false)
		_style(c, Color("38d66b") if wanted and not urgent else border, tag.get("vip", false), wanted)
		c.icon.texture = Icons.tex(tag.icon, 3)
		c.text.visible = open
		if open:
			_focused[att] = true
			c.title.text = ("★ " if tag.get("vip", false) else "") + tr(tag.title)
			# the crew member's own action prompt goes inside the card (with its key)
			var action: Array = []
			if is_instance_valid(att.target):
				for ln in att.prompt_lines:
					if ln[0] != "":
						action = ln
						break
			if not action.is_empty():
				_claimed[att] = true
				c.keycap.visible = true
				c.key.text = action[0]
				c.hint.text = action[1]
				c.hint.label_settings.font_color = Color("1c1c24")
			else:
				c.keycap.visible = false
				c.hint.text = _keyed(tag.hint, att)
				c.hint.label_settings.font_color = Color("4a5060")
			c.act.visible = c.hint.text != ""
		c.bar_bg.visible = frac >= 0.0
		var pc: PanelContainer = c.panel
		var sz := pc.get_combined_minimum_size()
		pc.size = sz
		if frac >= 0.0:
			var bw: float = maxf(4.0, sz.x - 10.0)
			c.bar.size = Vector2(bw * clampf(frac, 0.0, 1.0), 6)
			c.bar.color = patience_color(frac)
			if zone is Vector2:
				if not c.has("zone"):
					c.zone = ColorRect.new()
					c.bar_bg.add_child(c.zone)
				c.zone.visible = true
				c.zone.color = Color(1.0, 0.82, 0.2, 0.75)
				c.zone.position = Vector2(bw * zone.x, -2)
				c.zone.size = Vector2(bw * (zone.y - zone.x), 10)
				c.bar.color = Color("ffd23a") if frac >= zone.x and frac <= zone.y else Color("7fd0ff")
			elif c.has("zone"):
				c.zone.visible = false
		# position: centred above the anchor; step sideways out of overlaps
		var r := Rect2(sp - Vector2(sz.x * 0.5, sz.y + 8), sz)
		if not open:
			for _i in 4:
				var moved := false
				for q in placed:
					var g: Rect2 = q.grow(1)
					if r.intersects(g):
						var ov_l: float = r.end.x - g.position.x
						var ov_r: float = g.end.x - r.position.x
						if ov_l < sz.x * 0.4 or ov_r < sz.x * 0.4:
							r.position.x += -ov_l if ov_l < ov_r else ov_r
						else:
							r.position.y = g.position.y - sz.y - 2
						moved = true
				if not moved:
					break
		r.position.y = maxf(r.position.y, 120.0)
		placed.append(r)
		if c.pos == Vector2.INF:
			c.pos = r.position
		c.pos = c.pos.lerp(r.position, 0.4)
		root.position = c.pos
		c.tail.position = Vector2(sp.x - c.pos.x, sz.y - 1)
		c.tail.position.x = clampf(c.tail.position.x, 10.0, sz.x - 10.0)
		# scale: pop in, pulse when wanted / urgent
		var want_scale := 1.0
		if wanted:
			want_scale = 1.12 + 0.06 * sin(now * 0.014)
		elif urgent:
			want_scale = 1.0 + 0.06 * pulse
		if near and not open:
			want_scale = maxf(want_scale, 1.22)
		elif bmode == "focus" and not urgent and not wanted:
			want_scale *= 0.82
		want_scale *= float(Game.settings.get("bubble_size", 1.0))
		root.pivot_offset = Vector2(sz.x * 0.5, sz.y + 8)
		root.scale = Vector2.ONE * lerpf(root.scale.x, want_scale, 0.3)
		# see-through when a crew member is underneath (unless it's the one they're on)
		var a_want := 1.0
		if bmode == "focus" and not near and not urgent and not wanted:
			a_want = 0.5
		if not open and not near:
			for cr in crew_rects:
				if r.intersects(cr[1]):
					a_want = 0.3
					break
		c.alpha = lerpf(c.alpha, a_want, 0.25)
		root.modulate.a = c.alpha
	for k in _cards.keys():
		if not seen.has(k):
			var root: Control = _cards[k].root
			_cards.erase(k)
			var tw := root.create_tween()
			tw.tween_property(root, "modulate:a", 0.0, 0.15)
			tw.tween_callback(root.queue_free)

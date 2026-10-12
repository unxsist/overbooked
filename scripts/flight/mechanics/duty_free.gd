extends Mech
## Duty-free sales: shoppers ask for perfume / chocolate / shades / a plushie from the
## cart in the exit row. Deliver it (that's the sale), then haggle: hold USE at their row
## and let go while your bar is in the gold zone for a big extra tip. Hold too long
## and they walk away from the deal.

const ITEMS := DutyFreeCart.ITEMS
# i18n-const: NAMES
# i18n: "Duty-free haggling"
const NAMES := {"perfume": "Perfume", "chocolate": "Chocolate", "shades": "Sunglasses", "plushie": "Panda plushie"}
const ZONE := Vector2(0.62, 0.84)   # gold zone on the haggle bar

var cart: DutyFreeCart
var _t := 10.0
var _overlays := {}   # attendant -> Billboard (gold zone brackets over their progress bar)
var sales := 0
var _announced := false


func _setup() -> void:
	priority = 0
	var g := cabin.exit_gap_range()
	var x := (g.x + g.y) * 0.5
	var z := cabin.hw - 0.42
	cart = DutyFreeCart.new()
	cart.mod = self
	cabin._add_station(cart, Vector3(x, 0, z), 0.0)
	cabin._static_box(Vector3(x, 1.0, z + 0.05), Vector3(0.9, 2.0, 0.55))
	if flight.lvl.get("new", []).has("dutyfree"):
		_t = 6.0


func _cap() -> int:
	return 2 if flight.attendants.size() <= 2 else 3


func open_requests() -> Array:
	return flight.passengers.filter(func(p): return not p.request.is_empty() and (ITEMS.has(p.request.type) or p.request.type == "haggle"))


## The item the most impatient shopper wants ("" if nobody).
func most_wanted() -> String:
	var best := ""
	var bt := INF
	for p in flight.passengers:
		if not p.request.is_empty() and ITEMS.has(p.request.type) and p.request.time < bt:
			bt = p.request.time
			best = p.request.type
	return best


func _process(dt: float) -> void:
	if flight.phase in ["done", "failed"]:
		return
	_update_overlays()
	if not flight.phase in ["cruise", "descent"]:
		return
	for p in flight.passengers:
		if not p.request.is_empty() and p.request.type == "haggle":
			var held: bool = _idle.get(p, 1.0) < 0.1
			p.request["meter"] = clampf(float(_last.get(p, 0.0)) / Passenger.HOLD.haggle, 0.0, 1.0) if held else 0.0
			p.request["zone"] = ZONE
	if not cruising() or (flight.tutorial and flight.tutorial.holding_requests):
		return
	_t -= dt * flight.player_mult
	if _t <= 0.0:
		_t = randf_range(11.0, 17.0) if flight.lvl.get("new", []).has("dutyfree") else randf_range(15.0, 24.0)
		if flight.phase_time < flight.lvl.cruise_time * 0.85 and open_requests().size() < _cap():
			_new_shopper()


## Haggles resolve when the crew member lets go of USE: the hold work stops growing
## (or restarts from zero) for a moment. Tracked per physics step so it's frame-rate proof.
var _last := {}
var _idle := {}


func _physics_process(dt: float) -> void:
	if flight == null or not flight.phase in ["cruise", "descent"]:
		return
	for p in flight.passengers:
		if p.request.is_empty() or p.request.type != "haggle":
			_last.erase(p)
			_idle.erase(p)
			continue
		var last: float = _last.get(p, 0.0)
		if p.work > last + 0.0001:
			_last[p] = p.work
			_idle[p] = 0.0
		elif last > 0.05 and (p.work < last - 0.0001 or float(_idle.get(p, 0.0)) + dt >= 0.1):
			_last.erase(p)
			_idle.erase(p)
			_resolve(p, last / Passenger.HOLD.haggle)
		else:
			_idle[p] = float(_idle.get(p, 1.0)) + dt


func _new_shopper() -> void:
	var cand := seated()
	if cand.is_empty():
		return
	var p: Passenger = cand.pick_random()
	var item: String = ["plushie", "chocolate", "plushie"].pick_random() if p.is_kid else ITEMS.pick_random()
	set_req(p, item, {"on_fulfill": _sold.bind(p), "title": tr("Duty-free: %s") % tr(NAMES[item])})
	Audio.play("register", -12.0, 0.1)
	if sales == 0 and not _announced:
		_announced = true
		Audio.voice("pa_dutyfree")


func _sold(with_item: String, p: Passenger) -> bool:
	var item: String = p.request.type
	var frac: float = clampf(p.request.time / p.request.total, 0.0, 1.0)
	p.clear_request()
	flight.served(p, item, frac)
	sales += 1
	Audio.play("register", -2.0, 0.05)
	popup(tr("Sold! Now haggle..."), head(p, 2.2), Color("ff9ac8"))
	set_req(p, "haggle", {"on_fulfill": _too_greedy.bind(p), "on_expire": _no_haggle.bind(p),
		"title": tr("Haggle: %s") % tr(NAMES.get(item, item))})
	p.request["item"] = with_item
	return true


## Bar filled all the way: way too greedy.
func _too_greedy(_with_item: String, p: Passenger) -> bool:
	_resolve(p, 1.0)
	return true


func _no_haggle(p: Passenger) -> bool:
	p.clear_request()
	popup(tr("Full price, then."), head(p, 2.0), Color("cfd8ff"))
	return true


func _resolve(p: Passenger, v: float) -> void:
	p.clear_request()
	p.work = 0.0
	var pos := head(p, 1.9)
	if v >= 1.0:
		Audio.play("hmph", -4.0, 0.1)
		p._emote("angry", 1.6)
		p.rig.react("angry", 1.2, "", false, 1.0)
		flight.add_anger(2.0)
		popup(tr("Too greedy! No tip."), pos + Vector3.UP * 0.3, Color("e8433f"))
	elif v >= ZONE.x and v <= ZONE.y:
		Audio.play("sold", -2.0, 0.0)
		FX.burst(flight.world, pos, "stars", 8)
		p.rig.react("love", 1.4, "cheer", true, 1.6)
		flight.add_tips(20 if not p.is_vip else 34, pos, "Duty-free haggling")
		popup(tr("PERFECT HAGGLE!"), pos + Vector3.UP * 0.35, Color("ffd76a"))
	elif v < ZONE.x:
		Audio.play("coin", -8.0, 0.05)
		flight.add_tips(4, pos, "Duty-free haggling")
		popup(tr("What a bargain!"), pos + Vector3.UP * 0.3, Color("cfd8ff"))
	else:
		Audio.play("coin", -6.0, 0.05)
		flight.add_tips(9, pos, "Duty-free haggling")
		popup(tr("Pricey... fine."), pos + Vector3.UP * 0.3, Color("ffd76a"))


# ------------------------------------------------------------------ gold zone overlay

static var _zone_tex: ImageTexture


static func zone_tex() -> ImageTexture:
	if _zone_tex:
		return _zone_tex
	var img := Image.create(18, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var a := 1 + int(round(ZONE.x * 16.0))
	var b := 1 + int(round(ZONE.y * 16.0))
	var gold := Color("ffd23a")
	for x in range(a - 1, b + 1):
		img.set_pixel(x, 0, Color("1c1c24"))
		img.set_pixel(x, 1, gold)
		img.set_pixel(x, 6, gold)
		img.set_pixel(x, 7, Color("1c1c24"))
	for y in range(1, 7):
		img.set_pixel(a - 1, y, gold)
		img.set_pixel(b, y, gold)
	_zone_tex = ImageTexture.create_from_image(img)
	return _zone_tex


func _update_overlays() -> void:
	for att in flight.attendants:
		var ov: Billboard = _overlays.get(att)
		var show := false
		if att.bar.visible and att.target is SeatRow and att.held == null:
			var p: Passenger = att.target.best(Passenger.HOLD.keys())
			show = p != null and p.request.type == "haggle"
		if show and ov == null:
			ov = Billboard.make(zone_tex())
			ov.position = att.bar.position
			ov.render_priority = 12
			att.add_child(ov)
			_overlays[att] = ov
		if ov:
			ov.visible = show


# ------------------------------------------------------------------ hooks

func tags() -> Array:
	# the cart's own card, only while someone is at it
	for a in flight.attendants:
		if a.target == cart:
			return [{"key": cart, "pos": cart.global_position + Vector3.UP * 1.75, "icon": cart.item(),
				"title": tr("Duty-free: %s") % tr(NAMES[cart.item()]), "hint": tr("GRAB take, hold USE: next item"), "cat": "shop"}]
	return []


func coach_trigger(id: String) -> Variant:
	match id:
		"dutyfree":
			if cruising() and most_wanted() != "":
				return cart
		"haggle":
			for p in flight.passengers:
				if not p.request.is_empty() and p.request.type == "haggle":
					return p
	return null


func bot_think(bot: Node) -> bool:
	var a: Attendant = bot.a
	if a.held and ITEMS.has(a.held.kind):
		var kind: String = a.held.kind
		for p in flight.passengers:
			if p.state == "seated" and not p.request.is_empty() and p.request.type == kind:
				bot._go(p.row_node)
				p.row_node.grab(a)
				return true
		bot._go(cart)
		cart.grab(a)
		return true
	if a.held or not flight.phase in ["cruise", "descent"]:
		return false
	for p in flight.passengers:
		if not p.request.is_empty() and p.request.type == "haggle" and p.state == "seated":
			var row: SeatRow = p.row_node
			var stop := randf_range(0.66, 0.8)
			bot._plan = [func():
				bot._go(row)
				if p.request.is_empty() or p.request.type != "haggle":
					return true
				var f: float = row.use(a, 0.1)
				if f < 0.0 or f >= stop:
					bot._busy_until = bot.t + 0.3   # let go of USE so the haggle resolves
					return true
				return false]
			bot._note("haggle")
			return true
	var want := most_wanted()
	if want != "" and flight.phase == "cruise":
		cart.set_display(ITEMS.find(want), false)
		bot._go(cart)
		cart.grab(a)
		bot._note("dutyfree")
		return true
	return false


func ai_reserved() -> Array:
	return open_requests()


func ai_job(ai: Node, c) -> Dictionary:
	var a: Attendant = c.a
	if a.held and ITEMS.has(a.held.kind):
		return {"name": "dutyfree_deliver", "run": func(): await _ai_deliver(ai, c)}
	if a.held or a.pushing or not flight.phase in ["cruise", "descent"]:
		return {}
	for p in flight.passengers:
		if not p.request.is_empty() and p.request.type == "haggle" and p.state == "seated" and ai._claim("df%d" % p.get_instance_id(), c):
			return {"name": "haggle", "run": func(): await _ai_haggle(ai, c, p)}
	var shoppers := flight.passengers.filter(func(p): return p.state == "seated" and not p.request.is_empty() and ITEMS.has(p.request.type))
	shoppers.sort_custom(func(x, y): return x.request.time < y.request.time)
	# shopping is a long errand: only when nothing else is burning
	var others := flight.passengers.filter(func(p): return p.state == "seated" and not p.request.is_empty() \
		and not ITEMS.has(p.request.type) and p.request.type != "haggle" and not p.request.get("calm", false))
	var urgent := INF
	for o in others:
		urgent = minf(urgent, o.request.time)
	if not flight.puddles.is_empty() or (not flight.toilet_queue.is_empty() and cabin.toilets.any(func(t): return t.dirty)):
		return {}
	for p in shoppers:
		if p.request.time > urgent + 3.0 and p.request.time > 14.0:
			break
		if not ai.claims.has("df%d" % p.get_instance_id()) and ai._claim("st_dutyfree", c):
			ai._claim("df%d" % p.get_instance_id(), c)
			return {"name": "dutyfree", "run": func(): await _ai_shop(ai, c, p)}
	return {}


func _ai_shop(ai: Node, c, p: Passenger) -> void:
	var want: String = p.request.type
	await ai._walk(c, ai._approach(cart))
	await ai._face(c, cart.global_position)
	var t := 0.0
	if cart.item() != want and c.a.target == cart:
		InputHub.virtual[c.dev]["use"] = true
		while ai_ok(ai, c) and cart.item() != want and t < 4.0:
			await ai._frame()
			t += get_physics_process_delta_time()
		InputHub.virtual[c.dev]["use"] = false
		await ai._frame()
	if cart.item() != want:
		cart.set_display(ITEMS.find(want), false)   # fallback: AI never gets stuck here
	await ai._use_grab(c, cart)
	ai.claims.erase("st_dutyfree")
	await _ai_deliver(ai, c)


func _ai_deliver(ai: Node, c) -> void:
	if c.a.held == null or not ITEMS.has(c.a.held.kind):
		return
	var kind: String = c.a.held.kind
	for p in flight.passengers:
		if p.state == "seated" and not p.request.is_empty() and p.request.type == kind:
			await ai._use_grab(c, p.row_node)
			if c.a.held == null:
				return
	await ai._use_grab(c, cart)


func _ai_haggle(ai: Node, c, p: Passenger) -> void:
	var row: SeatRow = p.row_node
	await ai._walk(c, ai._approach(row))
	await ai._face(c, row.global_position)
	var stop := randf_range(0.6, 0.86)
	InputHub.virtual[c.dev]["use"] = true
	var t := 0.0
	while ai_ok(ai, c) and t < 3.0 and not p.request.is_empty() and p.request.type == "haggle" \
			and p.work / Passenger.HOLD.haggle < stop:
		await ai._frame()
		t += get_physics_process_delta_time()
	InputHub.virtual[c.dev]["use"] = false
	await ai._frame()

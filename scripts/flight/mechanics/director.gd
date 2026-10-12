class_name MechDirector
extends Node
## Creates the season-2 mechanic modules a flight needs (from its mods and event
## lists) and forwards the flight / events / coach / HUD / test hooks to them.
## Also runs the boss-flight intro card.

var flight: Flight
var modules: Array = []
var by_id := {}
var _intro_done := false
var _rate := 1.0

## mod or event name -> module script
const MODULES := {
	"dutyfree": "res://scripts/flight/mechanics/duty_free.gd",
	"passports": "res://scripts/flight/mechanics/passports.gd",
	"unruly": "res://scripts/flight/mechanics/unruly.gd",
	"pilot": "res://scripts/flight/mechanics/pilot_break.gd",
	"celebrity": "res://scripts/flight/mechanics/celebrity.gd",
	"emergency": "res://scripts/flight/mechanics/emergency.gd",
	"toddlers": "res://scripts/flight/mechanics/toddlers.gd",
	"naptime": "res://scripts/flight/mechanics/toddlers.gd",
	"royals": "res://scripts/flight/mechanics/royals.gd",
	"team": "res://scripts/flight/mechanics/team.gd",
}


func setup(f: Flight) -> void:
	flight = f
	var wanted: Array = []
	for m in f.lvl.get("mods", []):
		wanted.append(m)
	for b in f.lvl.get("big", []):
		wanted.append(b[1])
	for s in f.lvl.get("small", []):
		wanted.append(s)
	# dev: --mech=a,b force-enables modules on any flight
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mech="):
			wanted.append_array(a.get_slice("=", 1).split(","))
	for w in wanted:
		if MODULES.has(w):
			add_module(w)
	f.phase_changed.connect(_on_phase)


func add_module(id: String) -> Mech:
	var path: String = MODULES[id]
	for m in modules:
		if m.get_script().resource_path == path:
			by_id[id] = m
			return m
	var m: Mech = load(path).new()
	m.name = id.capitalize().replace(" ", "")
	add_child(m)
	m.setup(self)
	modules.append(m)
	modules.sort_custom(func(a, b): return a.priority > b.priority)
	by_id[id] = m
	return m


func get_module(id: String) -> Mech:
	return by_id.get(id)


func has(id: String) -> bool:
	return by_id.has(id)


# ------------------------------------------------------------------ forwarding

func start_big(kind: String) -> bool:
	for m in modules:
		if m.start_big(kind):
			return true
	return false


func start_small(kind: String) -> bool:
	for m in modules:
		if m.start_small(kind):
			return true
	return false


func tags() -> Array:
	var out: Array = []
	for m in modules:
		out.append_array(m.tags())
	return out


func coach_trigger(id: String) -> Variant:
	for m in modules:
		var t: Variant = m.coach_trigger(id)
		if t != null:
			return t
	return null


func on_spawn(p: Passenger, info: Dictionary) -> void:
	for m in modules:
		m.on_spawn(p, info)


func request_rate() -> float:
	var r := 1.0
	for m in modules:
		r *= m.request_rate()
	return r


func bot_think(bot: Node) -> bool:
	for m in modules:
		if m.bot_think(bot):
			return true
	return false


func ai_job(ai: Node, c) -> Dictionary:
	# reservations (-7) keep the generic request picker off mechanic-owned requests
	if "claims" in ai:
		for k in ai.claims.keys():
			if ai.claims[k] == -7:
				ai.claims.erase(k)
		for m in modules:
			for p in m.ai_reserved():
				var key := "req%d" % p.get_instance_id()
				if not ai.claims.has(key):
					ai.claims[key] = -7
	for m in modules:
		var j: Dictionary = m.ai_job(ai, c)
		if not j.is_empty():
			return j
	return {}


func _on_phase(p: String) -> void:
	if p == "done" and OS.get_cmdline_user_args().has("--trace"):
		var src: Array = flight.anger_sources.keys()
		src.sort_custom(func(a, b): return flight.anger_sources[a] > flight.anger_sources[b])
		print("[trace] anger sources: ", src.slice(0, 12).map(func(k): return "%s=%.1f" % [k, flight.anger_sources[k]]))
	for m in modules:
		m.on_phase(p)
	if p == "boarding" and not _intro_done:
		get_tree().create_timer(0.8).timeout.connect(_boss_intro)


# ------------------------------------------------------------------ boss intro

func _boss_intro() -> void:
	if _intro_done:
		return
	_intro_done = true
	var boss: Dictionary = flight.lvl.get("boss", {})
	if boss.is_empty() or flight.hud == null or not is_inside_tree():
		return
	# its own layer, above the HUD's prompts and cards
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var card := PanelContainer.new()
	var sb := Hud.panel_style(Color(0.12, 0.04, 0.1, 0.95), Color("ff5a5a"), 22)
	sb.set_border_width_all(6)
	sb.content_margin_left = 40
	sb.content_margin_right = 40
	sb.content_margin_top = 24
	sb.content_margin_bottom = 24
	card.add_theme_stylebox_override("panel", sb)
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(v)
	var top := Label.new()
	top.text = tr("BOSS FLIGHT")
	top.label_settings = Hud.font(30, 6)
	top.label_settings.font_color = Color("ff7a6a")
	top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(top)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 20)
	v.add_child(h)
	var ic := TextureRect.new()
	ic.texture = UiKit.icon(boss.get("icon", "star"), 4)
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.custom_minimum_size = Vector2(88, 88)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(ic)
	var name_l := Label.new()
	# i18n: "BOSS"
	name_l.text = tr(String(boss.get("name", "BOSS")))
	name_l.label_settings = Hud.font(64, 12)
	name_l.label_settings.font_color = Color("ffd76a")
	h.add_child(name_l)
	for r in boss.get("rules", []):
		var l := Label.new()
		l.text = "•  " + tr(str(r))
		l.label_settings = Hud.font(26, 6)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	card.pivot_offset = Vector2(card.get_combined_minimum_size().x * 0.5, card.get_combined_minimum_size().y * 0.5)
	card.scale = Vector2(2.2, 2.2)
	card.modulate.a = 0.0
	var tw := card.create_tween()
	tw.tween_property(card, "modulate:a", 1.0, 0.18)
	tw.parallel().tween_property(card, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		flight.shake(0.25)
		Audio.play("boss_sting", -2.0, 0.0))
	tw.tween_interval(4.2)
	tw.tween_property(card, "modulate:a", 0.0, 0.4)
	tw.tween_callback(layer.queue_free)
	Audio.play("whoosh_big", -4.0, 0.0)

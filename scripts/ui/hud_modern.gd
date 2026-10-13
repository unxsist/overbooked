class_name HudModern
extends Control
## Decluttered HUD modules (picked per element in Settings > Interface):
##   status : capsule (slim top-centre pill) | auto (capsule that fades when calm) | dock
##   orders : dock (patience-ring tiles) | urgent (only requests about to expire)
##   dock   : one slim bar along the bottom edge holding orders, crew prompts,
##            the objective / checklist and the status, so nothing floats over the cabin.
## The classic HUD widgets keep computing everything; these just mirror them.

const INK := Color("101426")
const PANEL := Color(0.05, 0.06, 0.13, 0.9)

var hud: Hud
var flight: Flight

# capsule
var capsule: PanelContainer
var cap_phase: Label
var cap_route: Control
var cap_timer: Label
var cap_tips: Label
var cap_combo: Label
var cap_stars: Control
var cap_face: TextureRect
var cap_mood: Control
var cap_check: Label
var _cap_alpha := 1.0
var _last_tips := -1
var _calm_t := 0.0

# dock
var dock: PanelContainer
var dock_orders: HBoxContainer
var dock_order_tiles: Array = []
var dock_crew: HBoxContainer
var dock_crew_slots := {}     # attendant -> {panel, key, text}
var dock_obj: Label
var dock_status: HBoxContainer
var dock_timer: Label
var dock_tips: Label
var dock_stars: Control
var dock_face: TextureRect
var dock_mood: Control

# urgent orders
var urgent_box: VBoxContainer
var urgent_tiles: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_capsule()
	_build_dock()
	_build_urgent()


static func ui(key: String) -> String:
	return str(Game.settings.get("ui_" + key, Game.DEFAULT_SETTINGS.get("ui_" + key, "")))


## Any module living in the bottom dock?
static func dock_on() -> bool:
	for k in ["status", "orders", "prompts", "objective", "checklist"]:
		if ui(k) == "dock":
			return true
	return false


func _lbl(parent: Node, size: int, col := Color.WHITE, outline := 6) -> Label:
	var l := Label.new()
	l.label_settings = Hud.font(size, outline)
	l.label_settings.font_color = col
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _icon(parent: Node, tex: Texture2D, px: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(px, px)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


func _sep(parent: Node) -> void:
	var s := ColorRect.new()
	s.color = Color(1, 1, 1, 0.14)
	s.custom_minimum_size = Vector2(2, 34)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(s)


# ------------------------------------------------------------------ capsule

func _build_capsule() -> void:
	capsule = PanelContainer.new()
	var sb := Hud.panel_style(PANEL, Color(1, 1, 1, 0.12), 30)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	capsule.add_theme_stylebox_override("panel", sb)
	capsule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(capsule)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	capsule.add_child(h)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 0)
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(pv)
	cap_phase = _lbl(pv, 20, Color("ffd76a"), 5)
	cap_phase.custom_minimum_size = Vector2(250, 0)
	cap_phase.clip_text = true
	cap_route = MiniRoute.new()
	cap_route.hud = hud
	cap_route.custom_minimum_size = Vector2(250, 12)
	pv.add_child(cap_route)
	_sep(h)
	cap_timer = _lbl(h, 34, Color.WHITE, 7)
	cap_timer.custom_minimum_size = Vector2(92, 0)
	_sep(h)
	_icon(h, Icons.tex("coin", 3), 32)
	cap_tips = _lbl(h, 34, Color.WHITE, 7)
	cap_tips.custom_minimum_size = Vector2(110, 0)
	cap_combo = _lbl(h, 22, Color("ff9ac8"), 5)
	cap_stars = MiniStars.new()
	cap_stars.hud = hud
	cap_stars.custom_minimum_size = Vector2(180, 34)
	cap_stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(cap_stars)
	_sep(h)
	cap_face = _icon(h, Icons.tex("heart", 3), 30)
	cap_mood = MoodBar.new()
	cap_mood.hud = hud
	cap_mood.custom_minimum_size = Vector2(90, 12)
	cap_mood.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(cap_mood)
	# compact checklist line under the capsule
	cap_check = _lbl(self, 20, Color.WHITE, 6)
	cap_check.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _layout_capsule() -> void:
	var sz := capsule.get_combined_minimum_size()
	capsule.size = sz
	capsule.position = Vector2((size.x - sz.x) * 0.5, 14)
	cap_check.size = Vector2(size.x, 30)
	cap_check.position = Vector2(0, capsule.position.y + sz.y + 6)


# ------------------------------------------------------------------ dock

func _build_dock() -> void:
	dock = PanelContainer.new()
	var sb := Hud.panel_style(Color(0.04, 0.05, 0.11, 0.92), Color(1, 1, 1, 0.1), 20)
	sb.content_margin_left = 16
	sb.content_margin_right = 20
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	dock.add_theme_stylebox_override("panel", sb)
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dock)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	dock.add_child(h)
	dock_orders = HBoxContainer.new()
	dock_orders.add_theme_constant_override("separation", 6)
	h.add_child(dock_orders)
	for i in 6:
		var t := OrderTile.new()
		t.custom_minimum_size = Vector2(60, 66)
		t.visible = false
		dock_orders.add_child(t)
		dock_order_tiles.append(t)
	_sep(h)
	dock_crew = HBoxContainer.new()
	dock_crew.add_theme_constant_override("separation", 10)
	h.add_child(dock_crew)
	_sep(h)
	dock_obj = _lbl(h, 24, Color("fff3c4"), 6)
	dock_obj.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dock_obj.clip_text = true
	dock_obj.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sep(h)
	dock_status = HBoxContainer.new()
	dock_status.add_theme_constant_override("separation", 12)
	h.add_child(dock_status)
	dock_timer = _lbl(dock_status, 32, Color.WHITE, 7)
	dock_timer.custom_minimum_size = Vector2(86, 0)
	_icon(dock_status, Icons.tex("coin", 3), 30)
	dock_tips = _lbl(dock_status, 32, Color.WHITE, 7)
	dock_tips.custom_minimum_size = Vector2(100, 0)
	dock_stars = MiniStars.new()
	dock_stars.hud = hud
	dock_stars.custom_minimum_size = Vector2(140, 34)
	dock_stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dock_status.add_child(dock_stars)
	dock_face = _icon(dock_status, Icons.tex("heart", 3), 28)
	dock_mood = MoodBar.new()
	dock_mood.hud = hud
	dock_mood.custom_minimum_size = Vector2(80, 12)
	dock_mood.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dock_status.add_child(dock_mood)


func _crew_slot(a: Attendant) -> Dictionary:
	if dock_crew_slots.has(a):
		return dock_crew_slots[a]
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.05)
	sb.border_color = a.color
	sb.border_width_left = 5
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(250, 0)
	dock_crew.add_child(pc)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	pc.add_child(h)
	var key := PanelContainer.new()
	var ks := StyleBoxFlat.new()
	ks.bg_color = Color("f4f1e8")
	ks.set_corner_radius_all(6)
	ks.content_margin_left = 7
	ks.content_margin_right = 7
	ks.border_width_bottom = 3
	ks.border_color = Color("9aa3ae")
	key.add_theme_stylebox_override("panel", ks)
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(key)
	var kl := _lbl(key, 17, INK, 0)
	var tl := _lbl(h, 20, Color.WHITE, 5)
	tl.clip_text = true
	tl.custom_minimum_size = Vector2(170, 0)
	var d := {"panel": pc, "key": key, "key_l": kl, "text": tl}
	dock_crew_slots[a] = d
	return d


func _layout_dock() -> void:
	var w := minf(size.x - 40.0, 1880.0)
	dock.size = Vector2(w, 0)
	var sz := dock.get_combined_minimum_size()
	dock.size = Vector2(w, sz.y)
	dock.position = Vector2((size.x - w) * 0.5, size.y - sz.y - 12)


## Height reserved at the bottom of the screen by the dock (0 when hidden).
func bottom_inset() -> float:
	return dock.size.y + 20.0 if dock.visible else 0.0


# ------------------------------------------------------------------ urgent orders

func _build_urgent() -> void:
	urgent_box = VBoxContainer.new()
	urgent_box.position = Vector2(22, 110)
	urgent_box.add_theme_constant_override("separation", 6)
	add_child(urgent_box)
	for i in 4:
		var t := OrderTile.new()
		t.custom_minimum_size = Vector2(68, 74)
		t.visible = false
		urgent_box.add_child(t)
		urgent_tiles.append(t)


# ------------------------------------------------------------------ per frame

func _process(dt: float) -> void:
	if flight == null or hud == null:
		return
	var st := ui("status")
	var show_cap := st in ["capsule", "auto"]
	var show_dock := dock_on()
	capsule.visible = show_cap
	dock.visible = show_dock
	urgent_box.visible = ui("orders") == "urgent"
	# shared values (the classic widgets compute them)
	var tips_txt: String = hud.tips_label.text
	var face: Texture2D = hud.mood_face.texture
	if show_cap:
		cap_phase.text = hud.phase_label.text
		cap_timer.text = hud.timer_label.text
		cap_timer.label_settings.font_color = hud.timer_label.label_settings.font_color
		cap_tips.text = tips_txt
		cap_tips.scale = hud.tips_label.scale
		cap_tips.pivot_offset = Vector2(0, 20)
		cap_combo.text = hud.combo_label.text if hud.combo_label.modulate.a > 0.05 else ""
		cap_face.texture = face
		cap_stars.visible = hud.stars_bar.visible
		_layout_capsule()
		# "auto": the capsule steps back while nothing needs your attention
		var hot: bool = flight.tips != _last_tips or flight.anger > 45.0 or hud.timer_label.label_settings.font_color != Color.WHITE
		_last_tips = flight.tips
		_calm_t = 0.0 if hot else _calm_t + dt
		var want := 1.0 if st == "capsule" or _calm_t < 3.0 else 0.6
		_cap_alpha = move_toward(_cap_alpha, want, dt * 2.0)
		capsule.modulate.a = _cap_alpha
	# compact checklist under the capsule (or top-left when there's no capsule)
	var check_txt := ""
	if flight.phase in ["prep", "descent", "taxi", "deplane"]:
		var parts: Array = []
		for it in flight.checklist:
			parts.append(("✓ " if it[1] else "○ ") + str(it[0]))
		check_txt = "     ".join(parts)
	cap_check.visible = ui("checklist") == "compact" and check_txt != ""
	cap_check.text = check_txt
	if cap_check.visible and not show_cap:
		cap_check.position = Vector2(0, 18)
	if show_dock:
		_update_dock(tips_txt, face, check_txt)
		_layout_dock()
	if urgent_box.visible:
		_fill_tiles(urgent_tiles, _requests().filter(func(p): return p.request.get("calm", false) == false and p.request.time / p.request.total < 0.4))
	if show_dock and ui("orders") == "dock":
		dock_orders.visible = true
		_fill_tiles(dock_order_tiles, _requests())
	elif show_dock:
		dock_orders.visible = false


func _requests() -> Array:
	var reqs: Array = flight.passengers.filter(func(p): return not p.request.is_empty() and p.visible)
	reqs.sort_custom(func(x, y): return x.request.time / x.request.total < y.request.time / y.request.total)
	return reqs


func _fill_tiles(tiles: Array, reqs: Array) -> void:
	for i in tiles.size():
		var t: OrderTile = tiles[i]
		if i >= reqs.size():
			t.visible = false
			continue
		var p: Passenger = reqs[i]
		t.visible = true
		t.icon = Icons.tex(Passenger.ICON.get(p.request.type, p.request.type), 3)
		t.frac = -1.0 if p.request.get("calm", false) else clampf(p.request.time / p.request.total, 0.0, 1.0)
		t.row = p.seat.row + 1
		t.vip = p.is_vip
		t.queue_redraw()


func _update_dock(tips_txt: String, face: Texture2D, check_txt: String) -> void:
	dock_status.visible = ui("status") == "dock"
	dock_timer.text = hud.timer_label.text
	dock_timer.label_settings.font_color = hud.timer_label.label_settings.font_color
	dock_tips.text = tips_txt
	dock_face.texture = face
	dock_stars.visible = hud.stars_bar.visible
	# objective / checklist / banner text in the middle
	var mid := ""
	if ui("objective") == "dock":
		mid = hud.objective_label.text
	if ui("checklist") == "dock" and check_txt != "":
		mid = check_txt
	if hud.banner_box.modulate.a > 0.3 and ui("banners") != "big":
		mid = hud.banner_title.text + ("  -  " + hud.banner_sub.text if hud.banner_sub.text != "" else "")
	dock_obj.text = mid
	dock_obj.visible = mid != ""
	_fit(dock_obj, 24)
	# crew prompts
	dock_crew.visible = ui("prompts") == "dock"
	if dock_crew.visible:
		for a in flight.attendants:
			var d := _crew_slot(a)
			var line: Array = []
			for ln in a.prompt_lines:
				if ln[0] != "":
					line = ln
					break
			if line.is_empty() and not a.prompt_lines.is_empty():
				line = a.prompt_lines[0]
			d.key.visible = not line.is_empty() and line[0] != ""
			if d.key.visible:
				d.key_l.text = line[0]
			d.text.text = line[1] if not line.is_empty() else (tr(Game.PLAYER_NAMES[a.index]) if not CrewAI.is_ai(a) else "AI")
			d.text.label_settings.font_color = Color.WHITE if not line.is_empty() else Color(a.color.lightened(0.3), 0.7)


func _fit(l: Label, base: int) -> void:
	var f: Font = l.label_settings.font
	var fs := base
	var w := maxf(120.0, l.size.x - 8.0)
	while fs > 15 and f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 1
	l.label_settings.font_size = fs


## Where flying coins should land (the tip counter that's actually on screen).
func coin_target() -> Vector2:
	if capsule.visible:
		return cap_tips.get_global_rect().get_center()
	if dock.visible and dock_status.visible:
		return dock_tips.get_global_rect().get_center()
	return Vector2.INF


# ------------------------------------------------------------------ widgets

## Tiny route line with a plane marker.
class MiniRoute:
	extends Control
	var hud: Hud

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if hud == null or not hud.route.visible:
			return
		var p: float = hud.route.progress()
		var y := size.y * 0.5
		draw_rect(Rect2(0, y - 1.5, size.x, 3), Color(1, 1, 1, 0.22))
		draw_rect(Rect2(0, y - 1.5, size.x * p, 3), Color("ffd76a"))
		draw_circle(Vector2(size.x * p, y), 5.0, Color("ffd76a"))


## Star progress: a thin bar with three stars.
class MiniStars:
	extends Control
	var hud: Hud

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if hud == null:
			return
		var f: Flight = hud.flight
		var th: Array = Game.star_thresholds(f.lvl, Game.players.size())
		var maxv: float = float(th[2]) * 1.08
		var y := size.y * 0.5
		var w := size.x - 14.0
		draw_rect(Rect2(0, y - 3, w, 6), Color(1, 1, 1, 0.15))
		draw_rect(Rect2(0, y - 3, w * clampf(f.tips / maxv, 0.0, 1.0), 6), Color("ffd76a"))
		for i in 3:
			var x: float = w * float(th[i]) / maxv
			var got: bool = f.tips >= th[i]
			draw_texture_rect(Icons.tex("star", 2), Rect2(x - 12, y - 12, 24, 24), false, Color.WHITE if got else Color(0.35, 0.37, 0.45))


## Cabin mood as a thin bar (green -> amber -> red).
class MoodBar:
	extends Control
	var hud: Hud

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if hud == null:
			return
		var a: float = hud.flight.anger / 100.0
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.15))
		var c := Color("5ccb6b").lerp(Color("f7c843"), clampf(a * 2.0, 0.0, 1.0)).lerp(Color("e8433f"), clampf(a * 2.0 - 1.0, 0.0, 1.0))
		if a > 0.75:
			c = c.lerp(Color.WHITE, (sin(Time.get_ticks_msec() * 0.02) + 1.0) * 0.2)
		draw_rect(Rect2(0, 0, size.x * a, size.y), c)


## A request as an icon inside a patience ring, with the row number underneath.
class OrderTile:
	extends Control
	var icon: Texture2D
	var frac := 1.0
	var row := 0
	var vip := false

	func _draw() -> void:
		var r := minf(size.x, size.y - 16.0) * 0.5 - 2.0
		var c := Vector2(size.x * 0.5, r + 2.0)
		draw_circle(c, r, Color(0.06, 0.08, 0.16, 0.92) if not vip else Color(0.25, 0.2, 0.05, 0.95))
		draw_arc(c, r - 2.0, 0.0, TAU, 32, Color(1, 1, 1, 0.12), 4.0)
		if frac >= 0.0:
			var col := RequestCards.patience_color(frac)
			if frac < 0.25:
				col = col.lerp(Color.WHITE, 0.35 * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)))
			draw_arc(c, r - 2.0, -PI * 0.5, -PI * 0.5 + TAU * frac, 32, col, 4.0)
		if icon:
			var s := r * 1.15
			draw_texture_rect(icon, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false)
		var font := UiKit.pixel_font()
		draw_string(font, Vector2(0, size.y - 1), "R%d" % row, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color(1, 1, 1, 0.75))

	func _process(_dt: float) -> void:
		if frac >= 0.0 and frac < 0.25:
			queue_redraw()

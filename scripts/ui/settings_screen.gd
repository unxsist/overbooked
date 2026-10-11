class_name SettingsScreen
extends Control
## Settings: music, SFX and screen-shake sliders plus a fullscreen toggle.
## Up/down picks a row, left/right changes it (applied live), BACK saves and
## returns to the title.

const ROWS := [
	["music", "Music", "music"], ["sfx", "Sound effects", "speaker"],
	["shake", "Screen shake", "fight"], ["fullscreen", "Fullscreen", "monitor"],
	["relaxed", "Relaxed mode", "heart"], ["coach", "Coach tips", "question"], ["back", "Back", "bye"],
]
const STEPS := 10
const TOGGLES := ["fullscreen", "relaxed", "coach"]
const NOTES := {"relaxed": "More patient passengers, no diversions - for cozy co-op",
	"coach": "Tips for new mechanics. Switching on shows every tip again"}

var backdrop: Backdrop
var content: Control
var panel: PanelContainer
var rows: Array = []  # {key, node, label, value: Control}
var sel := 0
var t := 0.0
var shake_amt := 0.0
var _bump := {}


func _ready() -> void:
	backdrop = Backdrop.new()
	add_child(backdrop)
	backdrop.orbit_speed = 0.03
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.04, 0.12, 0.55)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	content = Control.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)
	panel = PanelContainer.new()
	var sb := UiKit.box(Color(0.07, 0.08, 0.14, 0.94), 26, UiKit.GOLD, 5, 40)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 24
	sb.shadow_offset = Vector2(0, 12)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(1060, 0)
	content.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	var hrow := HBoxContainer.new()
	hrow.alignment = BoxContainer.ALIGNMENT_CENTER
	hrow.add_theme_constant_override("separation", 18)
	v.add_child(hrow)
	hrow.add_child(UiKit.icon_rect("gear", 64))
	hrow.add_child(UiKit.shadowed("SETTINGS", 80, UiKit.CREAM, 14))
	var sub := UiKit.label("Cabin crew preferences", 28, Color(1, 1, 1, 0.55), 6)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	v.add_child(gap)
	for r in ROWS:
		var pc := PanelContainer.new()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 18)
		pc.add_child(h)
		h.add_child(UiKit.icon_rect(r[2], 48))
		var lv := VBoxContainer.new()
		lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lv.alignment = BoxContainer.ALIGNMENT_CENTER
		lv.add_theme_constant_override("separation", -2)
		h.add_child(lv)
		var l := UiKit.label(r[1], 40, Color.WHITE, 8)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lv.add_child(l)
		if NOTES.has(r[0]):
			var note := UiKit.label(NOTES[r[0]], 22, Color(1, 1, 1, 0.55), 6)
			lv.add_child(note)
		var val := Control.new()
		val.custom_minimum_size = Vector2(520, 56) if r[0] != "back" else Vector2(0, 56)
		val.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var key: String = r[0]
		val.draw.connect(func(): _draw_value(val, key))
		h.add_child(val)
		v.add_child(pc)
		rows.append({"key": key, "node": pc, "label": l, "value": val})
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 6)
	v.add_child(gap2)
	var hints := UiKit.hint_bar([[["@u", "@d"], "Choose"], [["@l", "@r"], "Adjust"], [UiKit.action_keys("back"), "Save & back"]], 22)
	hints.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(hints)
	_refresh()
	Audio.music("menu")
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.9, 0.9)
	await get_tree().process_frame
	panel.pivot_offset = panel.size * 0.5
	var tw := create_tween().set_parallel()
	tw.tween_property(panel, "modulate:a", 1.0, 0.2)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _refresh() -> void:
	for i in rows.size():
		var r: Dictionary = rows[i]
		var on := i == sel
		var sb := UiKit.box(Color(1, 1, 1, 0.1) if on else Color(1, 1, 1, 0.03), 18, UiKit.GOLD if on else Color(1, 1, 1, 0.08), 4 if on else 2, 22)
		r.node.add_theme_stylebox_override("panel", sb)
		r.label.label_settings.font_color = UiKit.GOLD if on else Color(1, 1, 1, 0.8)
		r.value.queue_redraw()


func _draw_value(c: Control, key: String) -> void:
	var on: bool = rows.size() > sel and rows[sel].key == key
	var font := UiKit.pixel_font()
	var h := c.size.y
	if key == "back":
		return
	var bump: float = _bump.get(key, 0.0)
	if TOGGLES.has(key):
		var v: bool = Game.settings.get(key, key == "coach")
		var w := 150.0
		var r := Rect2(c.size.x - w - 60, h * 0.5 - 26, w, 52)
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(26)
		sb.bg_color = Color("4fc56a") if v else Color(1, 1, 1, 0.15)
		sb.border_color = UiKit.INK
		sb.set_border_width_all(4)
		c.draw_style_box(sb, r)
		var knob_x: float = r.position.x + (w - 30 if v else 30)
		c.draw_circle(Vector2(knob_x, r.get_center().y + 3), 20, Color(0, 0, 0, 0.3))
		c.draw_circle(Vector2(knob_x, r.get_center().y), 20 + bump * 4.0, Color.WHITE)
		c.draw_string(font, Vector2(r.position.x - 80, h * 0.5 + 12), "ON" if v else "OFF", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, UiKit.GOLD if v else Color(1, 1, 1, 0.5))
		if on:
			_arrows(c, Rect2(r.position - Vector2(100, 0), Vector2(w + 100, r.size.y)))
		return
	var val: float = Game.settings.get(key, 1.0)
	var lit := int(round(val * STEPS))
	var x0 := 56.0
	var bw := (c.size.x - x0 - 170.0) / STEPS
	for i in STEPS:
		var bh := 16.0 + i * 3.0
		var r := Rect2(x0 + i * bw + 3, h * 0.5 + 20 - bh, bw - 6, bh)
		c.draw_rect(Rect2(r.position + Vector2(0, 4), r.size), Color(0, 0, 0, 0.3))
		var col := Color(1, 1, 1, 0.12)
		if i < lit:
			col = UiKit.GOLD.lerp(Color("f08a3a"), i / float(STEPS))
			if i == lit - 1:
				r = r.grow(bump * 4.0)
		c.draw_rect(r, col)
	c.draw_string(font, Vector2(c.size.x - 112, h * 0.5 + 12), "%d%%" % int(round(val * 100)), HORIZONTAL_ALIGNMENT_RIGHT, 108, 34, Color.WHITE if on else Color(1, 1, 1, 0.6))
	if on:
		_arrows(c, Rect2(Vector2(x0, 0), Vector2(c.size.x - x0 - 170, h)))


func _arrows(c: Control, r: Rect2) -> void:
	var off := 4.0 * sin(t * 6.0)
	var tl := UiKit.icon("arrow_l")
	var tr := UiKit.icon("arrow_r")
	c.draw_texture_rect(tl, Rect2(Vector2(r.position.x - 40 - off, r.get_center().y - 16), Vector2(32, 32)), false)
	c.draw_texture_rect(tr, Rect2(Vector2(r.end.x + 8 + off, r.get_center().y - 16), Vector2(32, 32)), false)


func _process(dt: float) -> void:
	t += dt
	var k := float(Game.settings.get("shake", 1.0))
	if shake_amt > 0.001:
		content.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake_amt * 26.0 * k
		shake_amt = move_toward(shake_amt, 0.0, dt * 2.0)
	else:
		content.position = Vector2.ZERO
	for key in _bump.keys():
		_bump[key] = move_toward(_bump[key], 0.0, dt * 5.0)
	for r in rows:
		r.value.queue_redraw()
	var n := InputHub.any_nav()
	if n.y != 0:
		sel = wrapi(sel + n.y, 0, rows.size())
		Audio.play("ui_move", -6.0, 0.0)
		_refresh()
	elif n.x != 0:
		_change(rows[sel].key, n.x)
	if InputHub.any_pressed("grab") != "":
		var key: String = rows[sel].key
		if key == "back":
			_leave()
		elif TOGGLES.has(key):
			_change(key, 1)
		else:
			_change(key, 1 if Game.settings.get(key, 1.0) < 1.0 else -STEPS)
	elif InputHub.any_pressed("back") != "":
		_leave()


func _change(key: String, d: int) -> void:
	if key == "back":
		return
	_bump[key] = 1.0
	if TOGGLES.has(key):
		Game.settings[key] = not Game.settings.get(key, key == "coach")
		if key == "coach" and Game.settings[key]:
			Game.seen = {}  # turning tips back on replays them all
		Game.apply_settings()
		if key == "fullscreen" and not Game.settings.fullscreen:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		Audio.play("ui_confirm" if Game.settings[key] else "ui_back", -4.0, 0.0)
		return
	var v: float = clampf(snappedf(float(Game.settings.get(key, 1.0)) + d * (1.0 / STEPS), 0.1), 0.0, 1.0)
	Game.settings[key] = v
	Game.apply_settings()
	match key:
		"music":
			# the music player only picks up its volume on track changes; nudge it live
			var mp = Audio.get("_music")
			if mp is AudioStreamPlayer:
				mp.volume_db = linear_to_db(maxf(v, 0.0001)) - 6.0
			Audio.play("ui_move", -6.0, 0.0)
		"sfx":
			Audio.play("serve", -4.0, 0.0)
		"shake":
			shake_amt = 0.6
			Audio.play("ui_move", -6.0, 0.0)


func _leave() -> void:
	Game.save_progress()
	Audio.play("ui_back", -4.0, 0.0)
	get_parent().goto("title")

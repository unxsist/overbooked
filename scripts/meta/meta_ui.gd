class_name MetaUi
extends RefCounted
## Shared UI bits for the meta screens (Locker, Hangar, Logbook, rewards): extra pixel
## icons, the premium panel frame, Air Miles / airline level chips, buttons, tabs.

## Fill-only 12x12 art (UiKit palette); outlined automatically by UiKit._from_art.
const ART := {
	"miles": [
		"............",
		"....YYYY....",
		"..YYyyyyYY..",
		".YyyyyyyyyY.",
		".YyyywyyyyY.",
		".YwyywwyyyY.",
		".YwwwwwwwyY.",
		".YwyywwyyyY.",
		".YyyywyyyyY.",
		"..YYyyyyYY..",
		"....YYYY....",
		"............",
	],
	"shirt": [
		"............",
		"...uu..uu...",
		".uuuuwwuuuu.",
		"uuuuuwwuuuuu",
		"uu.uuwwuu.uu",
		"uu.uurruu.uu",
		"uu.uurruu.uu",
		"...uuwwuu...",
		"...uuwwuu...",
		"...uuuuuu...",
		"...uuuuuu...",
		"............",
	],
	"hat": [
		"............",
		"............",
		"............",
		"...rrrrrr...",
		"..rrrrrrrr..",
		"..rrrrrrrr..",
		"..nnnnnnnn..",
		"..rrryyrrr..",
		"..rrrrrrrr..",
		"............",
		"............",
		"............",
	],
	"glasses": [
		"............",
		"............",
		"............",
		"............",
		"DDDDD..DDDDD",
		"DcccDDDDcccD",
		"DcwcD..DcwcD",
		".DDD....DDD.",
		"............",
		"............",
		"............",
		"............",
	],
	"bowtie": [
		"............",
		"............",
		"............",
		".r........r.",
		".rrr....rrr.",
		".rrrr..rrrr.",
		".rrrrRRrrrr.",
		".rrrr..rrrr.",
		".rrr....rrr.",
		".r........r.",
		"............",
		"............",
	],
	"shoe": [
		"............",
		"............",
		"............",
		"............",
		"...uuu......",
		"..uuuuu.....",
		"..uuwuuuu...",
		"..uuuwuuuuu.",
		".uuuuuuuuuuu",
		".wwwwwwwwwww",
		"............",
		"............",
	],
	"trophy": [
		"............",
		"..yyyyyyyy..",
		"yyyyyyyyyyyy",
		"y.yyyyyyyy.y",
		"y.yywyyyyy.y",
		".yyywyyyyyy.",
		"...yyyyyy...",
		".....yy.....",
		".....yy.....",
		"...YYYYYY...",
		"..YYYYYYYY..",
		"............",
	],
	"secret": [
		"............",
		"....LLLL....",
		"...LGGGGL...",
		"..LGG..GGL..",
		"......GGL...",
		".....GGL....",
		"....GGL.....",
		"....GGL.....",
		"............",
		"....GGL.....",
		"....LLL.....",
		"............",
	],
	"wrench": [
		"............",
		".......LL...",
		"......L..L..",
		"......L...L.",
		".....LLL.L..",
		"....LLL.LL..",
		"...LLL......",
		"..LLL.......",
		".LLL........",
		".LL.........",
		"............",
		"............",
	],
}

const PANEL_BG := Color(0.06, 0.07, 0.13, 0.96)

static var _tex := {}
static var _pad_prev := {}


static func icon(name: String, scale := 1) -> Texture2D:
	if not ART.has(name):
		return UiKit.icon(name, scale)
	var key := "%s_%d" % [name, scale]
	if not _tex.has(key):
		var img: Image = UiKit._from_art(ART[name])
		if scale > 1:
			img.resize(img.get_width() * scale, img.get_height() * scale, Image.INTERPOLATE_NEAREST)
		_tex[key] = ImageTexture.create_from_image(img)
	return _tex[key]


static func icon_rect(name: String, px: float) -> TextureRect:
	var tr := UiKit.icon_rect("star", px)
	tr.texture = icon(name)
	return tr


static func rarity_color(r: String) -> Color:
	return MetaCatalog.RARITY.get(r, MetaCatalog.RARITY.common).col


## Gamepad shoulder-button edge detection (LB/RB tab switching), shared by the screens.
static func pad_edge(btn: JoyButton) -> bool:
	var on := false
	for j in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(j, btn):
			on = true
	var was: bool = _pad_prev.get(btn, false)
	_pad_prev[btn] = on
	return on and not was


## Backdrop + shade + the big rounded panel used by every meta screen.
## Returns {content (shakeable layer), panel, body (VBox inside the panel), head (HBox)}.
static func frame(screen: Control, title: String, icon_name: String, tagline: String, size := Vector2(1720, 960)) -> Dictionary:
	var backdrop := Backdrop.new()
	screen.add_child(backdrop)
	backdrop.orbit_speed = 0.025
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.03, 0.09, 0.6)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(shade)
	var content := Control.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(content)
	var panel := PanelContainer.new()
	var sb := UiKit.box(PANEL_BG, 28, UiKit.GOLD, 5, 30)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 28
	sb.shadow_offset = Vector2(0, 14)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = size
	content.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	v.add_child(head)
	head.add_child(icon_rect(icon_name, 60))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", -6)
	head.add_child(tv)
	tv.add_child(UiKit.shadowed(title, 64, UiKit.CREAM, 12))
	var tg := UiKit.label(tagline, 24, Color(1, 1, 1, 0.5), 6)
	tv.add_child(tg)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(fill)
	return {"content": content, "panel": panel, "body": v, "head": head}


## Panel pop-in used when a screen opens.
static func pop_in(panel: Control) -> void:
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.94, 0.94)
	await panel.get_tree().process_frame
	if not is_instance_valid(panel):
		return
	panel.pivot_offset = panel.size * 0.5
	var tw := panel.create_tween().set_parallel()
	tw.tween_property(panel, "modulate:a", 1.0, 0.2)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## "[coin] 12,340 AIR MILES" chip. Returns the PanelContainer; its value label is meta "value".
static func miles_chip(amount: int, big := true) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UiKit.box(Color(UiKit.GOLD, 0.12), 18, Color(UiKit.GOLD, 0.6), 3, 16))
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	pc.add_child(h)
	h.add_child(icon_rect("miles", 48 if big else 34))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -6)
	h.add_child(v)
	var l := UiKit.label(MetaCatalog.fmt(amount), 40 if big else 30, UiKit.GOLD, 8)
	v.add_child(l)
	v.add_child(UiKit.label(I18n.t("AIR MILES"), 16, Color(UiKit.GOLD, 0.7), 0, true))
	pc.set_meta("value", l)
	return pc


## "LVL 4  National Carrier" chip with a progress bar to the next level.
static func level_chip(life: int) -> PanelContainer:
	var info: Array = Meta.level_info(life)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UiKit.box(Color(1, 1, 1, 0.06), 18, Color(1, 1, 1, 0.15), 3, 16))
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	pc.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	h.add_child(UiKit.label(I18n.t("LVL %d") % info[0], 30, Color("7fd0ff"), 7, true))
	h.add_child(UiKit.label(MetaCatalog.level_title(info[0]), 28, Color.WHITE, 7))
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(300, 14)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frac: float = info[1]
	bar.draw.connect(func():
		bar.draw_rect(Rect2(Vector2.ZERO, bar.size), Color(1, 1, 1, 0.12))
		bar.draw_rect(Rect2(Vector2.ZERO, Vector2(bar.size.x * frac, bar.size.y)), Color("7fd0ff")))
	v.add_child(bar)
	var nxt := UiKit.label(I18n.t("%s / %s to next level") % [MetaCatalog.fmt(info[2]), MetaCatalog.fmt(info[3])] if info[3] > 0 else I18n.t("Max level!"), 18, Color(1, 1, 1, 0.5), 4)
	v.add_child(nxt)
	return pc


## Pill button (PanelContainer) with optional icon; style it with button_style().
static func button(text: String, icon_name := "", size := 30) -> PanelContainer:
	var b := PanelContainer.new()
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(h)
	if icon_name != "":
		h.add_child(icon_rect(icon_name, size + 8))
	var l := UiKit.label(text, size, Color.WHITE, 7)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	b.set_meta("label", l)
	button_style(b, false)
	return b


static func button_style(b: PanelContainer, on: bool, enabled := true) -> void:
	var sb := UiKit.box(UiKit.GOLD if on and enabled else (Color(1, 1, 1, 0.14) if on else Color(1, 1, 1, 0.07)), 16,
		Color("c99a1e") if on and enabled else Color(1, 1, 1, 0.18), 3, 20)
	sb.border_width_bottom = 7 if on else 3
	b.add_theme_stylebox_override("panel", sb)
	var l: Label = b.get_meta("label")
	l.label_settings.font_color = UiKit.INK if on and enabled else Color(1, 1, 1, 0.85 if enabled else 0.4)
	l.label_settings.outline_size = 0 if on and enabled else 7


## Tab strip (like Settings); defs[i].name is translated here. Returns [HBoxContainer, Array of {node, label}].
static func tabs(defs: Array, on_click: Callable) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var nodes: Array = []
	for i in defs.size():
		var tb := PanelContainer.new()
		tb.mouse_filter = Control.MOUSE_FILTER_STOP
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var th := HBoxContainer.new()
		th.alignment = BoxContainer.ALIGNMENT_CENTER
		th.add_theme_constant_override("separation", 10)
		tb.add_child(th)
		th.add_child(icon_rect(defs[i].icon, 34))
		var tl := UiKit.label(I18n.t(str(defs[i].name)).to_upper(), 22, Color.WHITE, 6, true)
		th.add_child(tl)
		row.add_child(tb)
		var idx := i
		tb.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				on_click.call(idx))
		nodes.append({"node": tb, "label": tl})
	return [row, nodes]


static func tabs_style(nodes: Array, sel: int) -> void:
	for k in nodes.size():
		var on := k == sel
		var tsb := UiKit.box(UiKit.GOLD if on else Color(1, 1, 1, 0.06), 16, Color("c99a1e") if on else Color(1, 1, 1, 0.1), 3, 12)
		nodes[k].node.add_theme_stylebox_override("panel", tsb)
		nodes[k].label.label_settings.font_color = UiKit.INK if on else Color(1, 1, 1, 0.75)
		nodes[k].label.label_settings.outline_size = 0 if on else 6


## A small rarity / status badge.
static func badge(text: String, bg: Color, fg := UiKit.INK, size := 18) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UiKit.box(bg, 8, Color(0, 0, 0, 0), 0, 8))
	pc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(UiKit.label(text, size, fg, 0, true))
	return pc


static func hrule(alpha := 0.1) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(1, 1, 1, alpha)
	r.custom_minimum_size = Vector2(0, 3)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func fmt_time(sec: float) -> String:
	var m := int(sec / 60.0)
	if m >= 60:
		return "%dh %02dm" % [m / 60, m % 60]
	return "%dm %02ds" % [m, int(sec) % 60]


## Boarding-pass block listing a level's three challenges (ticked when completed).
static func challenge_card(lvl: Dictionary) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var flags: Array = Meta.challenge_flags(lvl)
	var done := flags.filter(func(x): return x).size()
	var cap := HBoxContainer.new()
	cap.add_theme_constant_override("separation", 8)
	v.add_child(cap)
	cap.add_child(UiKit.label(I18n.t("CHALLENGES"), 18, Color("2f7a4a"), 0, true))
	cap.add_child(UiKit.label("%d/3" % done, 18, Color(UiKit.NAVY, 0.45), 0, true))
	if done < 3:
		cap.add_child(UiKit.label(I18n.t("+%d miles each") % MetaCatalog.MILES_CHALLENGE, 18, Color(UiKit.NAVY, 0.45), 0, false))
	var cl := Challenges.for_level(lvl)
	for i in cl.size():
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var ok: bool = flags[i]
		var ic := icon_rect("check" if ok else Challenges.icon(cl[i]), 24)
		if not ok:
			ic.modulate = Color(1, 1, 1, 0.85)
		h.add_child(ic)
		var l := UiKit.label(Challenges.text(cl[i]), 21, Color("2f9e6a") if ok else UiKit.NAVY)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(l)
		v.add_child(h)
	return v

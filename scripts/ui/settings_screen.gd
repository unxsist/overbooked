class_name SettingsScreen
extends Control
## Premium settings: tabbed pages (display, graphics, audio, gameplay,
## accessibility, controls) with a live description panel, graphics presets,
## key remapping, and full mouse + keyboard + gamepad support. Everything applies
## live. Opens from the title screen, or as an overlay from the in-flight pause menu.

signal closed

# i18n-keys: name
const TABS := [
	{"id": "display", "name": "Display", "icon": "monitor"},
	{"id": "graphics", "name": "Graphics", "icon": "sun"},
	{"id": "audio", "name": "Audio", "icon": "speaker"},
	{"id": "gameplay", "name": "Gameplay", "icon": "plane"},
	{"id": "interface", "name": "Interface", "icon": "call"},
	{"id": "access", "name": "Accessibility", "icon": "heart"},
	{"id": "controls", "name": "Controls", "icon": "arrow_r"},
]
const STEPS := 10
# i18n-const: ACTION_NAMES
const ACTION_NAMES := {"up": "Move up", "down": "Move down", "left": "Move left", "right": "Move right",
	"grab": "Grab / serve", "use": "Use / throw", "dash": "Dash"}

var overlay := false
var backdrop: Backdrop
var content: Control
var panel: PanelContainer
var tab_row: HBoxContainer
var tab_nodes: Array = []
var scroll: ScrollContainer
var list: VBoxContainer
var rows: Array = []      # row dicts (see _rows_for)
var tab := 0
var sel := 0              # -1 = the tab bar
var t := 0.0
var shake_amt := 0.0
var _bump := {}
var capturing := -1       # row index waiting for a key press
var _capture_guard := 0
var _pad_prev := {}
# description panel
var d_icon: TextureRect
var d_title: Label
var d_value: Label
var d_text: Label
var d_badge: PanelContainer
var d_badge_l: Label


# ------------------------------------------------------------------ data

func _forward_plus() -> bool:
	return RenderingServer.get_current_rendering_method() != "gl_compatibility"


## Rows for a tab. type: toggle | slider | choice | bind | button | info
func _rows_for(id: String) -> Array:
	match id:
		"display":
			return [
				{"key": "window_mode", "label": tr("Window mode"), "icon": "monitor", "type": "choice",
					"opts": ["windowed", "borderless", "fullscreen"], "names": [tr("Windowed"), tr("Borderless"), tr("Fullscreen")],
					"desc": tr("Borderless fills the screen and switches instantly. Fullscreen takes over the display.")},
				{"key": "vsync", "label": tr("V-Sync"), "icon": "check", "type": "toggle",
					"desc": tr("Locks the frame rate to your display's refresh rate to stop screen tearing.")},
				{"key": "fps_cap", "label": tr("Frame rate limit"), "icon": "star", "type": "choice",
					"opts": [0, 30, 60, 120, 144, 240], "names": [tr("Unlimited"), "30 FPS", "60 FPS", "120 FPS", "144 FPS", "240 FPS"],
					"desc": tr("Caps the frame rate. Handy on laptops to save battery and keep the fans quiet.")},
				{"key": "hud_scale", "label": tr("HUD size"), "icon": "monitor", "type": "choice",
					"opts": [0.85, 1.0, 1.15, 1.3], "names": [tr("Small"), tr("Normal"), tr("Large"), tr("Extra large")],
					"desc": tr("Size of the in-flight HUD: order tickets, timer, tips and prompts.")},
				{"key": "show_fps", "label": tr("Show FPS counter"), "icon": "coin", "type": "toggle",
					"desc": tr("Shows the current frame rate in the top-left corner.")},
			]
		"graphics":
			var fp := _forward_plus()
			var na := "" if fp else "  " + tr("(Not available in this renderer.)")
			return [
				{"key": "preset", "label": tr("Quality preset"), "icon": "star", "type": "choice",
					"opts": ["low", "medium", "high", "ultra"], "names": [tr("Low"), tr("Medium"), tr("High"), tr("Ultra")], "extra": {"custom": tr("Custom")},
					"desc": tr("Sets all graphics options at once. Low is for older laptops, Ultra for strong GPUs. Changing any option below switches to Custom."), "impact": "High"},
				{"key": "pixel", "label": tr("Pixel size"), "icon": "monitor", "type": "choice",
					"opts": [3, 2, 1], "names": [tr("Chunky"), tr("Classic"), tr("Crisp")],
					"desc": tr("How big the game's pixels are. Classic is the intended look. Chunky is fastest, Crisp renders at full resolution."), "impact": "High"},
				{"key": "outline", "label": tr("Pixel outlines"), "icon": "check", "type": "toggle",
					"desc": tr("The dark outline around characters and props that makes the pixel art pop."), "impact": "Low"},
				{"key": "shadows", "label": tr("Shadows"), "icon": "moon", "type": "choice",
					"opts": [0, 1, 2, 3], "names": [tr("Off"), tr("Low"), tr("High"), tr("Ultra")],
					"desc": tr("Sun shadows across the cabin. Higher settings are sharper and reach further."), "impact": "Medium"},
				{"key": "ssao", "label": tr("Ambient occlusion"), "icon": "cloud", "type": "toggle", "disabled": not fp,
					"desc": tr("Soft contact shadows in corners and under seats for extra depth.") + na, "impact": "Medium"},
				{"key": "bloom", "label": tr("Bloom & glow"), "icon": "sun", "type": "toggle",
					"desc": tr("Glowing lights, screens, signs and lightning."), "impact": "Low"},
				{"key": "fog", "label": tr("Volumetric light"), "icon": "sunset", "type": "toggle", "disabled": not fp,
					"desc": tr("Sun shafts through the cabin windows and atmospheric haze.") + na, "impact": "Medium"},
				{"key": "aa", "label": tr("Edge smoothing"), "icon": "check", "type": "choice",
					"opts": [0, 1], "names": [tr("Off"), "FXAA"],
					"desc": tr("Smooths jagged edges. Off keeps the pixels razor sharp."), "impact": "Low"},
				{"key": "particles", "label": tr("Particle effects"), "icon": "star", "type": "choice",
					"opts": [0.5, 1.0, 1.5], "names": [tr("Low"), tr("Normal"), tr("High")],
					"desc": tr("Amount of confetti, sparkles, steam, rain and snow."), "impact": "Low"},
				{"key": "weather_fx", "label": tr("Weather effects"), "icon": "rain", "type": "toggle",
					"desc": tr("Rain, snow and storm streaks outside the plane."), "impact": "Low"},
			]
		"audio":
			return [
				{"key": "master", "label": tr("Master volume"), "icon": "speaker", "type": "slider", "desc": tr("Overall volume.")},
				{"key": "music", "label": tr("Music"), "icon": "music", "type": "slider", "desc": tr("Soundtrack volume.")},
				{"key": "sfx", "label": tr("Sound effects"), "icon": "coin", "type": "slider", "desc": tr("Tips, bells, slapstick and everything else that goes ding.")},
				{"key": "voice", "label": tr("Captain announcements"), "icon": "captain", "type": "slider", "desc": tr("The captain's PA announcements.")},
				{"key": "ambience", "label": tr("Cabin ambience"), "icon": "plane", "type": "slider", "desc": tr("Engine hum, cabin chatter, rain and wind.")},
				{"key": "mute_unfocused", "label": tr("Mute in background"), "icon": "sleep", "type": "toggle",
					"desc": tr("Silences the game while its window isn't focused.")},
			]
		"gameplay":
			var langs: Array = I18n.LANGS.map(func(l): return l[0])
			var lnames: Array = I18n.LANGS.map(func(l): return l[1])
			lnames[0] = tr("System default")
			return [
				{"key": "language", "label": tr("Language"), "icon": "chatter", "type": "choice",
					"opts": langs, "names": lnames,
					"desc": tr("Language of the menus and all on-screen text. The captain's announcements stay in English.")},
				{"key": "relaxed", "label": tr("Relaxed mode"), "icon": "heart", "type": "toggle",
					"desc": tr("More patient passengers, fewer requests at once, and the flight is never diverted. Great for cozy co-op.")},
				{"key": "coach", "label": tr("Coach tips"), "icon": "question", "type": "toggle",
					"desc": tr("A quick tip the first time each new mechanic shows up. Switching this back on replays every tip.")},
				{"key": "bubble_size", "label": tr("Request bubble size"), "icon": "call", "type": "choice",
					"opts": [0.85, 1.0, 1.2], "names": [tr("Small"), tr("Normal"), tr("Large")],
					"desc": tr("Size of the request bubbles over passengers and stations.")},
				{"key": "control_hints", "label": tr("Control hints"), "icon": "arrow_r", "type": "choice",
					"opts": ["auto", "always", "never"], "names": [tr("First 25 s"), tr("Always"), tr("Never")],
					"desc": tr("When to show each crew member's keys along the bottom of the screen.")},
			]
		"interface":
			return [
				{"key": "hud_layout", "label": tr("HUD layout"), "icon": "monitor", "type": "choice",
					"opts": ["classic", "minimal", "dock", "focus"],
					"names": [tr("Classic"), tr("A: Clean Cabin"), tr("B: Flight Deck"), tr("C: Smart Focus")], "extra": {"custom": tr("Custom")},
					"desc": tr("Classic: everything on screen. A: a slim top bar and icon bubbles, the cabin stays clear. B: everything in one dock along the bottom edge. C: the HUD only speaks up when something needs you. Change any option below to mix your own.")},
				{"key": "ui_status", "label": tr("Score & timer"), "icon": "coin", "type": "choice",
					"opts": ["panels", "capsule", "auto", "dock"],
					"names": [tr("Corner panels"), tr("Top bar"), tr("Top bar, fades when calm"), tr("Bottom dock")],
					"desc": tr("Where the route, timer, tips, stars and cabin mood live.")},
				{"key": "ui_orders", "label": tr("Order list"), "icon": "coffee", "type": "choice",
					"opts": ["tickets", "none", "urgent", "dock"],
					"names": [tr("Ticket row"), tr("Hidden"), tr("Only urgent ones"), tr("Bottom dock")],
					"desc": tr("The list of open requests. The bubbles over the passengers always show them too.")},
				{"key": "ui_bubbles", "label": tr("Request bubbles"), "icon": "call", "type": "choice",
					"opts": ["cards", "icons", "focus"],
					"names": [tr("Expanding cards"), tr("Icons only"), tr("Icons, dim far ones")],
					"desc": tr("Expanding cards spell out the request you're standing at. Icons only never grow text. Dim far ones fades calm requests you're not near.")},
				{"key": "ui_prompts", "label": tr("Action prompts"), "icon": "arrow_r", "type": "choice",
					"opts": ["pills", "keycap", "fade", "dock"],
					"names": [tr("Labels"), tr("Just the key"), tr("Fade once read"), tr("Bottom dock")],
					"desc": tr("The 'press this key to do that' hint over each crew member.")},
				{"key": "ui_objective", "label": tr("Objective"), "icon": "star", "type": "choice",
					"opts": ["pill", "toast", "fade", "dock"],
					"names": [tr("Always shown"), tr("When it changes"), tr("With reminders"), tr("Bottom dock")],
					"desc": tr("The 'what should we be doing' line.")},
				{"key": "ui_checklist", "label": tr("Checklists"), "icon": "check", "type": "choice",
					"opts": ["panel", "compact", "dock"],
					"names": [tr("Panel"), tr("One line"), tr("Bottom dock")],
					"desc": tr("Before pushback, during taxi, descent and deplaning.")},
				{"key": "ui_banners", "label": tr("Banners"), "icon": "sun", "type": "choice",
					"opts": ["big", "slim"], "names": [tr("Big"), tr("Slim")],
					"desc": tr("Announcements like TURBULENCE! or BOARDING.")},
				{"key": "ui_toasts", "label": tr("Unlock pop-ups"), "icon": "crown", "type": "choice",
					"opts": ["top", "corner", "results"], "names": [tr("Top centre"), tr("Small, top-right"), tr("After the flight")],
					"desc": tr("Achievements and challenges you complete.")},
				{"key": "ui_popups", "label": tr("Floating text"), "icon": "coin", "type": "choice",
					"opts": ["all", "less"], "names": [tr("All"), tr("Less")],
					"desc": tr("Less skips the +$ amounts over passengers (the coins already fly to your counter).")},
				{"key": "control_hints", "label": tr("Control hints"), "icon": "arrow_r", "type": "choice",
					"opts": ["auto", "always", "never"], "names": [tr("First 25 s"), tr("Always"), tr("Never")],
					"desc": tr("When to show each crew member's keys along the bottom of the screen.")},
			]
		"access":
			return [
				{"key": "shake", "label": tr("Screen shake"), "icon": "fight", "type": "slider",
					"desc": tr("How hard the camera shakes during turbulence, landings and slapstick.")},
				{"key": "flash", "label": tr("Flashes"), "icon": "storm", "type": "slider",
					"desc": tr("Brightness of lightning and full-screen flashes. Lower it if bright flashes bother you.")},
				{"key": "toggle_hold", "label": tr("Toggle instead of hold"), "icon": "check", "type": "toggle",
					"desc": tr("Tap USE once to start a hold action (soothing, cleaning, the safety demo...) and it keeps going on its own. Tap again to stop.")},
				{"key": "game_speed", "label": tr("Game speed"), "icon": "sleep", "type": "choice",
					"opts": [0.8, 0.9, 1.0], "names": ["80%", "90%", "100%"],
					"desc": tr("Slows the whole game down a little, giving you more time to react. Takes effect on the next flight.")},
				{"key": "high_contrast", "label": tr("High-contrast HUD"), "icon": "monitor", "type": "toggle",
					"desc": tr("Bolder borders and solid backgrounds on request bubbles and HUD panels.")},
				{"key": "colorblind", "label": tr("Colorblind-friendly colors"), "icon": "check", "type": "toggle",
					"desc": tr("Uses a palette that stays distinct with all common types of color blindness (request bubbles and patience bars).")},
				{"key": "hud_scale", "label": tr("HUD size"), "icon": "monitor", "type": "choice",
					"opts": [0.85, 1.0, 1.15, 1.3], "names": [tr("Small"), tr("Normal"), tr("Large"), tr("Extra large")],
					"desc": tr("Size of the in-flight HUD (same as Display > HUD size).")},
			]
		"controls":
			var out: Array = []
			for dev in ["kb0", "kb1"]:
				out.append({"type": "header", "label": tr("KEYBOARD %s") % ("A (left)" if dev == "kb0" else "B (right)"), "icon": "arrow_r"})
				for a in InputHub.REBINDABLE:
					out.append({"key": "bind_%s_%s" % [dev, a], "label": tr(ACTION_NAMES[a]), "icon": "arrow_r", "type": "bind",
						"dev": dev, "action": a,
						"desc": tr("Press GRAB to remap, then press the new key. If that key is used elsewhere, the two swap. Press ESC to cancel.")})
			out.append({"key": "reset_binds", "label": tr("Reset keyboard layouts"), "icon": "bye", "type": "button",
				"desc": tr("Restore the default keys for both keyboard layouts.")})
			out.append({"type": "info", "label": tr("Gamepad: A grab  ·  X use  ·  B dash  ·  Start pause"), "icon": "check",
				"desc": tr("Gamepads use a fixed layout. Up to 4 players can join with any mix of gamepads and keyboard halves.")})
			return out
	return []


func _selectable(i: int) -> bool:
	return i >= 0 and i < rows.size() and not rows[i].type in ["header", "info"]


# ------------------------------------------------------------------ build

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if overlay else Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not overlay:
		backdrop = Backdrop.new()
		add_child(backdrop)
		backdrop.orbit_speed = 0.03
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.03, 0.09, 0.78 if overlay else 0.55)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	content = Control.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)
	var start_tab := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--settings-tab="):
			start_tab = int(a.substr(15))  # dev: screenshots of a given tab
	_build_panel()
	_set_tab(start_tab, false)
	if not overlay:
		Audio.music("menu")
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.92, 0.92)
	await get_tree().process_frame
	panel.pivot_offset = panel.size * 0.5
	var tw := create_tween().set_parallel()
	tw.tween_property(panel, "modulate:a", 1.0, 0.2)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Rebuild every text after the language changed (keeps the tab and the selected row).
func _rebuild() -> void:
	var keep := sel
	content.remove_child(panel)
	panel.queue_free()
	tab_nodes.clear()
	_build_panel()
	_set_tab(tab, false)
	sel = keep
	_refresh()
	await get_tree().process_frame
	panel.pivot_offset = panel.size * 0.5


func _build_panel() -> void:
	panel = PanelContainer.new()
	var sb := UiKit.box(Color(0.06, 0.07, 0.13, 0.96), 28, UiKit.GOLD, 5, 34)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 28
	sb.shadow_offset = Vector2(0, 14)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(1640, 900)
	content.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	# header
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	v.add_child(head)
	head.add_child(UiKit.icon_rect("gear", 60))
	head.add_child(UiKit.shadowed(tr("SETTINGS"), 68, UiKit.CREAM, 12))
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(fill)
	var tag := UiKit.label(tr("Cabin crew preferences"), 26, Color(1, 1, 1, 0.45), 6)
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(tag)
	# tabs
	tab_row = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	v.add_child(tab_row)
	for i in TABS.size():
		var tb := PanelContainer.new()
		tb.mouse_filter = Control.MOUSE_FILTER_STOP
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var th := HBoxContainer.new()
		th.alignment = BoxContainer.ALIGNMENT_CENTER
		th.add_theme_constant_override("separation", 10)
		tb.add_child(th)
		var ti := UiKit.icon_rect(TABS[i].icon, 34)
		if String(TABS[i].icon).begins_with("arrow"):
			ti.modulate = Color(2.2, 2.2, 2.6)
		th.add_child(ti)
		var tl := UiKit.label(tr(TABS[i].name).to_upper(), 24, Color.WHITE, 6, true)
		th.add_child(tl)
		tab_row.add_child(tb)
		var idx := i
		tb.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and capturing < 0:
				_set_tab(idx))
		tab_nodes.append({"node": tb, "label": tl})
	# body: rows + description
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 22)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1040, 620)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	body.add_child(scroll)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	body.add_child(_build_desc())
	# footer
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 30)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(foot)
	var hints := UiKit.hint_bar([
		[["LB", "RB"], tr("Tabs")], [["@u", "@d"], tr("Choose")], [["@l", "@r"], tr("Adjust")],
		[UiKit.action_keys("use"), tr("Default")], [UiKit.action_keys("back"), tr("Save & back")]], 20)
	foot.add_child(hints)
	var back_btn := PanelContainer.new()
	back_btn.add_theme_stylebox_override("panel", UiKit.box(UiKit.GOLD, 14, Color("c99a1e"), 3, 14))
	back_btn.add_child(UiKit.label(tr("Done"), 26, UiKit.INK))
	back_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	back_btn.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_leave())
	foot.add_child(back_btn)


func _build_desc() -> Control:
	var dp := PanelContainer.new()
	dp.custom_minimum_size = Vector2(500, 0)
	dp.add_theme_stylebox_override("panel", UiKit.box(Color(1, 1, 1, 0.05), 22, Color(1, 1, 1, 0.1), 2, 28))
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 14)
	dp.add_child(dv)
	var ib := PanelContainer.new()
	ib.add_theme_stylebox_override("panel", UiKit.box(Color(UiKit.GOLD, 0.16), 20, Color(UiKit.GOLD, 0.5), 3, 14))
	ib.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	dv.add_child(ib)
	d_icon = UiKit.icon_rect("gear", 88)
	ib.add_child(d_icon)
	d_title = UiKit.label("", 40, UiKit.GOLD, 8)
	d_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_title.custom_minimum_size = Vector2(440, 0)
	dv.add_child(d_title)
	d_value = UiKit.label("", 30, Color.WHITE, 6)
	dv.add_child(d_value)
	var rule := ColorRect.new()
	rule.color = Color(1, 1, 1, 0.1)
	rule.custom_minimum_size = Vector2(0, 3)
	dv.add_child(rule)
	d_text = UiKit.label("", 25, Color(1, 1, 1, 0.75), 5)
	d_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_text.custom_minimum_size = Vector2(440, 0)
	dv.add_child(d_text)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dv.add_child(gap)
	d_badge = PanelContainer.new()
	d_badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	dv.add_child(d_badge)
	d_badge_l = UiKit.label("", 22, UiKit.INK, 0, true)
	d_badge.add_child(d_badge_l)
	return dp


func _set_tab(i: int, sound := true) -> void:
	tab = wrapi(i, 0, TABS.size())
	capturing = -1
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	rows.clear()
	for r in _rows_for(TABS[tab].id):
		_add_row(r)
	sel = 0
	while sel < rows.size() and not _selectable(sel):
		sel += 1
	for k in tab_nodes.size():
		var on := k == tab
		var tsb := UiKit.box(UiKit.GOLD if on else Color(1, 1, 1, 0.06), 16, Color("c99a1e") if on else Color(1, 1, 1, 0.1), 3, 12)
		tab_nodes[k].node.add_theme_stylebox_override("panel", tsb)
		tab_nodes[k].label.label_settings.font_color = UiKit.INK if on else Color(1, 1, 1, 0.75)
		tab_nodes[k].label.label_settings.outline_size = 0 if on else 6
	scroll.scroll_vertical = 0
	list.modulate.a = 0.0
	list.position.x = 30.0
	var tw := list.create_tween().set_parallel()
	tw.tween_property(list, "modulate:a", 1.0, 0.18)
	tw.tween_property(list, "position:x", 0.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if sound:
		Audio.play("ui_move", -4.0, 0.0)
	_refresh()


func _add_row(r: Dictionary) -> void:
	var i := rows.size()
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_STOP
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	pc.add_child(h)
	var icon := UiKit.icon_rect(r.get("icon", "check"), 40)
	if String(r.get("icon", "")).begins_with("arrow"):
		icon.modulate = Color(2.2, 2.2, 2.6)  # the arrow glyph is dark ink; light it up on the dark panel
	h.add_child(icon)
	var l := UiKit.label(r.label, 32 if r.type != "header" else 24, Color.WHITE, 7, r.type == "header")
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var val := Control.new()
	val.custom_minimum_size = Vector2(470, 52) if not r.type in ["header", "info"] else Vector2(0, 40)
	val.mouse_filter = Control.MOUSE_FILTER_IGNORE
	val.draw.connect(func(): _draw_value(val, i))
	h.add_child(val)
	if r.get("disabled", false):
		pc.modulate.a = 0.45
	list.add_child(pc)
	r = r.duplicate()
	r["node"] = pc
	r["label_node"] = l
	r["value"] = val
	rows.append(r)
	pc.gui_input.connect(func(e): _row_mouse(i, e))


# ------------------------------------------------------------------ values

func _val(r: Dictionary) -> Variant:
	if r.type == "bind":
		return InputHub.hint(r.dev, r.action) if not r.action in ["up", "down", "left", "right"] else _move_label(r.dev, r.action)
	return Game.settings.get(r.get("key", ""), Game.DEFAULT_SETTINGS.get(r.get("key", ""), null))


func _move_label(dev: String, action: String) -> String:
	var k: Array = InputHub.layout(dev)[action][0]
	return InputHub.key_label(int(k[0]), int(k[1]))


func _value_text(r: Dictionary) -> String:
	match r.type:
		"toggle": return tr("On") if _val(r) else tr("Off")
		"slider": return "%d%%" % int(round(float(_val(r)) * 100))
		"choice":
			var v = _val(r)
			if r.has("extra") and r.extra.has(v):
				return r.extra[v]
			var idx := _choice_index(r)
			return r.names[idx] if idx >= 0 else str(v)
		"bind": return tr("Press a key...") if capturing == rows.find(r) else str(_val(r))
		"button": return tr("Reset")
	return ""


func _choice_index(r: Dictionary) -> int:
	var v = _val(r)
	for k in r.opts.size():
		var o = r.opts[k]
		if (o is float or o is int) and (v is float or v is int):
			if absf(float(o) - float(v)) < 0.001:
				return k
		elif o == v:
			return k
	return -1


func _change(i: int, d: int) -> void:
	if not _selectable(i):
		return
	var r: Dictionary = rows[i]
	if r.get("disabled", false):
		Audio.play("ui_back", -8.0, 0.0)
		return
	_bump[i] = 1.0
	match r.type:
		"toggle":
			var nv: bool = not bool(_val(r))
			Game.set_setting(r.key, nv)
			if r.key == "coach" and nv:
				Game.seen = {}  # turning tips back on replays them all
			Audio.play("ui_confirm" if nv else "ui_back", -4.0, 0.0)
		"slider":
			var v: float = clampf(snappedf(float(_val(r)) + d * (1.0 / STEPS), 0.1), 0.0, 1.0)
			Game.set_setting(r.key, v)
			match r.key:
				"sfx": Audio.play("serve", -4.0, 0.0)
				"voice": Audio.play("ui_confirm", -4.0, 0.0)
				"shake":
					shake_amt = 0.6
					Audio.play("ui_move", -6.0, 0.0)
				_: Audio.play("ui_move", -6.0, 0.0)
		"choice":
			var idx := _choice_index(r)
			idx = wrapi((idx if idx >= 0 else 0) + d, 0, r.opts.size())
			Game.set_setting(r.key, r.opts[idx])
			Audio.play("ui_move", -4.0, 0.0)
			if r.key == "language":
				_rebuild.call_deferred()
		"bind":
			capturing = i
			_capture_guard = 2
			Audio.play("ui_confirm", -4.0, 0.0)
		"button":
			if r.key == "reset_binds":
				InputHub.reset_binds()
				Game.apply_settings()
				Audio.play("ui_confirm", -2.0, 0.0)
	_refresh()


func _reset_row(i: int) -> void:
	if not _selectable(i):
		return
	var r: Dictionary = rows[i]
	if r.type == "bind":
		var binds: Dictionary = Game.settings.get("binds", {}).duplicate(true)
		if binds.has(r.dev):
			binds[r.dev].erase(r.action)
		Game.settings["binds"] = binds
		Game.apply_settings()
	elif Game.DEFAULT_SETTINGS.has(r.get("key", "")):
		Game.set_setting(r.key, Game.DEFAULT_SETTINGS[r.key])
		if r.key == "language":
			_rebuild.call_deferred()
	else:
		return
	_bump[i] = 1.0
	Audio.play("ui_back", -4.0, 0.0)
	_refresh()


# ------------------------------------------------------------------ drawing

func _refresh() -> void:
	for i in rows.size():
		var r: Dictionary = rows[i]
		var on := i == sel
		var sb: StyleBoxFlat
		if r.type == "header":
			sb = UiKit.box(Color(0, 0, 0, 0), 0, Color(0, 0, 0, 0), 0, 10)
			r.label_node.label_settings.font_color = Color(UiKit.GOLD, 0.8)
		elif r.type == "info":
			sb = UiKit.box(Color(1, 1, 1, 0.03), 16, Color(0, 0, 0, 0), 0, 18)
			r.label_node.label_settings.font_color = Color(1, 1, 1, 0.6)
		else:
			sb = UiKit.box(Color(1, 1, 1, 0.1) if on else Color(1, 1, 1, 0.03), 16, UiKit.GOLD if on else Color(1, 1, 1, 0.07), 4 if on else 2, 18)
			r.label_node.label_settings.font_color = UiKit.GOLD if on else Color(1, 1, 1, 0.85)
		r.node.add_theme_stylebox_override("panel", sb)
		r.value.queue_redraw()
	_update_desc()
	_scroll_to_sel()


func _update_desc() -> void:
	if not _selectable(sel):
		d_title.text = tr(TABS[tab].name)
		d_value.text = ""
		d_text.text = tr("Choose a setting to see what it does.")
		d_icon.texture = UiKit.icon(TABS[tab].icon)
		d_badge.visible = false
		return
	var r: Dictionary = rows[sel]
	d_icon.texture = UiKit.icon(r.get("icon", "check"))
	d_title.text = r.label
	d_value.text = _value_text(r)
	var txt: String = r.get("desc", "")
	if r.type == "bind":
		txt = I18n.keyed(txt, "[" + " / ".join(UiKit.action_keys("grab")) + "]", "[" + " / ".join(UiKit.action_keys("use")) + "]")
	if r.get("key", "") == "preset":
		var p = _val(r)
		if p == "custom":
			txt += "\n\n" + tr("You've tweaked individual options.")
	d_text.text = txt
	var impact: String = r.get("impact", "")
	d_badge.visible = impact != ""
	if impact != "":
		var col: Color = {"Low": Color("7fe08a"), "Medium": Color("ffd76a"), "High": Color("ff8a6a")}[impact]
		d_badge.add_theme_stylebox_override("panel", UiKit.box(col, 10, Color(0, 0, 0, 0), 0, 12))
		# i18n: "Low||impact", "Medium||impact", "High||impact"
		d_badge_l.text = tr("PERFORMANCE IMPACT: %s") % tr(impact + "||impact").to_upper()


func _scroll_to_sel() -> void:
	if sel < 0 or sel >= rows.size():
		return
	await get_tree().process_frame
	if not is_instance_valid(scroll) or sel >= rows.size():
		return
	var n: Control = rows[sel].node
	var top := n.position.y
	var bottom := top + n.size.y
	if top < scroll.scroll_vertical + 10:
		scroll.scroll_vertical = int(maxf(0.0, top - 60.0))
	elif bottom > scroll.scroll_vertical + scroll.size.y - 10:
		scroll.scroll_vertical = int(bottom - scroll.size.y + 60.0)


func _draw_value(c: Control, i: int) -> void:
	if i >= rows.size():
		return
	var r: Dictionary = rows[i]
	var on := i == sel
	var font := UiKit.pixel_font()
	var h := c.size.y
	var w := c.size.x
	var bump: float = _bump.get(i, 0.0)
	match r.type:
		"toggle":
			var v: bool = bool(_val(r))
			var tw := 130.0
			var rr := Rect2(w - tw - 52, h * 0.5 - 23, tw, 46)
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(23)
			sb.bg_color = Color("4fc56a") if v else Color(1, 1, 1, 0.15)
			sb.border_color = UiKit.INK
			sb.set_border_width_all(4)
			c.draw_style_box(sb, rr)
			var kx: float = rr.position.x + (tw - 26 if v else 26)
			c.draw_circle(Vector2(kx, rr.get_center().y + 3), 17, Color(0, 0, 0, 0.3))
			c.draw_circle(Vector2(kx, rr.get_center().y), 17 + bump * 4.0, Color.WHITE)
			var onoff := tr("ON") if v else tr("OFF")
			c.draw_string(font, Vector2(rr.position.x - 214, h * 0.5 + 11), onoff, HORIZONTAL_ALIGNMENT_RIGHT, 200, _fit_size(font, onoff, 30, 200), UiKit.GOLD if v else Color(1, 1, 1, 0.5))
			if on:
				_arrows(c, Rect2(rr.position - Vector2(90, 0), Vector2(tw + 90, rr.size.y)))
		"slider":
			var val: float = float(_val(r))
			var lit := int(round(val * STEPS))
			var x0 := 50.0
			var bw := (w - x0 - 150.0) / STEPS
			for k in STEPS:
				var bh := 14.0 + k * 2.6
				var rr := Rect2(x0 + k * bw + 3, h * 0.5 + 17 - bh, bw - 6, bh)
				c.draw_rect(Rect2(rr.position + Vector2(0, 4), rr.size), Color(0, 0, 0, 0.3))
				var col := Color(1, 1, 1, 0.12)
				if k < lit:
					col = UiKit.GOLD.lerp(Color("f08a3a"), k / float(STEPS))
					if k == lit - 1:
						rr = rr.grow(bump * 4.0)
				c.draw_rect(rr, col)
			c.draw_string(font, Vector2(w - 102, h * 0.5 + 11), "%d%%" % int(round(val * 100)), HORIZONTAL_ALIGNMENT_RIGHT, 98, 30, Color.WHITE if on else Color(1, 1, 1, 0.6))
			if on:
				_arrows(c, Rect2(Vector2(x0, 0), Vector2(w - x0 - 150, h)))
		"choice":
			var txt := _value_text(r)
			var cx := w * 0.5 + 20
			c.draw_string(font, Vector2(cx - 170, h * 0.5 + 8 - bump * 3.0), txt, HORIZONTAL_ALIGNMENT_CENTER, 340, _fit_size(font, txt, 30, 340), UiKit.GOLD if on else Color.WHITE)
			var n: int = r.opts.size()
			var idx := _choice_index(r)
			var pw := 18.0
			var px0 := cx - n * pw * 0.5
			for k in n:
				c.draw_rect(Rect2(px0 + k * pw + 3, h - 8, pw - 6, 5), UiKit.GOLD if k == idx else Color(1, 1, 1, 0.2))
			if on:
				_arrows(c, Rect2(Vector2(cx - 175, 0), Vector2(350, h)))
		"bind":
			var txt := _value_text(r)
			var cap := capturing == i
			var fw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
			var bw2 := maxf(90.0, fw + 40.0)
			var rr := Rect2(w - bw2 - 40, h * 0.5 - 22, bw2, 44)
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(8)
			sb.bg_color = UiKit.GOLD if cap else Color("f3efe4")
			sb.border_color = Color("9aa3ae")
			sb.border_width_bottom = 5
			if cap:
				sb.bg_color = UiKit.GOLD.lerp(Color.WHITE, 0.3 + 0.3 * sin(t * 8.0))
			c.draw_style_box(sb, rr)
			c.draw_string(font, Vector2(rr.position.x, rr.get_center().y + 10), txt, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, 28, UiKit.INK)
		"button":
			var rr := Rect2(w - 200, h * 0.5 - 22, 160, 44)
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(12)
			sb.bg_color = UiKit.GOLD if on else Color(1, 1, 1, 0.12)
			c.draw_style_box(sb, rr)
			var rs := tr("Reset")
			c.draw_string(font, Vector2(rr.position.x, rr.get_center().y + 10), rs, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, _fit_size(font, rs, 28, rr.size.x - 16), UiKit.INK if on else Color.WHITE)


## Largest font size (down to 60%) at which a string fits a width.
func _fit_size(font: Font, txt: String, size: int, max_w: float) -> int:
	var fs := size
	while fs > int(size * 0.6) and font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > max_w:
		fs -= 1
	return fs


func _arrows(c: Control, r: Rect2) -> void:
	var off := 4.0 * sin(t * 6.0)
	c.draw_texture_rect(UiKit.icon("arrow_l"), Rect2(Vector2(r.position.x - 36 - off, r.get_center().y - 14), Vector2(28, 28)), false, UiKit.GOLD * 1.4)
	c.draw_texture_rect(UiKit.icon("arrow_r"), Rect2(Vector2(r.end.x + 8 + off, r.get_center().y - 14), Vector2(28, 28)), false, UiKit.GOLD * 1.4)


# ------------------------------------------------------------------ input

func _row_mouse(i: int, e: InputEvent) -> void:
	if capturing >= 0 or not _selectable(i):
		return
	if e is InputEventMouseMotion and sel != i:
		sel = i
		_refresh()
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT:
			sel = i
			var r: Dictionary = rows[i]
			var vx: float = r.value.get_local_mouse_position().x
			var vw: float = r.value.size.x
			match r.type:
				"slider":
					if vx >= 50.0 and vx <= vw - 150.0:
						var f := clampf((vx - 50.0) / (vw - 200.0), 0.0, 1.0)
						Game.set_setting(r.key, snappedf(ceilf(f * STEPS) / STEPS, 0.1))
						_bump[i] = 1.0
						Audio.play("ui_move", -6.0, 0.0)
						_refresh()
					else:
						_change(i, -1 if vx < vw * 0.5 else 1)
				"choice":
					_change(i, -1 if vx < vw * 0.5 + 20 else 1)
				_:
					_change(i, 1)
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			_reset_row(i)


func _input(event: InputEvent) -> void:
	if capturing >= 0 and event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		if code == KEY_ESCAPE:
			Audio.play("ui_back", -4.0, 0.0)
		else:
			var r: Dictionary = rows[capturing]
			var loc: int = event.location if code in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META] else 0
			InputHub.rebind(r.dev, r.action, code, loc)
			Game.apply_settings()
			Audio.play("ui_confirm", -2.0, 0.0)
			_bump[capturing] = 1.0
		capturing = -1
		_capture_guard = 12  # don't let the same key press also navigate / leave
		_refresh()
		return
	if event is InputEventKey and event.pressed and not event.echo and capturing < 0:
		match event.physical_keycode:
			KEY_TAB:
				_set_tab(tab + (-1 if event.shift_pressed else 1))
			KEY_PAGEUP, KEY_BRACKETLEFT:
				_set_tab(tab - 1)
			KEY_PAGEDOWN, KEY_BRACKETRIGHT:
				_set_tab(tab + 1)
	if event is InputEventMouseButton and event.pressed and capturing < 0:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll.scroll_vertical -= 40
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll.scroll_vertical += 40


func _pad_edge(btn: JoyButton) -> bool:
	var on := false
	for j in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(j, btn):
			on = true
	var was: bool = _pad_prev.get(btn, false)
	_pad_prev[btn] = on
	return on and not was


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
	if capturing >= 0:
		return
	if _capture_guard > 0:
		_capture_guard -= 1
		return
	if _pad_edge(JOY_BUTTON_LEFT_SHOULDER):
		_set_tab(tab - 1)
	if _pad_edge(JOY_BUTTON_RIGHT_SHOULDER):
		_set_tab(tab + 1)
	var n := InputHub.any_nav()
	if n.y != 0:
		var s := sel
		for _i in rows.size() + 1:
			s += n.y
			if s < -1:
				s = rows.size() - 1
			elif s >= rows.size():
				s = -1
			if s == -1 or _selectable(s):
				break
		sel = s
		Audio.play("ui_move", -6.0, 0.0)
		_refresh()
	elif n.x != 0:
		if sel == -1:
			_set_tab(tab + n.x)
		else:
			_change(sel, n.x)
	if InputHub.any_pressed("grab") != "":
		if sel == -1:
			sel = 0
			while sel < rows.size() and not _selectable(sel):
				sel += 1
			_refresh()
		elif _selectable(sel):
			var r: Dictionary = rows[sel]
			_change(sel, 1 if r.type != "slider" or float(_val(r)) < 1.0 else -STEPS)
	elif InputHub.any_pressed("use") != "":
		_reset_row(sel)
	elif InputHub.any_pressed("back") != "":
		_leave()
	# tab bar highlight when it has focus
	for kk in tab_nodes.size():
		var node: Control = tab_nodes[kk].node
		node.scale = Vector2.ONE * (1.0 + (0.04 * sin(t * 6.0) if sel == -1 and kk == tab else 0.0))
		node.pivot_offset = node.size * 0.5


func _leave() -> void:
	Game.save_progress()
	Audio.play("ui_back", -4.0, 0.0)
	if overlay:
		closed.emit()
		queue_free()
	else:
		get_parent().goto("title")

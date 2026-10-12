class_name LockerScreen
extends Control
## Crew Locker: spend Air Miles on cosmetics and dress each crew colour (P1-P4).
## Categories (tabs): uniform, hat, face, neckwear (per crew member), trolley skin and
## plane livery (airline-wide). Live turning 3D preview of whatever is selected;
## item cards with rendered thumbnails, rarity, price, lock reasons.
## Keyboard / gamepad: LB/RB (Q/E, Tab) category, arrows choose, GRAB buy/equip,
## USE next crew member, BACK leave. Mouse: click tabs/cards/buttons, drag to spin.

const COLS := 4
const CARD := Vector2(150, 196)

var f: Dictionary
var tab_nodes: Array = []
var tab := 0
var crew := 0
var items: Array = []        # ids in the current category
var cards: Array = []        # {id, node, thumb, status}
var sel := 0
var t := 0.0
var preview: MetaPreview
var thumbs: MetaThumbs
var grid: GridContainer
var scroll: ScrollContainer
var miles_chip: PanelContainer
var crew_row: HBoxContainer
var crew_chips: Array = []
var airline_note: Label
# detail panel
var d_panel: PanelContainer
var d_name: Label
var d_badges: HBoxContainer
var d_desc: Label
var d_status: Label
var d_btn: PanelContainer
var fx: Confetti
var _shown_miles := 0.0
var _shake := 0.0


func _ready() -> void:
	thumbs = MetaThumbs.new()
	add_child(thumbs)
	f = MetaUi.frame(self, tr("CREW LOCKER"), "shirt", tr("Dress your crew. Paint your planes."))
	_shown_miles = Meta.miles()
	miles_chip = MetaUi.miles_chip(Meta.miles())
	f.head.add_child(MetaUi.level_chip(Meta.lifetime()))
	f.head.add_child(miles_chip)
	var tb: Array = MetaUi.tabs(MetaCatalog.SLOTS, func(i): _set_tab(i))
	f.body.add_child(tb[0])
	tab_nodes = tb[1]
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 20)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	f.body.add_child(cols)
	cols.add_child(_build_left())
	cols.add_child(_build_grid())
	cols.add_child(_build_detail())
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 30)
	f.body.add_child(foot)
	foot.add_child(UiKit.hint_bar([[["LB", "RB"], tr("Category")], [["@l", "@r", "@u", "@d"], tr("Choose")],
		[UiKit.action_keys("grab"), tr("Buy / equip")], [UiKit.action_keys("use"), tr("Next crew member")],
		[UiKit.action_keys("back"), tr("Back")]], 20))
	var back := MetaUi.button(tr("Done"), "", 26)
	MetaUi.button_style(back, true)
	back.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_leave())
	foot.add_child(back)
	fx = Confetti.new()
	add_child(fx)
	var start_tab := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--locker-tab="):
			start_tab = int(a.substr(13))  # dev: screenshots of a given category
	_set_tab(start_tab, false)
	Audio.music("menu")
	MetaUi.pop_in(f.panel)


func _build_left() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.custom_minimum_size = Vector2(560, 0)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiKit.box(Color("1a2140"), 22, Color(1, 1, 1, 0.12), 3, 0))
	frame.clip_contents = true
	v.add_child(frame)
	preview = MetaPreview.new()
	preview.custom_minimum_size = Vector2(500, 560)
	frame.add_child(preview)
	crew_row = HBoxContainer.new()
	crew_row.add_theme_constant_override("separation", 10)
	crew_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(crew_row)
	for i in 4:
		var c := PanelContainer.new()
		c.mouse_filter = Control.MOUSE_FILTER_STOP
		c.custom_minimum_size = Vector2(112, 0)
		var l := UiKit.label("P%d %s" % [i + 1, tr(Game.PLAYER_NAMES[i])], 22, Color.WHITE, 6, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.add_child(l)
		var idx := i
		c.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_set_crew(idx))
		crew_row.add_child(c)
		crew_chips.append({"node": c, "label": l})
	airline_note = UiKit.label(tr("Airline-wide: every flight uses this"), 22, Color(1, 1, 1, 0.55), 6)
	airline_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(airline_note)
	return v


func _build_grid() -> Control:
	scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(COLS * CARD.x + (COLS - 1) * 12 + 8, 0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 6)
	m.add_theme_constant_override("margin_left", 4)
	m.add_theme_constant_override("margin_bottom", 10)
	scroll.add_child(m)
	grid = GridContainer.new()
	grid.columns = COLS
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	m.add_child(grid)
	return scroll


func _build_detail() -> Control:
	d_panel = PanelContainer.new()
	d_panel.custom_minimum_size = Vector2(440, 0)
	d_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_panel.add_theme_stylebox_override("panel", UiKit.box(Color(1, 1, 1, 0.05), 22, Color(1, 1, 1, 0.1), 2, 26))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	d_panel.add_child(v)
	d_badges = HBoxContainer.new()
	d_badges.add_theme_constant_override("separation", 8)
	v.add_child(d_badges)
	d_name = UiKit.label("", 42, UiKit.GOLD, 8)
	d_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_name.custom_minimum_size = Vector2(380, 0)
	v.add_child(d_name)
	v.add_child(MetaUi.hrule())
	d_desc = UiKit.label("", 25, Color(1, 1, 1, 0.78), 5)
	d_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_desc.custom_minimum_size = Vector2(380, 0)
	v.add_child(d_desc)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(gap)
	d_status = UiKit.label("", 24, Color(1, 1, 1, 0.6), 5)
	d_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_status.custom_minimum_size = Vector2(380, 0)
	v.add_child(d_status)
	d_btn = MetaUi.button(tr("Equip"), "check", 32)
	d_btn.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_activate())
	v.add_child(d_btn)
	return d_panel


# ------------------------------------------------------------------ state

func _slot() -> Dictionary:
	return MetaCatalog.SLOTS[tab]


func _crew_slot() -> bool:
	return _slot().get("crew", false)


func _set_tab(i: int, sound := true) -> void:
	tab = wrapi(i, 0, MetaCatalog.SLOTS.size())
	MetaUi.tabs_style(tab_nodes, tab)
	var slot: String = _slot().id
	items = MetaCatalog.items_for(slot)
	items.sort_custom(func(a, b):
		var ia := MetaCatalog.item(a)
		var ib := MetaCatalog.item(b)
		var ka: int = (0 if ia.rarity == "default" else (2 if ia.has("ach") else 1)) * 100000 + int(ia.price)
		var kb: int = (0 if ib.rarity == "default" else (2 if ib.has("ach") else 1)) * 100000 + int(ib.price)
		return ka < kb)
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()
	cards.clear()
	for id in items:
		_add_card(id)
	sel = maxi(0, items.find(Meta.equipped(slot, crew)))
	scroll.scroll_vertical = 0
	grid.modulate.a = 0.0
	grid.create_tween().tween_property(grid, "modulate:a", 1.0, 0.2)
	if sound:
		Audio.play("ui_move", -4.0, 0.0)
	_refresh(true)


func _set_crew(i: int) -> void:
	crew = posmod(i, 4)
	Audio.play("ui_move", -4.0, 0.0)
	_set_tab(tab, false)
	preview.celebrate()


func _add_card(id: String) -> void:
	var it := MetaCatalog.item(id)
	var i := cards.size()
	var pc := PanelContainer.new()
	pc.custom_minimum_size = CARD
	pc.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	pc.add_child(v)
	var th := TextureRect.new()
	th.custom_minimum_size = Vector2(112, 112)
	th.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	th.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	th.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	th.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	th.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(th)
	var item_name := tr(it.name)
	var nm := UiKit.fit(UiKit.label(item_name, 19, Color.WHITE, 5), CARD.x - 22, 0.68)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.clip_text = true
	nm.custom_minimum_size = Vector2(CARD.x - 16, 0)
	v.add_child(nm)
	var st := HBoxContainer.new()
	st.alignment = BoxContainer.ALIGNMENT_CENTER
	st.add_theme_constant_override("separation", 4)
	v.add_child(st)
	grid.add_child(pc)
	cards.append({"id": id, "node": pc, "thumb": th, "status": st, "name": nm})
	pc.gui_input.connect(func(e): _card_mouse(i, e))
	_request_thumb(i)


func _request_thumb(i: int) -> void:
	var id: String = cards[i].id
	var slot: String = _slot().id
	var key := "%s_%d" % [id, crew if _crew_slot() else 0]
	var th: TextureRect = cards[i].thumb
	var cb := func(tex: Texture2D):
		if is_instance_valid(th):
			th.texture = tex
	match slot:
		"outfit":
			thumbs.request(key, "crew", {"index": crew, "override": {"outfit": id, "hat": "hat_none", "acc": "acc_none", "neck": "neck_none"}, "focus": "full"}, cb)
		"hat":
			thumbs.request(key, "crew", {"index": crew, "override": {"hat": id, "acc": "acc_none"}, "focus": "head"}, cb)
		"acc":
			thumbs.request(key, "crew", {"index": crew, "override": {"acc": id, "hat": "hat_none"}, "focus": "head"}, cb)
		"neck":
			thumbs.request(key, "crew", {"index": crew, "override": {"neck": id, "hat": "hat_none", "acc": "acc_none"}, "focus": "upper"}, cb)
		"trolley":
			var a: Dictionary = MetaCosmetics.plane_for("a320")
			thumbs.request(key, "mesh", {"mesh": MetaCosmetics.trolley_mesh(a.livery, a.accent, 1.0, id)}, cb)
		"livery":
			thumbs.request(key, "airliner", {"liv": MetaCosmetics.airliner_livery(id)}, cb)


func _refresh(new_preview := false) -> void:
	var slot: String = _slot().id
	var eq := Meta.equipped(slot, crew)
	for i in cards.size():
		var c: Dictionary = cards[i]
		var it := MetaCatalog.item(c.id)
		var on := i == sel
		var rc := MetaUi.rarity_color(it.rarity)
		var state := Meta.item_state(c.id)
		var sb := UiKit.box(Color(rc, 0.16) if on else Color(1, 1, 1, 0.04), 16, rc if on else Color(rc, 0.45), 4 if on else 2, 8)
		sb.border_width_bottom = 8 if on else 5
		c.node.add_theme_stylebox_override("panel", sb)
		c.thumb.modulate = Color(1, 1, 1, 1) if state == "owned" or on else Color(0.75, 0.75, 0.8, 0.9)
		var stl: HBoxContainer = c.status
		for ch in stl.get_children():
			stl.remove_child(ch)
			ch.queue_free()
		if c.id == eq:
			stl.add_child(MetaUi.badge(tr("EQUIPPED"), Color("5ccb6b"), UiKit.INK, 15))
		elif state == "owned":
			stl.add_child(UiKit.label(tr("OWNED"), 16, Color(1, 1, 1, 0.6), 4, true))
		elif state == "ach":
			stl.add_child(MetaUi.icon_rect("trophy", 22))
			stl.add_child(UiKit.label(tr("REWARD"), 16, Color("ffb02e"), 4, true))
		elif state == "level":
			stl.add_child(MetaUi.icon_rect("lock", 22))
			stl.add_child(UiKit.label(tr("LVL %d") % int(it.get("lvl", 1)), 18, Color("7fd0ff"), 4, true))
		else:
			stl.add_child(MetaUi.icon_rect("miles", 22))
			stl.add_child(UiKit.label(MetaCatalog.fmt(int(it.price)), 20, UiKit.GOLD if state == "buy" else Color("ff8a7a"), 5))
	for k in crew_chips.size():
		var on2 := k == crew
		var col: Color = Game.PLAYER_COLORS[k]
		crew_chips[k].node.add_theme_stylebox_override("panel", UiKit.box(col if on2 else Color(col, 0.18), 14, col.lightened(0.3) if on2 else Color(col, 0.5), 3, 10))
		crew_chips[k].label.label_settings.font_color = Color.WHITE if on2 else Color(1, 1, 1, 0.6)
		crew_chips[k].node.visible = _crew_slot()
	airline_note.visible = not _crew_slot()
	_update_detail()
	if new_preview:
		_update_preview()
	_scroll_to_sel()


func _update_preview() -> void:
	if sel < 0 or sel >= items.size():
		return
	var id: String = items[sel]
	var slot: String = _slot().id
	match slot:
		"trolley":
			var a: Dictionary = MetaCosmetics.plane_for("a320")
			preview.show_mesh(MetaCosmetics.trolley_mesh(a.livery, a.accent, 1.0, id), 1.0, 0.5, 3.3)
		"livery":
			preview.show_airliner(MetaCosmetics.airliner_livery(id))
		_:
			preview.show_crew(crew, {slot: id})


func _update_detail() -> void:
	if sel < 0 or sel >= items.size():
		return
	var id: String = items[sel]
	var it := MetaCatalog.item(id)
	var rc := MetaUi.rarity_color(it.rarity)
	d_name.text = tr(it.name)
	d_name.label_settings.font_color = rc.lightened(0.2) if it.rarity != "default" else Color.WHITE
	for ch in d_badges.get_children():
		d_badges.remove_child(ch)
		ch.queue_free()
	d_badges.add_child(MetaUi.badge(tr(MetaCatalog.RARITY[it.rarity].name).to_upper(), rc))
	d_badges.add_child(MetaUi.badge(tr(_slot().name).to_upper(), Color(1, 1, 1, 0.15), Color.WHITE))
	var desc: String = tr(it.desc)
	if it.has("airline"):
		desc += "\n\n" + tr("Hull lettering: %s") % it.airline
	d_desc.text = desc
	var state := Meta.item_state(id)
	var slot: String = _slot().id
	var eq := Meta.equipped(slot, crew) == id
	var crew_name := tr(Game.PLAYER_NAMES[crew])
	var btn_text := ""
	var enabled := true
	match state:
		"owned":
			if _crew_slot():
				d_status.text = (tr("Equipped for %s (P%d)") if eq else tr("You own this. Equip it for %s (P%d).")) % [crew_name, crew + 1]
			else:
				d_status.text = tr("Equipped for the whole airline") if eq else tr("You own this. Equip it for the whole airline.")
			btn_text = tr("Equipped") if eq else tr("Equip")
			enabled = not eq
		"buy":
			d_status.text = tr("Costs %s Air Miles. You have %s.") % [MetaCatalog.fmt(int(it.price)), MetaCatalog.fmt(Meta.miles())]
			btn_text = tr("Buy  %s") % MetaCatalog.fmt(int(it.price))
		"poor":
			d_status.text = tr("Costs %s Air Miles: %s more to go. Fly to earn miles!") % [MetaCatalog.fmt(int(it.price)), MetaCatalog.fmt(int(it.price) - Meta.miles())]
			btn_text = tr("Need %s") % MetaCatalog.fmt(int(it.price))
			enabled = false
		"level":
			d_status.text = tr("Reach airline level %d to unlock this item (you are level %d).") % [int(it.get("lvl", 1)), Meta.airline_level()]
			btn_text = tr("Locked")
			enabled = false
		"ach":
			var a := MetaCatalog.achievement(it.ach)
			d_status.text = tr("Achievement reward: \"%s\" - %s") % [tr(a.get("name", "?")), tr(a.get("desc", ""))]
			btn_text = tr("Locked")
			enabled = false
	(d_btn.get_meta("label") as Label).text = btn_text
	MetaUi.button_style(d_btn, true, enabled)


func _scroll_to_sel() -> void:
	await get_tree().process_frame
	if sel < 0 or sel >= cards.size() or not is_instance_valid(scroll):
		return
	var n: Control = cards[sel].node
	var top := n.position.y
	var bottom := top + n.size.y + 20
	if top < scroll.scroll_vertical:
		scroll.scroll_vertical = int(maxf(0.0, top - 10))
	elif bottom > scroll.scroll_vertical + scroll.size.y:
		scroll.scroll_vertical = int(bottom - scroll.size.y)


# ------------------------------------------------------------------ actions

func _activate() -> void:
	if sel < 0 or sel >= items.size():
		return
	var id: String = items[sel]
	var slot: String = _slot().id
	match Meta.item_state(id):
		"owned":
			if Meta.equipped(slot, crew) == id:
				Audio.play("ui_back", -6.0, 0.0)
				return
			Meta.equip(slot, id, crew)
			Audio.play("ui_confirm", -2.0, 0.0)
			Audio.play("pickup", -6.0)
			preview.celebrate()
		"buy":
			if Meta.buy(id):
				Meta.equip(slot, id, crew)
				Audio.play("coin", -2.0, 0.0)
				Audio.play("unlock", -4.0, 0.0)
				preview.celebrate()
				var r: Rect2 = cards[sel].node.get_global_rect()
				fx.sparkle(r.get_center(), 16, 120.0, MetaUi.rarity_color(MetaCatalog.item(id).rarity))
				var c: Control = cards[sel].node
				c.pivot_offset = c.size * 0.5
				c.scale = Vector2.ONE * 1.15
				c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_:
			Audio.play("fail", -8.0, 0.0)
			_shake = 0.5
	_refresh()


func _card_mouse(i: int, e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if sel == i:
			_activate()
		else:
			sel = i
			Audio.play("ui_move", -6.0, 0.0)
			_refresh(true)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		scroll.scroll_vertical += 60
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
		scroll.scroll_vertical -= 60


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_TAB:
				_set_tab(tab + (-1 if event.shift_pressed else 1))
			KEY_Q, KEY_PAGEUP, KEY_BRACKETLEFT:
				_set_tab(tab - 1)
			KEY_PAGEDOWN, KEY_BRACKETRIGHT:
				_set_tab(tab + 1)


func _process(dt: float) -> void:
	t += dt
	# miles counter eases toward the balance (count-down after buying)
	var target := float(Meta.miles())
	if absf(_shown_miles - target) > 0.5:
		_shown_miles = move_toward(_shown_miles, target, maxf(30.0, absf(_shown_miles - target) * 6.0) * dt)
		(miles_chip.get_meta("value") as Label).text = MetaCatalog.fmt(int(round(_shown_miles)))
	_shake = move_toward(_shake, 0.0, dt * 2.5)
	f.content.position = Vector2(sin(t * 60.0) * _shake * 10.0 * float(Game.settings.get("shake", 1.0)), 0)
	if is_instance_valid(d_btn):
		d_btn.pivot_offset = d_btn.size * 0.5
		var pulse: bool = Meta.item_state(items[sel]) == "buy" if sel < items.size() else false
		d_btn.scale = Vector2.ONE * (1.0 + (0.03 * sin(t * 5.0) if pulse else 0.0))
	if MetaUi.pad_edge(JOY_BUTTON_LEFT_SHOULDER):
		_set_tab(tab - 1)
	if MetaUi.pad_edge(JOY_BUTTON_RIGHT_SHOULDER):
		_set_tab(tab + 1)
	var n := InputHub.any_nav()
	if n != Vector2i.ZERO and not items.is_empty():
		var s := sel
		if n.x != 0:
			s = clampi(sel + n.x, 0, items.size() - 1)
		elif n.y != 0:
			s = sel + n.y * COLS
			if s < 0 or s >= items.size():
				s = sel
		if s != sel:
			sel = s
			Audio.play("ui_move", -6.0, 0.0)
			_refresh(true)
	if InputHub.any_pressed("grab") != "":
		_activate()
	elif InputHub.any_pressed("use") != "":
		if _crew_slot():
			_set_crew(crew + 1)
	elif InputHub.any_pressed("back") != "":
		_leave()


func _leave() -> void:
	Audio.play("ui_back", -4.0, 0.0)
	get_parent().goto("title")

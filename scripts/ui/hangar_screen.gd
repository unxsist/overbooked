class_name HangarScreen
extends Control
## Hangar: your airline's career. Spend Air Miles on upgrades that tweak gameplay a
## little (each tier a few percent), see your airline level, livery and fleet.
## Keyboard / gamepad: up/down choose, GRAB buy the next tier, BACK leave. Mouse works too.

var f: Dictionary
var rows: Array = []      # {id, node, pips, price, name}
var sel := 0
var t := 0.0
var preview: MetaPreview
var miles_chip: PanelContainer
var level_box: VBoxContainer
var d_name: Label
var d_desc: Label
var d_now: Label
var d_next: Label
var d_btn: PanelContainer
var d_icon: TextureRect
var fx: Confetti
var _shown_miles := 0.0
var _shake := 0.0


func _ready() -> void:
	f = MetaUi.frame(self, tr("HANGAR"), "wrench", tr("Upgrade your airline. Every tier helps a little."))
	_shown_miles = Meta.miles()
	level_box = VBoxContainer.new()
	f.head.add_child(level_box)
	level_box.add_child(MetaUi.level_chip(Meta.lifetime()))
	miles_chip = MetaUi.miles_chip(Meta.miles())
	f.head.add_child(miles_chip)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 22)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	f.body.add_child(cols)
	cols.add_child(_build_list())
	cols.add_child(_build_right())
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 30)
	f.body.add_child(foot)
	foot.add_child(UiKit.hint_bar([[["@u", "@d"], tr("Choose")], [UiKit.action_keys("grab"), tr("Upgrade")],
		[UiKit.action_keys("back"), tr("Back")]], 20))
	var back := MetaUi.button(tr("Done"), "", 26)
	MetaUi.button_style(back, true)
	back.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_leave())
	foot.add_child(back)
	fx = Confetti.new()
	add_child(fx)
	_refresh()
	Audio.music("menu")
	MetaUi.pop_in(f.panel)


func _build_list() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size = Vector2(780, 0)
	v.add_child(UiKit.label(tr("UPGRADES"), 20, Color(UiKit.GOLD, 0.8), 0, true))
	for i in MetaCatalog.UPGRADES.size():
		var u: Dictionary = MetaCatalog.UPGRADES[i]
		var pc := PanelContainer.new()
		pc.mouse_filter = Control.MOUSE_FILTER_STOP
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		pc.add_child(h)
		h.add_child(MetaUi.icon_rect(u.icon, 44))
		var nm := UiKit.label(tr(u.name), 30, Color.WHITE, 7)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(nm)
		var pips := Control.new()
		pips.custom_minimum_size = Vector2(110, 40)
		pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var idx := i
		pips.draw.connect(func(): _draw_pips(pips, idx))
		h.add_child(pips)
		var price := HBoxContainer.new()
		price.custom_minimum_size = Vector2(170, 0)
		price.alignment = BoxContainer.ALIGNMENT_END
		price.add_theme_constant_override("separation", 6)
		h.add_child(price)
		v.add_child(pc)
		rows.append({"id": u.id, "node": pc, "pips": pips, "price": price, "name": nm})
		pc.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				if sel == idx:
					_buy()
				else:
					sel = idx
					Audio.play("ui_move", -6.0, 0.0)
					_refresh())
	return v


func _build_right() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# airline card: name + turning airliner in the current livery
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.box(Color("1a2140"), 22, Color(1, 1, 1, 0.12), 3, 0))
	card.clip_contents = true
	v.add_child(card)
	preview = MetaPreview.new()
	preview.bg = Color("5d8fd8")
	preview.custom_minimum_size = Vector2(0, 250)
	card.add_child(preview)
	preview.show_airliner.call_deferred(MetaCosmetics.airliner_livery(Meta.equipped("livery")))
	var tag := VBoxContainer.new()
	tag.add_theme_constant_override("separation", -4)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 22)
	m.add_theme_constant_override("margin_top", 14)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(tag)
	card.add_child(m)
	tag.add_child(UiKit.shadowed(Meta.airline_name(), 46, Color.WHITE, 10))
	var lv := Meta.airline_level()
	tag.add_child(UiKit.label(tr("Level %d  ·  %s") % [lv, MetaCatalog.level_title(lv)], 24, Color("7fd0ff"), 6))
	# selected upgrade
	var dp := PanelContainer.new()
	dp.add_theme_stylebox_override("panel", UiKit.box(Color(1, 1, 1, 0.05), 22, Color(1, 1, 1, 0.1), 2, 24))
	dp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(dp)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 10)
	dp.add_child(dv)
	var dh := HBoxContainer.new()
	dh.add_theme_constant_override("separation", 14)
	dv.add_child(dh)
	d_icon = MetaUi.icon_rect("gear", 56)
	dh.add_child(d_icon)
	d_name = UiKit.label("", 38, UiKit.GOLD, 8)
	d_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dh.add_child(d_name)
	d_desc = UiKit.label("", 24, Color(1, 1, 1, 0.75), 5)
	d_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_desc.custom_minimum_size = Vector2(760, 0)
	dv.add_child(d_desc)
	d_now = UiKit.label("", 25, Color("7fe08a"), 5)
	dv.add_child(d_now)
	d_next = UiKit.label("", 25, Color.WHITE, 5)
	dv.add_child(d_next)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dv.add_child(gap)
	d_btn = MetaUi.button(tr("Upgrade"), "wrench", 30)
	d_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	d_btn.custom_minimum_size = Vector2(380, 0)
	d_btn.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_buy())
	dv.add_child(d_btn)
	# fleet
	v.add_child(UiKit.label(tr("YOUR FLEET"), 20, Color(UiKit.GOLD, 0.8), 0, true))
	var fleet := HFlowContainer.new()
	fleet.add_theme_constant_override("h_separation", 10)
	fleet.add_theme_constant_override("v_separation", 10)
	v.add_child(fleet)
	var seen := {}
	for i in Game.LEVELS.size():
		var lvl: Dictionary = Game.LEVELS[i]
		if seen.has(lvl.plane):
			continue
		seen[lvl.plane] = true
		var have := Game.is_unlocked(i)
		var pl := MetaCosmetics.plane_for(lvl.plane)
		var fc := PanelContainer.new()
		fc.add_theme_stylebox_override("panel", UiKit.box(Color(pl.livery, 0.25) if have else Color(1, 1, 1, 0.04), 14,
			Color(pl.accent, 0.8) if have else Color(1, 1, 1, 0.1), 3, 10))
		fc.custom_minimum_size = Vector2(88, 0)
		var fv := VBoxContainer.new()
		fv.add_theme_constant_override("separation", 0)
		fv.alignment = BoxContainer.ALIGNMENT_CENTER
		fc.add_child(fv)
		var pi := MetaUi.icon_rect("plane" if have else "lock", 36)
		pi.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if have:
			pi.modulate = pl.livery.lightened(0.35)
		fv.add_child(pi)
		var short := "???"
		if have:
			var words: PackedStringArray = tr(pl.name).split(" ")
			short = words[words.size() - 1]
			for w in words:
				if w.contains("-") or (w.length() > 1 and w[1].is_valid_int()):
					short = w
					break
		var fl := UiKit.label(short, 16, Color.WHITE if have else Color(1, 1, 1, 0.4), 5)
		fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fv.add_child(fl)
		fc.tooltip_text = tr(pl.name) if have else tr("Unlock more of the campaign to add this aircraft")
		fleet.add_child(fc)
	return v


func _draw_pips(c: Control, i: int) -> void:
	var u: Dictionary = MetaCatalog.UPGRADES[i]
	var n: int = u.tiers.size()
	var have := Meta.upgrade_tier(u.id)
	for k in n:
		var r := Rect2(Vector2(c.size.x - (n - k) * 34.0, c.size.y * 0.5 - 12), Vector2(26, 24))
		c.draw_rect(Rect2(r.position + Vector2(0, 4), r.size), Color(0, 0, 0, 0.35))
		var col := UiKit.GOLD if k < have else Color(1, 1, 1, 0.12)
		if k == have and i == sel:
			col = Color(UiKit.GOLD, 0.25 + 0.2 * sin(t * 6.0))
		c.draw_rect(r, col)


func _refresh() -> void:
	for i in rows.size():
		var r: Dictionary = rows[i]
		var on := i == sel
		var sb := UiKit.box(Color(1, 1, 1, 0.1) if on else Color(1, 1, 1, 0.03), 16, UiKit.GOLD if on else Color(1, 1, 1, 0.07), 4 if on else 2, 16)
		r.node.add_theme_stylebox_override("panel", sb)
		r.name.label_settings.font_color = UiKit.GOLD if on else Color(1, 1, 1, 0.85)
		r.pips.queue_redraw()
		var pr: HBoxContainer = r.price
		for ch in pr.get_children():
			pr.remove_child(ch)
			ch.queue_free()
		var u := MetaCatalog.upgrade(r.id)
		var st := Meta.upgrade_state(r.id)
		match st:
			"max":
				pr.add_child(MetaUi.badge(tr("MAXED"), Color("5ccb6b"), UiKit.INK, 18))
			"level":
				pr.add_child(MetaUi.icon_rect("lock", 26))
				pr.add_child(UiKit.label(tr("LVL %d") % int(u.get("lvl", 1)), 22, Color("7fd0ff"), 5, true))
			_:
				pr.add_child(MetaUi.icon_rect("miles", 28))
				pr.add_child(UiKit.label(MetaCatalog.fmt(int(u.tiers[Meta.upgrade_tier(r.id)].price)), 26, UiKit.GOLD if st == "buy" else Color("ff8a7a"), 6))
	var u2: Dictionary = MetaCatalog.UPGRADES[sel]
	var tier := Meta.upgrade_tier(u2.id)
	d_icon.texture = MetaUi.icon(u2.icon)
	d_name.text = tr(u2.name)
	d_desc.text = tr(u2.desc)
	d_now.text = (tr("Now: %s") % tr(u2.tiers[tier - 1].txt)) if tier > 0 else tr("Now: not installed")
	var st2 := Meta.upgrade_state(u2.id)
	var label := ""
	var enabled := true
	if st2 == "max":
		d_next.text = tr("Fully upgraded!")
		label = tr("Maxed out")
		enabled = false
	else:
		var nt: Dictionary = u2.tiers[tier]
		d_next.text = tr("Tier %d: %s") % [tier + 1, tr(nt.txt)]
		match st2:
			"buy": label = tr("Upgrade  %s") % MetaCatalog.fmt(int(nt.price))
			"poor":
				label = tr("Need %s") % MetaCatalog.fmt(int(nt.price))
				enabled = false
			"level":
				label = tr("Airline level %d") % int(u2.get("lvl", 1))
				enabled = false
	(d_btn.get_meta("label") as Label).text = label
	MetaUi.button_style(d_btn, true, enabled)


func _buy() -> void:
	var id: String = MetaCatalog.UPGRADES[sel].id
	if Meta.buy_upgrade(id):
		Audio.play("coin", -2.0, 0.0)
		Audio.play("gear_thunk", -4.0, 0.0)
		Audio.play("unlock", -6.0, 0.0)
		var r: Rect2 = rows[sel].pips.get_global_rect()
		fx.sparkle(r.get_center(), 18, 120.0, UiKit.GOLD)
		var n: Control = rows[sel].node
		n.pivot_offset = n.size * 0.5
		n.scale = Vector2.ONE * 1.05
		n.create_tween().tween_property(n, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		preview.celebrate()
		for c in level_box.get_children():
			c.queue_free()
		level_box.add_child(MetaUi.level_chip(Meta.lifetime()))
	else:
		Audio.play("fail", -8.0, 0.0)
		_shake = 0.5
	_refresh()


func _process(dt: float) -> void:
	t += dt
	var target := float(Meta.miles())
	if absf(_shown_miles - target) > 0.5:
		_shown_miles = move_toward(_shown_miles, target, maxf(30.0, absf(_shown_miles - target) * 6.0) * dt)
		(miles_chip.get_meta("value") as Label).text = MetaCatalog.fmt(int(round(_shown_miles)))
	_shake = move_toward(_shake, 0.0, dt * 2.5)
	f.content.position = Vector2(sin(t * 60.0) * _shake * 10.0 * float(Game.settings.get("shake", 1.0)), 0)
	rows[sel].pips.queue_redraw()
	d_btn.pivot_offset = d_btn.size * 0.5
	d_btn.scale = Vector2.ONE * (1.0 + (0.03 * sin(t * 5.0) if Meta.upgrade_state(MetaCatalog.UPGRADES[sel].id) == "buy" else 0.0))
	var n := InputHub.any_nav()
	if n.y != 0:
		sel = wrapi(sel + n.y, 0, rows.size())
		Audio.play("ui_move", -6.0, 0.0)
		_refresh()
	if InputHub.any_pressed("grab") != "":
		_buy()
	elif InputHub.any_pressed("back") != "":
		_leave()


func _leave() -> void:
	Audio.play("ui_back", -4.0, 0.0)
	get_parent().goto("title")

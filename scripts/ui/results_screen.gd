class_name ResultsScreen
extends Control
## Post-flight results: a receipt-style flight log whose lines count up one by
## one, stars that stamp in, a crew rank, confetti and next steps.
## GRAB during the show skips to the end.

## Progress before the current flight, to detect new bests (see snapshot()).
static var before := {}

# i18n-const: RANKS
# i18n: "Everything else", "Requests served", "Requests missed", "Crew on duty"
const RANKS := {
	"failed": ["DIVERTED TO REYKJAVIK", "Bring a scarf. And an apology.", Color("ff7a6a")],
	"0": ["TRAINEE", "Everyone survived. Mostly.", Color("b9c4dc")],
	"1": ["TROLLEY DOLLY", "Drinks served, dignity intact.", Color("7fd0ff")],
	"2": ["SKY STAR", "The cabin is humming your name.", Color("f59ac0")],
	"3": ["PURSER OF THE YEAR", "Flawless. Utterly flawless.", Color("f7c843")],
	"legend": ["CAPTAIN'S LEGEND", "They'll name a lounge after you.", Color("ffe27a")],
}

var backdrop: Backdrop
var content: Control
var fx: Confetti
var panel: PanelContainer
var header: Label
var receipt_rows: VBoxContainer
var total_label: Label
var star_rects: Array = []
var star_caps: Array = []
var rank_box: Control
var best_flair: Control
var rewards: MetaRewards  # Air Miles, challenges & airline level (scripts/meta)
var options: Array = []  # [{name, node}]
var opt_row: HBoxContainer
var sel := 0
var t := 0.0
var res: Dictionary
var lvl: Dictionary
var lvl_index := 0
var failed := false
var mode := "campaign"  # "endless" / "daily" runs come from Modes (scripts/modes)
var _ending := false     # first clear of a season finale: the ending plays after this screen
var skip := false
var done := false
var shake_amt := 0.0
var _base_pos := Vector2.ZERO


## Called by the map/results screens right before a flight starts.
static func snapshot() -> void:
	before = {"progress": Game.progress.duplicate(), "tips": Game.best_tips.duplicate()}


func _ready() -> void:
	res = Game.last_result
	failed = res.get("failed", false)
	lvl_index = clampi(Game.current_level, 0, Game.LEVELS.size() - 1)
	var lid: String = res.get("level_id", "")
	for i in Game.LEVELS.size():
		if Game.LEVELS[i].id == lid:
			lvl_index = i
	lvl = Game.LEVELS[lvl_index]
	mode = str(res.get("mode", "campaign"))
	if mode != "campaign":
		if not Game.custom_level.is_empty():
			lvl = Game.custom_level
		failed = failed and mode != "endless"  # an endless shift always ends with the mood boiling over
	backdrop = Backdrop.new()
	add_child(backdrop)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.08, 0.1, 0.16, 0.72) if failed else Color(0.03, 0.04, 0.12, 0.5)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	content = Control.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)
	fx = Confetti.new()
	add_child(fx)
	if failed:
		fx.drizzle = 70.0
	_build()
	Audio.music("")
	Audio.play("lose" if failed else "win")
	# failed flights get a sad one-shot jingle instead of the happy results loop
	get_tree().create_timer(3.5).timeout.connect(func():
		if is_inside_tree():
			if failed: Audio.director.jingle("results_lose")
			else: Audio.music("results"))
	# clearing a season's final flight for the first time rolls the ending + credits next
	_ending = mode == "campaign" and EndingScreen.should_play(res, lvl_index, int(before.get("progress", {}).get(lvl.id, 0)))
	_show()


# ------------------------------------------------------------------ layout

func _build() -> void:
	var accent := Color("e8433f") if failed else UiKit.GOLD
	panel = PanelContainer.new()
	var sb := UiKit.box(Color(0.07, 0.08, 0.14, 0.94) if not failed else Color(0.1, 0.1, 0.14, 0.95), 26, accent, 5, 36)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 24
	sb.shadow_offset = Vector2(0, 12)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(1480, 0)
	content.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	panel.add_child(v)
	# header
	var city: String = Game.AIRPORTS.get(lvl.to, [lvl.to])[0]
	var hrow := HBoxContainer.new()
	hrow.alignment = BoxContainer.ALIGNMENT_CENTER
	hrow.add_theme_constant_override("separation", 22)
	v.add_child(hrow)
	hrow.add_child(UiKit.icon_rect("storm" if failed else ("moon" if lvl.time == "night" else "sun"), 76))
	header = UiKit.shadowed(tr("FLIGHT DIVERTED!") if failed else tr("WELCOME TO %s!") % tr(city).to_upper(), 80, Color("ff8a7a") if failed else UiKit.CREAM, 14)
	hrow.add_child(header)
	hrow.add_child(UiKit.icon_rect("plane", 76))
	var sub := UiKit.label("%s  >  %s     %s" % [lvl.from, lvl.to if not failed else "KEF", tr(lvl.title)], 30, Color(1, 1, 1, 0.6), 6)
	if failed:
		sub.text = tr("The cabin mood boiled over. Next stop: Reykjavik.") + "     " + tr(lvl.title)
	if mode == "endless":
		header.text = tr("SHIFT OVER!")
		sub.text = tr("Survived {time}   -   reached wave {wave}   -   {plane}").format({"time": Modes.fmt_clock(float(res.get("survived", 0.0))),
			"wave": int(res.get("wave", 0)), "plane": tr(Game.PLANES[lvl.plane].name)})
	elif mode == "daily":
		var db: Variant = Modes.daily_record(str(lvl.get("day", ""))).get("best")
		var day_best := int(db.score) if db is Dictionary else int(res.get("tips", 0))
		sub.text = tr("DAILY FLIGHT {date}   {from} > {to}   {title}   -   attempt {n} today, best ${best}").format({
			"date": Modes.short_date(str(lvl.get("day", ""))), "from": lvl.from, "to": lvl.to if not failed else "KEF",
			"title": tr(lvl.title), "n": int(res.get("attempts", 1)), "best": day_best})
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	# two columns: receipt | stars & rank
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 40)
	v.add_child(cols)
	cols.add_child(_build_receipt())
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 16)
	cols.add_child(right)
	var sr := HBoxContainer.new()
	sr.alignment = BoxContainer.ALIGNMENT_CENTER
	sr.add_theme_constant_override("separation", 26)
	right.add_child(sr)
	var th: Array = res.get("thresholds", [0, 0, 0])
	for i in 3:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		sr.add_child(col)
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(150, 150)
		col.add_child(holder)
		var ghost := TextureRect.new()
		ghost.texture = UiKit.icon("star", 10)
		ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ghost.size = Vector2(150, 150)
		ghost.modulate = Color(0.16, 0.17, 0.24) if not failed else Color(0.18, 0.16, 0.18)
		holder.add_child(ghost)
		var tr := TextureRect.new()
		tr.texture = UiKit.icon("star", 10)
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.size = Vector2(150, 150)
		tr.pivot_offset = Vector2(75, 75)
		tr.visible = false
		holder.add_child(tr)
		star_rects.append(tr)
		var cap := UiKit.label("$%d" % (th[i] if i < th.size() else 0), 30, Color(1, 1, 1, 0.45), 6)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(cap)
		star_caps.append(cap)
	# rank stamp
	var rk := _rank()
	var rc := CenterContainer.new()
	rc.custom_minimum_size = Vector2(0, 170)
	right.add_child(rc)
	var stamp := PanelContainer.new()
	stamp.add_theme_stylebox_override("panel", UiKit.box(Color(rk[2], 0.08), 14, rk[2], 5, 26))
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 2)
	stamp.add_child(sv)
	var rl := UiKit.label(tr("CREW RANK"), 20, Color(rk[2], 0.7), 0, true)
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sv.add_child(rl)
	var rank_name := tr(rk[0])
	var rn := UiKit.label(rank_name, 50 if rank_name.length() < 19 else 40, rk[2], 10, true)
	rn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sv.add_child(rn)
	var rq := UiKit.label(tr(rk[1]), 26, Color(1, 1, 1, 0.75), 6)
	rq.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sv.add_child(rq)
	rc.add_child(stamp)
	stamp.modulate.a = 0.0
	rank_box = stamp
	if mode != "campaign":
		sr.visible = mode == "daily"
		rc.custom_minimum_size.y = 140
		for col in sr.get_children():  # smaller stars to make room for the leaderboard
			var holder: Control = col.get_child(0)
			holder.custom_minimum_size = Vector2(104, 104)
			for st in holder.get_children():
				st.size = Vector2(104, 104)
				st.pivot_offset = Vector2(52, 52)
		right.add_child(_mode_board())
	rewards = MetaRewards.new()
	rewards.setup(res)
	right.add_child(rewards)
	# teaser: what the next flight brings
	var nx := lvl_index + 1
	if mode == "campaign" and not failed and nx < Game.LEVELS.size() and Game.is_unlocked(nx):
		var nl: Dictionary = Game.LEVELS[nx]
		var tease := HBoxContainer.new()
		tease.alignment = BoxContainer.ALIGNMENT_CENTER
		tease.add_theme_constant_override("separation", 10)
		var up := tr("UP NEXT: %s") % tr(nl.title)
		if Game.season_of(nx) != Game.season_of(lvl_index):
			var sn: Dictionary = Game.SEASONS[Game.season_of(nx)]
			up = tr("{season} UNLOCKED: {region}!  UP NEXT: {title}").format({"season": tr(sn.name), "region": tr(sn.region), "title": tr(nl.title)})
		tease.add_child(UiKit.label(up, 28, Color("ffd76a"), 6))
		var news: Array = nl.get("new", []).filter(func(m): return Game.MECHANICS.has(m))
		if not news.is_empty():
			tease.add_child(UiKit.label("   " + tr("NEW:"), 26, Color(1, 1, 1, 0.7), 6))
			for m in news:
				tease.add_child(UiKit.icon_rect(Game.MECHANICS[m][0], 34))
				tease.add_child(UiKit.label(tr(Game.MECHANICS[m][1]) + "  ", 24, Color.WHITE, 6))
		v.add_child(tease)
	# options
	opt_row = HBoxContainer.new()
	opt_row.alignment = BoxContainer.ALIGNMENT_CENTER
	opt_row.add_theme_constant_override("separation", 28)
	opt_row.modulate.a = 0.0
	v.add_child(opt_row)
	var names := []
	var nxt := lvl_index + 1
	if not failed and nxt < Game.LEVELS.size() and Game.is_unlocked(nxt):
		names.append(["next", tr("Next flight"), "plane"])
	names.append(["retry", tr("Try again") if failed else tr("Retry"), "coin"])
	names.append(["map", tr("Route map"), "star"])
	if mode != "campaign":
		names = [["retry", tr("New shift") if mode == "endless" else tr("Fly again"), "coin"], ["modes", tr("Endless & Daily"), "star"]]
	for n in names:
		var b := PanelContainer.new()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		b.add_child(h)
		h.add_child(UiKit.icon_rect(n[2], 40))
		var l := UiKit.label(n[1], 38, Color.WHITE, 8)
		h.add_child(l)
		opt_row.add_child(b)
		options.append({"name": n[0], "node": b, "label": l})
	_refresh()
	# NEW BEST flair, pinned to the panel's top-right corner
	best_flair = PanelContainer.new()
	best_flair.add_theme_stylebox_override("panel", UiKit.box(UiKit.RED, 12, Color.WHITE, 4, 18))
	var bl := UiKit.label(tr("NEW BEST!"), 34, Color.WHITE, 8, true)
	best_flair.add_child(bl)
	best_flair.visible = false
	best_flair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(best_flair)


func _build_receipt() -> Control:
	var paper := PanelContainer.new()
	var psb := UiKit.box(UiKit.PAPER if not failed else Color("d9d6cf"), 10, Color(0, 0, 0, 0), 0, 26)
	psb.shadow_color = Color(0, 0, 0, 0.3)
	psb.shadow_size = 0
	psb.shadow_offset = Vector2(6, 8)
	paper.add_theme_stylebox_override("panel", psb)
	paper.custom_minimum_size = Vector2(640, 0)
	paper.rotation = -0.012
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	paper.add_child(v)
	var cap := UiKit.label(tr("SHIFT LOG  -  %s") % tr(Game.PLANES[lvl.plane].name) if mode == "endless" else tr("FLIGHT LOG  -  %s %s") % [lvl.from, lvl.to], 22, Color(UiKit.NAVY, 0.6), 0, true)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(cap)
	v.add_child(_dash_rule())
	receipt_rows = VBoxContainer.new()
	receipt_rows.add_theme_constant_override("separation", 4)
	v.add_child(receipt_rows)
	for item in _items():
		receipt_rows.add_child(_row(item))
	v.add_child(_dash_rule())
	var tot := HBoxContainer.new()
	tot.add_theme_constant_override("separation", 12)
	v.add_child(tot)
	tot.add_child(UiKit.icon_rect("coin", 54))
	var tl := UiKit.label(tr("TOTAL TIPS"), 30, UiKit.NAVY, 0, true)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tot.add_child(tl)
	total_label = UiKit.label("$0", 64, Color("2f9e6a") if not failed else Color("8a7f74"))
	tot.add_child(total_label)
	var stats := UiKit.label(tr("Served %d     Missed %d     Mood %s") % [res.get("served", 0), res.get("missed", 0), _mood()], 22, Color(UiKit.NAVY, 0.55))
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(stats)
	return paper


func _dash_rule() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 12)
	c.draw.connect(func():
		var x := 0.0
		while x < c.size.x:
			c.draw_rect(Rect2(x, 5, 8, 3), Color(UiKit.NAVY, 0.3))
			x += 14.0)
	return c


func _mood() -> String:
	var a: float = res.get("anger", 0.0)
	if failed:
		return tr("Furious")
	if a < 15:
		return tr("Blissful")
	if a < 40:
		return tr("Content")
	if a < 70:
		return tr("Grumpy")
	return tr("Seething")


## Receipt lines: [label, amount, prefix, icon]. Labels stay English (icon lookup); _row translates.
func _items() -> Array:
	var out := []
	var bd = res.get("breakdown", [])
	if bd is Array and not bd.is_empty():
		for e in bd:
			if e is Array and e.size() >= 2:
				out.append([str(e[0]), int(e[1]), "$", _icon_for(str(e[0]))])
			elif e is Dictionary:
				out.append([str(e.get("label", "?")), int(e.get("amount", 0)), "$", _icon_for(str(e.get("label", "")))])
		if out.size() > 8:
			var rest := 0
			for e in out.slice(7):
				rest += e[1]
			out = out.slice(0, 7)
			out.append(["Everything else", rest, "$", "coin"])
	else:
		out.append(["Requests served", int(res.get("served", 0)), "x", "heart"])
		out.append(["Requests missed", int(res.get("missed", 0)), "x", "angry"])
		var crew := maxi(1, Game.players.size())
		out.append(["Crew on duty", crew, "x", "captain"])
	return out


func _icon_for(label: String) -> String:
	var l := label.to_lower()
	for k in [["coffee", "coffee"], ["water", "water"], ["drink", "water"], ["meal", "meal"], ["burger", "meal"],
			["snack", "snack"], ["blanket", "blanket"], ["trash", "trash"], ["bag", "bag"], ["toilet", "toilet"],
			["lav", "toilet"], ["baby", "baby"], ["combo", "fire"], ["bye", "bye"], ["goodbye", "bye"], ["wave", "bye"],
			["doctor", "doctor"], ["dog", "dog"], ["pet", "dog"], ["wifi", "screen"], ["screen", "screen"],
			["wine", "wine"], ["propos", "ring"], ["champagne", "ring"], ["call", "call"], ["belt", "belt"],
			["demo", "belt"], ["safety", "belt"], ["vip", "crown"], ["kid", "kid"], ["chicken", "chicken"],
			["aurora", "aurora"], ["lost", "lost"], ["item", "lost"], ["penalt", "angry"], ["miss", "angry"],
			["captain", "captain"], ["happy", "heart"], ["flawless", "star"], ["seated", "seat"],
			["landing", "seat"], ["extra", "ring"], ["event", "ring"], ["tip", "coin"], ["serv", "heart"]]:
		if l.contains(k[0]):
			return k[1]
	return "coin"


func _row(item: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.add_child(UiKit.icon_rect(item[3], 36))
	var l := UiKit.label(tr(item[0]), 28, UiKit.NAVY)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	UiKit.fit(l, 380.0, 0.7)  # longer translations shrink before they clip
	h.add_child(l)
	var val := UiKit.label("", 30, Color("2f9e6a") if item[1] >= 0 and item[2] == "$" else UiKit.NAVY)
	if item[1] < 0:
		val.label_settings.font_color = Color("c0392b")
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.custom_minimum_size = Vector2(130, 0)
	h.add_child(val)
	h.set_meta("item", item)
	h.set_meta("value", val)
	h.modulate.a = 0.0
	return h


func _rank() -> Array:
	if mode == "endless":
		var w := int(res.get("wave", 0))
		if w >= 8:
			return [tr("UNSINKABLE"), tr("Wave %d. The airline wants your secret.") % w, Color("ffe27a")]
		if w >= 6:
			return [tr("IRON CREW"), tr("Wave %d and still smiling. Mostly.") % w, Color("f59ac0")]
		if w >= 4:
			return [tr("DOUBLE SHIFT"), tr("Wave %d. Someone get this crew a coffee.") % w, Color("7fd0ff")]
		return [tr("ROOKIE SHIFT"), tr("Wave %d. Tomorrow is another shift.") % w, Color("b9c4dc")]
	if failed:
		return RANKS.failed
	var s: int = res.get("stars", 0)
	var th: Array = res.get("thresholds", [1, 1, 1])
	if s >= 3 and th.size() >= 3 and res.get("tips", 0) >= th[2] * 1.3:
		return RANKS.legend
	return RANKS[str(clampi(s, 0, 3))]


func _refresh() -> void:
	for i in options.size():
		var o: Dictionary = options[i]
		var on := i == sel
		var bsb := UiKit.box(UiKit.GOLD if on else Color(1, 1, 1, 0.08), 20, Color("c99a1e") if on else Color(1, 1, 1, 0.2), 3, 26)
		bsb.border_width_bottom = 8 if on else 3
		o.node.add_theme_stylebox_override("panel", bsb)
		o.label.label_settings.font_color = UiKit.INK if on else Color(1, 1, 1, 0.8)
		o.label.label_settings.outline_size = 0 if on else 8


# ------------------------------------------------------------------ the show

func _wait(d: float) -> void:
	if skip:
		return
	await get_tree().create_timer(d).timeout


func _alive() -> bool:
	return is_inside_tree()


func _show() -> void:
	await get_tree().process_frame
	_layout_flair()
	header.pivot_offset = header.size * 0.5
	header.scale = Vector2(0.3, 0.3)
	create_tween().tween_property(header, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	panel.modulate.a = 0.0
	panel.position.y += 40
	var tw := create_tween().set_parallel()
	tw.tween_property(panel, "modulate:a", 1.0, 0.3)
	tw.tween_property(panel, "position:y", panel.position.y - 40, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await _wait(0.7)
	if not _alive():
		return
	# receipt lines
	var pitch := 1.0
	for row in receipt_rows.get_children():
		if not _alive():
			return
		var item: Array = row.get_meta("item")
		var val: Label = row.get_meta("value")
		row.modulate.a = 1.0
		if not skip:
			row.position.x -= 30
			create_tween().tween_property(row, "position:x", row.position.x + 30, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await _count(val, item[1], 0.28, item[2], pitch)
		pitch += 0.06
		await _wait(0.08)
	if not _alive():
		return
	# total
	await _wait(0.2)
	await _count(total_label, int(res.get("tips", 0)), 0.8, "$", 1.0)
	if not _alive():
		return
	total_label.pivot_offset = total_label.size * 0.5
	_pop(total_label, 1.35)
	Audio.play("serve", -2.0, 0.0)
	await _wait(0.35)
	# stars
	var earned: int = 0 if failed else int(res.get("stars", 0))
	for i in earned:
		if not _alive():
			return
		var tr: TextureRect = star_rects[i]
		tr.visible = true
		star_caps[i].label_settings.font_color = UiKit.GOLD
		if not skip:
			tr.scale = Vector2.ONE * 2.6
			tr.rotation = -0.6
			tr.modulate.a = 0.0
			var st := create_tween().set_parallel()
			st.tween_property(tr, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			st.tween_property(tr, "rotation", 0.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			st.tween_property(tr, "modulate:a", 1.0, 0.12)
			await _wait(0.16)
			Audio.play("star", 0.0, 0.0)
			_shake(0.35 + i * 0.15)
			fx.sparkle(tr.get_global_rect().get_center(), 12, 140.0 + i * 40.0, UiKit.GOLD)
			await _wait(0.45)
	if not _alive():
		return
	if failed:
		for c in star_caps:
			c.label_settings.font_color = Color(1, 1, 1, 0.2)
	# rank stamp
	await _wait(0.15)
	rank_box.pivot_offset = rank_box.size * 0.5
	rank_box.modulate.a = 1.0
	rank_box.rotation = -0.06
	if not skip:
		rank_box.scale = Vector2.ONE * 2.2
		rank_box.modulate.a = 0.0
		var rt := create_tween().set_parallel()
		rt.tween_property(rank_box, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		rt.tween_property(rank_box, "modulate:a", 1.0, 0.15)
		await _wait(0.22)
	if not _alive():
		return
	Audio.play("knock" if not failed else "grumble", -2.0, 0.0)
	_shake(0.5)
	if earned >= 2:
		fx.burst(Vector2(0, size.y), 70, Vector2(1, -1.3).normalized(), 0.45, 1500.0)
		fx.burst(Vector2(size.x, size.y), 70, Vector2(-1, -1.3).normalized(), 0.45, 1500.0)
		if earned >= 3:
			fx.shower(120)
			Audio.play("champagne", -4.0, 0.0)
		Audio.play("applause", -6.0, 0.0)
	# new best / first clear flair
	var flair := _flair_text()
	if flair != "":
		(best_flair.get_child(0) as Label).text = flair
		best_flair.visible = true
		_layout_flair()
		best_flair.pivot_offset = best_flair.size * 0.5
		_pop(best_flair, 1.8)
		Audio.play("happy", -4.0, 0.0)
	if rewards:
		await rewards.play(self)
	await _wait(0.3)
	if not _alive():
		return
	create_tween().tween_property(opt_row, "modulate:a", 1.0, 0.25)
	done = true


func _flair_text() -> String:
	if mode != "campaign":
		if res.get("new_record", false):
			return tr("NEW RECORD!")
		if mode == "daily" and res.get("day_best", false) and int(res.get("day_prev", -1)) >= 0:
			return tr("TODAY'S BEST!")
		if res.get("first", false):
			return tr("FIRST RECORD!")
		return ""
	if failed:
		return ""
	if res.get("first_clear", false):
		return tr("FIRST CLEAR!")
	if res.get("new_best", false):
		return tr("NEW BEST!")
	if not before.has("tips"):
		return ""
	var id: String = lvl.id
	var stars: int = res.get("stars", 0)
	if stars >= 1 and int(before.progress.get(id, 0)) < 1:
		return tr("FIRST CLEAR!")
	if before.tips.has(id) and int(res.get("tips", 0)) > int(before.tips[id]):
		return tr("NEW BEST!")
	return ""


func _count(l: Label, target: int, dur: float, prefix: String, pitch: float) -> void:
	var fmt := ("$%d" if prefix == "$" else ("x%d" if prefix == "x" else "%d"))
	if target < 0 and prefix == "$":
		fmt = "-$%d"
	if skip or target == 0:
		l.text = fmt % absi(target)
		if not skip:
			Audio.play("tick", -8.0, 0.0)
		return
	var el := 0.0
	var last_tick := -1.0
	while el < dur:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		if skip:
			break
		el += get_process_delta_time()
		var k := clampf(el / dur, 0.0, 1.0)
		k = 1.0 - pow(1.0 - k, 2.0)
		l.text = fmt % int(round(absi(target) * k))
		if el - last_tick > 0.06:
			last_tick = el
			Audio.play("tick", -10.0, 0.03, 0.02)
	l.text = fmt % absi(target)
	l.pivot_offset = l.size * 0.5
	_pop(l, 1.25)


func _pop(c: Control, s: float) -> void:
	c.scale = Vector2.ONE * s
	create_tween().tween_property(c, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _shake(a: float) -> void:
	shake_amt = maxf(shake_amt, a)


func _layout_flair() -> void:
	var r := panel.get_global_rect()
	best_flair.reset_size()
	best_flair.position = Vector2(r.end.x - best_flair.size.x * 0.75, r.position.y - best_flair.size.y * 0.4)


func _process(dt: float) -> void:
	t += dt
	# never run off a short screen (extra panels can make the card tall): shrink to fit
	var fit := clampf((size.y - 40.0) / maxf(1.0, panel.size.y), 0.6, 1.0)
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(fit, fit)
	# screen shake on the whole content, scaled by the user's setting
	var k := float(Game.settings.get("shake", 1.0))
	if shake_amt > 0.001:
		content.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake_amt * 26.0 * k
		shake_amt = move_toward(shake_amt, 0.0, dt * 2.2)
	else:
		content.position = Vector2.ZERO
	for i in star_rects.size():
		var tr: TextureRect = star_rects[i]
		if tr.visible and done:
			tr.rotation = sin(t * 2.5 + i * 1.3) * 0.07
	if best_flair.visible and done:
		best_flair.rotation = 0.14 + sin(t * 3.0) * 0.05
		best_flair.scale = Vector2.ONE * (1.0 + 0.05 * sin(t * 6.0))
	if done:
		for i in options.size():
			var n: Control = options[i].node
			n.pivot_offset = n.size * 0.5
			n.scale = n.scale.lerp(Vector2.ONE * (1.08 + 0.02 * sin(t * 5.0) if i == sel else 1.0), dt * 12.0)
	var nav := InputHub.any_nav()
	if done and (nav.x != 0 or nav.y != 0):
		sel = wrapi(sel + (nav.x if nav.x != 0 else nav.y), 0, options.size())
		Audio.play("ui_move", -6.0, 0.0)
		_refresh()
	if InputHub.any_pressed("grab") != "":
		if not done:
			skip = true
			return
		Audio.play("ui_confirm", -2.0, 0.0)
		if _ending and options[sel].name != "retry":
			_ending = false
			EndingScreen.level_index = lvl_index
			EndingScreen.then = "map"
			get_parent().goto("ending")
			return
		match options[sel].name:
			"next":
				Game.current_level = lvl_index + 1
				snapshot()
				get_parent().goto("flight")
			"modes":
				get_parent().goto("modes")
			"retry" when mode != "campaign":
				Modes.prepare(mode)
				get_parent().goto("flight")
			"retry":
				Game.current_level = lvl_index
				snapshot()
				get_parent().goto("flight")
			_:
				get_parent().goto("map")
	elif done and InputHub.any_pressed("back") != "":
		Audio.play("ui_back", -4.0, 0.0)
		get_parent().goto("map" if mode == "campaign" else "modes")


## Endless / daily: the local leaderboard with this run highlighted.
func _mode_board() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var rank := int(res.get("rank", 0))
	var cap := tr("ENDLESS LEADERBOARD") if mode == "endless" else tr("DAILY LEADERBOARD  (BEST PER DAY)")
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	box.add_child(head)
	var cl := UiKit.label(cap, 20, Color(1, 1, 1, 0.6), 0, true)
	cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(cl)
	var rt := tr("#%d ON THE BOARD") % rank if rank > 0 else tr("NOT ON THE BOARD (YET)")
	if rank == 0 and int(res.get("day_rank", 0)) > 0:
		rt = tr("TODAY'S BEST IS #%d") % int(res.day_rank)
	head.add_child(UiKit.label(rt, 22, UiKit.GOLD if rank > 0 else Color(1, 1, 1, 0.5), 5, true))
	var lb := LeaderboardView.new()
	lb.setup(res.get("board", []), mode, 5 if mode == "endless" else 3, float(res.get("ts", 0.0)), false, 21)
	box.add_child(lb)
	return box

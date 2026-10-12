class_name EndlessDirector
extends ModeDirector
## Endless Shift: a short boarding, a "wheels up" cut straight into cruise, then
## an endless service in waves. Every wave raises the pressure (more open
## requests, faster requests, less patience) and mixes in more of the campaign's
## events, turbulence and big events. The shift ends when the cabin mood boils
## over (the flight's normal "failed" path); score = tips + survival bonus.

const WAVE_LEN := 50.0
## Wildcard events unlocked per wave (cumulative).
const UNLOCKS := {
	1: [], 2: ["coffee"], 3: ["recline", "snore"], 4: ["kid", "wine"], 5: ["proposal", "bins"],
}
# i18n-const: NEWS
# i18n: "Survival bonus", "Waves cleared"
const NEWS := {
	1: "Drinks & snacks. Warm up!",
	2: "Hot meals, blankets, the captain's coffee... and turbulence",
	3: "Seat fights, snorers and the first big event",
	4: "Runaway kids and a thirsty wine guy",
	5: "Proposals and bursting bins",
	6: "Party time! Beach balls and two big events per wave",
}
## Cruise act per wave (index into FlightEvents.acts), cycling.
const ACT_CYCLE := [0, 1, 2, 1, 3, 0, 1, 2]
const BIG_POOL := ["wifi", "pet", "doctor", "chicken"]

var wave := 0
var wave_t := 0.0
var wave_len := WAVE_LEN
var survived := 0.0
var _bigs: Array = []        # pending big-event times within the current wave
var _last_big := ""
var _turb_at := -1.0
var _turb_dur := 8.0
var _extra_t := 999.0
var _board: Array = []
var _passed := 0             # leaderboard scores passed this shift
var wave_bar: Control
var best_bar: Control


func setup(f: Flight) -> void:
	super.setup(f)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--wave-len="):
			wave_len = maxf(5.0, float(a.substr(11)))
	f.lvl["cruise_time"] = 1.0e9  # descent never comes
	_board = Modes.endless_board()
	_preseat()
	_build_hud()


## Most of the cabin is already seated when the crew arrives: only a few late
## passengers still board, so the shift starts quickly.
func _preseat() -> void:
	var q: Array = flight._spawn_queue
	var keep := clampi(5 + 2 * (Game.players.size() - 1), 5, 11)
	var n := q.size() - keep
	if n <= 0:
		return
	var idx := range(q.size())
	idx.shuffle()
	var chosen := {}
	for i in idx.slice(0, n):
		chosen[i] = true
	var rest: Array = []
	var pre: Array = []
	for i in q.size():
		if chosen.has(i):
			pre.append(q[i])
		else:
			rest.append(q[i])
	q.clear()
	q.append_array(rest)
	for info in pre:
		info.bag = false
		flight._spawn_passenger(info)
		var p: Passenger = flight.passengers.back()
		p.global_position = info.seat.pos
		p.path = []
		p.state = "seated"
		p.rig.seated = true
		p.collider.disabled = true
	flight.departure_slot = 25.0 + rest.size() * float(flight.lvl.boarding_interval) * 1.6


func _build_hud() -> void:
	var hud: Hud = flight.hud
	if hud == null:
		return
	# route bar -> wave progress; star bar -> leaderboard chase
	wave_bar = WaveBar.new()
	wave_bar.director = self
	wave_bar.custom_minimum_size = hud.route.custom_minimum_size
	var rv: Node = hud.route.get_parent()
	rv.add_child(wave_bar)
	rv.move_child(wave_bar, hud.route.get_index())
	hud.route.visible = false
	best_bar = BoardBar.new()
	best_bar.director = self
	best_bar.custom_minimum_size = hud.stars_bar.custom_minimum_size
	var sv: Node = hud.stars_bar.get_parent()
	sv.add_child(best_bar)
	hud.stars_bar.visible = false


func _on_phase(p: String) -> void:
	if p == "prep" and flight.phase == "prep":
		_wheels_up()
	elif p == "cruise":
		# the first act is set silently; the WAVE 1 banner introduces it
		_set_act(0, false)
	super._on_phase(p)


## Skip pushback and taxi: close up and cut straight to cruising altitude.
func _wheels_up() -> void:
	var c: Cabin = flight.cabin
	c.door.is_open = false
	c.door._place_panel()
	c.door.need_close(false)
	for b in c.bins:
		b.set_open(false)
	for a in flight.attendants:
		if a.pushing:
			a.pushing.release(a)
	for t in flight.trolleys:
		if not t.docked:
			t.dock()
	flight.airport.visible = false
	flight.airport.bridge_visible(true, false)
	c.clouds.visible = true
	c.terrain.visible = true
	flight._cloud_speed = 9.0
	flight.atmo.set_outside(false)
	flight.hud.flash(Color(1, 1, 1, 0.7))
	flight.shake(0.35)
	Audio.play("takeoff", -4.0, 0.0)
	Audio.play("whoosh_big", -4.0, 0.0)
	flight._set_phase("cruise")
	_set_act(0, false)
	flight.hud.banner(tr("WHEELS UP!"), tr("The shift starts now. How long can you keep them happy?"))


func _set_act(i: int, announce: bool) -> void:
	var ev: FlightEvents = flight.events
	i = clampi(i, 0, ev.acts.size() - 1)
	ev._act_i = i
	var a: Dictionary = ev.acts[i]
	ev.act_name = a.name
	ev._dim = a.get("dim", 1.0)
	flight.cabin.set_cabin_dim(ev._dim)
	if announce and a.pa != "":
		Audio.voice(a.pa)


func _process(dt: float) -> void:
	super._process(dt)
	if flight == null or flight.phase != "cruise":
		return
	survived += dt
	if wave == 0:
		if flight.phase_time > 3.0:
			_start_wave(1)
	else:
		wave_t += dt
		if wave_t >= wave_len:
			_wave_cleared()
			_start_wave(wave + 1)
		_update_wave(dt)
	_check_board()
	_override_hud()
	# relaxed mode caps the mood below 100: end the shift at the cap instead
	if Game.settings.get("relaxed", false) and flight.ticking() and flight.anger >= 84.9:
		flight._set_phase("failed")


func _start_wave(n: int) -> void:
	wave = n
	wave_t = 0.0
	var L: Dictionary = flight.lvl
	L["max_requests"] = mini(2 + n, 9)
	var k := pow(0.87, n - 1)
	L["request_interval"] = [maxf(1.1, 5.0 * k), maxf(1.9, 8.0 * k)]
	var kt := pow(0.9, n - 1)
	L["toilet_interval"] = [maxf(4.0, 14.0 * kt), maxf(6.0, 20.0 * kt)]
	patience = maxf(0.55, 1.05 - 0.06 * (n - 1))
	apply_patience()
	if n == 2:
		L["menu"] = ["water", "coffee", "snack", "call", "trash", "meal", "blanket"]
	elif n >= 3:
		L.erase("menu")
	var pool: Array = []
	for w in UNLOCKS:
		if w <= n:
			pool.append_array(UNLOCKS[w])
	flight.events.small_pool = pool
	if n >= 2:
		flight.events._small_t = minf(flight.events._small_t, randf_range(4.0, 10.0))
	if n >= 6 and not L.get("mods", []).has("party"):
		var mods: Array = L.get("mods", []).duplicate()
		mods.append("party")
		L["mods"] = mods
	_set_act(ACT_CYCLE[(n - 1) % ACT_CYCLE.size()], n > 1)
	# this wave's schedule
	_turb_at = randf_range(8.0, maxf(9.0, wave_len - 14.0)) if n >= 2 else -1.0
	_turb_dur = minf(6.0 + n * 1.5, 18.0)
	_bigs = []
	if n >= 3:
		_bigs.append(randf_range(wave_len * 0.15, wave_len * 0.45))
	if n >= 6:
		_bigs.append(randf_range(wave_len * 0.6, wave_len * 0.8))
	_extra_t = maxf(7.0, 24.0 - 2.0 * n) if n >= 4 else 999.0
	var news: String = tr(NEWS[n]) if NEWS.has(n) else tr("Faster. Grumpier. Hold on tight!")
	flight.hud.banner(tr("WAVE %d") % n, news)
	Audio.play("combo", -2.0, 0.0)
	if n > 1:
		Audio.play("crowd_whoa", -8.0, 0.1)
	flight.event_started.emit("wave_%d" % n)


func _wave_cleared() -> void:
	var bonus := 10 * wave
	flight.add_tips(bonus, flight.cabin.center() + Vector3(0, 2.4, 0), "Waves cleared")
	flight.popup(tr("Wave %d cleared!") % wave, flight.cabin.center() + Vector3(0, 2.9, 0), Color("7fe08a"))
	Audio.play("cheer_small", -6.0, 0.1)


func _update_wave(dt: float) -> void:
	var ev: FlightEvents = flight.events
	# turbulence burst
	if _turb_at >= 0.0 and wave_t >= _turb_at:
		_turb_at = -1.0
		if not flight.turbulence_on:
			flight.start_turbulence(_turb_dur)
	# big events (wait while another big event is still running)
	if not _bigs.is_empty() and wave_t >= _bigs[0]:
		if ev.event_label == "" and not ev.outage and not is_instance_valid(ev.pet):
			_bigs.pop_front()
			_start_big()
		else:
			_bigs[0] = wave_t + 3.0
	# later waves: extra wildcard events on top of the regular ones
	_extra_t -= dt
	if _extra_t <= 0.0:
		_extra_t = maxf(7.0, 24.0 - 2.0 * wave)
		var opts: Array = ev.small_pool.duplicate()
		opts.shuffle()
		for k in opts:
			if ev._start_small(k):
				break


func _start_big() -> void:
	var pool: Array = BIG_POOL.duplicate()
	# season-2 big events (their modules were registered through the level's "big" list)
	if wave >= 4:
		for e in flight.lvl.get("big", []):
			if not pool.has(e[1]):
				pool.append(e[1])
	if flight.night:
		pool.append("aurora")
	pool.erase(_last_big)
	var kind: String = pool.pick_random()
	_last_big = kind
	flight.events._start_big(kind)


## Score if the shift ended right now.
func projected() -> int:
	return flight.tips + int(survived)


func _check_board() -> void:
	var s := projected()
	var passed := 0
	for e in _board:
		if s > int(e.score):
			passed += 1
	if passed > _passed:
		_passed = passed
		var rank := _board.size() - passed + 1
		if rank > 3:
			return
		var txt := tr("NEW RECORD!") if rank == 1 else tr("Passed #%d on the board!") % rank
		flight.popup(txt, flight.cabin.center() + Vector3(0, 3.0, 0), Color("ffd76a"))
		Audio.play("star", -4.0 if rank > 1 else 0.0, 0.0)
		if rank == 1:
			flight.hud.flash(Color(1, 0.9, 0.4, 0.15))


func _override_hud() -> void:
	var hud: Hud = flight.hud
	hud.timer_label.text = Modes.fmt_clock(survived)
	hud.timer_label.label_settings.font_color = Color.WHITE
	if wave > 0:
		var ev: FlightEvents = flight.events
		var what: String = ev.event_label if ev.event_label != "" else ev.act_name
		hud.phase_label.text = tr(what)


func _finalize(res: Dictionary, _failed: bool) -> void:
	var bonus := int(survived)
	if bonus > 0:
		res["tips"] = int(res.get("tips", 0)) + bonus
		var bd: Array = res.get("breakdown", [])
		bd.append(["Survival bonus", bonus])
		res["breakdown"] = bd
	res["wave"] = wave
	res["survived"] = survived
	res["stars"] = 0
	res["thresholds"] = []


## HUD: "WAVE 3" + progress to the next wave (replaces the route bar).
class WaveBar:
	extends Control
	var director: EndlessDirector

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var font := UiKit.pixel_font()
		var y := size.y * 0.5
		var w := director.wave
		var label := tr("WAVE %d") % maxi(1, w)
		draw_string_outline(font, Vector2(0, y + 10), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 6, Color("101426"))
		draw_string(font, Vector2(0, y + 10), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color("ffd76a"))
		var x0 := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 16
		var x1 := size.x - 4
		var k := clampf(director.wave_t / director.wave_len, 0.0, 1.0) if w > 0 else 0.0
		var segs := 10
		var sw := (x1 - x0) / segs
		for i in segs:
			var on := (i + 1) / float(segs) <= k + 0.001
			var part := clampf(k * segs - i, 0.0, 1.0)
			var r := Rect2(x0 + i * sw + 2, y - 7, sw - 4, 14)
			draw_rect(r, Color(1, 1, 1, 0.16))
			if part > 0.0:
				var col := Color("ffd76a") if not on or k < 0.85 else Color("ff9a5a")
				draw_rect(Rect2(r.position, Vector2(r.size.x * part, r.size.y)), col)


## HUD: projected score vs. the endless leaderboard (replaces the star bar).
class BoardBar:
	extends Control
	var director: EndlessDirector

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var font := UiKit.pixel_font()
		var board: Array = director._board
		var s := director.projected()
		var w := size.x - 8
		var y := 24.0
		if board.is_empty():
			_text(font, Vector2(0, 18), tr("SCORE $%d  -  no record yet, set one!") % s, Color("cfd8ff"))
			return
		var top := float(board[0].score)
		# caption: the next leaderboard score to beat
		var next_i := -1
		for i in board.size():
			if s <= int(board[i].score):
				next_i = i
		if next_i < 0:
			_text(font, Vector2(0, 18), tr("SCORE $%d  -  NEW RECORD PACE!") % s, Color("7fe08a"))
		else:
			_text(font, Vector2(0, 18), tr("SCORE $%d  -  next: #%d $%d") % [s, next_i + 1, int(board[next_i].score)], Color("cfd8ff"))
		var maxv := maxf(top * 1.08, s * 1.04) + 1.0
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("232842")
		sb.set_corner_radius_all(6)
		draw_style_box(sb, Rect2(0, y, w, 12))
		var fw := w * clampf(s / maxv, 0.0, 1.0)
		if fw > 4:
			var fill := StyleBoxFlat.new()
			fill.bg_color = Color("ffd76a") if s <= top else Color("7fe08a")
			fill.set_corner_radius_all(6)
			draw_style_box(fill, Rect2(0, y, fw, 12))
		for i in range(mini(3, board.size()) - 1, -1, -1):
			var x: float = w * float(board[i].score) / maxv
			var got: bool = s > int(board[i].score)
			var col := Color("ffd76a") if got or i == 0 else Color(0.75, 0.78, 0.9)
			var hh := 22.0 if i == 0 else 16.0
			draw_rect(Rect2(x - 2, y + 6 - hh * 0.5 - 1, 4, hh + 2), Color("101426"))
			draw_rect(Rect2(x - 1, y + 6 - hh * 0.5, 2, hh), col)

	func _text(font: Font, p: Vector2, t: String, col: Color) -> void:
		draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 5, Color("101426"))
		draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)

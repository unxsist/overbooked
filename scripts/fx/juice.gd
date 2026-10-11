class_name Juice
extends Node
## Game-feel director for one flight: character reactions that ripple through the
## cabin (cheers, whoas, jumps, fist shaking), turbulence choreography (rhythmic jolts,
## bouncing rows, rattling bins, light flicker, wobbling drinks), storm lightning and
## thunder in the cabin, runway rumble / touchdown punch, serve / combo / fail flourishes.
## Prefers physical reactions, light and sound over extra text.

var flight: Flight
var cabin: Cabin
var _t := 0.0
var _queue: Array = []          # [time, passenger, kind]
var _voice_budget := 0          # voice bits left for the current ripple
var _turb_was := false
var _bump_t := 0.0
var _bin_jit := 0.0
var _hold_wob := 0.0
var _flicker_t := 0.0           # scripted light dip (1-2 dips, never strobing)
var _flicker_amt := 0.0
var _lights_owned := false
var _phase := ""
var _stars := 0
var _kid_t := 0.0
var _seam_t := 0.0


func setup(f: Flight) -> void:
	flight = f
	cabin = f.cabin
	if f.atmo.has_signal("lightning"):
		f.atmo.lightning.connect(_on_lightning)
		f.atmo.thunder.connect(_on_thunder)
	f.airport.segment_done.connect(_on_segment)


# ------------------------------------------------------------------ helpers

func _shake_amt() -> float:
	return float(Game.settings.get("shake", 1.0))


func _seated() -> Array:
	return flight.passengers.filter(func(p): return is_instance_valid(p) and p.state == "seated" and p.visible)


## Can this passenger do a big reaction right now (not a patient, not mid-event)?
func _free(p: Passenger) -> bool:
	if p.patient_stage > 0 or p.is_doctor:
		return false
	return p.request.is_empty() or not (p.request.type in ["doctor", "snore", "wake"])


## Queue a reaction on every seated passenger within `radius` of `origin`, delayed by
## distance so it travels through the cabin like a wave.
func ripple(origin: Vector3, radius: float, kind: String, speed := 7.0, chance := 1.0, max_n := 99, voices := 2) -> void:
	var list: Array = []
	for p in _seated():
		var d := Vector2(p.global_position.x - origin.x, p.global_position.z - origin.z).length()
		if d <= radius and randf() < chance:
			list.append([d, p])
	list.sort_custom(func(a, b): return a[0] < b[0])
	_voice_budget = voices
	for i in mini(max_n, list.size()):
		var d: float = list[i][0]
		_queue.append([_t + d / speed + randf_range(0.0, 0.12), list[i][1], kind])


## Apply one reaction to a passenger.
func react(p: Passenger, kind: String) -> void:
	if not is_instance_valid(p) or not p.visible:
		return
	var r := p.rig
	match kind:
		"bounce":
			r.hop(randf_range(0.8, 1.15))
		"bump":
			r.hop(randf_range(1.2, 1.6))
			r.poke(0.6)
		"whoa":
			if _free(p):
				r.react("shock", randf_range(0.6, 0.9), "flail", false, randf_range(1.0, 1.3))
				_voice(p, "whoa", -12.0)
			else:
				r.hop(0.9)
		"jump":
			if _free(p):
				r.react("shock", randf_range(0.8, 1.1), "flail", true, randf_range(1.6, 1.9))
				_voice(p, "whoa", -10.0)
			else:
				r.hop(1.1)
		"cheer":
			if _free(p):
				r.react("happy" if randf() < 0.6 else "love", randf_range(1.0, 1.5), "cheer", randf() < 0.5, randf_range(1.2, 1.6))
				_voice(p, "yay", -12.0)


func _voice(p: Passenger, name: String, vol: float) -> void:
	if _voice_budget <= 0:
		return
	_voice_budget -= 1
	var pitch := 1.35 if p.is_kid else randf_range(0.85, 1.15)
	Audio.play(name, vol, 0.05, 0.12, pitch)


# ------------------------------------------------------------------ frame

func _process(dt: float) -> void:
	if flight.phase in ["done", "failed"] or flight.paused:
		return
	_t += dt
	# reactions waiting for their wave to arrive
	if not _queue.is_empty():
		var keep: Array = []
		for q in _queue:
			if q[0] <= _t:
				react(q[1], q[2])
			else:
				keep.append(q)
		_queue = keep
	_update_phase()
	_update_turbulence(dt)
	_update_runway(dt)
	_update_lights(dt)
	_update_kids(dt)
	_update_holding(dt)
	_update_bins(dt)
	_update_sun_shafts()


func _update_phase() -> void:
	if flight.phase != _phase:
		var was := _phase
		_phase = flight.phase
		if _phase == "taxi_in" and was == "landing" and flight._landing_clean:
			# holiday-flight applause: arms up, rippling from the front
			ripple(Vector3(0, 0, 0), 99.0, "cheer", 9.0, 0.75, 99, 3)
	if flight._stars_reached > _stars:
		_stars = flight._stars_reached
		ripple(cabin.center(), 99.0, "cheer", 10.0, 0.5, 14, 2)
		Audio.play("cheer_small", -8.0, 0.05, 0.5)
		for i in 2:
			FX.burst(flight.world, cabin.center() + Vector3(randf_range(-3, 3), 2.0, randf_range(-1, 1)), "confetti")


# ------------------------------------------------------------------ turbulence

func _update_turbulence(dt: float) -> void:
	var on: bool = flight.turbulence_on
	flight.atmo.rough = on
	if on and not _turb_was:
		_bump_t = 0.35
		_turb_was = true
		Audio.play("crowd_whoa", -8.0, 0.05, 1.0)
		ripple(Vector3(cabin.length() * 0.5, 0, 0), 99.0, "whoa", 12.0, 0.45, 99, 2)
	elif not on and _turb_was:
		_turb_was = false
	if not on:
		return
	_bump_t -= dt
	if _bump_t <= 0.0:
		var big := randf() < 0.3
		_bump_t = randf_range(1.3, 2.0) if big else randf_range(0.6, 1.3)
		bump(1.0 if big else randf_range(0.4, 0.7))


## One turbulence jolt: camera hit, a bounce wave through the rows, rattling bins,
## sliding cups, wobbling drinks, and (big ones) a light flicker + crowd "whoa".
func bump(s: float) -> void:
	flight.shake(0.12 + 0.28 * s)
	flight.kick(Vector3(randf_range(-0.04, 0.04), -0.1 * s, 0))
	Audio.play("bump", -12.0 + s * 6.0, 0.15, 0.25)
	if randf() < 0.6:
		Audio.play("bin_rattle", -14.0 + s * 4.0, 0.15, 0.35)
	_bin_jit = maxf(_bin_jit, s)
	_hold_wob = maxf(_hold_wob, s)
	var from_front := randf() < 0.5
	var origin := Vector3(-2.0 if from_front else cabin.length() + 2.0, 0, 0)
	ripple(origin, 99.0, "bump" if s > 0.8 else "bounce", 9.0, 0.35 + 0.5 * s, 99, 0)
	if s > 0.8:
		_flicker(0.55)
		ripple(origin, 99.0, "whoa", 9.0, 0.25, 6, 1)
		for a in flight.attendants:
			if not a.strapped:
				a.rig.react("shock", 0.5, "flail")
	_jiggle_counters(s)


func _jiggle_counters(s: float) -> void:
	for st in cabin.stations:
		if not is_instance_valid(st) or st.slot_item == null:
			continue
		var it: Item = st.slot_item
		var base: float = st.slot_pos.y
		var h := 0.04 + 0.05 * s
		var tw := it.create_tween()
		tw.tween_method(func(v: float):
			if is_instance_valid(it) and it.get_parent() == st:
				it.position.y = base + sin(v * PI) * h
				it.rotation.z = sin(v * TAU) * 0.15 * s, 0.0, 1.0, 0.22)


func _update_bins(dt: float) -> void:
	if _bin_jit <= 0.0:
		return
	_bin_jit = maxf(0.0, _bin_jit - dt * 2.5)
	var i := 0
	for b in cabin.bins:
		i += 1
		if not is_instance_valid(b) or b.visual == null:
			continue
		var off := sin(_t * 70.0 + i * 1.7) * 0.025 * _bin_jit
		b.visual.position.y = b.mount_height + off
		b.visual.rotation.z = sin(_t * 53.0 + i) * 0.025 * _bin_jit


## Drinks and plates wobble in the crew's hands while the plane shakes.
func _update_holding(dt: float) -> void:
	var turb: bool = flight.turbulence_on
	_hold_wob = maxf(0.0, _hold_wob - dt * 1.8)
	var w := _hold_wob + (0.25 if turb else 0.0)
	for a in flight.attendants:
		var hp: Node3D = a.rig.hold_point
		if a.held and w > 0.0:
			hp.rotation.z = sin(_t * 17.0 + a.index) * 0.22 * w
			hp.rotation.x = sin(_t * 13.0 + a.index * 2.0) * 0.12 * w
		elif hp.rotation != Vector3.ZERO:
			hp.rotation = hp.rotation.move_toward(Vector3.ZERO, dt * 4.0)


# ------------------------------------------------------------------ lights

## A brief power dip: one or two dips, then back. Never a strobe.
func _flicker(amount: float) -> void:
	if _flicker_t > 0.0:
		return
	_flicker_t = 0.42
	_flicker_amt = amount
	Audio.play("flicker", -14.0, 0.1, 1.0)


func _rest_dim() -> float:
	return flight.events.dim() if flight.phase == "cruise" else 1.0


func _update_lights(dt: float) -> void:
	var turb: bool = flight.turbulence_on
	if _flicker_t <= 0.0 and not turb:
		if _lights_owned:
			_lights_owned = false
			cabin.set_cabin_dim(_rest_dim())
		return
	_lights_owned = true
	var f := _rest_dim() * (0.85 if turb else 1.0)
	if _flicker_t > 0.0:
		_flicker_t = maxf(0.0, _flicker_t - dt)
		var k := 0.42 - _flicker_t
		# dip, recover, smaller dip, recover
		if k < 0.07 or (k > 0.16 and k < 0.22):
			f *= 1.0 - _flicker_amt * (1.0 if k < 0.07 else 0.6)
	cabin.set_cabin_dim(f)


## Clear skies: clouds drifting past the sun dapple the shafts through the windows.
func _update_sun_shafts() -> void:
	if cabin.window_lights.is_empty():
		return
	var aloft: bool = flight.phase in ["cruise", "descent"] or (flight.phase == "takeoff" and flight.airport.current() == "climb")
	var i := 0
	for l in cabin.window_lights:
		i += 1
		var k := 1.0
		if aloft:
			var n := sin(_t * 0.7 - i * 0.9) * 0.6 + sin(_t * 1.9 - i * 2.3) * 0.4
			k = 0.55 + 0.45 * smoothstep(-0.6, 0.6, n)
		l.light_energy = 3.0 * k


# ------------------------------------------------------------------ storm

func _on_lightning(pos: Vector3, strength: float) -> void:
	if flight.phase in ["intro", "done", "failed"]:
		return
	if strength > 0.8:
		flight.hud.flash(Color(0.85, 0.9, 1.0, 0.08 * _shake_amt()))


func _on_thunder(pos: Vector3, strength: float) -> void:
	if flight.phase in ["intro", "done", "failed"]:
		return
	flight.shake(0.15 + 0.35 * strength)
	if strength > 0.8:
		flight.kick(Vector3(0, -0.08, 0))
		_flicker(0.5)
		_bin_jit = maxf(_bin_jit, 0.7)
		Audio.play("gasp", -10.0, 0.1, 2.0)
		ripple(Vector3(pos.x, 0, -cabin.hw), 99.0, "jump", 8.0, 0.55, 99, 2)
		for a in flight.attendants:
			if not a.strapped:
				a.rig.react("shock", 0.7, "flail", false, 1.2)
	else:
		ripple(Vector3(pos.x, 0, -cabin.hw), 5.0, "whoa", 6.0, 0.4, 4, 1)


# ------------------------------------------------------------------ takeoff & landing

func _on_segment(name: String) -> void:
	match name:
		"roll":
			# rotation / liftoff: tummy-drop "whoa" from the nose back
			flight.kick(Vector3(0, -0.12, 0))
			ripple(Vector3(-2, 0, 0), 99.0, "whoa", 10.0, 0.35, 8, 1)
			get_tree().create_timer(1.6).timeout.connect(func():
				if is_instance_valid(self):
					Audio.play("gear_thunk", -6.0, 0.05))
		"approach":
			# touchdown: everyone bounces front to back
			flight.kick(Vector3(0, -0.22, 0))
			_bin_jit = 1.0
			_hold_wob = 1.0
			_flicker(0.35)
			Audio.play("bin_rattle", -6.0, 0.1)
			ripple(Vector3(-2, 0, 0), 99.0, "bump", 14.0, 1.0, 99, 0)
			_voice_budget = 2
			for p in _seated().slice(0, 2):
				_voice(p, "oof", -10.0)
			_jiggle_counters(1.0)


## Runway seams on the takeoff roll: thunks that speed up with ground speed.
func _update_runway(dt: float) -> void:
	var rolling: bool = flight.phase == "takeoff" and flight.airport.current() == "roll"
	var rolling_out: bool = flight.phase == "landing" and flight.airport.current() == "rollout"
	if not rolling and not rolling_out:
		return
	var spd: float = flight.airport.speed
	if spd < 4.0:
		return
	_seam_t -= dt
	if _seam_t <= 0.0:
		_seam_t = clampf(5.0 / spd, 0.09, 0.8)
		Audio.play("bump", -20.0 + minf(6.0, spd * 0.08), 0.2, 0.05)
		var s := _seated()
		if not s.is_empty():
			s.pick_random().rig.hop(randf_range(0.6, 0.9))
		_bin_jit = maxf(_bin_jit, 0.25)


# ------------------------------------------------------------------ cabin life

## Kids can't sit still.
func _update_kids(dt: float) -> void:
	_kid_t -= dt
	if _kid_t > 0.0:
		return
	_kid_t = 0.3
	for p in flight.passengers:
		if is_instance_valid(p) and p.is_kid and p.state == "seated" and randf() < 0.15:
			p.rig.hop(randf_range(0.7, 1.0))


# ------------------------------------------------------------------ hooks from gameplay

func on_served(p: Passenger, frac: float, vip: bool) -> void:
	var combo: int = flight.combo
	Audio.play("coin", -10.0, 0.0, 0.0, 1.0 + minf(combo, 8) * 0.07)
	FX.burst(flight.world, p.global_position + Vector3.UP * 1.25, "sparkle")
	var great := frac > 0.6 or combo >= 2 or vip
	p.rig.react("love" if vip or frac > 0.8 else "happy", 1.1, "cheer" if great else "", great, 1.6 if great else 1.0)
	if combo >= 3 or vip:
		# the neighbours join in
		ripple(p.global_position, 2.6, "cheer", 5.0, 0.8, 4, 1)
		if combo >= 4:
			Audio.play("cheer_small", -12.0, 0.08, 1.5)


func on_failed(p: Passenger) -> void:
	p.rig.react("angry", 1.6, "", true, 1.0)
	p.rig.puff_steam()
	Audio.play("steam", -12.0, 0.1, 0.3)
	Audio.play("hmph", -10.0, 0.15, 0.3)
	# neighbours wince
	ripple(p.global_position, 1.8, "bounce", 5.0, 0.6, 3, 0)


func on_fire(pos: Vector3) -> void:
	Audio.play("smoke_alarm", -10.0, 0.0, 1.0)
	ripple(pos, 5.0, "jump", 6.0, 0.8, 6, 1)


func on_gust(dir: float) -> void:
	Audio.play("wind_gust", -6.0, 0.1, 1.0)
	flight.kick(Vector3(0, 0, 0.06 * dir))
	_bin_jit = maxf(_bin_jit, 0.6)
	_hold_wob = maxf(_hold_wob, 0.7)
	ripple(Vector3(cabin.length() * 0.5, 0, -cabin.hw * dir), 99.0, "whoa", 9.0, 0.3, 8, 1)


## Comedic bump between two bodies (dash into someone, loose trolley).
func bonk(pos: Vector3, victim: Node, loud := 1.0) -> void:
	Audio.play("bonk", -8.0 + loud * 3.0, 0.15, 0.15)
	FX.burst(flight.world, pos + Vector3.UP * 1.0, "stars", 3)
	flight.shake(0.08 * loud)
	if victim is Passenger:
		var p := victim as Passenger
		p.rig.react("shock", 0.7, "flail", false, 1.2)
		p.rig.poke(0.9)
		_voice_budget = 1
		_voice(p, "oof", -8.0)
	elif victim is Attendant:
		victim.rig.poke(0.9)
		victim.rig.dizzy(0.8)


## Cartoon squash-and-stretch wobble on any node (cubicles, carts...).
static func squish(n: Node3D, amt := 0.08, dur := 0.5) -> void:
	if n == null or not n.is_inside_tree():
		return
	var base := Vector3.ONE
	var tw := n.create_tween()
	tw.tween_method(func(v: float):
		if is_instance_valid(n):
			var k := sin(v * TAU * 2.5) * (1.0 - v) * amt
			n.scale = base + Vector3(k, -k, k), 0.0, 1.0, dur)
	tw.tween_callback(func():
		if is_instance_valid(n):
			n.scale = base)

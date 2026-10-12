class_name MusicDirector
extends Node
## Adaptive score. Created by the Audio autoload (Audio.director).
##
## Every flight track has an "_intense" twin: the same recording time-stretched ~12% faster
## (same key) and pushed brighter (tools/generate_audio.py). Both play in sync on their own
## buses and are equal-power crossfaded by the cabin state: calm while the cabin is happy,
## intense when the mood meter climbs, a big event runs or turbulence hits (with hysteresis
## so it doesn't flap). A heartbeat "danger" layer fades in when the mood is critical.
## Short musical stings mark events, stars, combo milestones, failure streaks and landing.
## The whole score ducks under captain announcements and is muffled while paused.
##
## Bus layout (all under the Music slider):  ScoreCalm, ScoreIntense -> Score -> Music
## Stings and jingles play on Music directly.

const DIR := "res://assets/audio/music/"
const RAMP := 1.4            # seconds for a full calm <-> intense crossfade
const INTENSE_ON := 55.0     # mood (anger 0..100) that switches to the intense layer
const INTENSE_OFF := 38.0    # ...and back to calm (hysteresis)
const DANGER_ON := 80.0
const DANGER_OFF := 68.0
const MIN_HOLD := 8.0        # seconds an intensity state is held at least
const BIG_EVENTS := ["doctor", "pet", "chicken", "wifi", "aurora"]
const ACTIVE_PHASES := ["boarding", "prep", "taxi", "crew_seats", "takeoff", "cruise", "descent", "landing_seats"]
const DUCK_DB := -8.0        # score level under voice lines
const STING_DUCK_DB := -6.0

var flight: Node = null
var anger := 0.0
var intensity := 0.0         # current crossfade position 0 calm .. 1 intense (read-only)
var intense_on := false
var danger_on := false

var _intense: AudioStreamPlayer
var _danger: AudioStreamPlayer
var _sting: AudioStreamPlayer
var _layer_name := "-"
var _hold := 99.0
var _boost := 0.0
var _danger_v := 0.0
var _duck := 0.0
var _sting_duck := 0.0
var _muffle := 0.0
var _drift_t := 0.0
var _stars := 0
var _fail_streak := 0
var _last_combo := 0
var _sting_t := {}
var _cache := {}
var _bus_score := -1
var _bus_calm := -1
var _bus_int := -1
var _lowpass: AudioEffectLowPassFilter
var _trace := OS.get_cmdline_user_args().has("--trace-music")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bus_score = _bus("Score", "Music")
	_bus_calm = _bus("ScoreCalm", "Score")
	_bus_int = _bus("ScoreIntense", "Score")
	_lowpass = AudioEffectLowPassFilter.new()
	_lowpass.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(_bus_score, _lowpass)
	_intense = _player("ScoreIntense")
	_danger = _player("Score")
	_sting = _player("Music")
	get_parent().music_player().bus = "ScoreCalm"
	# the Game autoload is added after Audio: hook its flight_started as soon as it exists
	var root := get_tree().root
	if root.has_node("Game"):
		_hook(root.get_node("Game"))
	else:
		root.child_entered_tree.connect(_on_root_child)


func _on_root_child(n: Node) -> void:
	if n.name == "Game":
		get_tree().root.child_entered_tree.disconnect(_on_root_child)
		_hook(n)


func _hook(game: Node) -> void:
	game.flight_started.connect(_on_flight)


func _bus(bus_name: String, send: String) -> int:
	var i := AudioServer.get_bus_index(bus_name)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus_name)
	AudioServer.set_bus_send(i, send)
	return i


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func _load(file: String, loop: bool) -> AudioStream:
	var key := file + ("#loop" if loop else "")
	if _cache.has(key):
		return _cache[key]
	var path := DIR + file + ".mp3"
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path)
		if s is AudioStreamMP3:
			s = s.duplicate()
			s.loop = loop
	_cache[key] = s
	return s


# ------------------------------------------------------------------ public API

## Plays a one-shot musical sting over the score (ducks the score while it rings).
func sting(file: String, volume_db := -5.0, cooldown := 4.0) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_sting_t.get(file, -99.0)) < cooldown:
		return
	var s := _load(file, false)
	if s == null:
		return
	_sting_t[file] = now
	_log("sting " + file)
	_sting.stream = s
	_sting.volume_db = volume_db
	_sting.play()


## A one-shot jingle on the Music bus (results, intro logo...). Same player as stings.
func jingle(file: String, volume_db := -3.0) -> void:
	sting(file, volume_db, 0.0)


## A stream from the music folder (cutscenes play their own one-shots from it).
func stream(file: String, loop := false) -> AudioStream:
	return _load(file, loop)


func stop_sting() -> void:
	_sting.stop()


# ------------------------------------------------------------------ flight hooks

func _on_flight(f: Node) -> void:
	flight = f
	anger = 0.0
	intense_on = false
	danger_on = false
	_boost = 0.0
	_hold = 99.0
	_stars = 0
	_fail_streak = 0
	_last_combo = 0
	f.mood_changed.connect(func(a: float): anger = a)
	f.event_started.connect(_on_event)
	f.request_served.connect(_on_served)
	f.request_missed.connect(_on_missed)
	f.tips_added.connect(func(_a: int, _c: String): _check_stars())
	f.phase_changed.connect(_on_phase)
	f.tree_exiting.connect(func():
		if flight == f:
			flight = null)
	var cap := CaptainChatter.new()
	cap.flight = f
	f.add_child.call_deferred(cap)


func _on_event(kind: String) -> void:
	sting("sting_event", -6.0, 10.0)
	if kind in BIG_EVENTS:
		_boost = 26.0


func _on_served(_p: Node, _type: String, _frac: float, _amount: int) -> void:
	_fail_streak = 0
	var c := int(flight.get("combo")) if flight else 0
	if c < _last_combo:
		_last_combo = 0
	if c >= 4 and c != _last_combo and (c == 4 or c == 8):
		sting("sting_combo", -6.0, 15.0)
	_last_combo = c
	_check_stars()


func _on_missed(_p: Node, _type: String) -> void:
	_fail_streak += 1
	if _fail_streak >= 3:
		_fail_streak = 0
		sting("sting_fail", -5.0, 10.0)


func _check_stars() -> void:
	if flight == null or not is_instance_valid(flight):
		return
	var lvl: Dictionary = flight.get("lvl")
	if not lvl.has("stars"):
		return
	var th: Array = Game.star_thresholds(lvl, maxi(1, Game.players.size()))
	var tips := int(flight.get("tips"))
	var n := 0
	for v in th:
		if tips >= int(v):
			n += 1
	if n > _stars:
		_stars = n
		sting("sting_star", -4.0, 1.0)


func _on_phase(p: String) -> void:
	match p:
		"taxi_in":
			sting("sting_landing", -4.0, 0.0)
		"landing", "deplane", "done", "failed":
			intense_on = false
			danger_on = false
			_boost = 0.0


# ------------------------------------------------------------------ mixing

func _process(dt: float) -> void:
	var calm := Audio.music_player()
	var cur := Audio.music_name()
	if cur != _layer_name:
		# track change (e.g. flight -> results): let the old intense layer fade with the
		# calm one instead of cutting it; the crossfade itself ramps down on its own
		_layer_name = cur
		if _intense.playing:
			var old := _intense
			_intense = _player("ScoreIntense")
			var tw := create_tween()
			tw.tween_property(old, "volume_db", -40.0, 0.6)
			tw.tween_callback(old.queue_free)
		_intense.stream = _load(cur + "_intense", true) if cur != "" else null
	_update_state(dt)
	var want := 1.0 if intense_on and _intense.stream != null else 0.0
	intensity = move_toward(intensity, want, dt / RAMP)
	if _intense.stream != null and intensity > 0.0 and calm.playing:
		if not _intense.playing:
			_intense.play(_sync_pos(calm))
		else:
			_drift_t -= dt
			if _drift_t <= 0.0:
				_drift_t = 0.5
				var want_pos := _sync_pos(calm)
				var len_i := _intense.stream.get_length()
				var d := absf(_intense.get_playback_position() - want_pos)
				d = minf(d, len_i - d)
				if d > 0.12:
					_intense.seek(want_pos)
	elif _intense.playing and (intensity <= 0.0 or not calm.playing):
		_intense.stop()
	AudioServer.set_bus_volume_db(_bus_calm, linear_to_db(maxf(cos(intensity * PI * 0.5), 0.0001)))
	AudioServer.set_bus_volume_db(_bus_int, linear_to_db(maxf(sin(intensity * PI * 0.5), 0.0001)))
	# danger heartbeat layer
	_danger_v = move_toward(_danger_v, 1.0 if danger_on else 0.0, dt / (1.5 if danger_on else 2.5))
	if _danger_v > 0.0:
		if not _danger.playing:
			_danger.stream = _load("danger_loop", true)
			if _danger.stream:
				_danger.play()
		_danger.volume_db = linear_to_db(maxf(_danger_v, 0.0001)) - 4.0
	elif _danger.playing:
		_danger.stop()
	# duck under voice lines and stings, muffle while paused
	var paused := get_tree().paused
	_duck = move_toward(_duck, 1.0 if Audio.voice_busy() else 0.0, dt * (5.0 if Audio.voice_busy() else 1.2))
	_sting_duck = move_toward(_sting_duck, 1.0 if _sting.playing else 0.0, dt * (8.0 if _sting.playing else 1.5))
	_muffle = move_toward(_muffle, 1.0 if paused else 0.0, dt * 3.0)
	AudioServer.set_bus_volume_db(_bus_score, DUCK_DB * _duck + STING_DUCK_DB * _sting_duck - 4.0 * _muffle)
	_lowpass.cutoff_hz = lerpf(20000.0, 900.0, _muffle)


## Position in the intense twin matching the calm player's musical position.
func _sync_pos(calm: AudioStreamPlayer) -> float:
	var lc := calm.stream.get_length() if calm.stream else 0.0
	var li := _intense.stream.get_length()
	if lc <= 0.0 or li <= 0.0:
		return 0.0
	return fposmod(calm.get_playback_position(), lc) * li / lc


func _update_state(dt: float) -> void:
	if flight == null or not is_instance_valid(flight):
		intense_on = false
		danger_on = false
		return
	if get_tree().paused:
		return
	_hold += dt
	_boost = maxf(0.0, _boost - dt)
	var phase := str(flight.get("phase"))
	var active := phase in ACTIVE_PHASES
	var turb: bool = flight.get("turbulence_on") == true
	if not intense_on:
		if active and _hold >= 3.0 and (anger >= INTENSE_ON or _boost > 0.0 or turb):
			intense_on = true
			_hold = 0.0
			_log("intense ON (mood %.0f boost %.0f turb %s)" % [anger, _boost, turb])
	elif not active or (anger <= INTENSE_OFF and _boost <= 0.0 and not turb and _hold >= MIN_HOLD):
		intense_on = false
		_hold = 0.0
		_log("intense OFF (mood %.0f, %s)" % [anger, phase])
	if not danger_on:
		if active and anger >= DANGER_ON:
			danger_on = true
			_log("danger ON (mood %.0f)" % anger)
			sting("sting_danger", -5.0, 15.0)
	elif not active or anger <= DANGER_OFF:
		danger_on = false
		_log("danger OFF (mood %.0f)" % anger)


func _log(msg: String) -> void:
	if _trace:
		print("[music] t=%.1f %s" % [Time.get_ticks_msec() / 1000.0, msg])

class_name CaptainChatter
extends Node
## The captain's extra PA lines on top of the scripted announcements: a destination joke
## early in the cruise, a rare bit of banter (sometimes with the first officer), reactions
## to wildcard events, kitchen fires and spills, and to the crew's performance.
## Lives under the Flight (so it pauses and dies with it). Never talks over another line:
## a reaction waits a few seconds for the PA to be free, then gives up. At most one extra
## line every ~20 s, so it stays a treat rather than noise.

const REACT := ["kid", "wine", "recline", "snore", "bins"]
const BANTER := ["banter_clouds", "banter_update", "banter_rivets", "banter_wifi", "banter_mic", "banter_where"]
const QUIET_PHASES := ["landing", "taxi_in", "deplane", "done", "failed"]

## Recently used banter / destination jokes this session (no repeats on replays).
static var _recent: Array = []
static var _dest_told := {}

var flight: Node
var enabled := true
var _quiet := 12.0           # seconds since the last extra line
var _since_voice := 0.0      # seconds since any PA line was playing
var _pending := ""           # line waiting for the PA to be free
var _pending_t := 0.0        # >0: delay before trying; <0: time spent waiting
var _pending_wait := 5.0     # how long a queued line may wait for the PA
var _cruise_t := -1.0
var _dest_at := -1.0
var _banter_at := -1.0
var _poll := 0.0
var _fire_said := 0
var _spill_said := false
var _combo_said := false
var _angry_armed := true
var _angry_said := 0


func _ready() -> void:
	var lvl: Dictionary = flight.get("lvl")
	# the tutorial flight is narrated step by step; don't talk over it
	enabled = not lvl.get("tutorial", false)
	flight.phase_changed.connect(_on_phase)
	flight.event_started.connect(_on_event)
	flight.request_served.connect(func(_p: Node, _t: String, _f: float, _a: int): _on_served())
	flight.mood_changed.connect(_on_mood)


func _on_phase(p: String) -> void:
	if p == "cruise":
		var cruise: float = float(flight.get("lvl").get("cruise_time", 100.0))
		_cruise_t = 0.0
		_dest_at = randf_range(14.0, 22.0)
		_banter_at = cruise * randf_range(0.45, 0.7) if randf() < 0.6 and cruise > 50.0 else -1.0
	elif p in QUIET_PHASES:
		_pending = ""
		_cruise_t = -1.0


func _on_event(kind: String) -> void:
	if kind in REACT and randf() < 0.75:
		_queue("react_" + kind, 2.5)


func _on_served() -> void:
	if not _combo_said and int(flight.get("combo")) >= 6 and randf() < 0.8:
		_combo_said = true
		_queue("crew_combo", 1.0)


func _on_mood(anger: float) -> void:
	if anger < 45.0:
		_angry_armed = true
	elif anger >= 72.0 and _angry_armed and _angry_said < 2:
		_angry_armed = false
		_angry_said += 1
		_queue("crew_angry", 0.5)


func _queue(line: String, delay: float, max_wait := 5.0) -> void:
	if not enabled or _pending != "" or str(flight.get("phase")) in QUIET_PHASES:
		return
	_pending = line
	_pending_t = delay
	_pending_wait = max_wait


func _process(dt: float) -> void:
	if not enabled:
		return
	_quiet += dt
	_since_voice = 0.0 if Audio.voice_busy() else _since_voice + dt
	# a queued reaction: wait the delay, then up to 5 s for the PA to be free
	if _pending != "":
		if _pending_t > 0.0:
			_pending_t -= dt
		else:
			_pending_t -= dt
			if _quiet >= 18.0 and _since_voice >= 2.0 and _say(_pending):
				_pending = ""
			elif _pending_t < -_pending_wait:
				_pending = ""
	# cruise: destination joke, then maybe one bit of banter
	if _cruise_t >= 0.0 and str(flight.get("phase")) == "cruise":
		_cruise_t += dt
		if _dest_at > 0.0 and _cruise_t >= _dest_at:
			_dest_at = -1.0
			var to := str(flight.get("lvl").get("to", "")).to_lower()
			var line := "dest_" + to
			var chance := 0.3 if _dest_told.has(to) else 0.85
			if Audio.has_voice(line) and randf() < chance and _pending == "":
				_dest_told[to] = true
				_queue(line, 0.0, 15.0)
		if _banter_at > 0.0 and _cruise_t >= _banter_at and _pending == "":
			_banter_at = -1.0
			var pool := BANTER.filter(func(b): return not _recent.has(b))
			if pool.is_empty():
				pool = BANTER.duplicate()
			_queue(pool.pick_random(), 0.0, 15.0)
	# kitchen fires and spills (no bus signal for these: poll twice a second)
	_poll -= dt
	if _poll <= 0.0:
		_poll = 0.5
		_check_fire_and_spills()


func _check_fire_and_spills() -> void:
	var phase := str(flight.get("phase"))
	if phase != "cruise" and phase != "descent":
		return
	if _fire_said < 1:
		for o in flight.interactables():
			if o is Oven and o.on_fire:
				_fire_said += 1
				_queue("react_fire", 1.5)
				return
	if not _spill_said:
		var puddles: Array = flight.get("puddles")
		if puddles.size() >= 3:
			_spill_said = true
			if randf() < 0.6:
				_queue("react_spill", 1.0)


func _say(line: String) -> bool:
	if not Audio.voice(line, false):
		return false
	_quiet = 0.0
	if OS.get_cmdline_user_args().has("--trace-music"):
		print("[captain] ", line)
	if line.begins_with("banter_"):
		_recent.append(line)
		while _recent.size() > 3:
			_recent.pop_front()
	return true

class_name ModeDirector
extends Node
## Shared base for the Endless / Daily directors: attached to a Flight by
## Modes when it starts, scales passenger patience and records the run on the
## local leaderboard when the flight ends (adding mode info to Game.last_result).

var flight: Flight
var mode := ""
## Multiplier on every passenger's base patience.
var patience := 1.0
var _recorded := false
var _pat_t := 0.0


func setup(f: Flight) -> void:
	flight = f
	mode = str(f.lvl.get("mode", ""))
	# run after the HUD so mode overrides of its labels stick
	process_priority = 50
	f.phase_changed.connect(_on_phase)


func _on_phase(p: String) -> void:
	if p in ["done", "failed"]:
		_record(p == "failed")


## Re-apply the patience multiplier (new passengers board, waves change it).
func apply_patience() -> void:
	for p in flight.passengers:
		if not is_instance_valid(p):
			continue
		if not p.has_meta("pm0"):
			p.set_meta("pm0", p.patience_mult)
		p.patience_mult = float(p.get_meta("pm0")) * patience


func _process(dt: float) -> void:
	_pat_t -= dt
	if _pat_t <= 0.0:
		_pat_t = 0.5
		apply_patience()


## Mode-specific bonuses and fields (override).
func _finalize(_res: Dictionary, _failed: bool) -> void:
	pass


func _record(failed: bool) -> void:
	if _recorded:
		return
	_recorded = true
	var res: Dictionary = flight.result
	_finalize(res, failed)
	res["mode"] = mode
	var lvl: Dictionary = flight.lvl
	var entry := {
		"score": int(res.get("tips", 0)), "plane": str(lvl.get("plane", "")), "failed": failed,
		"route": "%s > %s" % [lvl.get("from", "?"), lvl.get("to", "?")],
		"stars": int(res.get("stars", 0)), "wave": int(res.get("wave", 0)), "time": float(res.get("survived", 0.0)),
	}
	if mode == "daily":
		entry["day"] = str(lvl.get("day", Modes.today()))
	var r := Modes.record(mode, entry)
	for k in r:
		res[k] = r[k]
	if OS.get_cmdline_user_args().has("--trace") or OS.get_cmdline_user_args().has("--bot"):
		print("[modes] %s recorded score=%d rank=%d new_record=%s" % [mode, entry.score, r.rank, str(r.new_record)])

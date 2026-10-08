extends Node
## Captures screenshots at key ground/takeoff/landing moments (dev tool).

const OUT := "/tmp/ob/ph"
var main: Node
var taken := {}
var t_phase := {}


func _ready() -> void:
	main = get_parent()
	DirAccess.make_dir_recursive_absolute(OUT)


func _shot(name: String) -> void:
	if taken.has(name):
		return
	taken[name] = true
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, name])
	print("[shot] ", name)


func _process(_dt: float) -> void:
	if not main.current is Flight:
		if main.current is ResultsScreen and taken.size() > 0:
			get_tree().quit()
		return
	var f: Flight = main.current
	var ap := f.airport
	var seg := ap.current()
	if not t_phase.has(f.phase):
		t_phase[f.phase] = f.phase_time
	match f.phase:
		"boarding":
			if f.phase_time > 6.0: _shot("01_boarding")
		"taxi":
			if seg == "pushback" and ap.seg_t > 5.0: _shot("02_pushback")
			if seg == "taxi" and ap.seg_i == 3 and ap.seg_t > 2.0: _shot("03_taxi_turn")
			if seg == "taxi" and ap.seg_i == 4 and ap.seg_t > 3.0: _shot("04_taxiway")
		"crew_seats":
			if f.phase_time > 3.0: _shot("05_crew_seats")
		"takeoff":
			if seg == "roll" and ap.speed > 45.0: _shot("06_takeoff_roll")
			if seg == "climb" and ap.height > 6.0: _shot("07_climb")
			if seg == "climb" and ap.height > 35.0: _shot("08_climb_high")
		"landing":
			if seg == "approach" and ap.height < 30.0: _shot("09_approach")
			if seg == "approach" and ap.height < 6.0: _shot("10_flare")
			if seg == "rollout" and ap.seg_t > 1.5: _shot("11_rollout")
		"taxi_in":
			if f.phase_time > 7.0: _shot("12_taxi_in")
		"deplane":
			if f.phase_time > 2.0: _shot("13_arrived")
			if f.phase_time > 10.0: _shot("14_deplaning")

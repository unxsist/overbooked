extends Mech
## Toddlers' flight (boss): a cabin full of kids. Runaways, cranky criers (hold USE at
## the row to tuck one in) and nonstop potty breaks. Then NAP TIME: every kid gets
## cranky at once and a karaoke mic appears in the galley: hold USE on it to sing a
## lullaby over the PA, and the cabin nods off one kid at a time.

const SING := 4.5
# i18n-const: LABEL
# i18n: "Nap time"
const LABEL := "NAP TIME! Hold USE on the PA mic to sing a lullaby"

var mic: Node = null
var napping := false
var nap_done := false
var _run_t := 14.0
var _cranky_t := 10.0
var _sleep_t := 0.0
var _zzz_t := 0.0
var sung := 0.0
var _singers := {}


class PaMic extends Station:
	var mod: Node

	func _ready() -> void:
		super()
		label = "PA mic"
		mesh_node(S2Models.pa_mic())
		var ring := MeshInstance3D.new()
		ring.mesh = Mech.ring_mesh(Color("ff6fb0"), "mic")
		ring.scale.y = 0.2
		ring.position.y = 0.012
		add_child(ring)

	func can_target(att) -> bool:
		return att.held == null and att.pushing == null and mod.napping

	func grab(_att) -> bool:
		return false

	func use(att, dt: float) -> float:
		return mod.sing(att, dt)

	func custom_prompts(_att) -> Variant:
		return [["hold", tr("Sing a lullaby over the PA")]]


func _ready() -> void:
	set_physics_process(true)


func on_spawn(p: Passenger, _info: Dictionary) -> void:
	if p.is_kid:
		p.speed = randf_range(1.7, 2.1)


func start_big(kind: String) -> bool:
	if kind != "naptime" or napping or nap_done or not cruising():
		return false
	napping = true
	sung = 0.0
	mic = PaMic.new()
	mic.mod = self
	mic.flight = flight
	mic.position = Vector3(cabin.galley - 1.0, 0, 0.0)
	flight.world.add_child(mic)
	Audio.voice("pa_naptime")
	Audio.play("toddler_cry", -2.0, 0.0)
	flight.hud.banner(tr("NAP TIME!"), tr("Sing a lullaby: hold USE on the PA mic"))
	flight.events.event_label = LABEL
	var kids := flight.passengers.filter(func(p): return p.is_kid and p.state == "seated" and p.request.is_empty())
	var k := 0
	for p in kids:
		k += 1
		get_tree().create_timer(0.25 * k).timeout.connect(func():
			if is_instance_valid(p) and p.state == "seated" and p.request.is_empty():
				set_req(p, "cranky", {"title": tr("Overtired!")})
				p.request.total *= 1.4
				p.request.time = p.request.total)
	return true


## Called while a crew member holds USE on the mic.
func sing(att, dt: float) -> float:
	if not napping:
		return -1.0
	var n := note_holder(mic, att)
	att.rig.working = true
	sung += dt * (1.0 if n <= 1 else 0.6)
	Audio.loop("lullaby", "lullaby_loop", true, -4.0)
	_singers[att] = Engine.get_physics_frames()
	if sung >= SING:
		_finish_nap()
		return 1.0
	return sung / SING


func _finish_nap() -> void:
	napping = false
	nap_done = true
	Audio.loop("lullaby", "lullaby_loop", false)
	Audio.play("aww", -2.0)
	var asleep := 0
	for p in flight.passengers:
		if not p.request.is_empty() and p.request.type == "cranky":
			_tuck(p, true)
			asleep += 1
	flight.add_tips(25 + asleep * 3, mic.global_position + Vector3.UP * 2.0, "Nap time")
	flight.anger = maxf(0.0, flight.anger - 12.0)
	popup(tr("Sweet dreams, little ones..."), mic.global_position + Vector3.UP * 2.3, Color("c9a8ff"))
	_sleep_t = 35.0
	cabin.set_cabin_dim(0.6)
	get_tree().create_timer(12.0).timeout.connect(func():
		if is_instance_valid(flight) and flight.phase == "cruise":
			cabin.set_cabin_dim(flight.events.dim()))
	if flight.events.event_label == LABEL:
		flight.events.event_label = ""
	mic.queue_free()
	mic = null


func _tuck(p: Passenger, quiet := false) -> void:
	if not p.request.is_empty() and p.request.type == "cranky":
		var frac: float = clampf(p.request.time / p.request.total, 0.0, 1.0)
		p.clear_request()
		flight.served(p, "cranky", frac)
	p._dozing = true
	p.rig.doze = true
	p._emote("sleep", 3.0)
	if not quiet:
		Audio.play("yawn", -10.0, 0.2, 0.2)


func _physics_process(dt: float) -> void:
	if flight == null or flight.phase in ["done", "failed"]:
		return
	if napping and Engine.get_physics_frames() % 2 == 0:
		var singing := false
		for a in _singers:
			if Engine.get_physics_frames() - int(_singers[a]) <= 3:
				singing = true
		if not singing:
			Audio.loop("lullaby", "lullaby_loop", false)
		else:
			flight.anger = maxf(0.0, flight.anger - dt * 0.8)
			_zzz_t -= dt * 2.0
			if _zzz_t <= 0.0:
				_zzz_t = 0.75
				var cr := flight.passengers.filter(func(p): return not p.request.is_empty() and p.request.type == "cranky")
				if not cr.is_empty():
					_tuck(cr.pick_random())
				FX.burst(flight.world, mic.global_position + Vector3.UP * 1.6, "hearts", 3)
	if not cruising():
		if napping and flight.phase != "cruise":
			napping = false
			Audio.loop("lullaby", "lullaby_loop", false)
			if mic:
				mic.queue_free()
				mic = null
		return
	if not flight.lvl.get("mods", []).has("toddlers"):
		return
	_sleep_t -= dt
	if _sleep_t > 0.0 or napping:
		return
	_run_t -= dt * flight.player_mult
	if _run_t <= 0.0:
		_run_t = randf_range(13.0, 19.0)
		var running := flight.passengers.filter(func(p): return p.state == "running").size()
		if running < 2:
			var kids := seated(func(p): return p.is_kid)
			if not kids.is_empty():
				var k: Passenger = kids.pick_random()
				k.start_running()
				popup(tr("Wheee!"), head(k, 1.7), Color("ffd76a"))
	_cranky_t -= dt * flight.player_mult
	if _cranky_t <= 0.0:
		_cranky_t = randf_range(10.0, 15.0)
		var kids2 := seated(func(p): return p.is_kid)
		if not kids2.is_empty() and flight.phase_time < flight.lvl.cruise_time * 0.9:
			set_req(kids2.pick_random(), "cranky")


func tags() -> Array:
	if mic and napping:
		return [{"key": mic, "pos": mic.global_position + Vector3.UP * 1.6, "icon": "lullaby", "title": tr("Lullaby time!"),
			"hint": tr("Hold USE: sing over the PA"), "cat": "comfort", "frac": 1.0 - sung / SING, "urgent": true}]
	return []


func coach_trigger(id: String) -> Variant:
	match id:
		"toddlers":
			for p in flight.passengers:
				if p.state == "running" or (not p.request.is_empty() and p.request.type == "cranky" and not napping):
					return p
		"lullaby":
			if napping and mic:
				return mic
	return null


func bot_think(bot: Node) -> bool:
	if not napping or mic == null or bot.a.held or flight.phase != "cruise":
		return false
	var m: Node = mic
	bot._plan = [func(): bot._go(m); return not is_instance_valid(m) or not napping or m.use(bot.a, 0.25) >= 1.0]
	bot._note("lullaby")
	return true


func ai_job(ai: Node, c) -> Dictionary:
	if not napping or mic == null or c.a.held or c.a.pushing or flight.phase != "cruise":
		return {}
	if ai._claim("mic", c):
		var m: Node = mic
		return {"name": "lullaby", "run": func(): await ai._hold_use(c, m, func(): return not napping or not is_instance_valid(m), 9.0)}
	return {}

class_name Confetti
extends Control
## Control-drawn particles for menus: confetti bursts, sparkle pops and a sad
## drizzle. Purely cosmetic; ignores the mouse and costs nothing when idle.

const COLORS := [Color("e8433f"), Color("3f8fe8"), Color("f2c230"), Color("4fc56a"), Color("f59ac0"), Color("9a6be0"), Color("ffffff")]

var parts: Array = []  # {p, v, rot, vr, col, life, max, kind, s}
var drizzle := 0.0  # drops per second (failed results)
var _acc := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Upward cone burst of paper confetti from `at`.
func burst(at: Vector2, count := 60, dir := Vector2.UP, spread := 0.9, speed := 900.0) -> void:
	for i in count:
		var v := dir.rotated(randf_range(-spread, spread)) * speed * randf_range(0.45, 1.0)
		parts.append({"p": at, "v": v, "rot": randf() * TAU, "vr": randf_range(-12, 12),
			"col": COLORS.pick_random(), "life": 0.0, "max": randf_range(2.2, 3.6), "kind": 0,
			"s": randf_range(10.0, 18.0)})


## Radial pop of little 4-point sparkles.
func sparkle(at: Vector2, count := 10, radius := 160.0, col := Color("fff3c4")) -> void:
	for i in count:
		var d := Vector2.RIGHT.rotated(TAU * i / count + randf_range(-0.2, 0.2))
		parts.append({"p": at, "v": d * radius * randf_range(1.6, 2.6), "rot": 0.0, "vr": 0.0,
			"col": col, "life": 0.0, "max": randf_range(0.45, 0.7), "kind": 1, "s": randf_range(10.0, 18.0)})


## Gentle confetti rain from the top edge.
func shower(count := 80) -> void:
	for i in count:
		parts.append({"p": Vector2(randf() * size.x, -randf() * size.y * 0.6 - 20), "v": Vector2(randf_range(-60, 60), randf_range(120, 260)),
			"rot": randf() * TAU, "vr": randf_range(-8, 8), "col": COLORS.pick_random(), "life": 0.0,
			"max": 7.0, "kind": 0, "s": randf_range(10.0, 16.0)})


func _process(dt: float) -> void:
	if drizzle > 0.0:
		_acc += dt * drizzle
		while _acc >= 1.0:
			_acc -= 1.0
			parts.append({"p": Vector2(randf() * (size.x + 300), -30), "v": Vector2(-220, randf_range(900, 1200)), "rot": 0.0, "vr": 0.0,
				"col": Color(0.65, 0.75, 0.95, randf_range(0.25, 0.5)), "life": 0.0, "max": 2.0, "kind": 2, "s": randf_range(26, 46)})
	if parts.is_empty():
		return
	var alive: Array = []
	for q in parts:
		q.life += dt
		if q.life >= q.max or q.p.y > size.y + 60:
			continue
		match q.kind:
			0:
				q.v.y += 800.0 * dt
				q.v *= pow(0.12, dt)  # air drag: papers float down
				q.v.x += sin(q.life * 6.0 + q.rot) * 180.0 * dt
				q.rot += q.vr * dt
			1:
				q.v *= pow(0.02, dt)
		q.p += q.v * dt
		alive.append(q)
	parts = alive
	queue_redraw()


func _draw() -> void:
	for q in parts:
		var fade: float = clampf((q.max - q.life) / 0.5, 0.0, 1.0)
		match q.kind:
			0:
				# a flipping paper rectangle: width oscillates to fake 3D spin
				var w: float = q.s * absf(cos(q.rot * 1.7))
				draw_set_transform(q.p, q.rot, Vector2.ONE)
				draw_rect(Rect2(-w * 0.5, -q.s * 0.3, maxf(w, 2.0), q.s * 0.6), Color(q.col, fade))
			1:
				draw_set_transform(q.p, 0.0, Vector2.ONE)
				var k: float = 1.0 - q.life / q.max
				_star4(Vector2.ZERO, q.s * (0.4 + k), Color(q.col, k))
			2:
				draw_set_transform(q.p, 0.0, Vector2.ONE)
				draw_line(Vector2.ZERO, Vector2(-q.s * 0.18, q.s), q.col, 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Chunky 4-point sparkle, usable by other controls via Confetti.star4(ci, ...).
func _star4(c: Vector2, r: float, col: Color) -> void:
	star4(self, c, r, col)


static func star4(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var t := maxf(2.0, r * 0.22)
	ci.draw_rect(Rect2(c.x - t * 0.5, c.y - r, t, r * 2.0), col)
	ci.draw_rect(Rect2(c.x - r, c.y - t * 0.5, r * 2.0, t), col)
	ci.draw_rect(Rect2(c.x - t, c.y - t, t * 2.0, t * 2.0), col)

class_name Cabin
extends Node3D
## Builds the cutaway airplane cabin: shell, seats, galley, lavatories,
## lighting rig and exterior scenery. Aisle runs along +X; front is at x=0.

const AISLE_HALF := 0.6
const SEAT_W := 0.6
const PITCH := 1.0
## Interior palettes per aircraft.
const STYLES := {
	"standard": {"fabric": Color("2f4f9a"), "carpet": Color("2c3654"), "carpet2": Color("323d5e"),
		"runner": Color("b0352f"), "edge": Color("e8c66a"), "tile": Color("c3c7cd"), "wall": Color("ecebe6")},
	"club": {"fabric": Color("2f4f9a"), "biz": Color("7a2a3a"), "carpet": Color("2a2f45"), "carpet2": Color("31374f"),
		"runner": Color("8a2a3a"), "edge": Color("d8b24a"), "tile": Color("c9c4bb"), "wall": Color("efe9df")},
	"party": {"fabric": Color("13a6a0"), "carpet": Color("3a2f5e"), "carpet2": Color("44386b"),
		"runner": Color("ff6aa8"), "edge": Color("f7d35a"), "tile": Color("cfd8dc"), "wall": Color("f2efe9")},
	"retro": {"fabric": Color("c7623a"), "carpet": Color("4f5a3a"), "carpet2": Color("596545"),
		"runner": Color("8a5a2e"), "edge": Color("e8c66a"), "tile": Color("cfc7b5"), "wall": Color("e9e0cc")},
	"luxury": {"fabric": Color("e8dcc4"), "carpet": Color("7a5232"), "carpet2": Color("6b4629"),
		"runner": Color("6a1f2a"), "edge": Color("d8b24a"), "tile": Color("d9d2c4"), "wall": Color("f4eee2")},
}
const PLANE_STYLE := {"regional": "standard", "a320": "standard", "a320biz": "club", "a321": "party", "bizjet": "luxury", "prop": "retro"}
const EXIT_GAP := 1.0
const SH := Models.SHELL

var flight: Node
var plane: Dictionary
var night := false
var n := 3
var rows := 8
var exit_row := 4
var hw := 2.0          # inner half width
var galley := 4.0      # galley depth
var rear0 := 0.0       # rear area start x
var xb := 0.0          # back wall x
var door_x := 0.0
var livery := Color.RED
var accent := Color("f2c230")
var seat_w := SEAT_W
var biz_rows := 0
var style: Dictionary = {}
var style_name := "standard"
var plane_id := "a320"
var tod := "day"           # time of day: day, sunset, night

var seat_rows: Array = []      # SeatRow
var seats: Array = []          # dicts: {row, side, idx, pos, passenger, row_node}
var bins: Array = []
var toilets: Array = []
var stations: Array = []
var door: BoardingDoor
var cockpit: CockpitDoor
var jump_seats: Array = []   # world positions
var jump_markers: Array = []
var demo_spots: Array = []
var _fabric := Color.WHITE
var dock_pos := Vector3.ZERO
var ceiling_lights: Array = []
var mood_lights: Array = []
var window_lights: Array = []
var seatbelt_signs: Array = []
var exterior_ground: Node3D
var jetbridge: Node3D
var clouds: Node3D
var terrain: MeshInstance3D
var _terrain_mat: StandardMaterial3D
var _cloud_nodes: Array = []


func build(p: Dictionary, is_night: bool) -> void:
	plane = p
	night = is_night
	n = p.seats_side
	rows = p.rows
	exit_row = p.exit_row
	livery = p.livery
	accent = p.get("accent", Color("f2c230"))
	seat_w = p.get("seat_w", SEAT_W)
	biz_rows = p.get("biz_rows", 0)
	plane_id = p.get("id", p.name)
	for k in Game.PLANES:
		if Game.PLANES[k] == p:
			plane_id = k
	style_name = p.get("style", PLANE_STYLE.get(plane_id, "standard"))
	style = STYLES[style_name]
	tod = "night" if night else "day"
	if flight and "lvl" in flight:
		var lv: Dictionary = flight.lvl
		tod = lv.get("time", tod)
	hw = AISLE_HALF + n * seat_w + 0.1
	galley = 3.6 if n <= 2 else 4.0
	rear0 = row_x(rows - 1) + 0.6
	xb = rear0 + 1.9
	door_x = galley - 0.7
	_build_floor()
	_build_hull()
	_build_cockpit()
	_build_walls()
	_build_seats()
	_build_galley()
	_build_rear()
	_build_crew_spots()
	_build_colliders()
	_build_lights()
	_build_exterior()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--plane-view="):
			_dev_view = int(a.get_slice("=", 1))
			process_priority = 1000
			set_process(true)


## Dev tooling: --plane-view=N overrides the camera with an overview of the aircraft
## (0 front-left high, 1 rear-right high, 2 low side, 3 galley close-up, 4 lav close-up).
var _dev_view := -1


func _process(_dt: float) -> void:
	if _dev_view < 0:
		set_process(false)
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var c := center()
	var eye: Vector3
	var at := c
	match _dev_view:
		0: eye = c + Vector3(-14, 11, 16)
		1: eye = c + Vector3(16, 9, -14)
		2: eye = c + Vector3(-2, -1.5, 22)
		3:
			at = Vector3(1.6, 0.6, 0)
			eye = at + Vector3(2.5, 4.5, 5.5)
		4:
			at = Vector3(xb - 1.0, 0.6, 0)
			eye = at + Vector3(-3.0, 4.5, 5.0)
		5: eye = c + Vector3(0, 30, 0.1)
		6:
			at = Vector3(row_x(2), 1.0, -hw)
			eye = at + Vector3(0.5, 2.6, 4.2)
		7:
			at = Vector3(galley * 0.5, 0.9, 0.0)
			eye = at + Vector3(4.5, 3.4, 2.6)
		8:
			at = Vector3(row_x(1), 0.6, 0.3)
			eye = at + Vector3(3.4, 4.0, 3.8)
		9:
			at = Vector3(xb - 0.8, 0.9, 0.0)
			eye = at + Vector3(-5.0, 4.0, 3.0)
		_: eye = c + Vector3(-14, 11, 16)
	cam.far = 400.0
	cam.look_at_from_position(eye, at, Vector3.UP)


func row_x(i: int) -> float:
	return galley + 0.5 + i * PITCH + (EXIT_GAP if i >= exit_row else 0.0)


func length() -> float:
	return xb


func center() -> Vector3:
	return Vector3(xb * 0.5, 0, 0)


func exit_gap_range() -> Vector2:
	return Vector2(row_x(exit_row - 1) + 0.45, row_x(exit_row) - 0.45)


func in_aisle_zone(p: Vector3) -> bool:
	if absf(p.z) > AISLE_HALF + 0.15:
		return false
	if p.x < row_x(0) - 0.55 or p.x > row_x(rows - 1) + 0.55:
		return false
	var g := exit_gap_range()
	return not (p.x > g.x + 0.05 and p.x < g.y - 0.05)


func _mi(mesh: Mesh, pos := Vector3.ZERO, rot_y := 0.0, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	return mi


# ------------------------------------------------------------------ structure

func _vx(x: float) -> int:
	return int(floor(x / SH + 0.0001))


const NOSE_LEN := 2.9
const TAIL_LEN := 3.6


func hull_radius() -> float:
	return hw + 0.42


func _build_floor() -> void:
	var key := "floor2_%s_%s" % [plane_id, night]
	var mesh := Vox.cached(key, func():
		var v := Vox.new()
		var x0 := _vx(-0.25)
		var x1 := _vx(xb + 0.25)
		var zr := _vx(hull_radius() - 0.2)
		var dk := 0.3 if night else 0.0
		var carpet: Color = style.carpet.darkened(dk)
		var carpet2: Color = style.carpet2.darkened(dk)
		var runner: Color = style.runner.darkened(dk)
		var runner_edge: Color = style.edge.darkened(dk)
		var tile: Color = style.tile
		var biz_end := _vx(row_x(biz_rows - 1) + 0.55) if biz_rows > 0 else -9999
		var wood := style_name == "luxury"
		var g := _vx(galley)
		var rr := _vx(rear0)
		var ah := _vx(AISLE_HALF)
		for x in range(x0, x1):
			for z in range(-zr, zr):
				var c: Color
				if x < g or x >= rr:
					# galley / rear: anti-slip tiles with grout lines
					var tx := posmod(x, 4)
					var tz := posmod(z, 4)
					c = tile if ((x >> 2) + (z >> 2)) % 2 == 0 else tile.darkened(0.06)
					if tx == 0 or tz == 0:
						c = tile.darkened(0.14)
					elif (tx + tz) % 3 == 0:
						c = c.lightened(0.04)
				elif z == ah or z == -ah - 1:
					c = runner_edge if posmod(x, 3) != 0 else runner_edge.darkened(0.25)
				elif z == ah - 1 or z == -ah:
					c = runner.darkened(0.18)
				elif absi(z) < ah:
					# runner with a small repeating diamond motif
					var mx := posmod(x, 6)
					var mz := absi(z if z >= 0 else z + 1)
					c = runner
					if (mx == 3 and mz == 0) or (absi(mx - 3) == 1 and mz == 1):
						c = runner.lightened(0.14)
				elif wood:
					c = carpet if ((z / 2) % 2 == 0) != ((x / 7) % 2 == 0) else carpet2
					if posmod(x, 7) == 0:
						c = c.darkened(0.15)
				else:
					var base: Color = Color("4a2a3a") if x < biz_end else carpet
					var alt: Color = Color("55303f") if x < biz_end else carpet2
					# subtle diamond lattice
					var px := posmod(x, 4)
					var pz := posmod(z, 4)
					c = base
					if (px == 0 and pz == 0) or (px == 2 and pz == 2):
						c = alt
					elif (px + pz) % 4 == 1:
						c = base.lightened(0.03)
				v.put(x, -1, z, c)
		# blue guide chevrons in the galley pointing down the aisle
		for k in 2:
			var cx := _vx(galley - 0.9 + k * 0.45)
			for i in 3:
				v.put(cx + i, -1, -i, Color("4fa3ff")).put(cx + i, -1, i - 1, Color("4fa3ff"))
		return v.build(SH, Vector3.ZERO, 0.04))
	_mi(mesh)


## Elliptic cross-section of the fuselage at x: [half width, half height, centre y,
## near cut, far cut]. The tail keeps a straight top line while the belly sweeps up.
func _hull_profile(wx: float) -> PackedFloat32Array:
	var R := hull_radius()
	if wx < 0.0:
		var t := -wx / NOSE_LEN
		var s := sqrt(maxf(0.0, 1.0 - t * t * 0.92))
		return PackedFloat32Array([R * s, R * s, 0.45 - t * 0.3, lerpf(0.375, 0.95, clampf(t * 3.0, 0.0, 1.0)), 1.6 - t * 0.35])
	if wx > xb:
		var t2 := clampf((wx - xb) / TAIL_LEN, 0.0, 1.0)
		var top := 0.45 + R - R * 0.42 * pow(t2, 2.2)
		var bottom := 0.45 - R + R * 1.3 * pow(t2, 1.25)
		var rz := R * (1.0 - 0.74 * pow(t2, 1.35))
		return PackedFloat32Array([rz, (top - bottom) * 0.5, (top + bottom) * 0.5, 99.0, 99.0])
	return PackedFloat32Array([R, R, 0.45, 0.375, FAR_CUT])


## True when (dz, dy) lies inside the ellipse (rz, ry) shrunk by m.
static func _in_ell(dz: float, dy: float, rz: float, ry: float, m: float) -> bool:
	var a := rz - m
	var b := ry - m
	if a <= 0.0 or b <= 0.0:
		return false
	return (dz * dz) / (a * a) + (dy * dy) / (b * b) <= 1.0


const FAR_CUT := 2.2


## Rounded glossy fuselage. The cabin is cut away like a dollhouse (low on the
## camera side, high on the far side, with a livery trim along the cut); the
## cockpit is open, the tail cone is closed with a bulkhead cap.
func _build_hull() -> void:
	var key := "hull2_%s_%s_%s" % [plane_id, night, livery.to_html()]  # liveries recolour the hull
	var mesh := Vox.cached(key, func():
		var v := Vox.new()
		var R := hull_radius()
		var th := 2.2 * SH
		var xn := _vx(-NOSE_LEN)
		var xt := _vx(xb + TAIL_LEN)
		var xbv := _vx(xb)
		var wall: Color = style.get("wall", Color("ecebe6"))
		var lit := Color("ffd890") if night else Color("2c4466")
		var lit_e := 1.3 if night else 0.0
		var dg := Vector2(door_x - 0.45, door_x + 0.45)
		var eg := exit_gap_range()
		var exd := Vector2((eg.x + eg.y) * 0.5 - 0.4, (eg.x + eg.y) * 0.5 + 0.4)
		var win_x: Array = []
		var wxp := dg.y + 0.45
		while wxp < xb + 1.8:
			if absf(wxp - (exd.x + exd.y) * 0.5) > 0.6 and absf(wxp - xb) > 0.3:
				win_x.append(wxp)
			wxp += 0.5
		var cargo := Vector2(xb - 3.4, xb - 2.2)
		for x in range(xn, xt):
			var wx := (x + 0.5) * SH
			var pf := _hull_profile(wx)
			var r := pf[0]
			var ry := pf[1]
			var cy := pf[2]
			var ri := r - th
			var nose := wx < 0.0
			var tail := wx > xb
			var t2 := clampf((wx - xb) / TAIL_LEN, 0.0, 1.0)
			var cells := int(r / SH) + 2
			var cap := tail and wx - SH <= xb  # first tail slice: solid bulkhead
			for zi in range(-cells, cells):
				var wz := (zi + 0.5) * SH
				if absf(wz) > r:
					continue
				var ho := ry * sqrt(maxf(0.0, 1.0 - (wz * wz) / (r * r)))
				var hi := (ry - th) * sqrt(maxf(0.0, 1.0 - (wz * wz) / (ri * ri))) if absf(wz) < ri and ry > th else 0.0
				var cut := pf[3] if wz >= 0.0 else pf[4]
				for yi in range(_vx(cy - ho), _vx(cy + ho) + 1):
					var wy := (yi + 0.5) * SH
					var dy := wy - cy
					if absf(dy) > ho:
						continue
					var inner := absf(dy) < hi
					if inner and not (cap and wy > 1.5):
						# fill the floor gap between cabin floor and shell
						if yi == -1 and absf(wz) > hw + 0.2 and not tail:
							v.put(x, yi, zi, Color("8a8f98"))
						continue
					if wy > cut:
						continue
					# boarding door opening through the far side
					if not nose and not tail and wz < 0.0 and wx > dg.x and wx < dg.y and wy > 0.0 and wy < 1.25:
						continue
					var outer := not _in_ell(wz, dy, r, ry, 1.1 * SH)
					var deep := _in_ell(wz, dy, r, ry, 0.45)
					var c: Color
					var e := 0.0
					if inner:
						# tail bulkhead cap: panelled like the cabin walls, grey core near the skin
						c = wall.darkened(0.04) if deep else Color("cdd2d9")
						if posmod(zi, 6) == 0 and deep:
							c = wall.darkened(0.12)
					elif wy + SH > cut:
						# the cut face: livery trim on the skin, grey core with frames
						c = livery if outer else (Color("b3b9c2") if posmod(x, 4) == 0 else Color("cdd2d9"))
					elif not outer:
						c = wall if (wy > 0.0 and not nose) else Color("5a606b")
					else:
						c = _hull_paint(wx, wy, wz, cy, ry, t2, tail)
						# passenger windows: far side along the cabin, both sides on the tail
						if wy > 0.62 and wy < 0.98 and (wz < 0.0 or tail) and not nose:
							for wxx in win_x:
								if absf(wx - wxx) < 0.13:
									c = lit if posmod(yi, 3) != 1 or absf(wx - wxx) > 0.07 else lit.lightened(0.3)
									e = lit_e
						# door outlines (boarding door and the opposite service door)
						if not nose and not tail and wy > -0.05 and wy < 1.45:
							for dd in [dg, exd]:
								var on_edge := (absf(wx - dd.x) < 0.07 or absf(wx - dd.y) < 0.07) and wy < 1.4
								if wz < 0.0 and (on_edge or (wx > dd.x and wx < dd.y and absf(wy - 1.38) < 0.07)):
									c = Color("aab1bb")
						# cargo door (camera side, under the floor)
						if wz > 0.0 and not nose and not tail and wy < -0.55 and wy > -1.3:
							var edge := absf(wx - cargo.x) < 0.07 or absf(wx - cargo.y) < 0.07
							if (edge and wy < -0.6) or (wx > cargo.x and wx < cargo.y and (absf(wy + 0.6) < 0.07 or absf(wy + 1.24) < 0.07)):
								c = Color("b4bbc5")
						# cockpit windows
						if nose:
							var t := -wx / NOSE_LEN
							if t > 0.42 and t < 0.82 and wy > 0.72 and wy < 1.28 and wz < 0.0:
								c = Color("1e3550") if posmod(x, 4) != 0 else Color("e6eaef")
								if absf(wy - 1.15) < 0.07 and posmod(x, 4) == 2:
									c = Color("7fb0d8")
							elif t > 0.2 and t < 0.55 and wy > 0.5 and wy < 0.88 and wz > 0.0:
								c = Color("1e3550") if posmod(x, 3) != 0 else Color("e6eaef")
					v.put(x, yi, zi, c, e)
		# cockpit floor
		for x in range(xn + 4, 0):
			var t3 := -((x + 0.5) * SH) / NOSE_LEN
			var half := int((R * sqrt(maxf(0.0, 1.0 - t3 * t3 * 0.92)) - 0.3) / SH)
			for z in range(-half, half):
				v.put(x, -1, z, Color("3a3f4a") if (x + z) % 2 == 0 else Color("343944"))
		_build_fin(v)
		return CabinModels.glossify(v.build(SH, Vector3.ZERO, 0.025, 0.4)))
	_mi(mesh)


## Exterior paint: white top, livery cheatline with accent pinstripe that sweeps
## up the tail, grey belly. Shaded with the ideal cylinder normal so the voxel
## steps read as a smooth rounded fuselage.
func _hull_paint(wx: float, wy: float, wz: float, cy: float, r: float, t2: float, tail: bool) -> Color:
	var ny := (wy - cy) / r
	var band := -0.3 + (t2 * t2 * 2.2 if tail else 0.0)
	var bw := 0.17 + (t2 * 0.25 if tail else 0.0)
	var c := Color("f3f5f8")
	if ny < -0.62:
		c = Color("c8cdd5")
	elif ny < -0.56:
		c = Color("aeb5bf")
	if absf(wy - band) < bw:
		c = livery
	elif absf(wy - (band + bw + 0.09)) < 0.0625:
		c = accent
	if wx < -NOSE_LEN * 0.86:
		c = Color("d9dde3")  # radome
	var shade := 0.84 + 0.16 * clampf(ny * 0.6 + 0.6, 0.0, 1.0)
	# soft specular band along the upper flank
	if ny > 0.2 and ny < 0.5:
		shade += 0.04
	return Color(c.r * shade, c.g * shade, c.b * shade)


## Swept tail fin with the airline logo, rudder line and stabilizers.
func _build_fin(v: Vox) -> void:
	var xf := _vx(xb + TAIL_LEN * 0.35)
	var top := 34
	for y in top:
		var lead := xf + int(y * 0.78)
		var trail := xf + 26 + int(y * 0.22)
		var c: Color = livery if y > 2 else Color("f3f5f8")
		v.box(lead, 8 + y, -1, trail, 9 + y, 1, c)
		v.box(lead, 8 + y, -1, lead + 1, 9 + y, 1, c.lightened(0.18))  # leading edge
		if y > 3:
			v.box(trail - 6, 8 + y, -1, trail - 5, 9 + y, 1, c.darkened(0.18))  # rudder hinge
		if y >= top - 3:
			v.box(lead, 8 + y, -1, trail, 9 + y, 1, accent)
	# logo: accent disc with a white swoosh
	var lcx := xf + 21
	var lcy := 8 + 20
	for dx in range(-6, 7):
		for dy in range(-6, 7):
			var dd := Vector2(dx, dy).length()
			if dd <= 5.6:
				var col := accent if dd > 4.4 or dd < 3.2 else livery
				if absi(dy - int(dx * 0.5)) <= 0 and dd < 4.6:
					col = Color("f3f5f8")
				v.box(lcx + dx, lcy + dy, -1, lcx + dx + 1, lcy + dy + 1, 1, col)
	# horizontal stabilizers with livery tips
	for z in range(0, 22):
		var sw := int(z * 0.62)
		var c2 := Color("eef1f5") if z < 19 else livery
		v.box(xf + 6 + sw, 9, z, xf + 20 + int(z * 0.25), 10, z + 1, c2)
		v.box(xf + 6 + sw, 9, -z - 1, xf + 20 + int(z * 0.25), 10, -z, c2)
		v.box(xf + 16 + int(z * 0.25), 9, z, xf + 20 + int(z * 0.25), 10, z + 1, c2.darkened(0.1))
		v.box(xf + 16 + int(z * 0.25), 9, -z - 1, xf + 20 + int(z * 0.25), 10, -z, c2.darkened(0.1))
	# APU exhaust at the tail tip
	var xe := _vx(xb + TAIL_LEN) - 1
	v.box(xe, _vx(1.4), -1, xe + 2, _vx(1.4) + 2, 1, Color("4a4f58"))


func _build_cockpit() -> void:
	var panel := _mi(CabinModels.instrument_panel(), Vector3(-1.95, 0.0, 0.0))
	panel.rotation.y = 0.0
	var glow := OmniLight3D.new()
	glow.light_color = Color("5cd6ff")
	glow.light_energy = 1.2
	glow.omni_range = 2.2
	glow.position = Vector3(-1.4, 0.9, 0)
	add_child(glow)
	var seat_mesh := Models.seat(Color("3a3328"), Color("8a6a3a"))
	for side in [-1, 1]:
		var pos := Vector3(-1.05, 0, side * 0.42)
		_mi(seat_mesh, pos, PI * 0.5)
		var pilot := Rig.new()
		add_child(pilot)
		pilot.setup({
			"skin": Models.SKIN[[0, 2][int(side > 0)]],
			"hair": [Color("d8d8d8"), Color("2b1d14")][int(side > 0)],
			"hair_style": [3, 0][int(side > 0)],
			"shirt": Color("f4f4f0"),
			"pants": Color("1b2440"),
			"body_kind": "suit",
			"body_extra": Color("1b2440"),
			"accessory": "pilot_hat",
			"acc_color": Color("f2c230"),
		})
		pilot.position = pos + Vector3(0, 3 * Models.S, 0)
		pilot.rotation.y = PI * 0.5
		pilot.seated = true
		pilot.scale = Vector3.ONE * 1.1
		pilots.append(pilot)


func _build_walls() -> void:
	var v := Vox.new()
	var x0 := _vx(-0.25)
	var x1 := _vx(xb + 0.25)
	var zf := _vx(-hw)
	var zn := _vx(hw)
	var wall: Color = style.get("wall", Color("ecebe6"))
	var trim := Color("c9c7c0")
	var dado: Color = wall.darkened(0.16)
	var kick: Color = wall.darkened(0.3)
	var h := 12
	var dg := Vector2i(_vx(door_x - 0.45), _vx(door_x + 0.45))
	var g := exit_gap_range()
	var ex := Vector2i(_vx(g.x + 0.12), _vx(g.y - 0.12))
	var seams := {}
	for i in rows:
		seams[_vx(row_x(i) + 0.1)] = true
	# far wall: kick panel, dado rail, window band, upper panel, top trim
	for x in range(x0, x1):
		var in_door := x >= dg.x and x < dg.y
		for y in range(0, h):
			if in_door and y < 10:
				continue
			var c := wall
			if y == 0:
				c = kick
			elif y == 2:
				c = dado
			elif y == h - 1:
				c = trim
			elif y >= 8:
				c = wall.lightened(0.03)
			if seams.has(x) and y > 0 and y < h - 1 and y != 2:
				c = c.darkened(0.07)
			v.put(x, y, zf - 1, c)
			v.put(x, y, zf - 2, wall.darkened(0.08))
	# door frame around the boarding door
	for y in range(0, 11):
		v.put(dg.x - 1, y, zf, trim).put(dg.y, y, zf, trim)
	v.box(dg.x - 1, 10, zf, dg.y + 1, 11, zf + 1, trim)
	# emergency exit door in the exit-row gap: outline, handle, placard
	if ex.y - ex.x >= 4:
		for y in range(1, 11):
			v.put(ex.x, y, zf - 1, dado).put(ex.y, y, zf - 1, dado)
		v.box(ex.x, 11, zf - 1, ex.y + 1, 12, zf, dado)
		v.box(ex.x + 1, 8, zf, ex.x + 3, 9, zf + 1, Color("e8433f"))
		v.box(ex.y - 2, 9, zf, ex.y, 10, zf + 1, Color("f2c230"))
	# windows: one per row, just ahead of each seat back so they peek past heads
	var wins: Array = []
	for i in rows:
		wins.append(row_x(i) - 0.45)
	if ex.y - ex.x >= 4:
		wins.append((g.x + g.y) * 0.5)
	var wcol := _window_color()
	var wen := 1.7 if not night else 0.7
	var shade := Color("ece6d8")
	var bezel := wall.lightened(0.05)
	for k in wins.size():
		var cx := _vx(wins[k])
		# bezel ring standing proud of the wall (low on the wall so it peeks under the bins)
		v.box(cx - 2, 2, zf, cx + 2, 8, zf + 1, bezel)
		v.clear_box(cx - 1, 3, zf, cx + 1, 7, zf + 1)
		var hsh := (k * 7 + rows * 3) % 5
		for y in range(3, 7):
			for dx in [-1, 0]:
				var pane := wcol
				var en := wen
				# window shades: some half down, one fully down
				if (hsh == 0 and y >= 5) or (hsh == 2 and y >= 4) or (hsh == 4 and night):
					pane = shade
					en = 0.0
				if en > 0.0 and y == 6 and dx == -1:
					pane = pane.lightened(0.25)
				v.put(cx + dx, y, zf - 1, pane, en)
				v.put(cx + dx, y, zf - 2, pane, en)
		v.box(cx - 2, 2, zf + 1, cx + 2, 3, zf + 2, trim)  # sill ledge
	# near wall: low sill so the camera sees in
	for x in range(x0, x1):
		for y in range(0, 3):
			v.put(x, y, zn, trim if y == 2 else (kick if y == 0 else wall))
	# front and back walls (panelled)
	for z in range(zf - 2, zn + 1):
		for y in range(0, h):
			var pc := wall.darkened(0.05)
			if posmod(z, 6) == 0 or y == 3:
				pc = wall.darkened(0.12)
			v.put(x0, y, z, pc)
			v.put(x0 - 1, y, z, wall.darkened(0.12))
			v.put(x1 - 1, y, z, pc)
	# open cockpit doorway in the front wall
	v.clear_box(x0 - 1, 0, -3, x0 + 1, 10, 3)
	v.box(x0 - 1, 10, -3, x0 + 1, 11, 3, Color("9aa3ae"))
	v.box(x0, 0, -4, x0 + 1, 11, -3, Color("9aa3ae")).box(x0, 0, 3, x0 + 1, 11, 4, Color("9aa3ae"))
	_mi(v.build(SH, Vector3.ZERO, 0.03))
	# light strips: cove light along the far lining, LED cap on the near sill
	var strip := Vox.new()
	var sc := Color("ffe2b8") if not night else Color("ffc98a")
	var ywall := _vx(FAR_CUT) - 1
	var zl := -int(sqrt(maxf(0.0, pow(hull_radius() - 0.3, 2.0) - pow(FAR_CUT - 0.5, 2.0))) / SH) - 1
	strip.box(x0, ywall, zl, x1, ywall + 1, zl + 1, sc, 0.9 if not night else 0.75)
	strip.box(x0, 3, zn, x1, 4, zn + 1, Color("dcdad4") if not night else Color("c98a50"), 0.0 if not night else 0.55)
	_mi(strip.build(SH, Vector3.ZERO, 0.0))


func _window_color() -> Color:
	if night:
		return Color("26386a")
	if tod == "sunset":
		return Color("ffc89a")
	return Color("c4e8ff")


func _build_seats() -> void:
	var fabric: Color = style.fabric if not night else style.fabric.darkened(0.25)
	_fabric = fabric
	var kind := "luxury" if style_name == "luxury" else "economy"
	var eco_mesh := Models.seat(fabric, accent, true, kind)
	var biz_fab: Color = style.get("biz", Color("7a2a3a"))
	var biz_mesh := Models.seat(biz_fab if not night else biz_fab.darkened(0.25), accent, true, "business")
	for i in rows:
		var biz := i < biz_rows
		var per_side := 2 if biz else n
		var w := (n * seat_w) / per_side
		for side in [-1, 1]:
			var sr := SeatRow.new()
			sr.flight = flight
			sr.row = i
			sr.side = side
			sr.position = Vector3(row_x(i), 0, side * (AISLE_HALF - 0.02))
			add_child(sr)
			seat_rows.append(sr)
			for idx in per_side:
				var z: float = side * (AISLE_HALF + (idx + 0.5) * w)
				var pos := Vector3(row_x(i), 0, z)
				var smi := _mi(biz_mesh if biz else eco_mesh, pos, PI * 0.5)
				if biz:
					smi.scale = Vector3(1.4, 1.08, 1.1)
				elif kind == "luxury":
					smi.scale = Vector3(1.55, 1.12, 1.2)
					# walnut side table by the window
					var tb := _mi(Models.side_table(), Vector3(row_x(i) - 0.38, 0, side * (hw - 0.18)))
					tb.scale = Vector3.ONE
				var cls := "biz" if biz else ("lux" if kind == "luxury" else "eco")
				var s := {"row": i, "side": side, "idx": idx, "pos": pos + Vector3(-0.02, 0, 0), "passenger": null,
					"row_node": sr, "mesh": smi, "class": cls}
				sr.seats.append(s)
				seats.append(s)
	# curtain between club and economy
	if biz_rows > 0:
		var cx := (row_x(biz_rows - 1) + row_x(biz_rows)) * 0.5 + 0.05
		for side in [-1, 1]:
			var c := _mi(Models.curtain(Color("6a1f2a")), Vector3(cx, 0, side * (AISLE_HALF + n * seat_w * 0.5 + 0.05)))
			c.scale.z = (n * seat_w) / 1.0
	# overhead bins: one per two rows, on the far wall only (keeps the aisle readable)
	for i in range(0, rows, 2):
		var last := mini(i + 1, rows - 1)
		var cx := (row_x(i) + row_x(last)) * 0.5
		var b := OverheadBin.new()
		b.flight = flight
		b.accent = accent
		b.side = -1
		b.capacity = 4 if n <= 2 else 6
		b.mount_height = 1.55
		var zc: float = -(hw - 0.32)
		b.position = Vector3(cx, 0, zc)
		b.rotation.y = PI
		b.interact_offset = Vector3(0, 0, -(-AISLE_HALF * 0.6 - zc))
		add_child(b)
		bins.append(b)
		for sr in seat_rows:
			if sr.row == i or sr.row == last:
				sr.bin = b
	# static bin segments close the gaps so the bin row reads as one continuous unit
	var zb: float = -(hw - 0.32)
	var spans: Array = []
	for b in bins:
		spans.append(Vector2(b.position.x - 0.9375, b.position.x + 0.9375))
	spans.sort_custom(func(a: Vector2, c: Vector2): return a.x < c.x)
	var fills: Array = [Vector2(spans[0].x - 0.4, spans[0].x)]
	for k in range(1, spans.size()):
		if spans[k].x - spans[k - 1].y > 0.15:
			fills.append(Vector2(spans[k - 1].y, spans[k].x))
	for f in fills:
		var flen := int(round((f.y - f.x) / Models.S))
		if flen >= 3:
			_mi(CabinModels.bin_filler(flen), Vector3((f.x + f.y) * 0.5, 1.55, zb), PI)
	# seatbelt + exit signs on the bin fronts at the start of each section
	var g := exit_gap_range()
	var gx := (g.x + g.y) * 0.5
	var sx: Array = [(fills[0].x + fills[0].y) * 0.5, gx - 0.2]
	for f in fills:
		if gx > f.x and gx < f.y and f.y - f.x > 0.6:
			sx[1] = gx - 0.17
	for x in sx:
		seatbelt_signs.append(_mi(Models.sign_light(Color("f7c843"), 4, 2), Vector3(x, 1.77, zb + 0.4)))
	_mi(Models.sign_light(Color("3fe86a"), 4, 2), Vector3(gx + 0.17, 1.77, zb + 0.4))


func _add_station(st: Station, pos: Vector3, rot_y: float) -> Station:
	st.flight = flight
	st.livery = livery
	st.accent = accent
	st.position = pos
	st.rotation.y = rot_y
	add_child(st)
	stations.append(st)
	return st


func _make(kind: String) -> Station:
	match kind:
		"coffee": return CoffeeMachine.new()
		"oven": return Oven.new()
		"water": return Dispenser.new("water")
		"meals": return Dispenser.new("meals")
		"blankets": return Dispenser.new("blankets")
		"snacks": return Dispenser.new("snacks")
		"extinguisher": return Dispenser.new("extinguisher")
		"trash": return TrashBin.new()
		"closet":
			var d := Dispenser.new("closet")
			d.capacity = 4 if n <= 2 else 6
			return d
	return Counter.new()


func _build_galley() -> void:
	var front: Array
	var near: Array
	var far: Array
	if n <= 2:
		front = ["coffee", "water"]
		near = ["blankets", "snacks", "trash"]
		far = ["closet"]
	else:
		front = ["oven", "oven", "coffee", "water"]
		near = ["meals", "blankets", "trash"]
		far = ["extinguisher", "closet"]
	if not flight.meals_available():
		front = front.map(func(k): return "counter" if k == "oven" else k)
		near = near.map(func(k): return "counter" if k == "meals" else k)
	# leave a doorway gap in the middle for the cockpit
	var fz: Array = [-(hw - 0.52), hw - 0.52] if n <= 2 else [-1.8, -0.8, 0.8, 1.8]
	for i in front.size():
		_add_station(_make(front[i]), Vector3(0.375, 0, fz[i]), -PI * 0.5)
	for i in near.size():
		_add_station(_make(near[i]), Vector3(1.25 + i, 0, hw - 0.375), 0.0)
	for i in far.size():
		_add_station(_make(far[i]), Vector3(1.25 + i, 0, -hw + 0.375), PI)
	door = BoardingDoor.new()
	door.flight = flight
	door.position = Vector3(door_x, 0, -hw - 0.12)
	door.interact_offset = Vector3(0, 0, 0.62)
	add_child(door)
	dock_pos = Vector3(galley * 0.5 - 0.1, 0, 0.0)
	# upper galley cabinetry on the far wall, level with the bins (lit shelves, lockers)
	var ux1 := door_x - 0.6
	var ulen := int((ux1 - 0.05) / Models.S)
	_mi(CabinModels.galley_upper(ulen, livery, 0), Vector3(ux1, 1.56, -hw + 0.375), PI)
	# dock floor marking
	var mark := Vox.new()
	var y := Color("f7c843")
	for x in range(0, 16):
		mark.put(x, 0, 0, y if x % 3 != 2 else Color("2a2a2a")).put(x, 0, 9, y if x % 3 != 2 else Color("2a2a2a"))
	for z in range(0, 10):
		mark.put(0, 0, z, y).put(15, 0, z, y)
	var mm := _mi(mark.build(Models.S, "bottom", 0.0), dock_pos + Vector3(0, 0.003, 0))
	mm.scale.y = 0.1
	mm.rotation.y = PI * 0.5


func _build_rear() -> void:
	var tz: Array = [-(hw - 0.5)] if plane.toilets == 1 else [-(hw - 0.5), hw - 0.5]
	for z in tz:
		var t := Toilet.new()
		t.flight = flight
		t.livery = livery
		t.accent = accent
		t.position = Vector3(xb - 0.5, 0, z)
		t.rotation.y = PI * 0.5
		add_child(t)
		toilets.append(t)
	var slots: Array
	if plane.toilets == 1:
		slots = [[0.1, "trash"], [hw - 0.6, "counter"]]
	else:
		slots = [[-0.5, "trash"], [0.5, "snacks"]]
	for s in slots:
		_add_station(_make(s[1]), Vector3(xb - 0.375, 0, s[0]), PI * 0.5)
	# rear galley cabinets on the bulkhead above the rear stations
	var z0: float = hw - 1.05 if plane.toilets > 1 else hw - 0.05
	var z1: float = -(hw - 1.05)
	var rlen := int((z0 - z1) / Models.S)
	_mi(CabinModels.galley_upper(rlen, livery, 1), Vector3(_vx(xb) * SH - 0.375, 1.9, z0), PI * 0.5)


func _build_crew_spots() -> void:
	cockpit = CockpitDoor.new()
	cockpit.flight = flight
	cockpit.position = Vector3(0.12, 0, 0)
	cockpit.rotation.y = -PI * 0.5
	add_child(cockpit)
	# jump seats: two by the galley, two at the back
	for p in [Vector3(galley - 0.62, 0, -0.85), Vector3(galley - 0.62, 0, 0.85), Vector3(rear0 + 0.42, 0, -0.85), Vector3(rear0 + 0.42, 0, 0.85)]:
		var js := _mi(Models.jump_seat(), p, PI * 0.5)
		js.scale = Vector3.ONE * 0.9
		jump_seats.append(p)
		var mk := Billboard.make(Icons.bubble("sit", Color("fff1b0")), 0.034)
		mk.position = p + Vector3(0, 1.5, 0)
		mk.visible = false
		mk.modulate.a = 0.0  # shown as a HUD card instead
		add_child(mk)
		jump_markers.append(mk)
	# safety demo spots in the aisle (front section and the exit row)
	var g := exit_gap_range()
	for p in [Vector3(row_x(1), 0, 0), Vector3((g.x + g.y) * 0.5, 0, 0)]:
		var d := DemoSpot.new()
		d.flight = flight
		d.position = p
		add_child(d)
		demo_spots.append(d)


## Switch every seatback screen on or off (entertainment outage).
func set_screens(on: bool) -> void:
	var kind := "luxury" if style_name == "luxury" else "economy"
	var eco := Models.seat(_fabric, accent, on, kind)
	var bf: Color = style.get("biz", Color("7a2a3a"))
	var biz := Models.seat(bf if not night else bf.darkened(0.25), accent, on, "business")
	for s in seats:
		s.mesh.mesh = biz if s.get("class", "eco") == "biz" else eco


func set_recline(seat: Dictionary, on: bool) -> void:
	seat.mesh.rotation.z = -0.22 if on else 0.0


func queue_pos(i: int) -> Vector3:
	# the loo queue hugs one side of the aisle so crew can still squeeze past
	return Vector3(rear0 + 0.3 - i * 0.55, 0, -(AISLE_HALF - 0.28))


func _static_box(center: Vector3, size: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	sb.position = center
	sb.add_child(cs)
	add_child(sb)


func _build_colliders() -> void:
	var H := 2.0
	# outer walls
	_static_box(Vector3(xb * 0.5, H * 0.5, -hw - 0.15), Vector3(xb + 1.0, H, 0.3))
	_static_box(Vector3(xb * 0.5, H * 0.5, hw + 0.15), Vector3(xb + 1.0, H, 0.3))
	_static_box(Vector3(-0.15, H * 0.5, 0), Vector3(0.3, H, hw * 2 + 0.6))
	_static_box(Vector3(xb + 0.15, H * 0.5, 0), Vector3(0.3, H, hw * 2 + 0.6))
	# seat blocks (with the exit-row gap left open)
	var g := exit_gap_range()
	var blocks := [Vector2(row_x(0) - 0.45, g.x), Vector2(g.y, row_x(rows - 1) + 0.42)]
	for blk in blocks:
		for side in [-1, 1]:
			var zc: float = side * (AISLE_HALF + (hw - AISLE_HALF) * 0.5)
			_static_box(Vector3((blk.x + blk.y) * 0.5, H * 0.5, zc), Vector3(blk.y - blk.x, H, hw - AISLE_HALF))
	# galley counters & rear stations
	for st in stations:
		var sz := Vector3(1.0, H, 0.75)
		var c: Vector3 = st.position
		if absf(sin(st.rotation.y)) > 0.5:
			sz = Vector3(0.75, H, 1.0)
		_static_box(Vector3(c.x, H * 0.5, c.z), sz)
	# lavatories (walls only; the door side is open for the occupant)
	for t in toilets:
		_static_box(Vector3(t.position.x + 0.05, H * 0.5, t.position.z), Vector3(0.95, H, 1.0))


const WARM_LIGHT := {"day": Color("ffe2bc"), "sunset": Color("ffc995"), "night": Color("ffb574")}
var _ceil_energy := 1.0


func _build_lights() -> void:
	var warm: Color = WARM_LIGHT.get(tod, WARM_LIGHT.day)
	_ceil_energy = {"day": 1.0, "sunset": 1.05, "night": 0.85}.get(tod, 1.0)
	var x := 1.0
	while x < xb:
		var l := OmniLight3D.new()
		l.light_color = warm
		l.light_energy = _ceil_energy
		l.omni_range = 3.6
		l.omni_attenuation = 1.2
		l.position = Vector3(x, 2.3, 0)
		add_child(l)
		ceiling_lights.append(l)
		x += 2.2
	if night:
		# cool blue wash on the window wall only; the cabin itself stays warm
		for i in range(0, rows, 3):
			var m := OmniLight3D.new()
			m.light_color = Color("7a7cff")
			m.light_energy = 0.55
			m.omni_range = 2.4
			m.position = Vector3(row_x(i), 1.4, -(hw - 0.2))
			add_child(m)
			mood_lights.append(m)
		# warm reading lights over some seats
		for i in rows:
			if i % 2 == 1:
				continue
			var rl := SpotLight3D.new()
			rl.light_color = Color("ffc070")
			rl.light_energy = 2.2
			rl.spot_range = 3.0
			rl.spot_angle = 30.0
			var zz: float = [-1, 1][i % 4 / 2] * (AISLE_HALF + SEAT_W * 1.5)
			rl.position = Vector3(row_x(i), 2.3, zz)
			rl.rotation_degrees = Vector3(-90, 0, 0)
			add_child(rl)
	else:
		# sun shafts through the windows
		for i in range(0, rows, 2):
			var sp := SpotLight3D.new()
			sp.light_color = Color("ffe2b0") if tod != "sunset" else Color("ffb27a")
			sp.light_energy = 3.0
			sp.spot_range = 5.0
			sp.spot_angle = 22.0
			sp.light_volumetric_fog_energy = 3.0
			sp.position = Vector3(row_x(i) - 0.6, 3.0, -hw + 0.1)
			sp.look_at_from_position(sp.position, Vector3(row_x(i) + 0.4, 0.0, 0.2))
			add_child(sp)
			window_lights.append(sp)
	# galley under-cabinet warmth, front and rear
	for gp in [Vector3(1.4, 1.6, 0), Vector3(xb - 0.9, 1.7, 0)]:
		var gl := OmniLight3D.new()
		gl.light_color = Color("ffc98a")
		gl.light_energy = 0.9 if not night else 0.8
		gl.omni_range = 3.0
		gl.position = gp
		add_child(gl)


func set_seatbelt(on: bool) -> void:
	for s in seatbelt_signs:
		s.visible = on


func set_cabin_dim(f: float) -> void:
	for l in ceiling_lights:
		l.light_energy = _ceil_energy * f


func _build_exterior() -> void:
	# wings (both sides) at mid cabin, below floor level
	var wx := row_x(exit_row) - 1.2
	var prop := plane_id == "prop"
	_mi(CabinModels.wing(livery, accent, 1, prop), Vector3(wx, -0.62, hull_radius() - 0.35))
	_mi(CabinModels.wing(livery, accent, -1, prop), Vector3(wx, -0.62, -hull_radius() + 0.35))
	_build_exterior_details(wx)
	# ground during boarding
	exterior_ground = Node3D.new()
	add_child(exterior_ground)
	exterior_ground.position.y = -2.6
	var tarmac := Vox.new()
	for x in range(-20, 36):
		for z in range(-20, 14):
			var c := Color("5d6168") if (x + z) % 7 != 0 else Color("565a61")
			if z == 9 or z == 10:
				c = Color("f7c843") if x % 3 != 0 else c
			tarmac.put(x, 0, z, c)
	var tm := MeshInstance3D.new()
	tm.mesh = tarmac.build(0.6, Vector3(0, 1, 0), 0.05)
	exterior_ground.add_child(tm)
	# terminal building behind the plane
	var term := Vox.new()
	for x in range(0, 60):
		term.box(x, 0, 0, x + 1, 9, 3, Color("d7dbe0"))
		if x % 4 != 0:
			term.box(x, 3, 3, x + 1, 7, 4, Color("8fd3ff") if not night else Color("ffd27a"), 1.2)
	term.box(0, 9, 0, 60, 10, 4, Color("3a3f4a"))
	var termi := MeshInstance3D.new()
	termi.mesh = term.build(0.4, Vector3(0, 0, 0), 0.03)
	termi.position = Vector3(-6, 0, -11)
	exterior_ground.add_child(termi)
	# jet bridge to the door
	jetbridge = Node3D.new()
	add_child(jetbridge)
	var jb := Vox.new()
	for z in range(0, 40):
		jb.box(0, 0, z, 9, 1, z + 1, Color("8a8f98"))
		jb.box(0, 1, z, 1, 10, z + 1, Color("b7bcc4"))
		jb.box(8, 1, z, 9, 10, z + 1, Color("b7bcc4"))
		if z % 5 != 0:
			jb.box(0, 5, z, 1, 8, z + 1, Color("bfe6ff"), 1.0)
	var jbi := MeshInstance3D.new()
	jbi.mesh = jb.build(SH, Vector3(4.5, 0, 40), 0.03)
	jbi.position = Vector3(door_x, -0.02, -hw - 0.25)
	jetbridge.add_child(jbi)
	# the world far below: coastline, fields and cities (city lights at night)
	terrain = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(900, 900)
	terrain.mesh = pm
	terrain.position = Vector3(xb * 0.5, -60, 0)
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_terrain_mat = StandardMaterial3D.new()
	_terrain_mat.albedo_texture = _terrain_texture(false)
	_terrain_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_terrain_mat.uv1_scale = Vector3(3, 3, 1)
	_terrain_mat.roughness = 1.0
	if night:
		_terrain_mat.albedo_color = Color(0.25, 0.28, 0.45)
		_terrain_mat.emission_enabled = true
		_terrain_mat.emission_texture = _terrain_texture(true)
		_terrain_mat.emission_energy_multiplier = 1.4
	terrain.material_override = _terrain_mat
	terrain.visible = false
	add_child(terrain)
	# clouds below (visible once airborne)
	clouds = Node3D.new()
	add_child(clouds)
	clouds.visible = false
	for i in 10:
		var c := MeshInstance3D.new()
		c.mesh = Models.cloud(i)
		c.position = Vector3(randf_range(-14, xb + 14), randf_range(-26, -12), randf_range(-14, 6))
		c.scale = Vector3.ONE * randf_range(0.8, 1.6)
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if night:
			c.material_override = _night_cloud_mat()
		clouds.add_child(c)
		_cloud_nodes.append(c)


## Tint the cloud layer for the time of day (sunset peach, night blue).
func tint_clouds(c: Color) -> void:
	if c.is_equal_approx(Color(1, 1, 1)):
		return
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_color = c
	m.roughness = 1.0
	for cl in _cloud_nodes:
		cl.material_override = m
	if _terrain_mat and not night:
		_terrain_mat.albedo_color = c.lerp(Color.WHITE, 0.4)


func _night_cloud_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_color = Color(0.32, 0.36, 0.55)
	m.roughness = 1.0
	return m


func _terrain_texture(lights: bool) -> NoiseTexture2D:
	var nt := NoiseTexture2D.new()
	nt.width = 384
	nt.height = 384
	nt.seamless = true
	var fn := FastNoiseLite.new()
	fn.seed = 7
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.006
	fn.fractal_octaves = 5
	if lights:
		# sparse pinpoints of city light
		nt.width = 1024
		nt.height = 1024
		fn.noise_type = FastNoiseLite.TYPE_CELLULAR
		fn.frequency = 0.11
		fn.fractal_type = FastNoiseLite.FRACTAL_NONE
		fn.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	nt.noise = fn
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	if lights:
		g.offsets = PackedFloat32Array([0.0, 0.035])
		g.colors = PackedColorArray([Color("ffcf6a"), Color.BLACK])
	else:
		g.offsets = PackedFloat32Array([0.0, 0.4, 0.48, 0.52, 0.55, 0.64, 0.72, 0.8])
		g.colors = PackedColorArray([Color("1d5a9e"), Color("2a76c2"), Color("4fa8d8"), Color("e8d8a0"), Color("8cc068"), Color("6aa552"), Color("c9c4b8"), Color("e8e4dc")])
	nt.color_ramp = g
	return nt


var nav_lights: Array = []   # [OmniLight3D, mesh, kind]
var pilots: Array = []
var props: Array = []
var contrails: Array = []
var _blink := 0.0
const AIRLINE_NAMES := {"regional": "OVERBOOKED", "a320": "OVERBOOKED", "a320biz": "OVERBOOKED CLUB",
	"a321": "SUNWING", "bizjet": "G-WHIZ", "prop": "COCONUT AIR"}


func _build_exterior_details(wx: float) -> void:
	var R := hull_radius()
	var engine_z := R - 0.35 + 17 * SH
	# navigation lights on the wingtips + beacon + strobes
	var tip_z := R - 0.35 + 45 * SH
	var tip_x := wx + 33 * SH
	for side in [-1, 1]:
		var col := Color("ff3030") if side < 0 else Color("30ff60")
		_nav_light(Vector3(tip_x, -0.5, side * tip_z), col, "steady")
		_nav_light(Vector3(tip_x + 0.3, -0.45, side * (tip_z - 0.2)), Color.WHITE, "strobe")
	_nav_light(Vector3(xb * 0.55, -1.5, 0), Color("ff2020"), "beacon")
	_nav_light(Vector3(xb + TAIL_LEN * 0.9, 3.9, 0), Color.WHITE, "strobe")
	# airline name along the camera-facing hull, below the cut line
	var name_s: String = plane.get("airline", AIRLINE_NAMES.get(plane_id, "OVERBOOKED"))
	var txt := _hull_text(name_s, livery if livery.get_luminance() > 0.25 else accent)
	txt.scale = Vector3.ONE * 0.75
	txt.position = Vector3(0.3, -0.98, R - 0.03)
	# engines: spinning propellers on the island hopper, contrails on jets
	for side in [-1, 1]:
		var ez: float = side * engine_z
		if plane_id == "prop":
			var prop := MeshInstance3D.new()
			prop.mesh = Models.propeller()
			prop.position = Vector3(wx - 1.1, -1.12, ez)
			add_child(prop)
			props.append(prop)
		else:
			var c := CPUParticles3D.new()
			c.amount = 60
			c.lifetime = 1.6
			c.emitting = false
			c.local_coords = false
			c.direction = Vector3(1, 0, 0)
			c.spread = 2.0
			c.initial_velocity_min = 16.0
			c.initial_velocity_max = 18.0
			c.gravity = Vector3.ZERO
			c.scale_amount_min = 1.0
			c.scale_amount_max = 2.2
			var bm := BoxMesh.new()
			bm.size = Vector3(0.6, 0.18, 0.18)
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.vertex_color_use_as_albedo = true
			bm.material = m
			c.mesh = bm
			var g := Gradient.new()
			g.set_color(0, Color(1, 1, 1, 0.55))
			g.set_color(1, Color(1, 1, 1, 0.0))
			c.color_ramp = g
			c.position = Vector3(wx + 1.6, -1.12, ez)
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(c)
			contrails.append(c)


func _nav_light(pos: Vector3, col: Color, kind: String) -> void:
	var v := Vox.new()
	v.box(0, 0, 0, 2, 2, 2, col, 3.0)
	var mi := _mi(v.build(Models.S, "center"), pos)
	var l := OmniLight3D.new()
	l.light_color = col
	l.omni_range = 2.5 if kind != "strobe" else 4.0
	l.light_energy = 1.2
	l.position = pos
	add_child(l)
	nav_lights.append([l, mi, kind])


## Blocky 3x5 pixel lettering built from voxels (airline name on the hull).
func _hull_text(t: String, col: Color) -> MeshInstance3D:
	const FONT := {
		"A": ["010", "101", "111", "101", "101"], "B": ["110", "101", "110", "101", "110"],
		"C": ["011", "100", "100", "100", "011"], "D": ["110", "101", "101", "101", "110"],
		"E": ["111", "100", "110", "100", "111"], "G": ["011", "100", "101", "101", "011"],
		"H": ["101", "101", "111", "101", "101"], "I": ["111", "010", "010", "010", "111"],
		"K": ["101", "101", "110", "101", "101"], "L": ["100", "100", "100", "100", "111"],
		"N": ["101", "111", "111", "111", "101"], "O": ["010", "101", "101", "101", "010"],
		"R": ["110", "101", "110", "101", "101"], "S": ["011", "100", "010", "001", "110"],
		"T": ["111", "010", "010", "010", "010"], "U": ["101", "101", "101", "101", "111"],
		"V": ["101", "101", "101", "101", "010"], "W": ["101", "101", "111", "111", "101"],
		"Z": ["111", "001", "010", "100", "111"], "-": ["000", "000", "111", "000", "000"],
		" ": ["000", "000", "000", "000", "000"],
		"F": ["111", "100", "110", "100", "100"], "J": ["001", "001", "001", "101", "010"],
		"M": ["101", "111", "111", "101", "101"], "P": ["110", "101", "110", "100", "100"],
		"Q": ["010", "101", "101", "111", "011"], "X": ["101", "101", "010", "101", "101"],
		"Y": ["101", "101", "010", "010", "010"],
	}
	var v := Vox.new()
	var x := 0
	for ch in t:
		var g: Array = FONT.get(ch, FONT[" "])
		for row in 5:
			for c in 3:
				if g[row][c] == "1":
					v.box(x + c * 2, (4 - row) * 2, 0, x + c * 2 + 2, (4 - row) * 2 + 2, 1, col)
		x += 8
	var mi := _mi(v.build(0.06, Vector3.ZERO, 0.0))
	return mi


func update_exterior(dt: float, airborne: bool) -> void:
	_blink += dt
	for nl in nav_lights:
		var on := true
		match nl[2]:
			"strobe": on = fmod(_blink, 1.3) < 0.07
			"beacon": on = fmod(_blink + 0.4, 1.0) < 0.35
		nl[0].light_energy = (2.5 if nl[2] == "strobe" else 1.2) if on else 0.0
		nl[1].visible = on or nl[2] == "steady"
	for p in props:
		p.rotation.x += dt * 30.0
	for i in pilots.size():
		# flip a few switches now and then
		pilots[i].working = fmod(_blink + i * 2.7, 6.0) < 0.9
	for c in contrails:
		c.emitting = airborne


func update_clouds(dt: float, speed: float) -> void:
	if terrain and terrain.visible:
		_terrain_mat.uv1_offset.x -= dt * speed * 0.0015
	for c in _cloud_nodes:
		c.position.x += dt * speed * (1.0 + (c.position.y + 12.0) * 0.08)
		if c.position.x > xb + 16:
			c.position.x = -16
			c.position.z = randf_range(-14, 6)

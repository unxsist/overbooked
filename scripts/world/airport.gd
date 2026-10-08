class_name Airport
extends Node3D
## The ground world the plane drives over. The plane (cabin) never moves: the
## airport is transformed by the inverse of the plane's pose, so taxiing, turns,
## the takeoff roll, landing and taxi-in all happen under a fixed camera.
## Taxiways and the runway are built along the exact simulated route as crisp
## geometry (pavement ribbons + painted markings), with edge lights, signs,
## gates full of ground crew and vehicles, parked and taxiing traffic, and a
## themed surrounding (city / tropical / winter) for any time of day and weather.

signal segment_done(name: String)

const SIZE := 3600.0     # metres covered by the ground plane
const GEAR_HEIGHT := 2.6
const TAXI_W := 18.0
const RW_HALF := 20.0
const RW_START := -22.0  # runway pavement starts (approach end)
const RW_THRESH := -42.0
const RW_END := -1420.0
const TERM_GAP := 17.0   # fuselage side to terminal facade
const TWY_A_Z := 30.0    # parallel taxiway
const STEP := 1.0 / 120.0  # motion sub-step (s)

## Route segments: [name, speed_from, speed_to, duration, turn_degrees, surface]
const DEPARTURE := [
	["pushback", -1.6, -1.6, 9.0, 0.0, "apron"],
	["engine_start", 0.0, 0.0, 2.5, 0.0, "apron"],
	["taxi", 4.0, 7.0, 6.0, 0.0, "taxi"],
	["taxi", 6.0, 6.0, 4.5, 90.0, "taxi"],
	["taxi", 7.0, 8.0, 6.0, 0.0, "taxi"],
	["taxi", 6.0, 5.0, 4.5, -90.0, "taxi"],
	["lineup", 4.0, 0.0, 3.0, 0.0, "runway"],
	["hold", 0.0, 0.0, 999.0, 0.0, "runway"],
	["roll", 0.0, 78.0, 9.0, 0.0, "runway"],
	["climb", 78.0, 80.0, 8.0, 0.0, "runway"],
]
const ARRIVAL := [
	["approach", 72.0, 70.0, 7.0, 0.0, "runway"],
	["rollout", 70.0, 12.0, 9.0, 0.0, "runway"],
	["taxi_in", 10.0, 8.0, 4.5, -90.0, "taxi"],
	["taxi_in", 8.0, 8.0, 7.0, 0.0, "taxi"],
	["taxi_in", 7.0, 6.0, 4.5, 90.0, "taxi"],
	["taxi_in", 6.0, 0.0, 6.0, 0.0, "apron"],
]

# surface codes (vertex alpha) for the pavement shader
const C_APRON := 0.0
const C_SHOULDER := 0.2
const C_TAXI := 0.4
const C_RUNWAY := 0.65
const C_PAINT := 1.0
const YELLOW := Color("f2c230")
const PWHITE := Color("dcdfdc")
const PRED := Color("c8282e")
const PBLACK := Color("1c1d20")

var cabin: Cabin
var night := false
var theme := "city"
var time_of_day := "day"
var weather := "clear"
var lit := false                 # vehicle/building lights on (night or sunset)
var pivot: Node3D
var ground: Node3D
var tarmac: MeshInstance3D
var pose_pos := Vector3.ZERO     # plane reference point in airport coords
var pose_yaw := 0.0
var speed := 0.0
var accel := 0.0                 # signed longitudinal acceleration (m/s^2), + = speeding up forward
var height := 0.0                # extra height above the ground (climb/approach)
var pitch := 0.0
var segments: Array = []
var seg_i := -1
var seg_t := 0.0
var playing := false
var center_x := 0.0
var tug: Node3D
var _tug_attached := false
var _dep_end := {}
var _arr_start := {}
var _arr_end := {}
var gates: Array = []            # [{node, bridge, departure, ...}]

# plane dimensions in the gate frame (relative to the plane reference point)
var _nose_x := 0.0
var _tail_x := 0.0
var _door_x := 0.0
var _wing_x := 0.0
var _hull := 2.4
var _span := 8.2

var _rw_z := 79.1
var _dep_path: Array = []
var _arr_path: Array = []
var _rects: Array = []           # paved rects [Rect2] in ground xz (for clutter checks)
var _aprons: Array = []          # concrete aprons [Rect2]
var _blocked: Array = []         # building footprints [Rect2]
var _paved_cells := {}           # Vector2i(4 m cells) -> true along ribbons
var _pave := _Quads.new()
var _shoulder := _Quads.new()
var _paint := _Quads.new()
var _paint2 := _Quads.new()      # paint drawn on top of paint (text in boxes)
var _lights := {}                # kind -> {xf: [], col: [], cus: []}
var _scatter := {}               # mesh key -> {mesh, xf: []}
var _pools: Array = []           # [Vector4] night light pools
var _pave_mat: ShaderMaterial
var _ground_mat: ShaderMaterial
var _crew: Array = []            # [{rig, mode, t, wands}]
var _movers: Array = []          # path followers
var _follow: Array = []          # follow-me cars [{node, pts, cum, s, peel, state, route}]
var _traffic: Array = []
var _windsocks: Array = []
var _route_s := 0.0              # forward distance along the current taxi route
var _acc := 0.0
var _wing_walker: Node3D
var _snow_fx: CPUParticles3D
var _splash_fx: CPUParticles3D
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _leavers: Array = []         # departure-gate service vehicles that drive off at pushback


class _Quads:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()

	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color) -> void:
		var s := v.size()
		v.append(a)
		v.append(b)
		v.append(d)
		v.append(e)
		for k in 4:
			n.append(Vector3.UP)
			c.append(col)
		i.append_array(PackedInt32Array([s, s + 1, s + 2, s, s + 2, s + 3]))

	## Oriented rectangle: centre, direction of the length axis, length, width.
	func rect(ctr: Vector3, dir: Vector3, length: float, width: float, col: Color, y: float) -> void:
		var f := Vector3(dir.x, 0, dir.z).normalized() * length * 0.5
		var s := Vector3(-f.z, 0, f.x).normalized() * width * 0.5
		var p := Vector3(ctr.x, y, ctr.z)
		quad(p - f - s, p + f - s, p + f + s, p - f + s, col)

	func mesh() -> ArrayMesh:
		var m := ArrayMesh.new()
		if v.is_empty():
			return m
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_INDEX] = i
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m


# ====================================================================== build

func build(c: Cabin, is_night: bool, p_theme := "", p_time := "", p_weather := "") -> void:
	cabin = c
	night = is_night
	var lvl: Dictionary = Game.level() if Game else {}
	theme = p_theme if p_theme != "" else str(lvl.get("theme", "city"))
	time_of_day = p_time if p_time != "" else str(lvl.get("time", "night" if is_night else "day"))
	weather = p_weather if p_weather != "" else str(lvl.get("weather", "clear"))
	if time_of_day == "night":
		night = true
	lit = night or time_of_day == "sunset"
	_rng.seed = 1234
	center_x = cabin.xb * 0.5
	_nose_x = -center_x - Cabin.NOSE_LEN
	_tail_x = cabin.xb - center_x + 3.5
	_door_x = cabin.door_x - center_x
	_wing_x = cabin.row_x(cabin.exit_row) - 1.2 - center_x
	_hull = cabin.hull_radius()
	_span = _hull + 5.9
	pivot = Node3D.new()
	pivot.position = Vector3(center_x, -GEAR_HEIGHT, 0)
	add_child(pivot)
	ground = Node3D.new()
	pivot.add_child(ground)
	# plan both routes in airport coordinates
	var dep := _simulate(DEPARTURE, Vector3.ZERO, 0.0)
	_dep_end = dep.end
	_dep_path = dep.path
	var rw: Dictionary = dep.marks.get("hold", dep.end)
	_rw_z = rw.pos.z
	var fwd := _fwd(rw.yaw)
	var arr_start_pos: Vector3 = rw.pos - fwd * 470.0
	_arr_start = {"pos": arr_start_pos, "yaw": rw.yaw}
	var arr := _simulate(ARRIVAL, arr_start_pos, rw.yaw)
	_arr_end = arr.end
	_arr_path = arr.path

	_ground_plane()
	_runway()
	_gate(Transform3D.IDENTITY, true)
	_gate(Transform3D(Basis(Vector3.UP, _arr_end.yaw), _arr_end.pos), false)
	_taxiways()
	_surroundings()
	_traffic_planes()
	_follow_me_cars()
	_tug()
	_finish_pavement()
	_finish_lights()
	_finish_scatter()
	_weather_fx()
	set_pose(Vector3.ZERO, 0.0)


func _fwd(yaw: float) -> Vector3:
	return Basis(Vector3.UP, yaw) * Vector3(-1, 0, 0)


func _side(yaw: float) -> Vector3:
	return Basis(Vector3.UP, yaw) * Vector3(0, 0, 1)


## Integrates a segment list into a path: [{pos, yaw, surface}], plus named marks.
## Uses the same fixed sub-step as the runtime motion so the plane follows the
## painted route exactly, whatever the frame rate.
func _simulate(list: Array, pos: Vector3, yaw: float) -> Dictionary:
	var path: Array = []
	var marks := {}
	var n := 0
	for s in list:
		if not marks.has(s[0]):
			marks[s[0]] = {"pos": pos, "yaw": yaw}
		var dur: float = minf(s[3], 30.0)
		var rate: float = deg_to_rad(s[4]) / dur
		var t := 0.0
		while t < dur - 1e-6:
			var h := minf(STEP, dur - t)
			t += h
			var v: float = lerpf(s[1], s[2], clampf(t / dur, 0.0, 1.0))
			yaw += rate * h
			pos += _fwd(yaw) * v * h
			n += 1
			if n % 12 == 0:
				path.append({"pos": pos, "yaw": yaw, "surface": s[5]})
	return {"path": path, "end": {"pos": pos, "yaw": yaw}, "marks": marks}


# ---------------------------------------------------------------- palette

func _tint() -> Vector3:
	match time_of_day:
		"night":
			return Vector3(0.5, 0.55, 0.75)
		"sunset":
			return Vector3(1.06, 0.93, 0.84)
	return Vector3.ONE


func _wet() -> float:
	return 1.0 if weather in ["rain", "storm"] else 0.0


func _col_apron() -> Color:
	match theme:
		"tropical":
			return Color("aaa293")
		"winter":
			return Color("858b94")
	return Color("8f8f8c")


func _col_taxi() -> Color:
	return Color("5b5f66") if theme != "winter" else Color("62666e")


func _col_runway() -> Color:
	return Color("45484e")


func _col_shoulder() -> Color:
	match theme:
		"tropical":
			return Color("e8d5a8")
		"winter":
			return Color("e4ecf5")
	return Color("9a9a86")


# ---------------------------------------------------------------- ground

func _coast() -> PackedVector2Array:
	if theme != "tropical":
		return PackedVector2Array()
	var z := _rw_z
	return PackedVector2Array([Vector2(-2600, z + 35), Vector2(-30, z + 35), Vector2(-4, z + 13),
		Vector2(-4, z - 19), Vector2(22, z - 35), Vector2(2600, z - 35)])


func _ground_plane() -> void:
	tarmac = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(SIZE, SIZE)
	pm.subdivide_width = 8
	pm.subdivide_depth = 8
	tarmac.mesh = pm
	var origin := Vector2(-500, 60)
	tarmac.position = Vector3(origin.x, 0, origin.y)
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = load("res://shaders/airport_ground.gdshader")
	_ground_mat.set_shader_parameter("theme", {"city": 0, "tropical": 1, "winter": 2}.get(theme, 0))
	_ground_mat.set_shader_parameter("origin", origin)
	_ground_mat.set_shader_parameter("tint", _tint())
	_ground_mat.set_shader_parameter("wet", _wet())
	_ground_mat.set_shader_parameter("airfield", Vector4(RW_END - 160.0, -240.0, RW_START + 70.0, _rw_z + RW_HALF + 44.0))
	var coast := _coast()
	if coast.size() > 1:
		_ground_mat.set_shader_parameter("coast", coast)
		_ground_mat.set_shader_parameter("coast_n", coast.size())
		var sea := MeshInstance3D.new()
		var sm := PlaneMesh.new()
		sm.size = Vector2(SIZE, SIZE)
		sea.mesh = sm
		sea.position = Vector3(origin.x, -0.35, origin.y)
		var wm := ShaderMaterial.new()
		wm.shader = load("res://shaders/airport_water.gdshader")
		wm.set_shader_parameter("origin", origin)
		wm.set_shader_parameter("coast", coast)
		wm.set_shader_parameter("coast_n", coast.size())
		wm.set_shader_parameter("tint", _tint())
		wm.set_shader_parameter("night", 1.0 if night else 0.0)
		sea.material_override = wm
		sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ground.add_child(sea)
	tarmac.material_override = _ground_mat
	tarmac.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.add_child(tarmac)


func _in_sea(p: Vector3, margin := 0.0) -> bool:
	var coast := _coast()
	if coast.size() < 2:
		return false
	var best := 1e9
	var sgn := -1.0
	var q := Vector2(p.x, p.z)
	for i in coast.size() - 1:
		var a := coast[i]
		var b := coast[i + 1]
		var ab := b - a
		var t := clampf((q - a).dot(ab) / ab.dot(ab), 0.0, 1.0)
		var d := (q - a - ab * t).length()
		if d < best:
			best = d
			sgn = 1.0 if ab.x * (q.y - a.y) - ab.y * (q.x - a.x) > 0.0 else -1.0
	return best * sgn > -margin


func _mark_paved(p: Vector3, r: float) -> void:
	var c0 := Vector2i(floori((p.x - r) / 4.0), floori((p.z - r) / 4.0))
	var c1 := Vector2i(floori((p.x + r) / 4.0), floori((p.z + r) / 4.0))
	for x in range(c0.x, c1.x + 1):
		for z in range(c0.y, c1.y + 1):
			_paved_cells[Vector2i(x, z)] = true


## True if p is on (or within margin of) pavement.
func _paved(p: Vector3, margin := 0.0) -> bool:
	for r in _rects:
		if (r as Rect2).grow(margin).has_point(Vector2(p.x, p.z)):
			return true
	var m := maxf(margin, 0.0)
	for dx: float in [-m, 0.0, m]:
		for dz: float in [-m, 0.0, m]:
			if _paved_cells.has(Vector2i(floori((p.x + dx) / 4.0), floori((p.z + dz) / 4.0))):
				return true
	return false


func _rect_pave(r: Rect2, col: Color, code: float, y: float, shoulder := 0.0) -> void:
	var ctr := Vector3(r.get_center().x, 0, r.get_center().y)
	_pave.rect(ctr, Vector3(1, 0, 0), r.size.x, r.size.y, Color(col, code), y)
	if shoulder > 0.0:
		_shoulder.rect(ctr, Vector3(1, 0, 0), r.size.x + shoulder * 2.0, r.size.y + shoulder * 2.0, Color(_col_shoulder(), C_SHOULDER), 0.012)
	_rects.append(r)


## Ribbon along a list of path points (dicts with pos/yaw), between side offsets.
func _ribbon(q: _Quads, pts: Array, off_a: float, off_b: float, col: Color, y: float, step := 1) -> void:
	var prev_a := Vector3.INF
	var prev_b := Vector3.INF
	for idx in range(0, pts.size(), step):
		var p: Dictionary = pts[idx]
		if _in_apron(p.pos, -TAXI_W * 0.5):
			prev_a = Vector3.INF
			continue
		var side := _side(p.yaw)
		var a: Vector3 = p.pos + side * off_a
		var b: Vector3 = p.pos + side * off_b
		a.y = y
		b.y = y
		if prev_a != Vector3.INF:
			q.quad(prev_a, a, b, prev_b, col)
		prev_a = a
		prev_b = b


## Dashed (or solid when gap == 0) line along path points at a side offset.
func _path_line(q: _Quads, pts: Array, off: float, width: float, col: Color, dash: float, gap: float, y := 0.045) -> void:
	var s := 0.0
	var last := Vector3.INF
	for idx in pts.size():
		var p: Dictionary = pts[idx]
		var pos: Vector3 = p.pos + _side(p.yaw) * off
		if last != Vector3.INF:
			var seg := pos - last
			var l := seg.length()
			if l > 0.001:
				var on := gap <= 0.0 or fmod(s, dash + gap) < dash
				if on:
					q.rect((pos + last) * 0.5, seg, l + 0.02, width, Color(col, C_PAINT), y)
				s += l
		last = pos


## Painted pixel text. ctr = centre, up = text up direction on the ground.
func _paint_text(q: _Quads, text: String, ctr: Vector3, up: Vector3, px: float, col: Color, y := 0.05) -> void:
	up = Vector3(up.x, 0, up.z).normalized()
	var right := Vector3(-up.z, 0, up.x)  # text runs to the reader's right
	var w := AirportModels.text_width(text)
	var origin := ctr - right * (w * px * 0.5) - up * (2.5 * px)
	var cx := 0
	for i in text.length():
		var g: Array = AirportModels.glyph(text[i])
		for r in 5:
			var row: String = g[r]
			for k in row.length():
				if row[k] == "#":
					var pc := origin + right * ((cx + k + 0.5) * px) + up * ((4 - r + 0.5) * px)
					q.rect(pc, up, px * 1.02, px * 1.02, Color(col, C_PAINT), y)
		cx += (g[0] as String).length() + 1


func _finish_pavement() -> void:
	_pave_mat = ShaderMaterial.new()
	_pave_mat.shader = load("res://shaders/airport_pave.gdshader")
	_pave_mat.set_shader_parameter("tint", _tint())
	_pave_mat.set_shader_parameter("wet", _wet())
	_pave_mat.set_shader_parameter("rain", 1.0 if weather in ["rain", "storm"] else 0.0)
	_pave_mat.set_shader_parameter("snow", 1.0 if theme == "winter" or weather == "snow" else 0.0)
	_pave_mat.set_shader_parameter("runway_z", _rw_z)
	var refl := Color(0.32, 0.36, 0.42)
	match time_of_day:
		"night":
			refl = Color(0.05, 0.06, 0.12)
		"sunset":
			refl = Color(0.55, 0.38, 0.32)
	_pave_mat.set_shader_parameter("sky_refl", Vector3(refl.r, refl.g, refl.b))
	var pools := PackedVector4Array()
	var amount := 0.0
	if night:
		amount = 1.1
	elif time_of_day == "sunset":
		amount = 0.35
	if amount > 0.0:
		for p in _pools:
			var pv: Vector4 = p
			pools.append(Vector4(pv.x, pv.y, pv.z, pv.w * amount))
	for m in [_pave_mat, _ground_mat]:
		var moon := 0.0
		if night:
			moon = 0.3 if theme == "winter" else 0.22
		m.set_shader_parameter("moon", moon)
		if pools.size() > 0:
			m.set_shader_parameter("pools", pools)
		m.set_shader_parameter("pool_n", mini(pools.size(), 8))
	for q in [_shoulder, _pave, _paint, _paint2]:
		var mi := MeshInstance3D.new()
		mi.mesh = (q as _Quads).mesh()
		mi.material_override = _pave_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ground.add_child(mi)


# ---------------------------------------------------------------- lights

func _light(kind: String, pos: Vector3, col: Color, mode := 0.0, phase := 0.0, bright := 1.0) -> void:
	if not _lights.has(kind):
		_lights[kind] = {"xf": [], "col": [], "cus": []}
	var L: Dictionary = _lights[kind]
	L.xf.append(Transform3D(Basis(), pos))
	L.col.append(col)
	L.cus.append(Color(phase, mode, bright, 0))


func _finish_lights() -> void:
	var energy := 1.6
	var halo := 0.0
	match time_of_day:
		"night":
			energy = 4.0
			halo = 1.0
		"sunset":
			energy = 2.6
			halo = 0.45
	if weather in ["rain", "storm", "snow"] and halo < 0.3:
		halo = 0.3
	var glow_mat := ShaderMaterial.new()
	glow_mat.shader = load("res://shaders/airport_light.gdshader")
	glow_mat.set_shader_parameter("energy", energy)
	var halo_mat := StandardMaterial3D.new()
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	halo_mat.vertex_color_use_as_albedo = true
	halo_mat.no_depth_test = false
	halo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	halo_mat.disable_receive_shadows = true
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	gr.add_point(0.25, Color(1, 1, 1, 0.35))
	gt.gradient = gr
	gt.width = 32
	gt.height = 32
	halo_mat.albedo_texture = gt
	var sizes := {"elev": Vector3(0.22, 0.16, 0.22), "flush": Vector3(0.36, 0.07, 0.36), "bar": Vector3(0.3, 0.22, 0.3), "big": Vector3(0.5, 0.4, 0.5)}
	for kind in _lights:
		var L: Dictionary = _lights[kind]
		var n: int = L.xf.size()
		if n == 0:
			continue
		var bm := BoxMesh.new()
		bm.size = sizes.get(kind, Vector3(0.2, 0.15, 0.2))
		bm.material = glow_mat
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = bm
		mm.instance_count = n
		var stalk_mm: MultiMesh
		if kind == "elev":
			stalk_mm = MultiMesh.new()
			stalk_mm.transform_format = MultiMesh.TRANSFORM_3D
			stalk_mm.mesh = AirportModels.light_stalk()
			stalk_mm.instance_count = n
		var halo_mm: MultiMesh
		if halo > 0.0:
			halo_mm = MultiMesh.new()
			halo_mm.transform_format = MultiMesh.TRANSFORM_3D
			halo_mm.use_colors = true
			var qm := QuadMesh.new()
			var hs := 2.2 if kind != "flush" else 1.4
			if kind == "big":
				hs = 3.5
			qm.size = Vector2(hs, hs)
			qm.material = halo_mat
			halo_mm.mesh = qm
			halo_mm.instance_count = n
		for k in n:
			var xf: Transform3D = L.xf[k]
			var col: Color = L.col[k]
			var cus: Color = L.cus[k]
			var top := xf
			if kind == "elev":
				top.origin.y += 0.42
				stalk_mm.set_instance_transform(k, xf)
			elif kind == "flush":
				top.origin.y += 0.04
			mm.set_instance_transform(k, top)
			mm.set_instance_color(k, col)
			mm.set_instance_custom_data(k, cus)
			if halo_mm:
				var hx := top
				hx.origin.y += 0.15
				halo_mm.set_instance_transform(k, hx)
				var hc := col
				var blink_dim := 0.35 if cus.g > 0.5 else 1.0
				halo_mm.set_instance_color(k, Color(hc.r, hc.g, hc.b, 0.55 * halo * blink_dim * cus.b))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ground.add_child(mi)
		if stalk_mm:
			var si := MultiMeshInstance3D.new()
			si.multimesh = stalk_mm
			si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ground.add_child(si)
		if halo_mm:
			var hi := MultiMeshInstance3D.new()
			hi.multimesh = halo_mm
			hi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ground.add_child(hi)


# ---------------------------------------------------------------- scatter

func _add_scatter(mesh: Mesh, key: String, xf: Transform3D) -> void:
	if not _scatter.has(key):
		_scatter[key] = {"mesh": mesh, "xf": [], "shadow": key.begins_with("tree") or key.begins_with("bank")}
	_scatter[key].xf.append(xf)


func _finish_scatter() -> void:
	for key in _scatter:
		var S: Dictionary = _scatter[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = S.mesh
		mm.instance_count = S.xf.size()
		for k in S.xf.size():
			mm.set_instance_transform(k, S.xf[k])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if S.shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ground.add_child(mi)


func _rot_xf(pos: Vector3, yaw: float, s := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s)), pos)


func _mesh(mesh: Mesh, parent: Node3D, pos: Vector3, yaw := 0.0, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = yaw
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Yaw that makes a -Z-facing model face direction d.
func _face(d: Vector3) -> float:
	return atan2(-d.x, -d.z)


# ---------------------------------------------------------------- runway

func _runway() -> void:
	var z := _rw_z
	var len := RW_START - RW_END
	var ctr := Vector3((RW_START + RW_END) * 0.5, 0, z)
	_pave.rect(ctr, Vector3(1, 0, 0), len, RW_HALF * 2.0, Color(_col_runway(), C_RUNWAY), 0.03)
	_shoulder.rect(ctr, Vector3(1, 0, 0), len + 16.0, RW_HALF * 2.0 + 14.0, Color(_col_shoulder(), C_SHOULDER), 0.012)
	_rects.append(Rect2(RW_END, z - RW_HALF, len, RW_HALF * 2.0))
	var X := Vector3(1, 0, 0)
	# blast pad chevrons before the threshold
	_pave.rect(Vector3(RW_START + 8.0, 0, z), X, 16.0, RW_HALF * 2.0, Color(_col_taxi().darkened(0.05), C_TAXI), 0.028)
	for k in 3:
		for s: float in [-1.0, 1.0]:
			var a := Vector3(RW_START + 3.0 + k * 5.0, 0, z)
			var b := a + Vector3(4.0, 0, s * 12.0)
			_paint.rect((a + b) * 0.5, b - a, (b - a).length(), 0.9, Color(YELLOW, C_PAINT), 0.045)
	# edge lines
	for s: float in [-1.0, 1.0]:
		_paint.rect(Vector3(ctr.x, 0, z + s * (RW_HALF - 0.8)), X, len, 0.9, Color(PWHITE, C_PAINT), 0.045)
	# threshold bar + piano keys
	_paint.rect(Vector3(RW_THRESH, 0, z), X, 1.8, RW_HALF * 2.0 - 2.0, Color(PWHITE, C_PAINT), 0.045)
	for s: float in [-1.0, 1.0]:
		for k in 5:
			var dz := 3.0 + k * 3.4
			_paint.rect(Vector3(RW_THRESH - 21.0, 0, z + s * (dz + 0.9)), X, 30.0, 1.8, Color(PWHITE, C_PAINT), 0.045)
	# designation (reads for an aircraft rolling toward -X)
	_paint_text(_paint, "27", Vector3(RW_THRESH - 50.0, 0, z), Vector3(-1, 0, 0), 2.0, PWHITE)
	_paint_text(_paint, "09", Vector3(RW_END + 50.0, 0, z), Vector3(1, 0, 0), 2.0, PWHITE)
	for s: float in [-1.0, 1.0]:
		for k in 5:
			var dz2 := 3.0 + k * 3.4
			_paint.rect(Vector3(RW_END + 21.0, 0, z + s * (dz2 + 0.9)), X, 30.0, 1.8, Color(PWHITE, C_PAINT), 0.045)
	_paint.rect(Vector3(RW_END + 2.0, 0, z), X, 1.8, RW_HALF * 2.0 - 2.0, Color(PWHITE, C_PAINT), 0.045)
	# centreline dashes
	var x := RW_THRESH - 70.0
	while x > RW_END + 70.0:
		_paint.rect(Vector3(x - 15.0, 0, z), X, 30.0, 0.9, Color(PWHITE, C_PAINT), 0.045)
		x -= 50.0
	# touchdown zone: aiming point blocks + bar pairs
	for s: float in [-1.0, 1.0]:
		_paint.rect(Vector3(RW_THRESH - 170.0, 0, z + s * 7.5), X, 45.0, 4.0, Color(PWHITE, C_PAINT), 0.045)
		var bars := [[RW_THRESH - 95.0, 3], [RW_THRESH - 245.0, 2], [RW_THRESH - 320.0, 2], [RW_THRESH - 395.0, 1], [RW_THRESH - 470.0, 1]]
		for b in bars:
			for k in int(b[1]):
				_paint.rect(Vector3(b[0], 0, z + s * (4.5 + k * 2.6)), X, 22.0, 1.6, Color(PWHITE, C_PAINT), 0.045)
	# --- lights
	var edge_x := RW_START
	var k2 := 0
	while edge_x > RW_END:
		var caution := edge_x < RW_END + 600.0
		for s: float in [-1.0, 1.0]:
			_light("elev", Vector3(edge_x, 0, z + s * (RW_HALF + 1.0)), Color(1.0, 0.85, 0.35) if caution else Color(1.0, 0.95, 0.85))
		edge_x -= 60.0
		k2 += 1
	var cx := RW_THRESH - 8.0
	var ci := 0
	while cx > RW_END + 4.0:
		var col := Color(1.0, 0.95, 0.85)
		if cx < RW_END + 300.0:
			col = Color(1.0, 0.15, 0.1)
		elif cx < RW_END + 900.0 and ci % 2 == 0:
			col = Color(1.0, 0.15, 0.1)
		_light("flush", Vector3(cx, 0.03, z + 0.6), col, 0.0, 0.0, 0.8)
		cx -= 15.0
		ci += 1
	# touchdown zone barrettes
	var tx := RW_THRESH - 30.0
	while tx > RW_THRESH - 900.0:
		for s: float in [-1.0, 1.0]:
			for k in 3:
				_light("flush", Vector3(tx, 0.03, z + s * (4.6 + k * 1.2)), Color(1.0, 0.95, 0.85), 0.0, 0.0, 0.7)
		tx -= 30.0
	# threshold (green) + end (red) rows with wing bars
	var zz := -RW_HALF - 6.0
	while zz <= RW_HALF + 6.0:
		if absf(zz) < RW_HALF or absf(zz) > RW_HALF + 1.5:
			_light("elev", Vector3(RW_THRESH + 1.5, 0, z + zz), Color(0.2, 1.0, 0.35))
			_light("elev", Vector3(RW_END + 0.5, 0, z + zz), Color(1.0, 0.12, 0.08))
		zz += 2.5
	# approach lighting: barrettes, crossbar, red side rows and the "rabbit"
	var ax := RW_START + 6.0
	var bi := 0
	while ax < RW_START + 300.0:
		var w := 4.0
		if bi == 5:
			w = 26.0
		var post := _mesh(AirportModels.approach_bar(w), ground, Vector3(ax, -0.4 if _in_sea(Vector3(ax, 0, z)) else 0.0, z), PI * 0.5)
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var n := int(w / 1.0)
		for k in n + 1:
			var lz := z - w * 0.5 + k * (w / n)
			_light("bar", Vector3(ax, 1.95 + post.position.y, lz), Color(1.0, 0.95, 0.85))
		_light("big", Vector3(ax + 0.5, 2.3 + post.position.y, z), Color(1.0, 1.0, 1.0), 3.0, bi / 10.0, 1.4)
		if bi < 9:
			for s: float in [-1.0, 1.0]:
				for k in 3:
					_light("bar", Vector3(ax, 1.0, z + s * (5.0 + k * 1.2)), Color(1.0, 0.1, 0.08), 0.0, 0.0, 0.8)
		ax += 30.0
		bi += 1
	# PAPI on the terminal side of the touchdown zone
	for k in 4:
		var pz := z - RW_HALF - 8.0 - k * 4.0
		var px := RW_THRESH - 150.0
		_mesh(AirportModels.papi_unit(), ground, Vector3(px, 0, pz), PI * 0.5)
		_light("big", Vector3(px + 0.7, 0.85, pz), Color(1.0, 0.1, 0.08) if k < 2 else Color(1.0, 1.0, 1.0), 0.0, 0.0, 0.9)
	# distance remaining signs along the north edge
	var dist := 9
	var sx := RW_THRESH - 200.0
	while sx > RW_END + 100.0 and dist > 0:
		_mesh(AirportModels.sign([[str(dist), "dist"]], lit), ground, Vector3(sx, 0, z - RW_HALF - 9.0), PI * 0.5)
		sx -= 150.0
		dist -= 1
	# windsocks
	for wp: Vector3 in [Vector3(RW_THRESH - 120.0, 0, z + RW_HALF + 22.0), Vector3(RW_END + 300.0, 0, z - RW_HALF - 16.0)]:
		if _in_sea(wp, 6.0):
			wp.z = z - RW_HALF - 16.0
		_mesh(AirportModels.windsock_pole(), ground, wp)
		var sock := _mesh(AirportModels.windsock_sock(), ground, wp + Vector3(0, 4.85, 0))
		_windsocks.append(sock)
	# ILS localizer beyond the far end, glide slope antenna near the touchdown zone
	_mesh(AirportModels.ils_array(), ground, Vector3(RW_END - 120.0, 0, z), PI * 0.5)
	_mesh(AirportModels.sign([["ILS", "dist"]], lit), ground, Vector3(RW_THRESH - 280.0, 0, z - RW_HALF - 14.0), PI * 0.5)


# ---------------------------------------------------------------- taxiways

func _taxi_points(path: Array) -> Array:
	var out: Array = []
	for p in path:
		if p.surface == "taxi":
			out.append(p)
	return out


func _taxiways() -> void:
	var dep_t := _taxi_points(_dep_path)
	var arr_t := _taxi_points(_arr_path)
	# extend the arrival exit a little back onto the runway and the departure lead-on
	for pts in [dep_t, arr_t]:
		_ribbon(_shoulder, pts, -TAXI_W * 0.5 - 4.5, TAXI_W * 0.5 + 4.5, Color(_col_shoulder(), C_SHOULDER), 0.014)
		_ribbon(_pave, pts, -TAXI_W * 0.5, TAXI_W * 0.5, Color(_col_taxi(), C_TAXI), 0.025)
		for p in pts:
			_mark_paved(p.pos, TAXI_W * 0.5 + 1.0)
	# parallel taxiway A between the two taxiways
	var ax0 := _arr_t_x(arr_t) - TAXI_W * 0.5
	var ax1 := -36.0 + TAXI_W * 0.5 + 6.0
	var a_rect := Rect2(ax0, TWY_A_Z - TAXI_W * 0.5, ax1 - ax0, TAXI_W)
	_rect_pave(a_rect, _col_taxi(), C_TAXI, 0.024, 4.5)
	var X := Vector3(1, 0, 0)
	_paint.rect(Vector3((ax0 + ax1) * 0.5, 0, TWY_A_Z), X, ax1 - ax0, 0.3, Color(YELLOW, C_PAINT), 0.045)
	# junction fillets on taxiway A
	for jx: float in [-36.0, _arr_t_x(arr_t)]:
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var c := Vector3(jx + sx * (TAXI_W * 0.5 + 2.0), 0, TWY_A_Z + sz * (TAXI_W * 0.5 + 2.0))
				_pave.rect(c, Vector3(1, 0, 1), 6.0, 6.0, Color(_col_taxi(), C_TAXI), 0.0245)
	# taxiway A lights + edge lines
	var lx := ax0 + 4.0
	while lx < ax1:
		if absf(lx - (-36.0)) > TAXI_W * 0.5 + 3.0 and absf(lx - _arr_t_x(arr_t)) > TAXI_W * 0.5 + 3.0:
			for s: float in [-1.0, 1.0]:
				_light("elev", Vector3(lx, 0, TWY_A_Z + s * (TAXI_W * 0.5 + 0.7)), Color(0.3, 0.55, 1.7))
				for e: float in [0.0, 0.35]:
					_paint.rect(Vector3(lx, 0, TWY_A_Z + s * (TAXI_W * 0.5 - 0.4 - e)), X, 15.0, 0.15, Color(YELLOW, C_PAINT), 0.045)
		lx += 15.0
	var gx := ax0 + 4.0
	while gx < ax1:
		_light("flush", Vector3(gx, 0.03, TWY_A_Z), Color(0.1, 1.0, 0.3), 0.0, 0.0, 0.7)
		gx += 7.5
	# centrelines, edges and lights along the route taxiways
	for pts in [dep_t, arr_t]:
		_path_line(_paint, pts, 0.0, 0.3, YELLOW, 0.0, 0.0)
		var dist := 0.0
		var cl := 0.0
		var last := Vector3.INF
		for i in pts.size():
			var p: Dictionary = pts[i]
			if last != Vector3.INF:
				var d: float = p.pos.distance_to(last)
				dist += d
				cl += d
			last = p.pos
			var on_rw: bool = absf(p.pos.z - _rw_z) < RW_HALF + 1.0 and p.pos.x < RW_START
			if cl >= 6.0:
				cl = 0.0
				var gc := Color(0.1, 1.0, 0.3)
				if on_rw and int(dist / 6.0) % 2 == 0:
					gc = Color(1.0, 0.8, 0.1)
				_light("flush", p.pos + Vector3(0, 0.03, 0), gc, 0.0, 0.0, 0.7)
			if dist >= 12.0:
				dist = 0.0
				var side := _side(p.yaw)
				for s: float in [-1.0, 1.0]:
					var lp: Vector3 = p.pos + side * s * (TAXI_W * 0.5 + 0.7)
					if not _in_rect(lp, -1.0) and not _taxi_overlap(lp, pts):
						_light("elev", lp, Color(0.3, 0.55, 1.7))
		# edge double lines where the ribbon borders grass
		_edge_lines(pts)
	_hold_short(dep_t, true)
	_hold_short(arr_t, false)
	# location + direction signs at taxiway A crossings
	_sign_at(dep_t, TWY_A_Z - 15.0, [["A", "loc"], ["<A", "dir"]], 1.0)
	_sign_at(dep_t, TWY_A_Z - 15.0, [["A>", "dir"]], -1.0)
	_sign_at(arr_t, TWY_A_Z + 15.0, [["B", "loc"], ["A>", "dir"]], 1.0)
	_sign_at(arr_t, TWY_A_Z + 15.0, [["<A", "dir"]], -1.0)
	_sign_at(arr_t, TWY_A_Z - 18.0, [["B", "loc"], ["APRON", "dir"]], 1.0)
	# painted taxiway designators
	_paint_box_text(dep_t, TWY_A_Z - 13.0, "A", true)
	_paint_box_text(arr_t, TWY_A_Z + 13.0, "B", true)


func _arr_t_x(arr_t: Array) -> float:
	# x of the straight north-south part of the arrival taxiway
	return arr_t[int(arr_t.size() * 0.5)].pos.x if arr_t.size() > 0 else -491.0


func _in_apron(p: Vector3, margin := 0.0) -> bool:
	for r in _aprons:
		if (r as Rect2).grow(margin).has_point(Vector2(p.x, p.z)):
			return true
	return false


func _in_rect(p: Vector3, margin := 0.0) -> bool:
	for r in _rects:
		if (r as Rect2).grow(margin).has_point(Vector2(p.x, p.z)):
			return true
	return false


func _taxi_overlap(p: Vector3, own: Array) -> bool:
	# is p inside another taxiway (taxiway A)?
	return absf(p.z - TWY_A_Z) < TAXI_W * 0.5 + 0.5 and p.x < -36.0 + TAXI_W * 0.5 + 6.0


func _edge_lines(pts: Array) -> void:
	for s: float in [-1.0, 1.0]:
		for e: float in [0.0, 0.35]:
			var off: float = s * (TAXI_W * 0.5 - 0.4 - e)
			var last := Vector3.INF
			for i in range(0, pts.size()):
				var p: Dictionary = pts[i]
				var pos: Vector3 = p.pos + _side(p.yaw) * off
				var ok := not _in_rect(pos, 0.5) and not _taxi_overlap(pos, pts)
				if last != Vector3.INF and ok:
					var seg := pos - last
					if seg.length() > 0.001:
						_paint.rect((pos + last) * 0.5, seg, seg.length() + 0.02, 0.15, Color(YELLOW, C_PAINT), 0.045)
				last = pos if ok else Vector3.INF


## Index of the first path point whose z passes the given value.
func _at_z(pts: Array, z: float) -> int:
	for i in range(1, pts.size()):
		var a: float = pts[i - 1].pos.z
		var b: float = pts[i].pos.z
		if (a - z) * (b - z) <= 0.0 and absf(pts[i].pos.x - pts[int(pts.size() / 2)].pos.x) < 2.0:
			return i
	return -1


func _hold_short(pts: Array, departure: bool) -> void:
	var hz := _rw_z - 37.0
	var i := _at_z(pts, hz)
	if i < 0:
		return
	var p: Dictionary = pts[i]
	var travel := _fwd(p.yaw)
	var to_rw := Vector3(0, 0, signf(_rw_z - p.pos.z))
	var side := _side(p.yaw)
	var c: Vector3 = p.pos
	# two solid lines on the taxiway side, two dashed on the runway side
	for k in 4:
		var off := (k - 1.5) * 0.6
		var lc := c + to_rw * off
		if k < 2:
			_paint.rect(lc, side, TAXI_W - 1.0, 0.3, Color(YELLOW, C_PAINT), 0.046)
		else:
			var w := -TAXI_W * 0.5 + 0.5
			while w < TAXI_W * 0.5 - 0.5:
				_paint.rect(lc + side * (w + 0.5), side, 1.0, 0.3, Color(YELLOW, C_PAINT), 0.046)
				w += 2.0
	# painted mandatory instruction boxes before the line
	for s: float in [-1.0, 1.0]:
		var bc := c - to_rw * 5.0 + side * s * 4.6
		_paint.rect(bc, to_rw, 3.0, 5.0, Color(PRED, C_PAINT), 0.046)
		_paint_text(_paint2, "27-9", bc, to_rw, 0.42, PWHITE, 0.05)
	# stop bar (unlit: we are cleared) + runway guard lights (wig-wag)
	var w2 := -TAXI_W * 0.5 + 1.0
	while w2 <= TAXI_W * 0.5 - 1.0:
		_light("flush", c + to_rw * 1.5 + side * w2 + Vector3(0, 0.03, 0), Color(1.0, 0.1, 0.05), 0.0, 0.0, 0.15)
		w2 += 1.5
	for s: float in [-1.0, 1.0]:
		var gp := c + to_rw * 1.0 + side * s * (TAXI_W * 0.5 + 2.2)
		_light("big", gp + Vector3(0, 0.6, 0) - travel * 0.3, Color(1.0, 0.75, 0.05), 2.0, 0.0, 1.0)
		_light("big", gp + Vector3(0, 0.6, 0) + travel * 0.3, Color(1.0, 0.75, 0.05), 2.0, 0.5, 1.0)
		_mesh(AirportModels.light_stalk(), ground, gp, 0.0, false).scale = Vector3(1.4, 1.6, 1.4)
		var sp := c - to_rw * 1.5 + side * s * (TAXI_W * 0.5 + 3.4)
		var sign_parts := [["A", "loc"], ["27-9", "mand"]] if departure else [["27-9", "mand"], ["B", "loc"]]
		_mesh(AirportModels.sign(sign_parts, lit), ground, sp, _face(-to_rw) + PI)


func _sign_at(pts: Array, z: float, parts: Array, s: float, near_gate := false) -> void:
	var i := _at_z(pts, z)
	if near_gate:
		i = mini(60, pts.size() - 1)
	if i < 0:
		return
	var p: Dictionary = pts[i]
	var travel := _fwd(p.yaw)
	var pos: Vector3 = p.pos + _side(p.yaw) * s * (TAXI_W * 0.5 + 3.2)
	if _in_rect(pos, 0.5) and not near_gate:
		return
	_mesh(AirportModels.sign(parts, lit), ground, pos, _face(travel) + PI)


func _paint_box_text(pts: Array, z: float, text: String, loc: bool) -> void:
	var i := _at_z(pts, z)
	if i < 0:
		return
	var p: Dictionary = pts[i]
	var travel := _fwd(p.yaw)
	var side := _side(p.yaw)
	for s: float in [-1.0, 1.0]:
		var c: Vector3 = p.pos + side * s * 4.2
		_paint.rect(c, travel, 3.6, 3.0, Color(YELLOW, C_PAINT), 0.046)
		_paint2.rect(c, travel, 3.0, 2.4, Color(PBLACK, C_PAINT), 0.05)
		_paint_text(_paint2, text, c, travel, 0.4, YELLOW, 0.054)


# ---------------------------------------------------------------- gates

func _gate(xf: Transform3D, departure: bool) -> void:
	var g := Node3D.new()
	g.transform = xf
	ground.add_child(g)
	var stand := "B12" if departure else "C4"
	var term_z := -_hull - TERM_GAP + 0.4
	# apron
	var x0 := -48.0 if departure else -140.0
	var x1 := 195.0 if departure else 95.0
	var z1 := 24.0 if departure else 8.0
	var a0 := xf * Vector3(x0, 0, term_z - 0.5)
	var a1 := xf * Vector3(x1, 0, z1)
	var ar := Rect2(Vector2(minf(a0.x, a1.x), minf(a0.z, a1.z)), Vector2(absf(a1.x - a0.x), absf(a1.z - a0.z)))
	_rect_pave(ar, _col_apron(), C_APRON, 0.02, 3.0)
	_aprons.append(ar)
	var b0 := xf * Vector3(x0, 0, term_z - 26.0)
	var b1 := xf * Vector3(x1, 0, term_z)
	_blocked.append(Rect2(Vector2(minf(b0.x, b1.x), minf(b0.z, b1.z)), Vector2(absf(b1.x - b0.x), absf(b1.z - b0.z))))
	# terminal facade (segments of 24 m)
	var lc := _palette_logo()
	var sx := x0 + 12.0
	var seg := 0
	while sx < x1 - 6.0:
		_mesh(AirportModels.terminal_segment(theme, night, seg % 3), g, Vector3(sx, 0, term_z), 0.0)
		sx += 24.0
		seg += 1
	var code: String = str(Game.level().get("from" if departure else "to", "AMS")) if Game else "AMS"
	_mesh(AirportModels.roof_letters(code, lc, lit), g, Vector3(-20.0 if departure else 10.0, 9.5, term_z - 4.0), 0.0)
	_mesh(AirportModels.roof_letters("OVERBOOKED" if departure else "WELCOME", Color("f2f3f0"), lit), g, Vector3(60.0 if departure else -60.0, 9.5, term_z - 4.0), 0.0)
	# jet bridge
	var bridge := _jet_bridge(g, departure)
	# stand markings
	_stand_marks(g, xf, stand, departure)
	# nose-in neighbours along the terminal
	var nb: Array = [[48.0, true], [102.0, false], [150.0, false], [-80.0, false]] if departure else [[52.0, false], [-62.0, false], [-110.0, true]]
	var li := 0 if departure else 3
	for n in nb:
		var nx: float = n[0]
		var wide: bool = n[1]
		var L := 54.0 if wide else 31.0
		var pz := term_z + 2.5 + L * 0.5
		var liv: Dictionary = AirportModels.LIVERIES[(li + int(absf(nx))) % AirportModels.LIVERIES.size()]
		li += 1
		_mesh(AirportModels.airliner(liv, wide, night), g, Vector3(nx, 0, pz), 0.0)
		# lead-in line from the taxilane + stop bar
		var r := 14.0
		var pts: Array = []
		for k in 13:
			var a := PI * 0.5 + k / 12.0 * PI * 0.5
			pts.append(Vector3(nx + r + cos(a) * r, 0, -r + sin(a) * r))
		for k in range(1, pts.size()):
			var pa: Vector3 = xf * pts[k - 1]
			var pb: Vector3 = xf * pts[k]
			_paint.rect((pa + pb) * 0.5, pb - pa, pa.distance_to(pb) + 0.05, 0.3, Color(YELLOW, C_PAINT), 0.045)
		var lead_a: Vector3 = xf * Vector3(nx, 0, -r)
		var lead_b: Vector3 = xf * Vector3(nx, 0, term_z + 2.0)
		_paint.rect((lead_a + lead_b) * 0.5, lead_b - lead_a, lead_a.distance_to(lead_b), 0.3, Color(YELLOW, C_PAINT), 0.045)
		_paint.rect(xf * Vector3(nx, 0, term_z + 5.0), xf.basis * Vector3(1, 0, 0), 3.0, 0.4, Color(YELLOW, C_PAINT), 0.045)
		# a jet bridge to each neighbour (static, docked) + a cart train / belt loader
		var nbr := _mesh(AirportModels.jb_rotunda(theme, night), g, Vector3(nx - (12.0 if wide else 10.0), GEAR_HEIGHT, term_z + 4.5))
		_mesh(AirportModels.jb_outer(night), g, nbr.position, 1.1)
		_mesh(AirportModels.belt_loader(lit), g, Vector3(nx + (4.0 if wide else 3.2), 0, pz + L * 0.28), -PI * 0.5)
		_mesh(AirportModels.bag_tug(Color("2f6fd0"), lit), g, Vector3(nx + 9.0, 0, pz + L * 0.2), PI)
		for k in 3:
			_mesh(AirportModels.bag_cart(k + li), g, Vector3(nx + 9.0, 0, pz + L * 0.2 + 3.0 + k * 3.0), PI)
	# taxilane centreline along the terminal + pushback release mark
	var tl0: Vector3 = xf * Vector3(x0 + 4.0, 0, 0)
	var tl1: Vector3 = xf * Vector3(x1 - 4.0, 0, 0)
	_paint.rect((tl0 + tl1) * 0.5, tl1 - tl0, tl0.distance_to(tl1), 0.3, Color(YELLOW, C_PAINT), 0.044)
	# floodlight masts (+ light pools on the ground)
	for mx: float in [_nose_x - 12.0, _tail_x + 14.0]:
		var mp := Vector3(mx, 0, term_z + 3.0)
		_mesh(AirportModels.mast(lit), g, mp)
		var wp: Vector3 = xf * Vector3(mx, 0, -2.0)
		_pools.append(Vector4(wp.x, wp.z, 30.0, 1.0))
	# warm apron floodlight that also lights crew and vehicles at night
	if lit:
		for lp: Vector3 in [Vector3(_nose_x + 2.0, 7.0, 5.0), Vector3(_tail_x - 4.0, 7.0, -7.0)]:
			var ol := OmniLight3D.new()
			ol.light_color = Color("ffd9a0")
			ol.light_energy = 1.4 if night else 0.6
			ol.omni_range = 18.0
			ol.omni_attenuation = 1.2
			ol.position = lp
			g.add_child(ol)
	var dp: Vector3 = xf * Vector3(_door_x, 0, -_hull - 4.0)
	_pools.append(Vector4(dp.x, dp.z, 12.0, 0.8))
	_frontage(g, x0, x1, term_z)
	# services and crew
	if departure:
		_dep_services(g)
	else:
		_arr_services(g)
	gates.append({"node": g, "bridge": bridge.root, "departure": departure, "jb": bridge})


## Planters, trees and benches along the terminal frontage (far side).
func _frontage(g: Node3D, x0: float, x1: float, term_z: float) -> void:
	var z := term_z + 2.6
	var x := x0 + 8.0
	var k := 0
	var snowy := theme == "winter"
	while x < x1 - 6.0:
		if absf(x - _door_x) > 7.0:
			var pl := Vox.cached("ap_planter_%s" % theme, func():
				var v := Vox.new()
				var rim := Color("d9d4c8") if theme != "winter" else Color("6a5444")
				v.box(0, 0, 0, 14, 4, 6, rim)
				v.box(1, 3, 1, 13, 4, 5, Color("5a3e2a"))
				for i in 10:
					var c := Color("ff7ab0") if i % 3 == 0 else (Color("f7d84a") if i % 3 == 1 else Color("3f8a3a"))
					if theme == "winter":
						c = Color("eef4fb")
					v.put(1 + i, 4, 1 + (i * 7) % 4, c)
				return v.build(AirportModels.V))
			_mesh(pl, g, Vector3(x, 0, z))
			var kind := "palm" if theme == "tropical" else ("pine" if snowy else "oak")
			_mesh(AirportModels.tree(kind, k % 3, snowy), g, Vector3(x, 0.45, z), k * 1.3).scale = Vector3.ONE * (0.75 if kind != "palm" else 0.85)
		# parked ground equipment in white boxes between the planters
		var ex := x + 6.0
		if absf(ex - _door_x) > 8.0 and ex < x1 - 6.0:
			var ep := Vector3(ex, 0, z - 0.4)
			for sgn: float in [-1.0, 1.0]:
				_paint.rect(g.transform * (ep + Vector3(sgn * 2.4, 0, 0)), g.transform.basis * Vector3(0, 0, 1), 4.2, 0.14, Color(PWHITE, C_PAINT), 0.046)
			match k % 4:
				0:
					_mesh(AirportModels.uld_dolly(k), g, ep, PI * 0.5)
				1:
					_mesh(AirportModels.bag_tug(Color("2f6fd0") if k % 2 else Color("e8433f"), lit), g, ep, PI * 0.5)
				2:
					_mesh(AirportModels.gpu(), g, ep, PI * 0.5)
				3:
					_mesh(AirportModels.bag_cart(k), g, ep, PI * 0.5)
		x += 12.0
		k += 1


func _palette_logo() -> Color:
	match theme:
		"tropical":
			return Color("ff8f6b")
		"winter":
			return Color("c8a46a")
	return Color("e8433f")


## Jet bridge with a rotunda; the tunnel swings and telescopes.
func _jet_bridge(g: Node3D, departure: bool) -> Dictionary:
	var root := Node3D.new()
	root.position = Vector3(_door_x, GEAR_HEIGHT - 0.02, -_hull - 12.0)
	g.add_child(root)
	_mesh(AirportModels.jb_rotunda(theme, night), root, Vector3.ZERO)
	var swing := Node3D.new()
	root.add_child(swing)
	_mesh(AirportModels.jb_outer(night), swing, Vector3.ZERO)
	var inner := Node3D.new()
	swing.add_child(inner)
	_mesh(AirportModels.jb_inner(night), inner, Vector3.ZERO)
	# the door end of the inner mesh is 11.25 m from the rotunda axis
	var jb := {"root": root, "swing": swing, "inner": inner, "ext": (-_hull - 0.25) - root.position.z - 11.25, "out": true}
	_set_bridge(jb, departure, false)
	return jb


func _set_bridge(jb: Dictionary, out: bool, animate := true) -> void:
	jb.out = out
	var rot := 0.0 if out else -1.57
	var z: float = jb.ext if out else jb.ext - 2.6
	var swing: Node3D = jb.swing
	var inner: Node3D = jb.inner
	if not animate or not is_inside_tree():
		swing.rotation.y = rot
		inner.position.z = z
		return
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if out:
		tw.tween_property(swing, "rotation:y", rot, 3.0)
		tw.tween_property(inner, "position:z", z, 1.5)
	else:
		tw.tween_property(inner, "position:z", z, 1.2)
		tw.tween_property(swing, "rotation:y", rot, 3.0)


func _stand_marks(g: Node3D, xf: Transform3D, stand: String, departure: bool) -> void:
	var X := xf.basis * Vector3(1, 0, 0)
	var Z := xf.basis * Vector3(0, 0, 1)
	var P := func(x: float, z: float) -> Vector3: return xf * Vector3(x, 0, z)
	# lead-in line under the fuselage (+ beyond the tail toward the taxilane)
	# stop bar at the nose wheel + aircraft type
	var nx := _nose_x + 2.3
	_paint.rect(P.call(nx, 0.0), Z, 3.4, 0.4, Color(YELLOW, C_PAINT), 0.046)
	_paint.rect(P.call(nx, _hull + 0.6), Z, 1.6, 0.3, Color(YELLOW, C_PAINT), 0.046)
	_paint_text(_paint, _type_label(), P.call(nx, _hull + 2.3), -Z, 0.3, YELLOW)
	# stand number box on the near side
	var sc: Vector3 = P.call(_nose_x + 8.5, _hull + 2.4)
	_paint.rect(sc, X, 5.0, 2.6, Color(YELLOW, C_PAINT), 0.046)
	_paint2.rect(sc, X, 4.5, 2.1, Color(PBLACK, C_PAINT), 0.05)
	_paint_text(_paint2, stand, sc, -Z, 0.32, YELLOW, 0.054)
	# equipment restraint lines (red), dashed, both sides
	for zl: float in [_span + 2.2, -_span - 1.2]:
		var x := _nose_x - 7.0
		while x < _tail_x + 6.0:
			_paint.rect(P.call(x + 0.9, zl), X, 1.8, 0.25, Color(PRED, C_PAINT), 0.046)
			x += 2.8
	_paint_text(_paint, "ERA", P.call(_tail_x + 2.5, _span + 3.3), -Z, 0.28, PRED)
	# no-parking hatch under the jet bridge drive
	var hc: Vector3 = P.call(_door_x, -_hull - 5.2)
	for s: float in [-1.0, 1.0]:
		_paint.rect(hc + X * s * 3.0, Z, 6.0, 0.2, Color(PRED, C_PAINT), 0.046)
		_paint.rect(hc + Z * s * 3.0, X, 6.0, 0.2, Color(PRED, C_PAINT), 0.046)
	for k in range(-4, 5):
		var a: Vector3 = hc + X * (k * 0.75)
		_paint.rect(a, X + Z, 3.6, 0.16, Color(PRED, C_PAINT), 0.046)
	# service road between the bridge and the terminal
	var r0 := -_span - 1.9
	var r1 := r0 - 3.4
	var xs := _nose_x - 30.0
	var xe := _tail_x + 30.0
	for zl: float in [r0, r1]:
		_paint.rect(P.call((xs + xe) * 0.5, zl), X, xe - xs, 0.18, Color(PWHITE, C_PAINT), 0.046)
	var x2 := xs
	while x2 < xe:
		_paint.rect(P.call(x2, (r0 + r1) * 0.5), X, 1.6, 0.14, Color(PWHITE, C_PAINT), 0.046)
		x2 += 3.6
	# zebra crossing from the terminal to the stairs
	for k in 6:
		_paint.rect(P.call(_tail_x - 6.0 + k * 0.9, (r0 + r1) * 0.5), Z, 3.2, 0.45, Color(PWHITE, C_PAINT), 0.047)
	# equipment parking boxes near side
	for k in 3:
		var bc: Vector3 = P.call(_wing_x + 8.0 + k * 5.0, _span + 5.0)
		for s: float in [-1.0, 1.0]:
			_paint.rect(bc + X * s * 2.0, Z, 3.2, 0.14, Color(PWHITE, C_PAINT), 0.046)
		_paint.rect(bc - Z * 1.6, X, 4.0, 0.14, Color(PWHITE, C_PAINT), 0.046)
	# pushback release point
	if departure:
		var pb: Vector3 = P.call(_nose_x + 14.6 + 2.3, 0.0)
		_paint.rect(pb, Z, 3.0, 0.3, Color(PWHITE, C_PAINT), 0.046)
		_paint_text(_paint, "PB", pb + Z * 2.6, -Z, 0.25, PWHITE)
	# arrow marks on the service road
	for ax: float in [_nose_x - 10.0, _tail_x + 10.0]:
		_paint_text(_paint, ">", P.call(ax, (r0 + r1) * 0.5), Z, 0.3, PWHITE)


func _type_label() -> String:
	var key: String = str(Game.level().get("plane", "a320")) if Game else "a320"
	return {"regional": "E175", "a320": "A320", "a320biz": "A320", "a321": "A321", "bizjet": "G650", "prop": "AT72"}.get(key, "A320")


func _add_crew(parent: Node3D, pos: Vector3, yaw: float, mode: String, variant: int, wands := false) -> Rig:
	var r := Rig.new()
	r.setup(AirportModels.crew_look(variant))
	r.process_priority = -10   # Rig animates head/bob first, then _animate poses the arms
	r.position = pos
	r.rotation.y = yaw
	parent.add_child(r)
	if wands:
		for arm: Node3D in [r.arm_l, r.arm_r]:
			var w := MeshInstance3D.new()
			w.mesh = AirportModels.wand()
			w.position = Vector3(0, -4 * Models.S, 0)
			(arm as Node3D).add_child(w)
	if lit:
		var tape := MeshInstance3D.new()
		tape.mesh = Vox.cached("ap_tape", func():
			var v := Vox.new()
			v.box(0, 1, -1, 6, 2, 0, Color("e8eef4"), 1.4).box(0, 1, 4, 6, 2, 5, Color("e8eef4"), 1.4)
			return v.build(Models.S, Vector3(3, 0, 2), 0.0))
		r.torso.add_child(tape)
	_crew.append({"rig": r, "mode": mode, "t": _rng.randf() * 10.0})
	return r


func _dep_services(g: Node3D) -> void:
	# Tall vehicles go on the far side (behind the cut-away cabin) or well away
	# on the near side, so they never hide the cabin interior.
	var near := _hull
	# catering truck at the rear door on the far side, box raised to the floor
	var cat := Node3D.new()
	cat.position = Vector3(_tail_x - 6.6, 0, -near - 3.0)
	g.add_child(cat)
	_mesh(AirportModels.catering_base(lit), cat, Vector3.ZERO)
	var sc := _mesh(AirportModels.scissor(), cat, Vector3(0, 0.95, -0.6))
	sc.scale = Vector3(1, GEAR_HEIGHT - 1.0, 1)
	_mesh(AirportModels.catering_box(), cat, Vector3(0, GEAR_HEIGHT - 0.05, -0.6))
	_leavers.append({"node": cat, "p1": Vector3(0, 0, -6.0), "p2": Vector3(-9.0, 0, -9.5), "delay": 0.0})
	# belt loader at the aft hold (high end of the belt at the fuselage)
	var bl := _mesh(AirportModels.belt_loader(lit), g, Vector3(_tail_x - 9.0, 0, near + 0.3), PI)
	_leavers.append({"node": bl, "p1": Vector3(0, 0, 5.0), "p2": Vector3(5.0, 0, 8.0), "delay": 0.6})
	var bt := _mesh(AirportModels.bag_tug(Color("2f6fd0"), lit), g, Vector3(_tail_x - 1.0, 0, near + 2.0), -PI * 0.5)
	_leavers.append({"node": bt, "p1": Vector3(6.0, 0, 0.0), "p2": Vector3(10.0, 0, 6.0), "delay": 1.0})
	for k in 2:
		var cart := _mesh(AirportModels.bag_cart(k + 2), g, Vector3(_tail_x - 4.0 - k * 2.9, 0, near + 2.0), -PI * 0.5)
		_leavers.append({"node": cart, "p1": Vector3(6.0, 0, 0.0), "p2": Vector3(10.0, 0, 6.0), "delay": 1.0})
	# fuel truck ahead of the near wing, hose up to the wing
	var ft := _mesh(AirportModels.fuel_truck(lit), g, Vector3(_wing_x - 6.0, 0, near + 6.6), PI * 0.5)
	_leavers.append({"node": ft, "p1": Vector3(-8.0, 0, 0.0), "p2": Vector3(-10.0, 0, 8.0), "delay": 0.4})
	var hose := _hose(Vector3(_wing_x - 2.0, 0.35, near + 5.5), Vector3(_wing_x + 1.2, 1.85, near + 3.6))
	g.add_child(hose)
	_leavers.append({"node": hose, "hide": true, "delay": 0.0})
	# GPU at the nose with its cable
	var gp := _mesh(AirportModels.gpu(), g, Vector3(_nose_x + 4.8, 0, near + 1.7), PI * 0.5)
	_leavers.append({"node": gp, "p1": Vector3(0, 0, 3.0), "p2": Vector3(-3.0, 0, 6.0), "delay": 0.3})
	# cones + chocks
	for cp: Vector3 in [Vector3(_nose_x - 1.2, 0, 0.4), Vector3(_wing_x + 4.0, 0, _span + 0.6), Vector3(_wing_x + 4.0, 0, -_span - 0.6), Vector3(_tail_x + 1.0, 0, 0.0), Vector3(_door_x - 1.5, 0, near + 1.2)]:
		var cn := _mesh(AirportModels.cone(), g, cp)
		_leavers.append({"node": cn, "hide": true, "delay": 2.0})
	for chx: float in [_nose_x + 2.3, _wing_x + 1.5]:
		var ch := _mesh(AirportModels.chocks(), g, Vector3(chx, 0, 1.1), PI * 0.5)
		_leavers.append({"node": ch, "hide": true, "delay": 0.0})
	# ground crew
	_add_crew(g, Vector3(_nose_x + 1.4, 0, near + 1.2), PI, "headset", 0)
	_add_crew(g, Vector3(_tail_x - 7.6, 0, near + 1.5), PI * 0.6, "load", 1)
	_add_crew(g, Vector3(_wing_x - 3.0, 0, near + 1.6), PI * 1.1, "wave", 2)
	_add_crew(g, Vector3(_tail_x - 3.6, 0, -near - 7.5), 0.4, "idle", 3)
	_add_crew(g, Vector3(_door_x + 2.5, 0, -near - 7.0), -0.3, "wave", 5)
	# parked equipment beyond the restraint lines
	_mesh(AirportModels.uld_dolly(1), g, Vector3(_wing_x + 13.0, 0, _span + 5.4))
	_mesh(AirportModels.uld_dolly(2), g, Vector3(_wing_x + 15.2, 0, _span + 5.4))
	_mesh(AirportModels.barrier(Color("e8433f")), g, Vector3(_nose_x - 6.0, 0, -_span - 0.6), 0.0)
	_mesh(AirportModels.stairs_truck(lit), g, Vector3(_nose_x - 9.0, 0, -_span - 3.6), -PI * 0.5)
	if theme == "winter":
		var de := _mesh(AirportModels.deicer(lit), g, Vector3(_tail_x + 11.0, 0, -_span - 3.4), PI * 0.5)
		var spray := _spray(Color(1.0, 0.6, 0.2, 0.5))
		spray.position = Vector3(0, 6.5, -4.0)
		de.add_child(spray)
		_mesh(AirportModels.snowplough(lit), g, Vector3(_tail_x + 24.0, 0, _span + 8.0), -PI * 0.5)
	# baggage trains + a follow-me driving the service road behind the stand
	var r0 := -_span - 1.9
	_bag_train_loop(g, Vector3(_nose_x - 45.0, 0, r0 - 0.85), Vector3(_tail_x + 60.0, 0, r0 - 2.55), 0.0, Color("2f6fd0"))
	_bag_train_loop(g, Vector3(_nose_x - 45.0, 0, r0 - 0.85), Vector3(_tail_x + 60.0, 0, r0 - 2.55), 0.45, Color("e8433f"))
	# a bus waiting by the terminal
	_mesh(AirportModels.bus(lit), g, Vector3(_tail_x + 22.0, 0, -_span - 6.0), -PI * 0.5)


func _arr_services(g: Node3D) -> void:
	var near := _hull
	# marshaller guiding us in, wing walkers, waiting equipment
	_add_crew(g, Vector3(_nose_x + 0.4, 0, near + 1.3), -PI * 0.5, "marshal", 0, true)
	_add_crew(g, Vector3(_tail_x - 5.0, 0, near + 1.5), PI, "wave", 3)
	_add_crew(g, Vector3(_wing_x - 4.0, 0, near + 1.8), PI * 0.9, "idle", 1)
	_mesh(AirportModels.gpu(), g, Vector3(_nose_x + 4.8, 0, near + 1.7), PI * 0.5)
	for cp2: Vector3 in [Vector3(_door_x - 1.0, 0, near + 1.4), Vector3(_tail_x - 2.0, 0, near + 1.2)]:
		_mesh(AirportModels.cone(), g, cp2)
	var r0 := -_span - 1.9
	_bag_train_loop(g, Vector3(_nose_x - 45.0, 0, r0 - 0.85), Vector3(_tail_x + 60.0, 0, r0 - 2.55), 0.2, Color("3fa37a"))
	_add_crew(g, Vector3(_door_x + 3.0, 0, -near - 6.0), 0.3, "wave", 5)
	_mesh(AirportModels.belt_loader(lit), g, Vector3(_tail_x - 9.5, 0, near + 12.0), PI)
	_mesh(AirportModels.bag_tug(Color("e8433f"), lit), g, Vector3(_tail_x + 2.0, 0, _span + 6.5), PI * 0.5)
	for k in 3:
		_mesh(AirportModels.bag_cart(k + 7), g, Vector3(_tail_x + 5.0 + k * 3.0, 0, _span + 6.5), PI * 0.5)
	_mesh(AirportModels.stairs_truck(lit), g, Vector3(_tail_x - 7.2, 0, -near - 10.0), PI)
	_mesh(AirportModels.gpu(), g, Vector3(_nose_x + 8.0, 0, _span + 5.0))
	_mesh(AirportModels.catering_base(lit), g, Vector3(_door_x + 6.0, 0, _span + 9.0), PI * 0.5)
	for cp: Vector3 in [Vector3(_nose_x - 8.0, 0, -3.0), Vector3(_nose_x - 8.0, 0, 3.0)]:
		_mesh(AirportModels.cone(), g, cp)
	if theme == "winter":
		_mesh(AirportModels.snowplough(lit), g, Vector3(_tail_x + 16.0, 0, -_span - 4.0), PI * 0.5)


func _hose(a: Vector3, b: Vector3) -> Node3D:
	var n := Node3D.new()
	var steps := 8
	for k in steps:
		var t0 := float(k) / steps
		var t1 := float(k + 1) / steps
		var p0 := a.lerp(b, t0) - Vector3(0, sin(t0 * PI) * 0.6, 0)
		var p1 := a.lerp(b, t1) - Vector3(0, sin(t1 * PI) * 0.6, 0)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.1, 0.1, p0.distance_to(p1) + 0.05)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("1a1a1a")
		bm.material = m
		mi.mesh = bm
		mi.position = (p0 + p1) * 0.5
		n.add_child(mi)
		mi.look_at_from_position(mi.position, p1, Vector3.UP)
	return n


func _spray(col: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 60
	p.lifetime = 1.2
	p.direction = Vector3(0, -0.6, -1)
	p.spread = 14.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0, -4.0, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.12, 0.12)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.material = m
	p.mesh = bm
	return p


## A baggage tug + carts driving a rounded-rectangle loop in the gate frame.
func _bag_train_loop(g: Node3D, a: Vector3, b: Vector3, phase: float, col: Color) -> void:
	var pts := PackedVector3Array()
	var r := (b.z - a.z) * 0.5
	var zc := (a.z + b.z) * 0.5
	# along the near lane toward -X, U-turn, back along the far lane
	var x := b.x - r
	while x > a.x + r:
		pts.append(Vector3(x, 0, a.z))
		x -= 1.0
	for k in 13:
		var ang := PI * 0.5 + k / 12.0 * PI
		pts.append(Vector3(a.x + r + cos(ang) * r, 0, zc - sin(ang) * r))
	x = a.x + r
	while x < b.x - r:
		pts.append(Vector3(x, 0, b.z))
		x += 1.0
	for k in 13:
		var ang2 := -PI * 0.5 + k / 12.0 * PI
		pts.append(Vector3(b.x - r + cos(ang2) * r, 0, zc - sin(ang2) * r))
	var head := _mesh(AirportModels.bag_tug(col, lit), g, Vector3.ZERO)
	var carts: Array = []
	for k in 3:
		carts.append(_mesh(AirportModels.bag_cart(k + int(phase * 10.0)), g, Vector3.ZERO))
	var m := _make_mover(pts, true, 3.2)
	m.s = phase * float(m.total)
	m.node = head
	m.trailers = carts
	m.gaps = [2.55, 5.4, 8.25]
	_movers.append(m)


func _make_mover(pts: PackedVector3Array, loop: bool, spd: float) -> Dictionary:
	var cum := PackedFloat32Array()
	var tot := 0.0
	cum.append(0.0)
	for i in range(1, pts.size()):
		tot += pts[i].distance_to(pts[i - 1])
		cum.append(tot)
	if loop:
		tot += pts[pts.size() - 1].distance_to(pts[0])
	return {"pts": pts, "cum": cum, "total": tot, "loop": loop, "speed": spd, "s": 0.0, "node": null, "trailers": [], "gaps": [], "active": true}


## Position + direction along a mover path at arc length s.
func _mover_at(m: Dictionary, s: float) -> Array:
	var pts: PackedVector3Array = m.pts
	var cum: PackedFloat32Array = m.cum
	var total: float = m.total
	if m.loop:
		s = fposmod(s, total)
	else:
		s = clampf(s, 0.0, cum[cum.size() - 1])
	var n := pts.size()
	var lo := 0
	var hi := n - 1
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if cum[mid] <= s:
			lo = mid
		else:
			hi = mid
	var a := pts[lo]
	var b := pts[(lo + 1) % n] if (m.loop or lo + 1 < n) else pts[lo]
	var seg := (cum[lo + 1] if lo + 1 < n else total) - cum[lo]
	var t := clampf((s - cum[lo]) / maxf(seg, 0.001), 0.0, 1.0)
	var d := b - a
	if d.length() < 0.001:
		d = pts[lo] - pts[maxi(0, lo - 1)]
	return [a.lerp(b, t), d.normalized()]


func _place_mover(m: Dictionary) -> void:
	var head: Node3D = m.node
	var r := _mover_at(m, m.s)
	head.position = r[0]
	head.rotation.y = _face(r[1])
	for k in m.trailers.size():
		var tr: Node3D = m.trailers[k]
		var r2 := _mover_at(m, float(m.s) - float(m.gaps[k]))
		tr.position = r2[0]
		tr.rotation.y = _face(r2[1])


# ---------------------------------------------------------------- traffic

func _traffic_planes() -> void:
	# planes holding short on taxiway A while we cross, then rolling on
	var dep_pts := PackedVector3Array()
	var x := -66.0
	while x < -50.0:
		dep_pts.append(Vector3(x, 0, TWY_A_Z))
		x += 1.0
	for k in 13:
		var a := k / 12.0 * PI * 0.5
		dep_pts.append(Vector3(-50.0 + sin(a) * 14.0, 0, TWY_A_Z + 14.0 - cos(a) * 14.0))
	dep_pts.append(Vector3(-36.0, 0, TWY_A_Z + 18.0))
	_add_traffic(dep_pts, AirportModels.LIVERIES[3], "dep", 5)
	var ax := _arr_t_x(_taxi_points(_arr_path))
	var arr_pts := PackedVector3Array()
	x = ax + 25.5
	while x > ax + 14.0:
		arr_pts.append(Vector3(x, 0, TWY_A_Z))
		x -= 1.0
	for k in 13:
		var a2 := k / 12.0 * PI * 0.5
		arr_pts.append(Vector3(ax + 14.0 - sin(a2) * 14.0, 0, TWY_A_Z + 14.0 - cos(a2) * 14.0))
	arr_pts.append(Vector3(ax, 0, TWY_A_Z + 17.0))
	_add_traffic(arr_pts, AirportModels.LIVERIES[1], "arr", 4)


func _add_traffic(pts: PackedVector3Array, liv: Dictionary, route: String, go_seg: int) -> void:
	var tp := Node3D.new()
	ground.add_child(tp)
	_mesh(AirportModels.airliner(liv, false, true), tp, Vector3.ZERO)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.35, 0.25, 0.35)
	var bmat := ShaderMaterial.new()
	bmat.shader = load("res://shaders/airport_light.gdshader")
	bmat.set_shader_parameter("energy", 4.0)
	bm.material = bmat
	var beacon := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = bm
	mm.instance_count = 2
	mm.set_instance_transform(0, Transform3D(Basis(), Vector3(0, 5.15, 0.5)))
	mm.set_instance_transform(1, Transform3D(Basis(), Vector3(0, 0.95, 0.5)))
	for k in 2:
		mm.set_instance_color(k, Color(1.0, 0.1, 0.05))
		mm.set_instance_custom_data(k, Color(k * 0.5, 1.0, 1.0, 0))
	beacon.multimesh = mm
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tp.add_child(beacon)
	var m := _make_mover(pts, false, 0.0)
	m.node = tp
	m.route = route
	m.go_seg = go_seg
	_traffic.append(m)
	_place_mover(m)


func _follow_me_cars() -> void:
	# departure: waits ahead on the taxi route, leads us to the hold-short, peels off
	var dep_t := _taxi_points(_dep_path)
	var dep_pts := PackedVector3Array()
	for p in dep_t:
		dep_pts.append(p.pos)
	var hold_i := _at_z(dep_t, _rw_z - 44.0)
	_follow.append(_new_follow(dep_pts, hold_i, "dep"))
	var arr_t := _taxi_points(_arr_path)
	var arr_pts := PackedVector3Array()
	for p in arr_t:
		arr_pts.append(p.pos)
	for p in _arr_path.slice(_arr_path.size() - 60):
		if p.surface == "apron":
			arr_pts.append(p.pos)
	_follow.append(_new_follow(arr_pts, maxi(0, arr_pts.size() - 70), "arr"))


func _new_follow(pts: PackedVector3Array, peel_i: int, route: String) -> Dictionary:
	var m := _make_mover(pts, false, 0.0)
	var car := _mesh(AirportModels.follow_me(lit), ground, Vector3.ZERO)
	m.node = car
	m.route = route
	m.lead = -_nose_x + 9.0
	m.peel_s = float(m.cum[clampi(peel_i, 0, pts.size() - 1)]) if peel_i >= 0 else float(m.total) - 30.0
	m.s = m.lead + 14.0 if route == "dep" else m.lead + 6.0
	m.state = "wait"
	m.v = 0.0
	_place_mover(m)
	return m


func _tug() -> void:
	tug = MeshInstance3D.new()
	(tug as MeshInstance3D).mesh = AirportModels.pushback_tug(lit)
	add_child(tug)
	_tug_attached = true
	_place_tug()
	# a headset crew member walking with the tug, and a wing walker
	_add_crew(tug, Vector3(1.9, 0, 0.6), PI * 0.5, "walk", 2)
	_wing_walker = _add_crew(self, Vector3(_wing_x + center_x - 1.5, -GEAR_HEIGHT, _hull + 2.0), PI * 0.5, "walk", 4, true)


func _place_tug() -> void:
	# sits under the nose, in plane (world) space while attached
	tug.position = Vector3(-Cabin.NOSE_LEN - 0.4, -GEAR_HEIGHT, 0.6)
	tug.rotation.y = PI * 0.5


func detach_tug() -> void:
	if not _tug_attached:
		return
	_tug_attached = false
	for n in [tug, _wing_walker]:
		var node: Node3D = n
		var xf := ground.global_transform.affine_inverse() * node.global_transform
		node.get_parent().remove_child(node)
		ground.add_child(node)
		node.transform = xf
	# the tug drives off to the side (away from our taxi path), the walker waves
	var p0: Vector3 = tug.position
	var pts := PackedVector3Array()
	for k in 21:
		var t := k / 20.0
		var a := p0
		var b := p0 + Vector3(-7.0, 0, 0)
		var c := p0 + Vector3(-9.0, 0, -12.5)
		pts.append(a.lerp(b, t).lerp(b.lerp(c, t), t))
	var m := _make_mover(pts, false, 3.5)
	m.node = tug
	_movers.append(m)
	for cr in _crew:
		if cr.rig == _wing_walker:
			cr.mode = "marshal_off"


func bridge_visible(departure: bool, on: bool) -> void:
	for g in gates:
		if g.departure == departure:
			if g.has("jb"):
				_set_bridge(g.jb, on, visible)
			else:
				g.bridge.visible = on


# ---------------------------------------------------------------- surroundings

func _surroundings() -> void:
	var z := _rw_z
	# perimeter fence + road on the far (south) side, unless that's the sea
	var fz := z + RW_HALF + 40.0
	var x := RW_START + 140.0
	while x > RW_END - 200.0:
		var fp := Vector3(x, 0, fz)
		if not _in_sea(fp, 4.0):
			_add_scatter(AirportModels.fence(), "fence", _rot_xf(fp, 0.0))
		x -= 4.0
	if theme != "tropical":
		_rect_pave(Rect2(RW_END - 300.0, fz + 6.0, 1900.0, 8.0), Color("4a4d53"), C_TAXI, 0.02, 1.0)
		_paint.rect(Vector3(RW_END + 650.0, 0, fz + 10.0), Vector3(1, 0, 0), 1900.0, 0.2, Color(PWHITE, C_PAINT), 0.045)
		# a road crossing under the approach
		_rect_pave(Rect2(RW_START + 140.0, z - 400.0, 8.0, 800.0), Color("4a4d53"), C_TAXI, 0.019, 1.0)
		_road_traffic(Vector3(RW_START + 142.0, 0, z - 380.0), Vector3(RW_START + 142.0, 0, z + 380.0))
		_road_traffic(Vector3(RW_END + 1500.0, 0, fz + 12.0), Vector3(RW_END - 250.0, 0, fz + 12.0))
	# control tower + hangars + fire station
	var tz := fz + 40.0 if theme != "tropical" else -120.0
	_mesh(AirportModels.control_tower(theme, lit), ground, Vector3(-300.0, 0, tz))
	var hz := fz + 50.0 if theme != "tropical" else -90.0
	var hcol := Color("2f6fd0") if theme != "tropical" else Color("35c4b0")
	_mesh(AirportModels.hangar(hcol, lit, "OVERBOOKED"), ground, Vector3(-520.0, 0, hz), PI if theme != "tropical" else 0.0)
	_mesh(AirportModels.hangar(Color("e8433f"), lit, "MRO"), ground, Vector3(-600.0, 0, hz), PI if theme != "tropical" else 0.0)
	# fuel farm
	for k in 3:
		_mesh(AirportModels.tank(Color("e8e8e2")), ground, Vector3(-200.0 + k * 16.0, 0, -90.0))
	# parking lot + cars behind the terminal
	var pz := -_hull - TERM_GAP - 60.0
	_rect_pave(Rect2(-60.0, pz - 30.0, 180.0, 50.0), Color("4a4d53"), C_TAXI, 0.02)
	var car_cols := [Color("e8433f"), Color("2f6fd0"), Color("f2f3f0"), Color("2a2c31"), Color("8a8f98"), Color("f2c230"), Color("3fa37a")]
	for row in 4:
		for k in 30:
			if _rng.randf() < 0.3:
				continue
			var cp := Vector3(-50.0 + k * 5.5, 0, pz - 22.0 + row * 12.0)
			_add_scatter(AirportModels.car(car_cols[_rng.randi() % car_cols.size()], false), "car%d" % (_rng.randi() % 7), _rot_xf(cp, 0.0 if row % 2 == 0 else PI))
	# trees, buildings and clutter by theme
	_vegetation()
	_ground_clutter()
	if theme == "tropical":
		_beach_life()
	else:
		_city_skyline(fz)


func _road_traffic(a: Vector3, b: Vector3) -> void:
	var pts := PackedVector3Array()
	var n := int(a.distance_to(b) / 4.0)
	for k in n + 1:
		pts.append(a.lerp(b, float(k) / n) + Vector3(0, 0, 0))
	var back := PackedVector3Array()
	for k in range(n, -1, -1):
		var side := (b - a).normalized().cross(Vector3.UP) * 3.0
		back.append(a.lerp(b, float(k) / n) + side)
	pts.append_array(back)
	var cols := [Color("e8433f"), Color("2f6fd0"), Color("f2f3f0"), Color("f2c230"), Color("2a2c31")]
	for k in 4:
		var car := _mesh(AirportModels.car(cols[k % cols.size()], lit), ground, Vector3.ZERO)
		var m := _make_mover(pts, true, 13.0)
		m.s = k * m.total / 4.0
		m.node = car
		_movers.append(m)


func _tree_ok(p: Vector3, margin: float) -> bool:
	for r in _blocked:
		if (r as Rect2).grow(margin).has_point(Vector2(p.x, p.z)):
			return false
	return not _paved(p, margin) and not _in_sea(p, 6.0) and absf(p.z - _rw_z) > RW_HALF + 30.0 \
		and not (p.x > RW_START - 10.0 and absf(p.z - _rw_z) < 18.0)


func _vegetation() -> void:
	var kinds: Array
	match theme:
		"tropical":
			kinds = [["palm", 0], ["palm", 1], ["palm", 2], ["bush", 3]]
		"winter":
			kinds = [["pine", 0], ["pine", 1], ["pine", 2]]
		_:
			kinds = [["oak", 0], ["oak", 1], ["pine", 0], ["bush", 0]]
	var snowy := theme == "winter"
	# rows along the south side of the airfield and clumps between taxiways
	var areas := [Rect2(RW_END - 200.0, _rw_z + RW_HALF + 48.0, 1900.0, 70.0), Rect2(-460.0, -10.0, 400.0, 30.0),
		Rect2(RW_START + 90.0, _rw_z - 70.0, 380.0, 50.0), Rect2(RW_START + 90.0, _rw_z + 22.0, 380.0, 50.0),
		Rect2(RW_START + 30.0, _rw_z - 300.0, 400.0, 230.0), Rect2(RW_START + 30.0, _rw_z + 70.0, 400.0, 200.0),
		Rect2(-480.0, TWY_A_Z + 15.0, 420.0, 12.0)]
	for ar in areas:
		var r: Rect2 = ar
		var count := int(r.get_area() / 900.0)
		for k in mini(count, 45):
			var p := Vector3(r.position.x + _rng.randf() * r.size.x, 0, r.position.y + _rng.randf() * r.size.y)
			if not _tree_ok(p, 6.0):
				continue
			var kv: Array = kinds[_rng.randi() % kinds.size()]
			var s := 0.8 + _rng.randf() * 0.5
			_add_scatter(AirportModels.tree(kv[0], kv[1], snowy), "tree_%s_%d" % [kv[0], kv[1]], _rot_xf(p, _rng.randf() * TAU, s))
	# trees/planters by the terminals
	for gx: float in [-30.0, 40.0, 90.0]:
		var p2 := Vector3(gx, 0, -_hull - TERM_GAP - 2.0)
		var kv2: Array = kinds[0]
		_add_scatter(AirportModels.tree(kv2[0], kv2[1], snowy), "tree_%s_%d" % [kv2[0], kv2[1]], _rot_xf(p2 + Vector3(0, 0, -16.0), 0.0, 0.9))
	# visible greenery near our taxi routes (grass islands)
	for pts in [_taxi_points(_dep_path), _taxi_points(_arr_path)]:
		for i in range(0, pts.size(), 14):
			var p: Dictionary = pts[i]
			for s: float in [-1.0, 1.0]:
				var off: float = TAXI_W * 0.5 + 16.0 + _rng.randf() * 18.0
				var tp: Vector3 = p.pos + _side(p.yaw) * s * off
				if _rng.randf() < 0.35 and _tree_ok(tp, 7.0):
					var kv3: Array = kinds[_rng.randi() % kinds.size()]
					_add_scatter(AirportModels.tree(kv3[0], kv3[1], snowy), "tree_%s_%d" % [kv3[0], kv3[1]], _rot_xf(tp, _rng.randf() * TAU, 0.8 + _rng.randf() * 0.4))


func _ground_clutter() -> void:
	var kinds: Array
	match theme:
		"tropical":
			kinds = [["grass", 0], ["grass", 1], ["flower", 0], ["flower", 1], ["flower", 2], ["grass", 2]]
		"winter":
			kinds = [["snow", 0], ["snow", 1], ["grass", 3], ["stone", 0]]
		_:
			kinds = [["grass", 0], ["grass", 1], ["grass", 2], ["grass", 3], ["flower", 3], ["stone", 0]]
	var routes := [_taxi_points(_dep_path), _taxi_points(_arr_path)]
	for pts in routes:
		for i in range(0, pts.size(), 2):
			var p: Dictionary = pts[i]
			var side := _side(p.yaw)
			var fw := _fwd(p.yaw)
			for k in 7:
				var s := -1.0 if _rng.randf() < 0.5 else 1.0
				var off: float = TAXI_W * 0.5 + 4.8 + _rng.randf() * 14.0
				var cp: Vector3 = p.pos + side * s * off + fw * (_rng.randf() - 0.5) * 2.0
				if _paved(cp, 0.5) or _in_sea(cp, 1.0):
					continue
				var kv: Array = kinds[_rng.randi() % kinds.size()]
				_add_scatter(AirportModels.tuft(kv[0], kv[1]), "tuft_%s_%d" % [kv[0], kv[1]], _rot_xf(cp, _rng.randf() * TAU, 1.0 + _rng.randf() * 0.6))
	# along the runway (seen during the roll and the approach)
	var x := RW_START
	while x > RW_THRESH - 900.0:
		for s: float in [-1.0, 1.0]:
			var cp2 := Vector3(x + _rng.randf() * 4.0, 0, _rw_z + s * (RW_HALF + 8.0 + _rng.randf() * 20.0))
			if not _paved(cp2, 0.5) and not _in_sea(cp2, 1.0):
				var kv2: Array = kinds[_rng.randi() % kinds.size()]
				_add_scatter(AirportModels.tuft(kv2[0], kv2[1]), "tuft_%s_%d" % [kv2[0], kv2[1]], _rot_xf(cp2, _rng.randf() * TAU, 1.3))
		x -= 2.5
	# snowbanks along pavement edges in winter
	if theme == "winter":
		for pts in routes:
			var d := 0.0
			var last := Vector3.INF
			for p in pts:
				if last != Vector3.INF:
					d += p.pos.distance_to(last)
				last = p.pos
				if d < 3.2:
					continue
				d = 0.0
				for s: float in [-1.0, 1.0]:
					var bp: Vector3 = p.pos + _side(p.yaw) * s * (TAXI_W * 0.5 + 2.6)
					if not _in_rect(bp, 1.0) and not _taxi_overlap(bp, pts):
						_add_scatter(AirportModels.snowbank(_rng.randi() % 3), "bank%d" % (_rng.randi() % 3), _rot_xf(bp, (p.yaw as float) + PI * 0.5 + _rng.randf() * 0.2))
		var bx := RW_START
		while bx > RW_THRESH - 700.0:
			for s: float in [-1.0, 1.0]:
				_add_scatter(AirportModels.snowbank(_rng.randi() % 3), "bank%d" % (_rng.randi() % 3), _rot_xf(Vector3(bx, 0, _rw_z + s * (RW_HALF + 4.0)), _rng.randf() * 0.2))
			bx -= 3.4
		# a snowplough working the far end of taxiway A
		var plough := _mesh(AirportModels.snowplough(lit), ground, Vector3.ZERO)
		var pts2 := PackedVector3Array()
		var px := -300.0
		while px < -60.0:
			pts2.append(Vector3(px, 0, TWY_A_Z - 3.0))
			px += 2.0
		px = -60.0
		while px > -300.0:
			pts2.append(Vector3(px, 0, TWY_A_Z + 3.0))
			px -= 2.0
		var m := _make_mover(pts2, true, 6.0)
		m.node = plough
		_movers.append(m)


func _beach_life() -> void:
	var cols := [Color("ff7ab0"), Color("f7d84a"), Color("35c4b0"), Color("ff6a3a")]
	var z := _rw_z + 35.0 - 7.0
	var x := -60.0
	while x > -900.0:
		if _rng.randf() < 0.5:
			_mesh(AirportModels.parasol(cols[_rng.randi() % cols.size()]), ground, Vector3(x, 0, z + _rng.randf() * 4.0), _rng.randf() * TAU)
		if _rng.randf() < 0.5:
			_add_scatter(AirportModels.tree("palm", _rng.randi() % 3, false), "tree_palm_b%d" % (_rng.randi() % 3), _rot_xf(Vector3(x + 5.0, 0, z - 8.0 - _rng.randf() * 4.0), _rng.randf() * TAU, 0.9 + _rng.randf() * 0.3))
		x -= 14.0
	# pastel beach bars along the sand
	var hut_cols := [Color("ff8f6b"), Color("35c4b0"), Color("ffd84a"), Color("c9b3ff")]
	for k in 8:
		var hp := Vector3(-120.0 - k * 95.0, 0, _rw_z + 35.0 - 13.0)
		if not _in_sea(hp, 3.0):
			_mesh(AirportModels.building(5, 4, 3, hut_cols[k % 4], night, 200 + k, Color("e8d5a8")), ground, hp, 0.0)
	# sailboats near the approach
	for k in 5:
		var bp := Vector3(RW_START + 80.0 + k * 70.0, -0.3, _rw_z + (40.0 if k % 2 == 0 else -50.0) + _rng.randf() * 20.0)
		if _in_sea(bp, -20.0):
			var boat := _mesh(_sailboat(k), ground, bp, _rng.randf() * TAU)
			_windsocks.append(boat)
	# pastel hotels along the north side behind the terminal row
	var pcols := [Color("ffb3a7"), Color("ffe08a"), Color("9fe3d6"), Color("c9b3ff")]
	for k in 6:
		_mesh(AirportModels.building(18, 12, 8 + (k % 3) * 3, pcols[k % 4], night, k + 3, Color("e07a4f")), ground, Vector3(-150.0 - k * 40.0, 0, -70.0 - (k % 2) * 25.0))


func _sailboat(k: int) -> Mesh:
	return Vox.cached("ap_boat_%d" % k, func():
		var v := Vox.new()
		var hull: Color = [Color("f2f3f0"), Color("2f6fd0"), Color("e8433f")][k % 3]
		for z in 24:
			var w := int(4.0 * sin(float(z) / 24.0 * PI)) + 1
			v.box(-w, 0, z, w, 3, z + 1, hull)
		v.box(0, 3, 9, 1, 30, 10, Color("c8ccd2"))
		for y in range(5, 28):
			var l := int((28 - y) * 0.5)
			v.box(0, y, 10, 1, y + 1, 10 + l, Color("fafaf4"))
		return v.build(0.18))


func _city_skyline(fz: float) -> void:
	# farms under the approach
	var barn := Color("a8432f") if theme != "winter" else Color("8a3a2a")
	for k in 4:
		var bp := Vector3(RW_START + 140.0 + k * 85.0, 0, _rw_z + (34.0 if k % 2 == 0 else -40.0))
		_mesh(AirportModels.building(10, 7, 4, barn, night, 90 + k, Color("eef3f8") if theme == "winter" else Color("5a4a40")), ground, bp, 0.3 * k)
		_mesh(AirportModels.tank(Color("c8ccd2")), ground, bp + Vector3(9.0, 0, 3.0))
	var cols := [Color("c8ccd2"), Color("a9b0b8"), Color("d9cbb0"), Color("8a9aaa")]
	for k in 10:
		var w := 12 + (k * 7) % 14
		var h := 6 + (k * 5) % 18
		var p := Vector3(RW_END + 200.0 + k * 130.0 + _rng.randf() * 40.0, 0, fz + 110.0 + _rng.randf() * 60.0)
		_mesh(AirportModels.building(w, 12, h, cols[k % 4], night, k + 1), ground, p, 0.0)
	# cargo sheds along the south road
	for k in 3:
		_mesh(AirportModels.building(30, 18, 7, Color("c3c8cf"), night, 40 + k, Color("8a9098")), ground, Vector3(-200.0 - k * 45.0, 0, fz + 24.0))
	_mesh(AirportModels.building(24, 14, 6, Color("e8433f"), night, 77), ground, Vector3(-120.0, 0, fz + 24.0))


func _weather_fx() -> void:
	if weather == "snow" or (theme == "winter" and weather != "clear"):
		_snow_fx = CPUParticles3D.new()
		_snow_fx.amount = 320
		_snow_fx.lifetime = 3.0
		_snow_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_snow_fx.emission_box_extents = Vector3(24, 1.0, 14)
		_snow_fx.direction = Vector3(1, 0.1, 0.2)
		_snow_fx.spread = 25.0
		_snow_fx.gravity = Vector3(0, -0.25, 0)
		_snow_fx.initial_velocity_min = 2.0
		_snow_fx.initial_velocity_max = 3.5
		_snow_fx.scale_amount_min = 0.5
		_snow_fx.scale_amount_max = 1.3
		var bm := BoxMesh.new()
		bm.size = Vector3(0.07, 0.07, 0.07)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1, 1, 1, 0.85)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.material = m
		_snow_fx.mesh = bm
		_snow_fx.position = Vector3(0, 0.9, 2.0)
		pivot.add_child(_snow_fx)
	if weather in ["rain", "storm"]:
		_splash_fx = CPUParticles3D.new()
		_splash_fx.amount = 500
		_splash_fx.lifetime = 0.35
		_splash_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_splash_fx.emission_box_extents = Vector3(22, 0.02, 14)
		_splash_fx.direction = Vector3(0, 1, 0)
		_splash_fx.spread = 40.0
		_splash_fx.gravity = Vector3(0, -12.0, 0)
		_splash_fx.initial_velocity_min = 1.2
		_splash_fx.initial_velocity_max = 2.2
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(0.09, 0.07, 0.09)
		var m2 := StandardMaterial3D.new()
		m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m2.albedo_color = Color(0.85, 0.92, 1.0, 0.7)
		m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm2.material = m2
		_splash_fx.mesh = bm2
		_splash_fx.position = Vector3(0, 0.08, 2.0)
		pivot.add_child(_splash_fx)


# ====================================================================== motion

## Seconds left in the current route until an open-ended hold (or the end).
func time_left() -> float:
	if not playing:
		return 0.0
	var t := maxf(0.0, minf(segments[seg_i][3], 30.0) - seg_t)
	for i in range(seg_i + 1, segments.size()):
		if segments[i][0] == "hold":
			break
		t += minf(segments[i][3], 30.0)
	return t


func set_pose(pos: Vector3, yaw: float) -> void:
	pose_pos = pos
	pose_yaw = yaw
	var plane_xf := Transform3D(Basis(Vector3.UP, yaw), pos)
	ground.transform = plane_xf.affine_inverse()


## Start playing a route (DEPARTURE or ARRIVAL) from its named start.
func play(list: Array, start: Dictionary) -> void:
	segments = list
	seg_i = 0
	seg_t = 0.0
	playing = true
	_route_s = 0.0
	_acc = 0.0
	set_pose(start.pos, start.yaw)


func play_departure() -> void:
	play(DEPARTURE, {"pos": Vector3.ZERO, "yaw": 0.0})
	# service vehicles drive away from the plane before it moves
	for l in _leavers:
		var node: Node3D = l.node
		var delay: float = l.delay
		if l.get("hide", false):
			get_tree().create_timer(delay + 0.5).timeout.connect(func(): node.visible = false)
			continue
		var p0 := node.position
		var p1: Vector3 = p0 + (l.p1 as Vector3)
		var p2: Vector3 = p0 + (l.p2 as Vector3)
		var pts := PackedVector3Array()
		pts.append(p0 + (p0 - p1).normalized() * 0.05)
		for k in range(1, 17):
			var t := k / 16.0
			pts.append(p0.lerp(p1, t).lerp(p1.lerp(p2, t), t))
		var m := _make_mover(pts, false, 0.0)
		m.node = node
		m.accel = 1.6
		m.vmax = 4.0
		m.delay = delay
		_movers.append(m)


func play_arrival() -> void:
	if tug.get_parent() == ground:
		tug.visible = false
	if _wing_walker and _wing_walker.get_parent() == ground:
		_wing_walker.visible = false
	play(ARRIVAL, _arr_start)


## Current turning rate in rad/s (for sideways shoves while taxiing).
func yaw_rate() -> float:
	if not playing or seg_i < 0 or seg_i >= segments.size():
		return 0.0
	var s: Array = segments[seg_i]
	return deg_to_rad(s[4]) / minf(s[3], 30.0)


func current() -> String:
	return segments[seg_i][0] if playing and seg_i >= 0 and seg_i < segments.size() else ""


## Advance past an open-ended segment (e.g. "hold" until the crew is seated).
func release_hold() -> void:
	if current() == "hold":
		_next()


func _next() -> void:
	var name: String = segments[seg_i][0]
	seg_i += 1
	seg_t = 0.0
	if seg_i >= segments.size():
		playing = false
		speed = 0.0
		accel = 0.0
		if segments == ARRIVAL:
			for g in gates:
				if not g.departure and g.has("jb"):
					_set_bridge(g.jb, true, true)
	segment_done.emit(name)


func _process(dt: float) -> void:
	_t += dt
	_animate(dt)
	if not playing:
		accel = 0.0
		_update_fx(0.0)
		return
	var v0 := speed
	_acc += dt
	var guard := 0
	while _acc >= STEP and playing and guard < 600:
		_acc -= STEP
		_advance(STEP)
		guard += 1
	accel = (speed - v0) / maxf(dt, 0.0001)
	set_pose(pose_pos, pose_yaw)
	if not playing:
		_update_fx(0.0)
		return
	var s: Array = segments[seg_i]
	var k := clampf(seg_t / minf(s[3], 30.0), 0.0, 1.0)
	# vertical profile
	match s[0]:
		"roll":
			pitch = lerpf(0.0, 0.11, smoothstep(0.75, 1.0, k))
		"climb":
			pitch = 0.11
			height = pow(k, 1.6) * 90.0
		"approach":
			pitch = lerpf(0.06, 0.03, k)
			height = lerpf(60.0, 0.0, smoothstep(0.0, 1.0, k))
		"rollout":
			pitch = lerpf(0.03, 0.0, smoothstep(0.0, 0.25, k))
			height = 0.0
		_:
			pitch = move_toward(pitch, 0.0, dt * 0.2)
	pivot.position.y = -GEAR_HEIGHT - height
	pivot.rotation.z = pitch
	if _tug_attached:
		_place_tug()
	_update_fx(speed)


## One fixed motion sub-step along the current segment (carries into the next).
func _advance(h: float) -> void:
	while h > 1e-9 and playing:
		var s: Array = segments[seg_i]
		var dur: float = s[3]
		var d30 := minf(dur, 30.0)
		var step := minf(h, dur - seg_t)
		h -= step
		seg_t += step
		var turning := seg_t <= d30 + 1e-6
		speed = lerpf(s[1], s[2], clampf(seg_t / d30, 0.0, 1.0))
		if turning:
			pose_yaw += deg_to_rad(s[4]) / d30 * step
		pose_pos += _fwd(pose_yaw) * speed * step
		if s[0] in ["taxi", "lineup", "taxi_in"]:
			_route_s += speed * step
		if seg_t >= dur - 1e-6:
			_next()


## Weather particles live in the plane frame; give them the ground's velocity.
func _update_fx(spd: float) -> void:
	var gv := Vector3(spd, 0, 0)   # the ground streams toward +X when we move forward
	if _snow_fx:
		var v := gv + Vector3(2.4, 0.15, 0.6)
		_snow_fx.direction = v.normalized()
		_snow_fx.initial_velocity_min = v.length() * 0.8
		_snow_fx.initial_velocity_max = v.length() * 1.15
		_snow_fx.position.x = -clampf(spd * 1.2, 0.0, 40.0)
		_snow_fx.position.y = 0.9
	if _splash_fx:
		var v2 := gv + Vector3(0, 1.8, 0)
		_splash_fx.direction = v2.normalized()
		_splash_fx.initial_velocity_min = v2.length() * 0.85
		_splash_fx.initial_velocity_max = v2.length() * 1.1
		_splash_fx.emitting = height < 2.0
		_splash_fx.position.y = 0.08


func _animate(dt: float) -> void:
	# crew
	for c in _crew:
		var r: Rig = c.rig
		if not r.visible or not r.is_inside_tree():
			continue
		c.t += dt
		var t: float = c.t
		var al := 0.0
		var ar := 0.0
		var zl := -0.12
		var zr := 0.12
		var legs := 0.0
		match c.mode:
			"marshal", "marshal_off":
				# both wands up, waving overhead
				zl = -2.5 - sin(t * 5.0) * 0.5
				zr = 2.5 + sin(t * 5.0) * 0.5
				if c.mode == "marshal_off":
					zl = -2.6
					zr = 2.6 + sin(t * 7.0) * 0.4
			"wave":
				zr = 2.5 + sin(t * 8.0) * 0.45
			"headset":
				al = 0.4
				zr = 2.6 if fmod(t, 6.0) < 1.2 else 0.12
				ar = 0.0
			"load":
				al = 1.1 + sin(t * 3.0) * 0.5
				ar = 1.1 + sin(t * 3.0) * 0.5
				r.bob.position.y = absf(sin(t * 3.0)) * 0.04
			"walk":
				var moving := _tug_attached and current() == "pushback"
				if moving:
					legs = sin(t * 7.0) * 0.6
					al = -legs * 0.8
					ar = legs * 0.8
				if r == _wing_walker:
					zl = -1.4
					zr = 1.4
			_:
				al = sin(t * 0.7) * 0.08
				ar = -al
		r.arm_l.rotation = Vector3(al, 0, zl)
		r.arm_r.rotation = Vector3(ar, 0, zr)
		r.leg_l.rotation.x = legs
		r.leg_r.rotation.x = -legs
	# vehicles on paths
	for m in _movers:
		if not m.active:
			continue
		if m.has("vmax"):
			if float(m.delay) > 0.0:
				m.delay = float(m.delay) - dt
				continue
			m.speed = move_toward(float(m.speed), float(m.vmax), float(m.accel) * dt)
		m.s = float(m.s) + float(m.speed) * dt
		if not m.loop and float(m.s) >= float(m.total):
			m.s = m.total
			m.active = false
		_place_mover(m)
	# follow-me cars
	for f in _follow:
		_update_follow(f, dt)
	# traffic planes: hold on taxiway A until we are past the crossing
	for tr in _traffic:
		var route_list: Array = DEPARTURE if tr.route == "dep" else ARRIVAL
		var go: bool = playing and segments == route_list and seg_i >= int(tr.go_seg)
		tr.speed = move_toward(float(tr.speed), 5.0 if go else 0.0, dt * 1.5)
		if float(tr.speed) > 0.0:
			tr.s = minf(float(tr.s) + float(tr.speed) * dt, float(tr.total))
			_place_mover(tr)
	# windsocks + boats sway
	for i in _windsocks.size():
		var w: Node3D = _windsocks[i]
		if w.position.y > 0.0:
			w.rotation.y = 0.6 + sin(_t * 0.7 + i) * 0.25
			w.rotation.x = -0.1 - sin(_t * 1.3 + i) * 0.08
		else:
			w.rotation.z = sin(_t * 1.1 + i) * 0.06
			w.position.y = -0.3 + sin(_t * 0.9 + i) * 0.06


func _update_follow(f: Dictionary, dt: float) -> void:
	var mine: bool = playing and ((f.route == "dep" and segments == DEPARTURE) or (f.route == "arr" and segments == ARRIVAL))
	var car: Node3D = f.node
	if f.route == "arr":
		car.visible = playing and segments == ARRIVAL and seg_i >= 1 or f.state == "parked"
	match f.state:
		"wait", "lead":
			if mine:
				var target: float = _route_s + float(f.lead)
				var gap: float = target - float(f.s)
				var want := clampf(gap * 1.5, 0.0, 14.0) if (gap > -2.0) else 0.0
				if f.state == "wait" and gap > 0.0:
					f.state = "lead"
				if f.state == "lead":
					f.v = move_toward(float(f.v), want, dt * 6.0)
					f.s = float(f.s) + float(f.v) * dt
				if float(f.s) >= float(f.peel_s):
					# peel off to the left of the route
					var r := _mover_at(f, f.s)
					var p: Vector3 = r[0]
					var d: Vector3 = r[1]
					var left := Vector3(-d.z, 0, d.x) * (1.0 if f.route == "dep" else 0.8)
					var pts := PackedVector3Array()
					for k in 13:
						var t := k / 12.0
						var a := p
						var b := p + d * 7.0
						var c := p + d * 11.0 + left * 11.0
						pts.append(a.lerp(b, t).lerp(b.lerp(c, t), t))
					var m := _make_mover(pts, false, 0.0)
					f.pts = m.pts
					f.cum = m.cum
					f.total = m.total
					f.s = 0.0
					f.state = "peel"
				_place_mover(f)
		"peel":
			f.v = move_toward(float(f.v), 0.0, dt * 2.0)
			f.s = minf(float(f.s) + maxf(float(f.v), 2.0) * dt, float(f.total))
			if float(f.s) >= float(f.total):
				f.state = "parked"
			_place_mover(f)


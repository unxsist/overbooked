class_name MapScreen
extends Control
## Route map: a pixel-art world map (pre-rasterised once, shaded and animated
## by a shader), great-circle routes, airport pins, a flying plane and a
## boarding-pass card for the selected flight.

const LON0 := -180.0
const LAT_TOP := 90.0
const LAT_BOT := -58.0
const TEX_PER_DEG := 4  # 0.25 degree per map texel
const TEX_W := 1440
const TEX_H := 592

## Label side per airport (x: -1 left / 1 right, y: nudge)
const LABEL_DIR := {
	"AMS": Vector2(1, -0.3), "LHR": Vector2(-1, 0), "BCN": Vector2(-1, 0.2), "NCE": Vector2(1, 0.3),
	"OSL": Vector2(-1, 0), "TOS": Vector2(1, 0), "JFK": Vector2(1, -0.2), "MIA": Vector2(-1, 0),
	"SXM": Vector2(1, 0.2), "LAS": Vector2(-1, 0), "NRT": Vector2(1, 0),
	"ICN": Vector2(-1, -0.3), "HKG": Vector2(1, 0.2), "SIN": Vector2(-1, 0.2), "SYD": Vector2(-1, 0.3),
	"AKL": Vector2(1, 0), "DXB": Vector2(-1, -0.2), "MLE": Vector2(1, 0.3), "NBO": Vector2(1, -0.2),
	"CPT": Vector2(1, 0.3), "GRU": Vector2(-1, 0),
}

const MAP_SHADER := """
shader_type canvas_item;
uniform sampler2D mask : filter_nearest, repeat_disable;
uniform sampler2D shelf : filter_linear, repeat_disable;
uniform sampler2D abyss : filter_linear, repeat_disable;
uniform vec2 tex_size;
uniform float time;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float a = 0.5; float s = 0.0;
	for (int i = 0; i < 4; i++) { s += a * vnoise(p); p = p * 2.03 + 17.0; a *= 0.5; }
	return s;
}
float region(vec2 ll, vec4 b, float soft) {
	return smoothstep(b.x - soft, b.x + soft, ll.x) * (1.0 - smoothstep(b.y - soft, b.y + soft, ll.x))
		* smoothstep(b.z - soft, b.z + soft, ll.y) * (1.0 - smoothstep(b.w - soft, b.w + soft, ll.y));
}
float land_at(vec2 texel) { return texture(mask, (texel + 0.5) / tex_size).r; }
float cloud_at(vec2 cp) {
	return fbm(cp * vec2(0.055, 0.075) + vec2(-time * 0.018, time * 0.004));
}

void fragment() {
	vec2 texel = floor(UV * tex_size);
	vec2 uv = (texel + 0.5) / tex_size;
	vec2 ll = vec2(-180.0 + uv.x * 360.0, 90.0 - uv.y * 148.0);
	float land = land_at(texel);
	float n = fbm(texel * 0.07);
	float h = hash(texel);
	vec3 col;
	if (land > 0.5) {
		float lat = ll.y + (n - 0.5) * 7.0;
		float alat = abs(lat);
		vec3 green = mix(vec3(0.45, 0.76, 0.37), vec3(0.36, 0.67, 0.33), step(0.52, n));
		vec3 forest = vec3(0.25, 0.53, 0.32);
		vec3 tundra = mix(vec3(0.62, 0.69, 0.53), vec3(0.55, 0.62, 0.49), step(0.5, n));
		vec3 snow = mix(vec3(0.95, 0.97, 0.99), vec3(0.83, 0.90, 0.96), step(0.62, n * 0.7 + h * 0.3));
		vec3 sand = mix(vec3(0.93, 0.82, 0.55), vec3(0.86, 0.71, 0.45), step(0.56, n));
		vec3 jungle = mix(vec3(0.16, 0.60, 0.38), vec3(0.11, 0.49, 0.31), step(0.5, n));
		col = green;
		col = mix(col, forest, smoothstep(47.0, 53.0, lat) * step(0.47, n));
		col = mix(col, jungle, 1.0 - smoothstep(13.0, 21.0, alat));
		// domain-warped boxes give organic desert outlines
		vec2 lw = ll + vec2(n - 0.5, fbm(texel * 0.05 + 33.0) - 0.5) * 14.0;
		float desert = max(region(lw, vec4(-16.0, 33.0, 16.0, 30.0), 4.0), region(lw, vec4(36.0, 58.0, 15.0, 30.0), 3.0));
		desert = max(desert, region(lw, vec4(52.0, 70.0, 26.0, 37.0), 3.0));
		desert = max(desert, region(lw, vec4(-116.0, -106.0, 29.0, 37.0), 2.5));
		desert = max(desert, region(lw, vec4(120.0, 140.0, -30.0, -20.0), 4.0));
		desert = max(desert, region(lw, vec4(90.0, 110.0, 39.0, 45.0), 3.0));
		desert = max(desert, region(lw, vec4(15.0, 25.0, -28.0, -21.0), 2.0));
		desert = max(desert, region(lw, vec4(-71.0, -69.0, -26.0, -18.0), 1.5));
		col = mix(col, sand, step(0.5, desert + (h - 0.5) * 0.25));
		col = mix(col, tundra, smoothstep(57.0, 62.0, lat));
		float snowy = step(66.5, lat) + region(ll, vec4(-58.0, -18.0, 59.0, 90.0), 1.0);
		col = mix(col, snow, clamp(snowy, 0.0, 1.0));
		// relief: light from the north-west on a noise height field
		float shade = n - fbm((texel + vec2(1.0, 1.0)) * 0.07);
		col *= 1.0 + clamp(shade * 5.0, -0.13, 0.13);
		// sunlit coast rim
		float coast = 4.0 - land_at(texel + vec2(1.0, 0.0)) - land_at(texel - vec2(1.0, 0.0)) - land_at(texel + vec2(0.0, 1.0)) - land_at(texel - vec2(0.0, 1.0));
		if (coast > 0.5 && land_at(texel - vec2(0.0, 1.0)) < 0.5) col *= 1.12;
		if (coast > 0.5 && land_at(texel + vec2(0.0, 1.0)) < 0.5) col *= 0.82;
		col *= 0.96 + 0.07 * h;
	} else {
		float s = texture(shelf, uv).r;
		float a = texture(abyss, uv).r;
		float d = 1.0 - clamp(a * 2.6 + s * 0.8, 0.0, 1.0) + (n - 0.5) * 0.35;
		vec3 deep = vec3(0.11, 0.27, 0.52);
		vec3 mid = vec3(0.15, 0.37, 0.65);
		vec3 shallow = vec3(0.21, 0.49, 0.77);
		col = d > 0.78 ? deep : (d > 0.48 ? mid : shallow);
		float near = land_at(texel + vec2(1.0, 0.0)) + land_at(texel - vec2(1.0, 0.0)) + land_at(texel + vec2(0.0, 1.0)) + land_at(texel - vec2(0.0, 1.0));
		float near2 = land_at(texel + vec2(2.0, 0.0)) + land_at(texel - vec2(2.0, 0.0)) + land_at(texel + vec2(0.0, 2.0)) + land_at(texel - vec2(0.0, 2.0))
			+ land_at(texel + vec2(1.0, 1.0)) + land_at(texel - vec2(1.0, 1.0)) + land_at(texel + vec2(1.0, -1.0)) + land_at(texel - vec2(1.0, -1.0));
		if (near2 > 0.5) col = vec3(0.30, 0.62, 0.86);
		if (near > 0.5) {
			float surf = step(0.5, fract(time * 0.45 + h * 0.35 + texel.x * 0.03));
			col = mix(vec3(0.46, 0.77, 0.93), vec3(0.78, 0.93, 0.98), surf);
		}
		// arctic pack ice
		float ice = step(77.0 + (n - 0.5) * 8.0, ll.y);
		col = mix(col, mix(vec3(0.86, 0.93, 0.97), vec3(0.76, 0.87, 0.94), step(0.6, h)), ice);
		// wave glints: little 2-texel dashes that blink
		vec2 wc = vec2(floor(texel.x / 3.0), texel.y);
		float hw = hash(wc * 1.37 + 3.1);
		if (ice < 0.5 && near < 0.5 && hw > 0.975 && mod(texel.x, 3.0) < 2.0 && fract(time * 0.25 + hw * 37.0) < 0.35) {
			col = mix(col, vec3(0.75, 0.9, 1.0), 0.55);
		}
	}
	// graticule every 15 degrees, dotted
	float gx = mod(texel.x, 60.0);
	float gy = mod(texel.y, 60.0);
	if ((gx < 0.5 || gy < 0.5) && mod(texel.x + texel.y, 2.0) < 0.5) col = mix(col, vec3(1.0), 0.16);
	// drifting clouds with shadows (2x2 texel blocks)
	vec2 cp = floor(texel / 2.0);
	float th = 0.67;
	float c = cloud_at(cp);
	float cs = cloud_at(cp - vec2(2.0, 3.0));
	if (c > th) {
		float under = cloud_at(cp + vec2(0.0, 1.0));
		vec3 cc = (c > th + 0.05) ? vec3(1.0) : vec3(0.92, 0.95, 1.0);
		if (under < th) cc = vec3(0.80, 0.85, 0.93);
		col = mix(col, cc, 0.72);
	} else if (cs > th) {
		col *= 0.8;
	}
	// soft vignette
	vec2 v = (SCREEN_UV - 0.5) * vec2(1.0, 1.15);
	col *= 1.0 - 0.45 * pow(length(v) * 1.25, 3.0);
	COLOR = vec4(col, 1.0);
}
"""

static var _mask_tex: Texture2D
static var _shelf_tex: Texture2D
static var _abyss_tex: Texture2D

var sel := 0
var t := 0.0
var map_layer: Control
var overlay: Control
var mat: ShaderMaterial
var banner: Control
var pips: Control
var card_holder: Control
var card: PanelContainer
var hints: Control
var fx: Confetti
## camera: centre in lon/lat and zoom in screen px per degree
var cam := Vector2(10, 40)
var zoom := 5.0
var cam_goal := Vector2(10, 40)
var zoom_goal := 5.0
var arcs: Array = []  # per level: PackedVector2Array of lon/lat
var fly_t := 0.0
var _sel_time := 0.0
var fly_btn: Control
## Campaign season shown on the map (Game.SEASONS); only its routes and airports are drawn.
var season := 0
var tabs: HBoxContainer
var _season_t := 0.0


func _ready() -> void:
	sel = clampi(Game.current_level, 0, Game.LEVELS.size() - 1)
	season = Game.season_of(sel)
	_build_textures()
	for l in Game.LEVELS:
		arcs.append(_arc(Game.airport_pos(l.from), Game.airport_pos(l.to)))
	map_layer = Control.new()
	map_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = MAP_SHADER
	mat.shader = sh
	mat.set_shader_parameter("mask", _mask_tex)
	mat.set_shader_parameter("shelf", _shelf_tex)
	mat.set_shader_parameter("abyss", _abyss_tex)
	mat.set_shader_parameter("tex_size", Vector2(TEX_W, TEX_H))
	map_layer.material = mat
	map_layer.draw.connect(_draw_map)
	add_child(map_layer)
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)
	fx = Confetti.new()
	add_child(fx)
	_build_banner()
	card_holder = Control.new()
	card_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(card_holder)
	_build_hints()
	# start on the whole campaign, then swoop into the selected route
	await get_tree().process_frame
	_overview()
	cam = cam_goal
	zoom = zoom_goal
	_select(sel, false)
	Audio.music("menu")


# ------------------------------------------------------------------ map texture

func _build_textures() -> void:
	if _mask_tex:
		return
	var rows := []
	rows.resize(TEX_H)
	for i in TEX_H:
		rows[i] = []
	for ring in WorldData.RINGS:
		var n: int = ring.size() / 2
		for i in n:
			var j := (i + 1) % n
			var x0: float = (ring[i * 2] - LON0) * TEX_PER_DEG
			var y0: float = (LAT_TOP - ring[i * 2 + 1]) * TEX_PER_DEG
			var x1: float = (ring[j * 2] - LON0) * TEX_PER_DEG
			var y1: float = (LAT_TOP - ring[j * 2 + 1]) * TEX_PER_DEG
			if is_equal_approx(y0, y1):
				continue
			var ya := minf(y0, y1)
			var yb := maxf(y0, y1)
			for yy in range(maxi(0, ceili(ya - 0.5)), mini(TEX_H, ceili(yb - 0.5))):
				var yc := yy + 0.5
				rows[yy].append(x0 + (yc - y0) * (x1 - x0) / (y1 - y0))
	var img := Image.create(TEX_W, TEX_H, false, Image.FORMAT_L8)
	img.fill(Color.BLACK)
	for yy in TEX_H:
		var xs: Array = rows[yy]
		xs.sort()
		for k in range(0, xs.size() - 1, 2):
			var a := clampi(ceili(xs[k] - 0.5), 0, TEX_W)
			var b := clampi(ceili(xs[k + 1] - 0.5), 0, TEX_W)
			if b > a:
				img.fill_rect(Rect2i(a, yy, b - a, 1), Color.WHITE)
	_mask_tex = ImageTexture.create_from_image(img)
	_shelf_tex = ImageTexture.create_from_image(_blurred(img, 4))
	_abyss_tex = ImageTexture.create_from_image(_blurred(img, 5))


func _blurred(src: Image, halvings: int) -> Image:
	var b: Image = src.duplicate()
	for i in halvings:
		b.resize(maxi(2, b.get_width() / 2), maxi(2, b.get_height() / 2), Image.INTERPOLATE_BILINEAR)
	# a second small blur pass smooths blockiness of the downsample
	var w := b.get_width()
	var h := b.get_height()
	b.resize(w * 2, h * 2, Image.INTERPOLATE_BILINEAR)
	b.resize(w, h, Image.INTERPOLATE_BILINEAR)
	return b


# ------------------------------------------------------------------ geometry

## Great-circle path from a to b (lon/lat), with a gentle extra bow so even
## short hops read as arcs.
func _arc(a: Vector2, b: Vector2) -> PackedVector2Array:
	var pa := _vec3(a)
	var pb := _vec3(b)
	var ang := pa.angle_to(pb)
	var out := PackedVector2Array()
	var steps := 64
	var span := a.distance_to(b)
	var perp := (b - a).orthogonal().normalized()
	if perp.y < 0:
		perp = -perp
	for s in steps + 1:
		var u := s / float(steps)
		var p: Vector3
		if ang < 0.0001:
			p = pa
		else:
			p = (pa * sin((1.0 - u) * ang) + pb * sin(u * ang)) / sin(ang)
		var ll := Vector2(rad_to_deg(atan2(p.y, p.x)), rad_to_deg(asin(clampf(p.z, -1.0, 1.0))))
		ll += perp * sin(u * PI) * minf(span * 0.12, 6.0)
		out.append(ll)
	return out


func _vec3(ll: Vector2) -> Vector3:
	var lo := deg_to_rad(ll.x)
	var la := deg_to_rad(ll.y)
	return Vector3(cos(la) * cos(lo), cos(la) * sin(lo), sin(la))


func _card_width() -> float:
	return clampf(size.x * 0.31, 560.0, 700.0)


## Screen area left for the map (excluding the card and the top banner).
func _view_rect() -> Rect2:
	var cw := _card_width() + 60.0
	return Rect2(Vector2(40, 250), Vector2(maxf(400.0, size.x - cw - 60.0), maxf(300.0, size.y - 250 - 110)))


func _to_screen(ll: Vector2) -> Vector2:
	var vc := _view_rect().get_center()
	return vc + Vector2(ll.x - cam.x, cam.y - ll.y) * zoom


func _fit(lls: PackedVector2Array, min_span: Vector2) -> void:
	var r := Rect2(lls[0], Vector2.ZERO)
	for p in lls:
		r = r.expand(p)
	var span := Vector2(maxf(r.size.x * 1.35 + 6.0, min_span.x), maxf(r.size.y * 1.45 + 6.0, min_span.y))
	var vr := _view_rect()
	zoom_goal = minf(vr.size.x / span.x, vr.size.y / span.y)
	cam_goal = r.get_center() + Vector2(0, 1.5)


func _overview() -> void:
	var pts := PackedVector2Array()
	for i in arcs.size():
		if _in_season(i):
			pts.append_array(arcs[i])
	_fit(pts, Vector2(60, 30))


func _in_season(i: int) -> bool:
	return Game.season_of(i) == season


func _season_range() -> Array:
	var r: Array = Game.SEASONS[season].levels
	return range(r[0], r[1] + 1)


## Jump to the other season: its furthest unlocked flight (or its first).
func _switch_season(d: int) -> void:
	var s := wrapi(season + d, 0, Game.SEASONS.size())
	var r: Array = Game.SEASONS[s].levels
	var pick: int = r[0]
	for i in range(r[0], r[1] + 1):
		if Game.is_unlocked(i):
			pick = i
	_select(pick)


func _clamp_cam() -> void:
	var minz := maxf(size.x / 360.0, size.y / (LAT_TOP - LAT_BOT))
	zoom = maxf(zoom, minz)
	var vc := _view_rect().get_center()
	# the world wraps horizontally (see _draw_map); only clamp vertically
	var top := cam.y + vc.y / zoom
	var bot := cam.y - (size.y - vc.y) / zoom
	if top > LAT_TOP + 16.0:  # a little polar ice band may show above the texture
		cam.y -= top - LAT_TOP - 16.0
	elif bot < LAT_BOT:
		cam.y += LAT_BOT - bot


# ------------------------------------------------------------------ selection & input

func _select(i: int, sound := true) -> void:
	sel = i
	_sel_time = t
	fly_t = 0.0
	var s := Game.season_of(i)
	if s != season:
		season = s
		_season_t = t
		_refresh_tabs()
		Audio.play("whoosh_big", -8.0, 0.0)
	var pts: PackedVector2Array = arcs[i]
	_fit(pts, Vector2(28, 14))
	_build_card()
	if sound:
		Audio.play("ui_move", -6.0, 0.0)
	pips.queue_redraw()


func _process(dt: float) -> void:
	t += dt
	fly_t += dt
	if is_instance_valid(fly_btn):
		fly_btn.pivot_offset = fly_btn.size * 0.5
		fly_btn.scale = Vector2.ONE * (1.0 + 0.025 * sin(t * 5.0))
	# camera: exponential ease, zoom in log space
	var k := 1.0 - exp(-dt * 3.2)
	cam = cam.lerp(cam_goal, k)
	zoom = exp(lerpf(log(zoom), log(zoom_goal), k))
	_clamp_cam()
	mat.set_shader_parameter("time", t)
	map_layer.queue_redraw()
	overlay.queue_redraw()
	var n := InputHub.any_nav()
	if n != Vector2i.ZERO:
		if n.y != 0 and n.x == 0:
			_switch_season(n.y)
		else:
			_select(wrapi(sel + n.x, 0, Game.LEVELS.size()))
	if InputHub.any_pressed("grab") != "":
		if Game.is_unlocked(sel):
			Game.current_level = sel
			Audio.play("ui_confirm", -2.0, 0.0)
			Audio.play("takeoff", -10.0, 0.0)
			ResultsScreen.snapshot()
			get_parent().goto("flight")
		else:
			Audio.play("fail", -8.0, 0.0)
			_shake_card()
	elif InputHub.any_pressed("back") != "":
		Audio.play("ui_back", -4.0, 0.0)
		get_parent().goto("join")


# ------------------------------------------------------------------ drawing

func _draw_map() -> void:
	var tl := _to_screen(Vector2(LON0, LAT_TOP))
	var br := _to_screen(Vector2(-LON0, LAT_BOT))
	var w := br.x - tl.x
	for k in [-1, 0, 1]:
		var r := Rect2(tl + Vector2(w * k, 0), br - tl)
		if r.end.x > 0 and r.position.x < size.x:
			map_layer.draw_texture_rect(_mask_tex, r, false)


func _status(i: int) -> String:
	if Game.progress.get(Game.LEVELS[i].id, 0) >= 1:
		return "done"
	return "open" if Game.is_unlocked(i) else "locked"


func _draw_overlay() -> void:
	var o := overlay
	var font := UiKit.pixel_font()
	# polar band above the texture (drawn here, outside the map shader)
	var top_y := _to_screen(Vector2(0, LAT_TOP)).y
	if top_y > 0:
		o.draw_rect(Rect2(0, 0, size.x, top_y + 1), Color(0.6, 0.67, 0.72))
		for k in 4:
			o.draw_rect(Rect2(0, top_y + k * 6, size.x, 6), Color(0.6, 0.67, 0.72, 0.6 - k * 0.15))
	# routes, selected last so it sits on top
	var order := _season_range()
	order.erase(sel)
	order.append(sel)
	for i in order:
		var pts := PackedVector2Array()
		for ll in arcs[i]:
			pts.append(_to_screen(ll))
		var reveal := clampf((t - _season_t - 0.15 - (i - int(Game.SEASONS[season].levels[0])) * 0.07) / 0.5, 0.0, 1.0)
		if reveal <= 0.0:
			continue
		if reveal < 1.0:
			pts = pts.slice(0, maxi(2, int(pts.size() * reveal)))
		var st: String = _status(i)
		var is_sel: bool = i == sel
		var w := 7.0 if is_sel else 5.0
		if is_sel:
			o.draw_polyline(pts, Color(1, 0.9, 0.4, 0.22 + 0.08 * sin(t * 4.0)), 26.0)
		match st:
			"done":
				o.draw_polyline(pts, UiKit.INK, w + 6.0)
				o.draw_polyline(pts, UiKit.GOLD if is_sel else Color("fff3c4"), w)
			"open":
				_dashed(pts, 22.0, 14.0, -t * 40.0, UiKit.INK, w + 6.0)
				_dashed(pts, 22.0, 14.0, -t * 40.0, UiKit.GOLD if is_sel else Color.WHITE, w)
			_:
				_dashed(pts, 12.0, 14.0, 0.0, Color(UiKit.INK, 0.45), w + 4.0)
				_dashed(pts, 12.0, 14.0, 0.0, Color(1, 1, 1, 0.75 if is_sel else 0.4), w - 1.0)
	# airports
	var sel_lvl: Dictionary = Game.LEVELS[sel]
	var reach := {}
	for i in Game.LEVELS.size():
		if Game.is_unlocked(i):
			reach[Game.LEVELS[i].from] = true
			reach[Game.LEVELS[i].to] = true
	var codes := []
	var shown := {}
	for i in _season_range():
		shown[Game.LEVELS[i].from] = true
		shown[Game.LEVELS[i].to] = true
	for code in Game.AIRPORTS:
		if code != sel_lvl.from and code != sel_lvl.to and shown.has(code):
			codes.append(code)
	codes.append(sel_lvl.from)
	codes.append(sel_lvl.to)
	for idx in codes.size():
		var code: String = codes[idx]
		var p := _to_screen(Game.airport_pos(code))
		var on_route: bool = code == sel_lvl.from or code == sel_lvl.to
		var pop := clampf((t - _season_t - 0.25 - idx * 0.05) / 0.35, 0.0, 1.0)
		if pop <= 0.0:
			continue
		var sc := maxf(0.1, _back_ease(pop))
		var lift := 0.0
		if on_route:
			lift = absf(sin((t - _sel_time) * 5.0)) * 8.0 * exp(-(t - _sel_time) * 0.8) + 2.0 * sin(t * 2.0)
		_pin(p, sc * (1.25 if on_route else 1.0), lift, UiKit.GOLD if on_route else (Color("fff3c4") if reach.has(code) else Color("9aa3b5")))
		var dir: Vector2 = LABEL_DIR.get(code, Vector2(1, 0))
		var fs := 34 if on_route else 26
		var tw := font.get_string_size(code, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var anchor := p + Vector2(dir.x * 30.0, -26.0 + dir.y * 40.0) * sc
		var box_pos := anchor + Vector2(0 if dir.x > 0 else -tw - 20, -fs * 0.62)
		var box := Rect2(box_pos, Vector2(tw + 20, fs * 1.15))
		if pop < 1.0:
			continue
		o.draw_rect(Rect2(box.position + Vector2(0, 4), box.size), Color(0, 0, 0, 0.3))
		_round_rect(box, UiKit.INK if not on_route else Color("2a1f0a"), 6.0)
		if on_route:
			_round_rect(box.grow(-3), Color("c99a1e"), 4.0)
		o.draw_string(font, box.position + Vector2(10, fs * 0.92), code, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE if on_route else (Color("fff3c4") if reach.has(code) else Color("9aa3b5")))
		if on_route:
			var city: String = tr(Game.AIRPORTS[code][0])
			var cs := 26
			var cw := font.get_string_size(city, HORIZONTAL_ALIGNMENT_LEFT, -1, cs).x
			var cp := Vector2(box.position.x if dir.x > 0 else box.end.x - cw, box.end.y + cs + 2)
			o.draw_string_outline(font, cp, city, HORIZONTAL_ALIGNMENT_LEFT, -1, cs, 8, UiKit.INK)
			o.draw_string(font, cp, city, HORIZONTAL_ALIGNMENT_LEFT, -1, cs, Color.WHITE)
	# route badges (stars / lock / new), skip cramped ones
	for i in _season_range():
		if t - _season_t < 0.9:
			break
		var a := _to_screen(arcs[i][0])
		var b := _to_screen(arcs[i][arcs[i].size() - 1])
		if a.distance_to(b) < 170.0:
			continue
		var mid := _to_screen(arcs[i][arcs[i].size() / 2])
		_badge(i, mid + Vector2(0, -26), i == sel)
	_draw_plane()


func _back_ease(x: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)


func _round_rect(r: Rect2, col: Color, rad: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(rad))
	overlay.draw_style_box(sb, r)


func _dashed(pts: PackedVector2Array, dash: float, gap: float, offset: float, col: Color, width: float) -> void:
	var period := dash + gap
	var acc := fposmod(offset, period)
	for k in range(1, pts.size()):
		var a := pts[k - 1]
		var b := pts[k]
		var seg := a.distance_to(b)
		var s := 0.0
		while s < seg:
			var phase := fposmod(acc + s, period)
			var step := minf(seg - s, (dash - phase) if phase < dash else (period - phase))
			if phase < dash:
				overlay.draw_line(a.lerp(b, s / seg), a.lerp(b, (s + step) / seg), col, width)
			s += maxf(step, 0.5)
		acc += seg


func _pin(p: Vector2, sc: float, lift: float, col: Color) -> void:
	var o := overlay
	o.draw_circle(p + Vector2(0, 2), 9.0 * sc, Color(0, 0, 0, 0.35))
	var head := p + Vector2(0, (-30.0 - lift) * sc)
	var r := 14.0 * sc
	var tri := PackedVector2Array([head + Vector2(-r * 0.8, r * 0.45), head + Vector2(r * 0.8, r * 0.45), p + Vector2(0, -lift * sc)])
	o.draw_colored_polygon(tri, UiKit.INK)
	o.draw_circle(head, r + 4.0, UiKit.INK)
	var tri2 := PackedVector2Array([head + Vector2(-r * 0.6, r * 0.4), head + Vector2(r * 0.6, r * 0.4), p + Vector2(0, (-lift - 6.0) * sc)])
	o.draw_colored_polygon(tri2, col.darkened(0.15))
	o.draw_circle(head, r, col)
	o.draw_circle(head + Vector2(-r * 0.3, -r * 0.3), r * 0.35, col.lightened(0.5))
	o.draw_circle(head, r * 0.38, UiKit.INK)


func _badge(i: int, at: Vector2, is_sel: bool) -> void:
	var o := overlay
	var st := _status(i)
	var bob := sin(t * 3.0 + i) * 3.0
	at.y += bob
	match st:
		"done":
			var stars: int = Game.progress.get(Game.LEVELS[i].id, 0)
			var r := Rect2(at - Vector2(64, 22), Vector2(128, 44))
			_round_rect(r.grow(3), UiKit.INK, 22)
			_round_rect(r, Color("2b3557"), 20)
			for k in 3:
				var tex := UiKit.icon("star")
				var c := Color.WHITE if k < stars else Color(0.25, 0.28, 0.4)
				o.draw_texture_rect(tex, Rect2(at + Vector2(-58 + k * 39, -19), Vector2(38, 38)), false, c)
		"locked":
			var wob := 0.0
			if is_sel:
				wob = sin((t - _sel_time) * 20.0) * 0.25 * exp(-(t - _sel_time) * 3.0)
			o.draw_set_transform(at, wob, Vector2.ONE)
			o.draw_circle(Vector2.ZERO, 30, UiKit.INK)
			o.draw_circle(Vector2.ZERO, 26, Color("3a4258"))
			o.draw_texture_rect(UiKit.icon("lock"), Rect2(Vector2(-21, -22), Vector2(42, 42)), false)
			o.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"open":
			var font := UiKit.caps_font()
			var s := 1.0 + 0.08 * sin(t * 6.0)
			o.draw_set_transform(at, -0.06, Vector2(s, s))
			var txt := tr("NEW!")
			var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
			var bw := maxf(104.0, tw + 24.0)  # grows for longer translations
			var r := Rect2(Vector2(-bw * 0.5, -20), Vector2(bw, 40))
			_round_rect(r.grow(3), UiKit.INK, 12)
			_round_rect(r, UiKit.RED, 10)
			o.draw_string(font, Vector2(-tw * 0.5, 10), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
			o.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_plane() -> void:
	if not Game.is_unlocked(sel) or t < 0.8:
		return
	var arc: PackedVector2Array = arcs[sel]
	var span := Game.airport_pos(Game.LEVELS[sel].from).distance_to(Game.airport_pos(Game.LEVELS[sel].to))
	var dur := clampf(span / 22.0, 1.8, 4.5)
	var cycle := dur + 1.4
	var ft := fmod(fly_t, cycle)
	var u := clampf(ft / dur, 0.0, 1.0)
	u = u * u * (3.0 - 2.0 * u)
	var p := _arc_at(arc, u)
	var ahead := _arc_at(arc, minf(1.0, u + 0.01))
	var behind := _arc_at(arc, maxf(0.0, u - 0.01))
	var heading := (ahead - behind).angle()
	# altitude: climbs and descends, plane grows a little at cruise
	var alt := sin(u * PI)
	var sc := 3.4 + alt * 1.4
	var fade := 1.0
	if ft > dur:
		fade = clampf(1.0 - (ft - dur) / 0.6, 0.0, 1.0)
	if fly_t < 0.3:
		fade = fly_t / 0.3
	# contrail
	for k in 14:
		var uu := u - (k + 1) * 0.018
		if uu <= 0.0:
			break
		var cp := _arc_at(arc, uu) + Vector2(0, -alt * 18.0)
		overlay.draw_circle(cp, 7.0 - k * 0.4, Color(1, 1, 1, (0.55 - k * 0.035) * fade))
	var tex := UiKit.icon("plane")
	var half := tex.get_size() * 0.5
	overlay.draw_set_transform(p + Vector2(8, 10) * (0.5 + alt), heading, Vector2(sc, sc))
	overlay.draw_texture(tex, -half, Color(0, 0, 0, 0.3 * fade))
	overlay.draw_set_transform(p + Vector2(0, -alt * 18.0), heading, Vector2(sc, sc))
	overlay.draw_texture(tex, -half, Color(1, 1, 1, fade))
	overlay.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _arc_at(arc: PackedVector2Array, u: float) -> Vector2:
	var f := u * (arc.size() - 1)
	var i := clampi(int(f), 0, arc.size() - 2)
	return _to_screen(arc[i].lerp(arc[i + 1], f - i))


# ------------------------------------------------------------------ banner, hints, card

func _build_banner() -> void:
	banner = VBoxContainer.new()
	banner.position = Vector2(48, 30)
	banner.add_theme_constant_override("separation", 6)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(banner)
	var ribbon := PanelContainer.new()
	var sb := UiKit.box(UiKit.RED, 14, Color("a52a26"), 0, 22)
	sb.border_width_bottom = 8
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 0
	sb.shadow_offset = Vector2(0, 8)
	ribbon.add_theme_stylebox_override("panel", sb)
	ribbon.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	banner.add_child(ribbon)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	ribbon.add_child(h)
	h.add_child(UiKit.icon_rect("plane", 56))
	var title := UiKit.shadowed(tr("ROUTE MAP"), 64, UiKit.CREAM, 12)
	h.add_child(title)
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UiKit.box(Color(0.06, 0.08, 0.15, 0.85), 18, Color(1, 1, 1, 0.15), 3, 16))
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	banner.add_child(chip)
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 12)
	chip.add_child(ch)
	ch.add_child(UiKit.icon_rect("star", 40))
	var tot := UiKit.label("%d / %d" % [Game.total_stars(), Game.LEVELS.size() * 3], 36, UiKit.GOLD, 8)
	ch.add_child(tot)
	pips = Control.new()
	pips.custom_minimum_size = Vector2(_season_range().size() * 30 + 10, 40)
	pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pips.draw.connect(_draw_pips)
	ch.add_child(pips)
	tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(tabs)
	_refresh_tabs()


## Season tabs ("SEASON 1 · Europe & the Americas" / "SEASON 2 · Around the World").
func _refresh_tabs() -> void:
	if tabs == null:
		return
	for c in tabs.get_children():
		c.queue_free()
	for i in Game.SEASONS.size():
		var sd: Dictionary = Game.SEASONS[i]
		var first: int = sd.levels[0]
		var open := Game.is_unlocked(first)
		var on := i == season
		var pc := PanelContainer.new()
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bg := Color("f7c843") if on else Color(0.06, 0.08, 0.15, 0.85)
		pc.add_theme_stylebox_override("panel", UiKit.box(bg, 14, Color(1, 1, 1, 0.5) if on else Color(1, 1, 1, 0.15), 3, 14))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		pc.add_child(h)
		if not open:
			h.add_child(UiKit.icon_rect("lock", 26))
		h.add_child(UiKit.label(tr(sd.name), 24, UiKit.INK if on else (Color("fff3c4") if open else Color("9aa3b5")), 0 if on else 5, true))
		var stars := 0
		for k in range(sd.levels[0], sd.levels[1] + 1):
			stars += int(Game.progress.get(Game.LEVELS[k].id, 0))
		var sub := "%s  ·  %d/%d" % [tr(sd.region), stars, (sd.levels[1] - sd.levels[0] + 1) * 3]
		h.add_child(UiKit.label(sub, 20, Color(UiKit.INK, 0.75) if on else Color(1, 1, 1, 0.6), 0 if on else 4))
		tabs.add_child(pc)
		if i == Game.SEASONS.size() - 1:
			# up / down switches seasons
			var keys := HBoxContainer.new()
			keys.add_theme_constant_override("separation", 2)
			keys.add_child(UiKit.keycap("@u", 20))
			keys.add_child(UiKit.keycap("@d", 20))
			keys.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			tabs.add_child(keys)
		if on:
			pc.pivot_offset = Vector2(60, 20)
			pc.scale = Vector2(1.08, 1.08)
			pc.create_tween().tween_property(pc, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if pips:
		pips.custom_minimum_size = Vector2(_season_range().size() * 30 + 10, 40)
		pips.queue_redraw()


func _draw_pips() -> void:
	var first: int = Game.SEASONS[season].levels[0]
	for i in _season_range():
		var c := Vector2(20 + (i - first) * 30, 20)
		var st := _status(i)
		var col := Color("f7c843") if st == "done" else (Color.WHITE if st == "open" else Color(1, 1, 1, 0.25))
		if i == sel:
			pips.draw_rect(Rect2(c - Vector2(13, 13), Vector2(26, 26)), Color(1, 1, 1, 0.9), false, 3.0)
		if Game.LEVELS[i].has("boss"):
			# boss flights: a diamond pip
			pips.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -10), c + Vector2(10, 0), c + Vector2(0, 10), c + Vector2(-10, 0)]),
				Color("ff6a5a") if st != "locked" else Color(1, 0.4, 0.35, 0.3))
			pips.draw_rect(Rect2(c - Vector2(4, 4), Vector2(8, 8)), col)
			continue
		pips.draw_rect(Rect2(c - Vector2(7, 7), Vector2(14, 14)), col)


func _build_hints() -> void:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UiKit.box(Color(0.06, 0.08, 0.15, 0.82), 22, Color(1, 1, 1, 0.12), 3, 20))
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = 48
	bar.offset_top = -92
	bar.offset_bottom = -30
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(UiKit.hint_bar([[["@l", "@r"], tr("Choose flight")], [UiKit.action_keys("grab"), tr("Fly!")], [UiKit.action_keys("back"), tr("Crew")]], 24))
	add_child(bar)
	hints = bar


func _thresholds(lvl: Dictionary) -> Array:
	var n := maxi(1, Game.players.size())
	return Game.star_thresholds(lvl, n)


func _build_card() -> void:
	if card:
		card.queue_free()
	fly_btn = null
	var lvl: Dictionary = Game.LEVELS[sel]
	var pl: Dictionary = MetaCosmetics.plane_for(lvl.plane)  # with the Crew Locker livery
	var unlocked := Game.is_unlocked(sel)
	var w := _card_width()
	card = PanelContainer.new()
	var csb := UiKit.box(UiKit.PAPER, 18, Color(0, 0, 0, 0), 0, 0)
	csb.shadow_color = Color(0, 0, 0, 0.4)
	csb.shadow_size = 18
	csb.shadow_offset = Vector2(0, 10)
	card.add_theme_stylebox_override("panel", csb)
	card.anchor_left = 1.0
	card.anchor_right = 1.0
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -w - 44
	card.offset_right = -44
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.custom_minimum_size = Vector2(w, 0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_holder.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	card.add_child(v)
	# header strip in the plane's livery
	var head := PanelContainer.new()
	var hsb := UiKit.box(pl.livery, 0, Color(0, 0, 0, 0), 0, 22)
	hsb.corner_radius_top_left = 18
	hsb.corner_radius_top_right = 18
	hsb.border_width_bottom = 6
	hsb.border_color = pl.accent
	head.add_theme_stylebox_override("panel", hsb)
	v.add_child(head)
	var hh := HBoxContainer.new()
	hh.add_theme_constant_override("separation", 12)
	head.add_child(hh)
	hh.add_child(UiKit.icon_rect("plane", 34))
	var bp := UiKit.label(tr("BOARDING PASS"), 24, Color.WHITE, 6, true)
	bp.label_settings.outline_color = pl.livery.darkened(0.5)
	bp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hh.add_child(bp)
	var srange: Array = Game.SEASONS[season].levels
	var fno := UiKit.label(tr("S{season}  FLIGHT {n}/{total}").format({"season": season + 1, "n": sel - int(srange[0]) + 1, "total": int(srange[1]) - int(srange[0]) + 1}), 24, pl.accent, 6, true)
	fno.label_settings.outline_color = pl.livery.darkened(0.5)
	hh.add_child(fno)
	# longer translations: shrink "BOARDING PASS" into what the flight number leaves
	var fno_w := UiKit.caps_font().get_string_size(fno.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	UiKit.fit(bp, w - 44.0 - 34.0 - 24.0 - fno_w - 12.0)
	# body
	var body := MarginContainer.new()
	for side in ["left", "right"]:
		body.add_theme_constant_override("margin_" + side, 28)
	body.add_theme_constant_override("margin_top", 14)
	body.add_theme_constant_override("margin_bottom", 14)
	v.add_child(body)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 10)
	body.add_child(bv)
	var title := UiKit.label(tr(lvl.title), 50, UiKit.NAVY)
	bv.add_child(title)
	# FROM -> TO
	var route := HBoxContainer.new()
	route.add_theme_constant_override("separation", 10)
	bv.add_child(route)
	route.add_child(_endpoint(tr("FROM"), lvl.from, HORIZONTAL_ALIGNMENT_LEFT))
	var mid := HBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 6)
	var dots1 := UiKit.label(". . .", 26, Color(UiKit.NAVY, 0.35))
	var dots2 := UiKit.label(". . .", 26, Color(UiKit.NAVY, 0.35))
	mid.add_child(dots1)
	var pim := UiKit.icon_rect("plane", 54)
	pim.modulate = pl.livery.lightened(0.2)
	mid.add_child(pim)
	mid.add_child(dots2)
	route.add_child(mid)
	route.add_child(_endpoint(tr("TO"), lvl.to, HORIZONTAL_ALIGNMENT_RIGHT))
	bv.add_child(_rule())
	# info chips
	var info := HFlowContainer.new()
	info.add_theme_constant_override("h_separation", 10)
	info.add_theme_constant_override("v_separation", 8)
	bv.add_child(info)
	var time_icon: String = {"day": "sun", "sunset": "sunset", "night": "moon"}.get(lvl.time, "sun")
	info.add_child(_chip(time_icon, tr(UiKit.TIME_NAMES.get(lvl.time, lvl.time)), Color("e9e1cc")))
	info.add_child(_chip(lvl.weather, tr(UiKit.WEATHER_NAMES.get(lvl.weather, lvl.weather)), Color("e9e1cc")))
	info.add_child(_chip("plane", tr(pl.name), Color("e9e1cc")))
	for m in lvl.get("mods", []):
		var md: Array = UiKit.MODS.get(m, ["question", m])
		info.add_child(_chip(md[0], tr(md[1]), Color("f3d9a6")))
	if lvl.get("meals", false):
		info.add_child(_chip("meal", tr("Hot meals"), Color("e9e1cc")))
	if lvl.has("boss"):
		info.add_child(_chip(lvl.boss.get("icon", "star"), tr("BOSS: %s") % (tr(String(lvl.boss.name)).capitalize() if I18n.lang() == "en" else tr(String(lvl.boss.name))), Color("ffc9bf"), Color("e8433f")))
	# what this flight teaches
	var news: Array = lvl.get("new", []).filter(func(m): return Game.MECHANICS.has(m))
	if not news.is_empty():
		bv.add_child(UiKit.label(tr("NEW ON THIS FLIGHT"), 18, Color("c0392b"), 0, true))
		var nf := HFlowContainer.new()
		nf.add_theme_constant_override("h_separation", 8)
		nf.add_theme_constant_override("v_separation", 8)
		bv.add_child(nf)
		for m in news:
			var md: Array = Game.MECHANICS[m]
			nf.add_child(_chip(md[0], tr(md[1]), Color("fff0b8"), Color("f2b230")))
	elif sel == int(Game.SEASONS[0].levels[1]):
		bv.add_child(UiKit.label(tr("FINAL EXAM: EVERYTHING AT ONCE"), 18, Color("c0392b"), 0, true))
	# events
	var evs := []
	var big := []
	# (things already listed under NEW aren't repeated here)
	var taught := func(e: String) -> bool: return news.has({"coffee": "captain"}.get(e, e))
	for b in lvl.get("big", []):
		if not big.has(b[1]) and not taught.call(b[1]):
			big.append(b[1])
	for e in lvl.get("small", []):
		if not evs.has(e) and not taught.call(e):
			evs.append(e)
	if not big.is_empty() or not evs.is_empty():
		bv.add_child(UiKit.label(tr("EXPECT ON BOARD"), 18, Color(UiKit.NAVY, 0.55), 0, true))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		bv.add_child(flow)
		for e in big:
			var ed: Array = UiKit.EVENTS.get(e, ["question", e])
			flow.add_child(_chip(ed[0], tr(ed[1]), Color("f6c9c0"), Color("e8433f")))
		for e in evs:
			var ed: Array = UiKit.EVENTS.get(e, ["question", e])
			var ic := PanelContainer.new()
			ic.add_theme_stylebox_override("panel", UiKit.box(Color("e9e1cc"), 10, Color(0, 0, 0, 0), 0, 4))
			ic.add_child(UiKit.icon_rect(ed[0], 38))
			ic.tooltip_text = tr(ed[1])
			flow.add_child(ic)
	var blurb := UiKit.label(tr(lvl.blurb), 26, Color("4a4f63"))
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.custom_minimum_size = Vector2(w - 60, 0)
	bv.add_child(blurb)
	bv.add_child(MetaUi.challenge_card(lvl))  # three-star challenges (scripts/meta)
	# perforation
	var perf := Control.new()
	perf.custom_minimum_size = Vector2(0, 22)
	perf.draw.connect(func():
		var x := 10.0
		while x < perf.size.x - 10:
			perf.draw_rect(Rect2(x, 10, 10, 3), Color(UiKit.NAVY, 0.25))
			x += 20.0
		pass)
	v.add_child(perf)
	# stub: best + targets + action
	var stub := MarginContainer.new()
	for side in ["left", "right"]:
		stub.add_theme_constant_override("margin_" + side, 28)
	stub.add_theme_constant_override("margin_top", 6)
	stub.add_theme_constant_override("margin_bottom", 22)
	v.add_child(stub)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 12)
	stub.add_child(sv)
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 18)
	sv.add_child(sh)
	var best: int = Game.progress.get(lvl.id, 0)
	var stars_box := VBoxContainer.new()
	stars_box.add_theme_constant_override("separation", 2)
	stars_box.add_child(UiKit.label(tr("YOUR BEST"), 18, Color(UiKit.NAVY, 0.55), 0, true))
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 2)
	for k in 3:
		var s := UiKit.icon_rect("star", 48)
		if k >= best:
			s.modulate = Color(0.3, 0.3, 0.38, 0.45)
		srow.add_child(s)
	stars_box.add_child(srow)
	sh.add_child(stars_box)
	var tips_box := VBoxContainer.new()
	tips_box.add_theme_constant_override("separation", 2)
	tips_box.add_child(UiKit.label(tr("BEST TIPS"), 18, Color(UiKit.NAVY, 0.55), 0, true))
	var bt := UiKit.label("$%d" % Game.best_tips[lvl.id] if Game.best_tips.has(lvl.id) else "--", 40, Color("2f9e6a") if Game.best_tips.has(lvl.id) else Color(UiKit.NAVY, 0.35))
	tips_box.add_child(bt)
	sh.add_child(tips_box)
	var tg := VBoxContainer.new()
	tg.add_theme_constant_override("separation", 0)
	tg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var crew := maxi(1, Game.players.size())
	tg.add_child(UiKit.label(tr("TARGETS (%d CREW)") % crew if crew > 1 else tr("TARGETS"), 18, Color(UiKit.NAVY, 0.55), 0, true))
	var th := _thresholds(lvl)
	for k in 3:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		for s in k + 1:
			row.add_child(UiKit.icon_rect("star", 20))
		var lt := UiKit.label("  $%d" % th[k], 22, UiKit.NAVY if k >= best else Color("2f9e6a"))
		row.add_child(lt)
		tg.add_child(row)
	sh.add_child(tg)
	# action / locked
	var act := PanelContainer.new()
	act.add_theme_stylebox_override("panel", UiKit.box(UiKit.GOLD if unlocked else Color("d9d2bf"), 16, Color("c99a1e") if unlocked else Color("b8b09b"), 0, 14))
	(act.get_theme_stylebox("panel") as StyleBoxFlat).border_width_bottom = 6
	sv.add_child(act)
	var ah := HBoxContainer.new()
	ah.alignment = BoxContainer.ALIGNMENT_CENTER
	ah.add_theme_constant_override("separation", 14)
	act.add_child(ah)
	if unlocked:
		ah.add_child(UiKit.label(tr("Fly this route!"), 34, UiKit.INK))
		for k in UiKit.action_keys("grab"):
			ah.add_child(UiKit.keycap(k, 22))
		fly_btn = act
	else:
		ah.add_child(UiKit.icon_rect("lock", 40))
		var prev: Dictionary = Game.LEVELS[sel - 1]
		var why := tr("Earn a star on \"%s\" to unlock") % tr(prev.title)
		if sel == int(srange[0]) and season > 0:
			why = tr("Clear the Season {season} finale \"{title}\" to unlock Season {next}").format({"season": season, "title": tr(prev.title), "next": season + 1})
		var lt := UiKit.label(why, 24, Color("5a5446"))
		lt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lt.custom_minimum_size = Vector2(w - 160, 0)
		ah.add_child(lt)
	# LOCKED stamp on top
	if not unlocked:
		var stamp := Label.new()
		stamp.text = tr("LOCKED")
		stamp.label_settings = UiKit.ls(64, Color(0.85, 0.2, 0.2), 0, true)
		var ssb := UiKit.box(Color(UiKit.PAPER, 0.92), 10, Color(0.85, 0.2, 0.2), 6, 18)
		body.modulate = Color(1, 1, 1, 0.55)
		stamp.add_theme_stylebox_override("normal", ssb)
		stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(stamp)
		stamp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		stamp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		stamp.rotation = -0.22
		stamp.set_meta("stamp", true)
	# entrance: slide + tilt
	card.modulate.a = 0.0
	await get_tree().process_frame
	if not is_instance_valid(card):
		return
	var c := card
	c.pivot_offset = c.size * 0.5
	# a tall boarding pass (lots of chips + challenges) shrinks to fit the screen
	var fit := minf(1.0, (size.y - 24.0) / maxf(1.0, c.size.y))
	c.scale = Vector2(fit, fit)
	for ch in c.get_children():
		if ch.has_meta("stamp"):
			ch.pivot_offset = ch.size * 0.5
	c.rotation = 0.05
	c.position.x += 70
	var tw := c.create_tween().set_parallel()
	tw.tween_property(c, "modulate:a", 1.0, 0.18)
	tw.tween_property(c, "position:x", c.position.x - 70, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "rotation", 0.0, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _endpoint(caption: String, code: String, align: HorizontalAlignment) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", -4)
	var c := UiKit.label(caption, 18, Color(UiKit.NAVY, 0.55), 0, true)
	c.horizontal_alignment = align
	b.add_child(c)
	var code_l := UiKit.label(code, 76, UiKit.NAVY)
	code_l.horizontal_alignment = align
	b.add_child(code_l)
	var city := UiKit.label(tr(Game.AIRPORTS[code][0]), 26, Color("6a6f83"))
	city.horizontal_alignment = align
	b.add_child(city)
	return b


func _rule() -> Control:
	var r := ColorRect.new()
	r.color = Color(UiKit.NAVY, 0.12)
	r.custom_minimum_size = Vector2(0, 3)
	return r


func _chip(icon: String, text: String, bg: Color, border := Color(0, 0, 0, 0)) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UiKit.box(bg, 12, border, 3 if border.a > 0 else 0, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	pc.add_child(h)
	h.add_child(UiKit.icon_rect(icon, 30))
	var l := UiKit.label(text, 22, UiKit.NAVY)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	return pc


func _shake_card() -> void:
	if not card:
		return
	var tw := card.create_tween()
	var x := card.position.x
	for k in 6:
		tw.tween_property(card, "position:x", x + (14.0 if k % 2 == 0 else -14.0) * (1.0 - k / 6.0), 0.04)
	tw.tween_property(card, "position:x", x, 0.04)

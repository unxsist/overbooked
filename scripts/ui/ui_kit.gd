class_name UiKit
extends RefCounted
## Shared menu helpers: fonts, extra pixel icons (weather, time of day, lock,
## plane...), keycap/button glyphs and hint bars, pill styles.

const INK := Color("101426")
const CREAM := Color("fff3c4")
const GOLD := Color("f7c843")
const PAPER := Color("f6f1e4")
const NAVY := Color("1f2a4d")
const RED := Color("e8433f")

const PAL := {
	"k": Color("1c1c24"), "w": Color("ffffff"), "y": Color("f7c843"), "Y": Color("c99a1e"),
	"o": Color("f08a3a"), "r": Color("e8433f"), "R": Color("a52a26"), "L": Color("d3d8de"),
	"G": Color("8a929e"), "D": Color("5a6272"), "c": Color("7fd0ff"), "C": Color("2f8fe0"),
	"g": Color("5ccb6b"), "e": Color("2f9e6a"), "v": Color("9a6be0"), "s": Color("f5d0b0"),
	"u": Color("4a78d0"), "n": Color("1f2a4d"), "m": Color("fff3c4"), "p": Color("f59ac0"),
}

## Fill-only art; a dark outline is added automatically.
const ART := {
	"lock": [
		"............",
		"....LLLL....",
		"...LL..LL...",
		"...L....L...",
		"...L....L...",
		"..yyyyyyyy..",
		"..yyyyyyyy..",
		"..yyyRRyyy..",
		"..yyyRRyyy..",
		"..yyyyyyyy..",
		"..YYYYYYYY..",
		"............",
	],
	"plane": [
		"............",
		"....LL......",
		".....ww.....",
		"L.....ww....",
		"LL....www...",
		"wwwwwwwwwwr.",
		"wwwwwwwwwwr.",
		"LL....www...",
		"L.....ww....",
		".....ww.....",
		"....LL......",
		"............",
	],
	"chicken": [
		"............",
		"....rr......",
		"...wwww.....",
		"...wkww.....",
		"..oowww.....",
		"....wwww..w.",
		"...wwwwwwww.",
		"...wwwwwwLw.",
		"....wwwwLL..",
		".....o..o...",
		".....o..o...",
		"............",
	],
	"aurora": [
		"............",
		"..g...v...v.",
		".gg..gv..vv.",
		".gg.ggvv.vv.",
		".ggggggvvvv.",
		".gggcggvvcv.",
		"..gcgcgcvcv.",
		"..c.c.c.c.c.",
		"............",
		".nnnnnnnnnn.",
		".nLnnnnnLnn.",
		"............",
	],
	"kid": [
		"............",
		".....oo.....",
		"....ssss....",
		"....ssss....",
		"..s.yyyy.s..",
		"...yyyyyy...",
		"....yyyy....",
		"....uuuu....",
		"...uu..uu...",
		"..uu....uu..",
		"............",
		"............",
	],
	"crown": [
		"............",
		"............",
		".y...yy...y.",
		".yy..yy..yy.",
		".yyy.yy.yyy.",
		".yyyyyyyyyy.",
		".yyryyyyryy.",
		".yyyyyyyyyy.",
		".YYYYYYYYYY.",
		"............",
		"............",
		"............",
	],
	"ball": [
		"............",
		"....rrww....",
		"...rrrwww...",
		"..rrrrwwww..",
		"..rrrrwwww..",
		"..yyyyCCCC..",
		"..yyyyCCCC..",
		"...yyyCCC...",
		"....yyCC....",
		"............",
		"............",
		"............",
	],
	"ski": [
		"............",
		".r........r.",
		"..r......r..",
		"...r....r...",
		"....r..r....",
		".....rr.....",
		".....rr.....",
		"....r..r....",
		"...r....r...",
		"..r......r..",
		".rr......rr.",
		"............",
	],
	"tilt": [
		"............",
		"............",
		"..........L.",
		"........LLL.",
		"......LLLLL.",
		"....LLLLLLL.",
		"..LLLLLLLLL.",
		"LLLLLLLLLLL.",
		"............",
		".....yy.....",
		"....yyyy....",
		"............",
	],
	"snow": [
		"............",
		".....w......",
		"..w..w..w...",
		"...w.w.w....",
		"....www.....",
		".wwwwwwwww..",
		"....www.....",
		"...w.w.w....",
		"..w..w..w...",
		".....w......",
		"............",
		"............",
	],
	"check": [
		"............",
		"..........g.",
		".........gg.",
		"........gg..",
		".g.....gg...",
		".gg...gg....",
		"..gg.gg.....",
		"...ggg......",
		"....g.......",
		"............",
		"............",
		"............",
	],
	"gear": [
		"............",
		".....LL.....",
		"..L.LLLL.L..",
		"...LLLLLL...",
		"..LLLDDLLL..",
		".LLLD..DLLL.",
		".LLLD..DLLL.",
		"..LLLDDLLL..",
		"...LLLLLL...",
		"..L.LLLL.L..",
		".....LL.....",
		"............",
	],
	"cocoa": [
		"............",
		"....w.w.....",
		".....w.w....",
		"............",
		"..rrrrrrr...",
		"..rwwwwwrrr.",
		"..rrrrrrr.r.",
		"..rrrrrrr.r.",
		"..rrrrrrrr..",
		"...rrrrr....",
		"............",
		"............",
	],
	"speaker": [
		"............",
		"......L.....",
		".....LL..c..",
		"..LLLLL...c.",
		"..LLLLL.c.c.",
		"..LLLLL.c.c.",
		"..LLLLL...c.",
		".....LL..c..",
		"......L.....",
		"............",
		"............",
		"............",
	],
	"arrow": [
		"............",
		"............",
		"......n.....",
		"......nn....",
		"......nnn...",
		"..nnnnnnnn..",
		"..nnnnnnnn..",
		"......nnn...",
		"......nn....",
		"......n.....",
		"............",
		"............",
	],
	"monitor": [
		"............",
		"............",
		".LLLLLLLLLL.",
		".LccccccccL.",
		".LcCccccccL.",
		".LccccccccL.",
		".LccccccCcL.",
		".LLLLLLLLLL.",
		"....LLLL....",
		"...LLLLLL...",
		"............",
		"............",
	],
}

# Labels below are translated where they are shown (map / modes briefing chips):
# i18n-const: TIME_NAMES, WEATHER_NAMES, EVENTS, MODS
const TIME_NAMES := {"day": "Daytime", "sunset": "Golden hour", "night": "Night flight"}
const WEATHER_NAMES := {"clear": "Clear skies", "rain": "Tropical rain", "snow": "Snowfall", "storm": "Thunderstorms"}
## event -> [icon, label]
const EVENTS := {
	"doctor": ["doctor", "Doctor on board"], "wifi": ["screen", "Entertainment outage"],
	"pet": ["dog", "Escaped dog"], "chicken": ["chicken", "Loose chicken"],
	"aurora": ["aurora", "Northern lights"], "coffee": ["coffee", "Captain's coffee"],
	"kid": ["kid", "Kid on the loose"], "snore": ["sleep", "Snorers"],
	"recline": ["fight", "Recline wars"], "bins": ["bag", "Bursting bins"],
	"proposal": ["ring", "Mid-air proposal"], "wine": ["wine", "The wine guy"],
	"unruly": ["unruly", "Unruly passenger"], "pilot": ["captain", "Pilot loo break"],
	"naptime": ["lullaby", "Nap time"], "emergency": ["brace", "Emergency landing"],
}
## mod -> [icon, label]
const MODS := {
	"vip": ["crown", "VIP cabin"], "vip_all": ["crown", "All VIPs"], "party": ["ball", "Party plane"],
	"tilt": ["tilt", "Tilting floor"], "ski_bags": ["ski", "Ski bags"],
	"dutyfree": ["perfume", "Duty-free"], "passports": ["passport", "Passport checks"],
	"celebrity": ["celeb", "Celebrity"], "emergency": ["brace", "Emergency!"], "toddlers": ["kid", "Toddlers"],
	"royals": ["crown", "Royal family"], "team": ["trophy", "Sports team"], "kit_bags": ["bag", "Kit bags"],
}

static var _tex := {}
static var _fonts := {}


static func pixel_font() -> Font:
	if not _fonts.has("p"):
		_fonts["p"] = load("res://assets/fonts/PixelifySans.ttf")
	return _fonts["p"]


static func caps_font() -> Font:
	if not _fonts.has("s"):
		_fonts["s"] = load("res://assets/fonts/Silkscreen.ttf")
	return _fonts["s"]


static func ls(size: int, col := Color.WHITE, outline := 0, caps := false) -> LabelSettings:
	var s := LabelSettings.new()
	s.font = caps_font() if caps else pixel_font()
	s.font_size = size
	s.font_color = col
	s.outline_size = outline
	s.outline_color = INK
	return s


static func label(text: String, size: int, col := Color.WHITE, outline := 0, caps := false) -> Label:
	var l := Label.new()
	l.text = text
	l.label_settings = ls(size, col, outline, caps)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Shrink a one-line label's font (down to min_ratio of its size) until its text fits max_w.
## For translated text that can run ~30% longer than the English.
static func fit(l: Label, max_w: float, min_ratio := 0.65) -> Label:
	var s: LabelSettings = l.label_settings
	if s == null or l.text == "":
		return l
	var f: Font = s.font if s.font else pixel_font()
	var txt := l.text.to_upper() if l.uppercase else l.text
	var base := s.font_size
	var fs := base
	while fs > int(base * min_ratio) and f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + s.outline_size > max_w:
		fs -= 1
	if fs != base:
		s = s.duplicate()
		s.font_size = fs
		l.label_settings = s
	return l


## For autowrapped labels: shrink the font until the longest single word fits max_w, so long
## compound words (German!) don't get split mid-word.
static func fit_words(l: Label, max_w: float, min_ratio := 0.7) -> Label:
	var s: LabelSettings = l.label_settings
	if s == null or l.text == "":
		return l
	var f: Font = s.font if s.font else pixel_font()
	var longest := ""
	for w in l.text.replace("\n", " ").replace("-", "- ").split(" ", false):
		if f.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, s.font_size).x > f.get_string_size(longest, HORIZONTAL_ALIGNMENT_LEFT, -1, s.font_size).x:
			longest = w
	var probe := Label.new()
	probe.text = longest
	probe.label_settings = s
	probe.uppercase = l.uppercase
	fit(probe, max_w, min_ratio)
	if probe.label_settings != s:
		l.label_settings = probe.label_settings
	probe.free()
	return l


static func shadowed(text: String, size: int, col := Color.WHITE, outline := 10) -> Label:
	var l := label(text, size, col, outline)
	l.label_settings.shadow_color = Color(0, 0, 0, 0.35)
	l.label_settings.shadow_offset = Vector2(0, maxf(3.0, size * 0.07))
	l.label_settings.shadow_size = 0
	return l


## Icon from this kit, falling back to the gameplay Icons set.
static func icon(name: String, scale := 1) -> Texture2D:
	var key := "%s_%d" % [name, scale]
	if _tex.has(key):
		return _tex[key]
	var img: Image = null
	if ART.has(name):
		img = _from_art(ART[name])
	else:
		match name:
			"sun": img = _sun()
			"moon": img = _moon()
			"sunset": img = _sunset()
			"clear": img = _cloud(false, "")
			"rain": img = _cloud(false, "rain")
			"storm": img = _cloud(true, "storm")
			"cloud": img = _cloud(false, "")
			"arrow_r": img = _from_art(ART.arrow)
			"arrow_l":
				img = _from_art(ART.arrow)
				img.flip_x()
			"arrow_d":
				img = _from_art(ART.arrow)
				img.rotate_90(CLOCKWISE)
			"arrow_u":
				img = _from_art(ART.arrow)
				img.rotate_90(COUNTERCLOCKWISE)
	if img == null:
		_tex[key] = Icons.tex(name, scale)
		return _tex[key]
	if scale > 1:
		img.resize(img.get_width() * scale, img.get_height() * scale, Image.INTERPOLATE_NEAREST)
	_tex[key] = ImageTexture.create_from_image(img)
	return _tex[key]


static func _blank() -> Image:
	var img := Image.create(14, 14, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


static func _from_art(art: Array) -> Image:
	var img := _blank()
	for y in art.size():
		var row: String = art[y]
		for x in row.length():
			if PAL.has(row[x]):
				img.set_pixel(x + 1, y + 1, PAL[row[x]])
	return _outline(img)


static func _outline(img: Image) -> Image:
	var out := img.duplicate()
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a > 0.5:
				continue
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + o
				if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and img.get_pixelv(q).a > 0.5:
					out.set_pixel(x, y, PAL.k)
					break
	return out


static func _disc(img: Image, c: Vector2, r: float, col: Color) -> void:
	for y in img.get_height():
		for x in img.get_width():
			if Vector2(x + 0.5, y + 0.5).distance_to(c) <= r:
				img.set_pixel(x, y, col)


static func _sun() -> Image:
	var img := _blank()
	var c := Vector2(7, 7)
	for i in 8:
		var d := Vector2.RIGHT.rotated(i * PI / 4.0)
		var p := c + d * 5.2
		img.set_pixel(clampi(int(p.x), 0, 13), clampi(int(p.y), 0, 13), PAL.y)
	_disc(img, c, 3.4, PAL.y)
	_disc(img, c + Vector2(-0.8, -0.8), 1.4, Color("fff3a0"))
	img.set_pixel(8, 9, PAL.Y)
	img.set_pixel(9, 8, PAL.Y)
	return _outline(img)


static func _moon() -> Image:
	var img := _blank()
	var c := Vector2(6.6, 7.2)
	var cut := Vector2(9.2, 5.2)
	for y in 14:
		for x in 14:
			var p := Vector2(x + 0.5, y + 0.5)
			if p.distance_to(c) <= 5.0 and p.distance_to(cut) > 4.2:
				img.set_pixel(x, y, PAL.m if p.distance_to(c) < 3.8 else Color("e8d9a0"))
	img.set_pixel(11, 10, PAL.w)
	img.set_pixel(12, 3, PAL.w)
	return _outline(img)


static func _sunset() -> Image:
	var img := _blank()
	var c := Vector2(7, 8.5)
	for y in 14:
		for x in 14:
			var p := Vector2(x + 0.5, y + 0.5)
			if p.distance_to(c) <= 4.6 and y <= 8:
				img.set_pixel(x, y, PAL.y if y < 6 else PAL.o)
	for x in range(1, 13):
		img.set_pixel(x, 9, PAL.r)
	for x in range(3, 11):
		if x % 3 != 0:
			img.set_pixel(x, 11, PAL.o)
	for i in [Vector2i(2, 4), Vector2i(11, 4), Vector2i(7, 1)]:
		img.set_pixelv(i, PAL.y)
	return _outline(img)


static func _cloud(dark: bool, extra: String) -> Image:
	var img := _blank()
	var base := Color("6d7486") if dark else PAL.w
	var shade := Color("4a5062") if dark else PAL.L
	var dy := -2.0 if extra != "" else 0.0
	for y in 14:
		for x in 14:
			var p := Vector2(x + 0.5, y + 0.5)
			var inside := p.distance_to(Vector2(4.5, 8.5 + dy)) < 2.8 or p.distance_to(Vector2(7.5, 7.0 + dy)) < 3.6 \
				or p.distance_to(Vector2(10.3, 8.8 + dy)) < 2.4 or (p.y > 7.5 + dy and p.y < 10.8 + dy and p.x > 3 and p.x < 11.5)
			if inside:
				img.set_pixel(x, y, shade if p.y > 9.4 + dy else base)
	if extra == "rain":
		for d in [Vector2i(4, 10), Vector2i(7, 11), Vector2i(10, 10), Vector2i(5, 12), Vector2i(9, 12)]:
			img.set_pixelv(d, PAL.C)
	elif extra == "storm":
		for d in [Vector2i(8, 8), Vector2i(7, 9), Vector2i(6, 10), Vector2i(7, 10), Vector2i(8, 10), Vector2i(7, 11), Vector2i(6, 12)]:
			img.set_pixelv(d, PAL.y)
	return _outline(img)


## A small icon TextureRect with nearest filtering.
static func icon_rect(name: String, px: float) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = icon(name)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(px, px)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


static func box(bg: Color, radius := 12, border := Color(0, 0, 0, 0), bw := 0, margin := 12.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.content_margin_left = margin
	sb.content_margin_right = margin
	sb.content_margin_top = margin * 0.6
	sb.content_margin_bottom = margin * 0.6
	return sb


## Chunky 3D-ish key/button glyph. Gamepad face buttons are drawn round and coloured.
static func keycap(text: String, size := 26) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad_cols := {"A": Color("4fc56a"), "B": Color("e8433f"), "X": Color("3f8fe8"), "Y": Color("f2c230")}
	var sb := StyleBoxFlat.new()
	var round := pad_cols.has(text)
	sb.bg_color = pad_cols.get(text, Color("f3efe4"))
	sb.border_color = (sb.bg_color.darkened(0.45))
	sb.border_width_bottom = maxi(3, size / 7)
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.set_corner_radius_all(size if round else maxi(5, size / 4))
	var h := size * 0.3
	sb.content_margin_left = h if round else h + 2
	sb.content_margin_right = h if round else h + 2
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	pc.add_theme_stylebox_override("panel", sb)
	if text.begins_with("@"):
		var ar := icon_rect("arrow_" + text.substr(1), size * 1.1)
		pc.add_child(ar)
		return pc
	var l := label(text, size, Color.WHITE if round else INK, 0, true)
	if round:
		l.label_settings.outline_size = 4
		l.label_settings.outline_color = sb.border_color
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if round:
		l.custom_minimum_size = Vector2(size * 0.75, 0)
	elif text.length() == 1:
		l.custom_minimum_size = Vector2(size * 0.85, 0)  # keep "." "/" "," keys a readable size
	pc.add_child(l)
	return pc


## Keys for an action on all input families, e.g. ["SPACE", "ENTER", "A"].
static func action_keys(action: String) -> Array:
	var out := []
	for d in ["kb0", "kb1", "pad0"]:
		var k := InputHub.hint(d, action)
		if not out.has(k):
			out.append(k)
	return out


## Hint row: [[keys(Array or String), "label"], ...]
## Keycap hint row; shrinks its text size until it fits max_w (translations run longer).
static func hint_bar(items: Array, size := 24, col := Color.WHITE, max_w := 1840.0) -> HBoxContainer:
	var row := _hint_row(items, size, col)
	var s := size
	while s > int(size * 0.7) and row.get_combined_minimum_size().x > max_w:
		row.free()
		s -= 1
		row = _hint_row(items, s, col)
	return row


static func _hint_row(items: Array, size: int, col: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(size * 1.4))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for it in items:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", int(size * 0.3))
		var keys: Array = it[0] if it[0] is Array else [it[0]]
		for i in keys.size():
			if i > 0:
				h.add_child(label("/", size, Color(col, 0.5), 6))
			var kc := keycap(keys[i], size)
			kc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(kc)
		var l := label(it[1], size + 2, col, 8)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(l)
		row.add_child(h)
	return row



## Overshooting ease-out (0..1 -> 0..1 with a little bounce past 1).
static func back_ease(x: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)

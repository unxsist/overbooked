class_name Icons
extends RefCounted
## Code-defined 12x12 pixel-art icons, turned into nearest-filtered textures.

const PAL := {
	"k": Color("1c1c24"), "w": Color("ffffff"), "b": Color("6b3d1f"), "B": Color("a0663a"),
	"c": Color("7fd0ff"), "C": Color("2f8fe0"), "r": Color("e8433f"), "R": Color("a52a26"),
	"y": Color("f7c843"), "Y": Color("c99a1e"), "g": Color("5ccb6b"), "G": Color("8a929e"),
	"L": Color("d3d8de"), "o": Color("f08a3a"), "p": Color("f59ac0"), "u": Color("4a78d0"),
	"U": Color("2c4f9a"), "s": Color("f5d0b0"), "n": Color("1f2a4d"), "v": Color("9a6be0"),
}

const ART := {
	"trolley": [
		"............",
		".kkkkkkkkk..",
		".kLLLLLLLk..",
		".krrrrrrrkkk",
		".kLLLLLLLk.k",
		".kLLkLLLLk.k",
		".kLLLLLLLk..",
		".kRRRRRRRk..",
		".kLLLLLLLk..",
		".kkkkkkkkk..",
		"..kk...kk...",
		"............",
	],
	"coffee": [
		"............",
		"...w..w.....",
		"....w..w....",
		"...w..w.....",
		"..kkkkkkk...",
		"..kwbbbwkkk.",
		"..kwwwwwk.k.",
		"..kwrrrwk.k.",
		"..kwwwwwkkk.",
		"..kwwwwwk...",
		"...kkkkk....",
		"............",
	],
	"water": [
		"............",
		"...kkkkkk...",
		"...kccccck..",
		"...kwcccck..",
		"...kCCCCCk..",
		"...kCwCCCk..",
		"...kCCCCCk..",
		"....kCCCk...",
		"....kCCCk...",
		"....kkkkk...",
		"............",
		"............",
	],
	"meal": [
		"............",
		"....kkkk....",
		"..kkooyokk..",
		".koyooooyok.",
		".kooooooook.",
		"kgggggggggk.",
		"kbbbbbbbbbbk",
		"kyyyyyyyyyyk",
		".krrrrrrrrk.",
		".koooooooook",
		"..kkkkkkkk..",
		"............",
	],
	"snack": [
		"............",
		"...ywyyw....",
		"..ywyywyy...",
		"..kkkkkkk...",
		"..krwrwrk...",
		"..krwrwrk...",
		"...rwrwr....",
		"...krwrk....",
		"...krwrk....",
		"...kkkkk....",
		"............",
		"............",
	],
	"blanket": [
		"............",
		"............",
		".kkkkkkkkkk.",
		".kuuuuuuuuk.",
		".kuwuuwuuuk.",
		".kUUUUUUUUk.",
		".kuuuuuuuuk.",
		".kuuwuuuwuk.",
		".kUUUUUUUUk.",
		".kkkkkkkkkk.",
		"............",
		"............",
	],
	"trash": [
		"............",
		".....kk.....",
		"....kyyk....",
		"....kwwk....",
		"...kwwwwk...",
		"..kwwLwwwk..",
		"..kwwwwLwk..",
		"..kwLwwwwk..",
		"..kwwwwwwk..",
		"...kkkkkk...",
		"............",
		"............",
	],
	"call": [
		"............",
		".....kk.....",
		"....kyyk....",
		"...kyyyyk...",
		"...kywyyk...",
		"...kywyyk...",
		"..kyyyyyyk..",
		"..kyyyyyyk..",
		".kkkkkkkkkk.",
		".....kk.....",
		"............",
		"............",
	],
	"baby": [
		"............",
		"...kkkkkk...",
		"..kssssssk..",
		".ksskssksk..",
		".kssssssssk.",
		".ksskkkkssk.",
		".kssrrrrssk.",
		"..ksskksk...",
		"...kkkkk....",
		"..c.....c...",
		".c.......c..",
		"............",
	],
	"bag": [
		"............",
		"....kkkk....",
		"....k..k....",
		"..kkkkkkkk..",
		"..kvvvvvvk..",
		"..kvvvvvvk..",
		"..kkkkkkkk..",
		"..kvvvvvvk..",
		"..kvvvvvvk..",
		"..kkkkkkkk..",
		"...k....k...",
		"............",
	],
	"toilet": [
		"............",
		"..kkkk......",
		"..kwwk......",
		"..kwwk......",
		"..kwwkkkkk..",
		"..kwwwwwwwk.",
		"..kLLLLLLk..",
		"...kwwwwk...",
		"....kwwk....",
		"....kkkk....",
		"............",
		"............",
	],
	"angry": [
		"............",
		"....kkkk....",
		"...krrrrk...",
		"...krrrrk...",
		"...krrrrk...",
		"...krrrrk...",
		"....krrk....",
		"....krrk....",
		".....kk.....",
		"....krrk....",
		"....kkkk....",
		"............",
	],
	"heart": [
		"............",
		"............",
		"..kkk..kkk..",
		".kpppkkpppk.",
		".kpwpppppppk",
		".kppppppppk.",
		"..kppppppk..",
		"...kppppk...",
		"....kppk....",
		".....kk.....",
		"............",
		"............",
	],
	"question": [
		"............",
		"....kkkk....",
		"...kyyyyk...",
		"..kyykkyyk..",
		"...kk.kyyk..",
		".....kyyk...",
		"....kyyk....",
		"....kyyk....",
		".....kk.....",
		"....kyyk....",
		"....kkkk....",
		"............",
	],
	"fire": [
		"............",
		".....k......",
		"....krk.....",
		"....krrk.k..",
		"...krrrkkrk.",
		"..krroorrrk.",
		"..kroooyork.",
		"..kroyyyork.",
		"..kroyyyork.",
		"...krooork..",
		"....kkkkk...",
		"............",
	],
	"clean": [
		"............",
		".......kk...",
		"......kyyk..",
		".....kyyk...",
		"....kyyk....",
		"...kBBk.....",
		"..kBBBBk....",
		".kgggggk....",
		".kgggggk.c..",
		"..kkkkk.c.c.",
		"............",
		"............",
	],
	"sleep": [
		"............",
		"......kkkkk.",
		"......kwwwk.",
		".......kwk..",
		"..kkkk.kwwk.",
		"..kwwk.kkkk.",
		"...kwk......",
		"..kwwk......",
		"..kkkk......",
		"............",
		"............",
		"............",
	],
	"seat": [
		"............",
		"...kkkk.....",
		"..kuuuuk....",
		"..kuuuuk....",
		"..kuuuuk....",
		"..kuuuukkkk.",
		"..kuuuuuuuk.",
		"..kUUUUUUUk.",
		"..kkkkkkkkk.",
		"..k......k..",
		"..k......k..",
		"............",
	],
	"star": [
		"............",
		".....kk.....",
		"....kyyk....",
		"....kyyk....",
		"kkkkkyykkkkk",
		"kyyyyyyyyyyk",
		".kkyyyyyykk.",
		"..kyyyyyyk..",
		"..kyykkyyk..",
		".kyyk..kyyk.",
		".kkk....kkk.",
		"............",
	],
	"wine": [
		"............",
		"..kkkkkkk...",
		"..kwwwwwk...",
		"..krrrrrk...",
		"..krRrrrk...",
		"...krrrk....",
		"....kkk.....",
		".....k......",
		".....k......",
		"...kkkkk....",
		"............",
		"............",
	],
	"ring": [
		"............",
		".....kk.....",
		"....kcck....",
		"...kcwcck...",
		"....kcck....",
		"...kykkyk...",
		"..ky....yk..",
		"..ky....yk..",
		"..ky....yk..",
		"...kyyyyk...",
		"....kkkk....",
		"............",
	],
	"doctor": [
		"............",
		"..kkkkkkkk..",
		"..kwwwwwwk..",
		"..kwwrrwwk..",
		"..kwwrrwwk..",
		"..krrrrrrk..",
		"..krrrrrrk..",
		"..kwwrrwwk..",
		"..kwwrrwwk..",
		"..kwwwwwwk..",
		"..kkkkkkkk..",
		"............",
	],
	"dog": [
		"............",
		"..kk....kk..",
		".kBBk..kBBk.",
		".kBBBkkBBBk.",
		"..kBBBBBBk..",
		"..kBkBBkBk..",
		"..kBBBBBBk..",
		"...kBkkBk...",
		"...kBBBBk...",
		"....kppk....",
		".....kk.....",
		"............",
	],
	"screen": [
		"............",
		".kkkkkkkkkk.",
		".kGGGGGGGGk.",
		".kGrGGGGrGk.",
		".kGGrGGrGGk.",
		".kGGGrrGGGk.",
		".kGGGrrGGGk.",
		".kGGrGGrGGk.",
		".kGrGGGGrGk.",
		".kkkkkkkkkk.",
		"....kkkk....",
		"............",
	],
	"belt": [
		"............",
		"............",
		"............",
		"kkkkk..kkkkk",
		"uuuuk..kuuuu",
		"UUUUkkkkUUUU",
		"uuuukLLkuuuu",
		"UUUUkkkkUUUU",
		"kkkkk..kkkkk",
		"............",
		"............",
		"............",
	],
	"tray": [
		"............",
		"............",
		"..kkkkkkkk..",
		"..kLLLLLLk..",
		"..kLLLLLLk..",
		"..kkkkkkkk..",
		"...k....k...",
		"...k....k...",
		"..kkk..kkk..",
		"............",
		".r.r.r.r.r..",
		"............",
	],
	"phone": [
		"............",
		"....kkkk....",
		"...kkkkkk...",
		"...kccccck..",
		"...kcwcccc..",
		"...kccccck..",
		"...kccccck..",
		"...kccccck..",
		"...kkkkkkk..",
		"...kkkLkkk..",
		"....kkkkk...",
		"............",
	],
	"music": [
		"............",
		".....kkkkkk.",
		".....kvvvvk.",
		".....kkkkvk.",
		".....k...vk.",
		".....k...vk.",
		"..kkkk.kkvk.",
		".kvvvk.kvvk.",
		".kvvvk.kvvk.",
		"..kkk...kk..",
		"............",
		"............",
	],
	"chatter": [
		"............",
		".kkkkkkkkkk.",
		"kwwwwwwwwwwk",
		"kwkwkwkwkwwk",
		"kwwwwwwwwwwk",
		"kwkkwkwkkwwk",
		"kwwwwwwwwwwk",
		".kkkwwkkkkk.",
		"...kwk......",
		"...kk.......",
		"............",
		"............",
	],
	"fight": [
		"............",
		"...kk..kk...",
		"..kyyk.kyk..",
		"..kyyykyyk..",
		"...kyyyyk...",
		"..kkyrryk...",
		".kyyyrryyk..",
		"..kkyyyykk..",
		"...kyk.kyk..",
		"...kk...kk..",
		"............",
		"............",
	],
	"captain": [
		"............",
		"..kkkkkkkk..",
		".knnnnnnnnk.",
		".knnnyynnnk.",
		".kkkkkkkkkk.",
		"..kssssssk..",
		"..kskssksk..",
		"..kssssssk..",
		"..ksskksk...",
		"...kkkkk....",
		"............",
		"............",
	],
	"sit": [
		"............",
		"....kkk.....",
		"...kuuuk....",
		"...kuuuk....",
		"...kuuukkkk.",
		"...kuuuuuuk.",
		"...kUUUUUUk.",
		"...kkkkkkkk.",
		"...k.....k..",
		"..kkk...kkk.",
		"............",
		"............",
	],
	"bye": [
		"............",
		"...k.k.k....",
		"..kskskskk..",
		"..ksssssk...",
		".kksssssk...",
		".ksssssk....",
		"..kssssk....",
		"...kssk.....",
		"....kk......",
		"............",
		"............",
		"............",
	],
	"lost": [
		"............",
		".....kk.....",
		"....kyyk....",
		"....kyyk....",
		"....kyyk....",
		"....kyyk....",
		"....kyyk....",
		".....kk.....",
		"............",
		"....kyyk....",
		"....kkkk....",
		"............",
	],
	"chicken": [
		"............",
		"....rr......",
		"...kwwk.....",
		"..kwwkwk....",
		".ykwwwwk....",
		"..kwwwwwkk..",
		"..kwwwwwwwk.",
		"..kwwwwwwwk.",
		"...kwwwwwk..",
		"....kkkkk...",
		".....y.y....",
		"............",
	],
	"beachball": [
		"............",
		"....kkkk....",
		"...krrwwk...",
		"..krrrwwwk..",
		"..krrwwwCk..",
		"..kyyywCCk..",
		"..kyyyCCCk..",
		"..kyyCCCCk..",
		"...kyCCCk...",
		"....kkkk....",
		"............",
		"............",
	],
	"aurora": [
		"............",
		".g...v..g...",
		".g..gv.gg...",
		"gg.gvvgg..v.",
		"g.ggvgg..vv.",
		".gg.gg..vv..",
		"..gggggvv...",
		"...gggvv....",
		"............",
		"kkkkkkkkkkkk",
		"kGkGGGGkGGkk",
		"kkkkkkkkkkkk",
	],
	"coin": [
		"............",
		"...kkkkkk...",
		"..kyyyyyyk..",
		".kyyYyyYyyk.",
		".kyyYyyyyyk.",
		".kyyyYyyyyk.",
		".kyyyyYyyyk.",
		".kyyYyyYyyk.",
		"..kyyyyyyk..",
		"...kkkkkk...",
		"............",
		"............",
	],
}

static var _tex := {}


static func image(name: String, scale := 1) -> Image:
	var art: Array = ART.get(name, S2Icons.ART.get(name, ART["question"]))
	var h := art.size()
	var w: int = art[0].length()
	var img := Image.create(w * scale, h * scale, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		var row: String = art[y]
		for x in w:
			var ch := row[x]
			if PAL.has(ch):
				for sy in scale:
					for sx in scale:
						img.set_pixel(x * scale + sx, y * scale + sy, PAL[ch])
	return img


static func tex(name: String, scale := 1) -> ImageTexture:
	var key := "%s_%d" % [name, scale]
	if not _tex.has(key):
		_tex[key] = ImageTexture.create_from_image(image(name, scale))
	return _tex[key]


## Speech bubble (18x19) with the icon inside; border tinted by `tint`.
static func bubble(name: String, tint := Color.WHITE) -> ImageTexture:
	var key := "bubble_%s_%s" % [name, tint.to_html()]
	if _tex.has(key):
		return _tex[key]
	var w := 18
	var h := 19
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var k: Color = PAL["k"]
	for y in 16:
		for x in w:
			var corner := (x == 0 or x == w - 1) and (y == 0 or y == 15)
			if corner:
				continue
			var edge := x == 0 or x == w - 1 or y == 0 or y == 15 or ((x == 1 or x == w - 2) and (y == 1 or y == 14))
			img.set_pixel(x, y, k if edge else tint)
	# tail
	for i in 3:
		for x in range(7 + i, 11 - i):
			img.set_pixel(x, 16 + i, tint)
		img.set_pixel(6 + i, 16 + i, k)
		img.set_pixel(11 - i, 16 + i, k)
	img.set_pixel(8, 18, k)
	img.set_pixel(9, 18, k)
	var icon := image(name)
	img.blend_rect(icon, Rect2i(0, 0, 12, 12), Vector2i(3, 2))
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t


## Pixel progress bar texture (18x4), fill quantized to 16 steps.
static func bar(fraction: float, fill: Color) -> ImageTexture:
	var steps := clampi(int(round(fraction * 16.0)), 0, 16)
	var key := "bar_%d_%s" % [steps, fill.to_html()]
	if _tex.has(key):
		return _tex[key]
	var img := Image.create(18, 4, false, Image.FORMAT_RGBA8)
	img.fill(PAL["k"])
	for x in 16:
		for y in 2:
			img.set_pixel(1 + x, 1 + y, fill if x < steps else Color("3a3f4a"))
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t


## 14x14 passenger portrait from a look dictionary (hair, skin, eyes, shirt).
static func portrait(look: Dictionary) -> ImageTexture:
	var skin: Color = look.get("skin", Color("f5d0b0"))
	var hair: Color = look.get("hair", Color("2b1d14"))
	var shirt: Color = look.get("shirt", Color("4fa3e0"))
	var style: int = look.get("hair_style", 0)
	var acc: String = look.get("accessory", "")
	var key := "portrait_%s_%s_%s_%d_%s" % [skin.to_html(), hair.to_html(), shirt.to_html(), style, acc]
	if _tex.has(key):
		return _tex[key]
	var img := Image.create(14, 14, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var k: Color = PAL["k"]
	# shoulders
	for y in range(11, 14):
		for x in range(2, 12):
			img.set_pixel(x, y, shirt)
	# face
	for y in range(3, 11):
		for x in range(3, 11):
			img.set_pixel(x, y, skin)
	# hair
	if style != 3:
		for x in range(3, 11):
			img.set_pixel(x, 2, hair)
			img.set_pixel(x, 3, hair)
		img.set_pixel(3, 4, hair)
		img.set_pixel(10, 4, hair)
		if style == 1 or style == 5:
			for y in range(3, 11):
				img.set_pixel(2, y, hair)
				img.set_pixel(11, y, hair)
		if style == 2:
			for x in range(6, 8):
				img.set_pixel(x, 0, hair)
				img.set_pixel(x, 1, hair)
		if style == 4:
			for x in [3, 5, 7, 9]:
				img.set_pixel(x, 1, hair)
	else:
		img.set_pixel(3, 6, hair)
		img.set_pixel(10, 6, hair)
	# eyes, blush, mouth
	img.set_pixel(5, 6, k)
	img.set_pixel(5, 7, k)
	img.set_pixel(8, 6, k)
	img.set_pixel(8, 7, k)
	img.set_pixel(4, 8, Color("f4a3a3"))
	img.set_pixel(9, 8, Color("f4a3a3"))
	img.set_pixel(6, 9, Color("a8413f"))
	img.set_pixel(7, 9, Color("a8413f"))
	match acc:
		"glasses", "sunglasses":
			for x in range(4, 10):
				img.set_pixel(x, 6, k)
		"cap":
			for x in range(2, 12):
				img.set_pixel(x, 2, look.get("acc_color", Color.RED))
				img.set_pixel(x, 3, look.get("acc_color", Color.RED))
		"beard":
			for x in range(4, 10):
				img.set_pixel(x, 10, hair)
			img.set_pixel(4, 9, hair)
			img.set_pixel(9, 9, hair)
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

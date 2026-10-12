class_name Models
extends RefCounted
## Procedural voxel model library. All models face -Z (Godot forward).
## S is the prop/character voxel size, SHELL is the coarser cabin structure size.

const S := 0.0625
const SHELL := 0.125

const SKIN := [Color("f7c6a0"), Color("e8ae80"), Color("c68a58"), Color("8d5a3a"), Color("5e3a24"), Color("fbd5b4")]
const HAIR := [Color("2b1d14"), Color("5a3a22"), Color("b5752e"), Color("e8c66a"), Color("d8d8d8"), Color("1a1a1a"), Color("a33a2a"), Color("6b4d9a")]
const SHIRTS := [Color("e85d5d"), Color("4fa3e0"), Color("7ec850"), Color("f2b63d"), Color("b26fd6"), Color("f28cb1"), Color("3fc1b0"), Color("f0f0f0"), Color("555b6e"), Color("e07b39")]
const PANTS := [Color("2f3b59"), Color("3d3d3d"), Color("6b5a44"), Color("4a6b8a"), Color("7a2f3a")]
const NAVY := Color("1f2a4d")
const METAL := Color("b9c0c9")
const METAL_DARK := Color("7b838e")
const WHITE := Color("f4f4f0")


# ---------------------------------------------------------------- characters

## Facial expressions understood by head() / face(). "blink" is used by Rig.
const EXPRESSIONS := ["neutral", "happy", "angry", "worried", "sleep", "shock", "sick", "love", "blink"]
## Number of hair styles head() knows (0 short, 1 long, 2 bun, 3 bald, 4 spiky, 5 afro,
## 6 ponytail, 7 pigtails, 8 mohawk, 9 curly, 10 long straight, 11 buzz, 12 bob).
const HAIR_STYLES := 13
const ELDER_HAIR := [Color("d8d8d8"), Color("f0efe9"), Color("b4b4bc"), Color("9a9aa2")]
const GOLD := Color("e8c04a")
const FACE_EYE := Color("1a1a24")
const FACE_MOUTH := Color("7a2630")
const FACE_TONGUE := Color("f2707e")
const FACE_BLUSH := Color("f58e98")
## Hats that replace whatever hair sticks out above the head.
const _FULL_HATS := ["cap", "crew_hat", "pilot_hat", "beanie", "sun_hat", "cowboy", "fedora"]

static var _tint_mats := {}


## Chibi head (8x7x7) with the face on -Z.
## accessory: one or more "+"-joined tokens: glasses, sunglasses, gold_shades, cap, beard,
##   moustache, crew_hat, pilot_hat, headphones, beanie, sun_hat, cowboy, fedora, hibiscus,
##   flower_crown, bow, earrings.
## extra: cap / crew hat colour. hat_color: colour of other hats and bows (defaults to extra).
## expression: one of EXPRESSIONS, or "none" for a blank face (Rig adds a face() decal on top).
static func head(skin: Color, hair: Color, style: int, accessory := "", extra := Color.WHITE,
		expression := "neutral", hat_color := Color.TRANSPARENT) -> Mesh:
	var key := "head3_%s_%s_%d_%s_%s_%s_%s" % [skin.to_html(), hair.to_html(), style, accessory,
		extra.to_html(), expression, hat_color.to_html()]
	return Vox.cached(key, func():
		var v := Vox.new()
		var sk := skin
		if expression != "none":
			sk = skin * face_tint(expression)
		var hc := hat_color if hat_color.a > 0.0 else extra
		var acc := accessory.split("+", false)
		v.box(0, 0, 0, 8, 7, 7, sk)
		v.box(1, -1, 1, 7, 0, 6, sk.darkened(0.12))  # neck
		v.box(-1, 2, 3, 0, 4, 5, sk.darkened(0.05)).box(8, 2, 3, 9, 4, 5, sk.darkened(0.05))  # ears
		if expression != "none":
			paint_face(v, expression, 0)
		_hair(v, hair, style, sk)
		for a in acc:
			if a in _FULL_HATS:
				v.clear_box(-2, 8, -2, 10, 14, 10)
		for a in acc:
			_accessory(v, a, hair, extra, hc)
		return v.build(S, Vector3(4, 0, 3.5)))


## Thin face decal (eyes, brows, mouth, blush) for the 8-wide face plane of head().
## Built in face space: x 0..7, y 0..6, one voxel deep; pivot at the face plane.
static func face(expression: String) -> Mesh:
	return Vox.cached("face2_" + expression, func():
		var v := Vox.new()
		paint_face(v, expression, 0)
		return v.build(S, Vector3(4, 0, 1), 0.0))


## Skin multiplier for an expression (angry flushes red, sick turns green).
static func face_tint(expression: String) -> Color:
	match expression:
		"angry": return Color(1.0, 0.8, 0.76)
		"sick": return Color(0.8, 1.0, 0.68)
	return Color.WHITE


## Shared tinted copy of the voxel material (used on a Rig head for angry/sick).
static func tint_material(expression: String) -> Material:
	var t := face_tint(expression)
	if t == Color.WHITE:
		return null
	if not _tint_mats.has(expression):
		var m: StandardMaterial3D = Vox.opaque_material().duplicate()
		m.albedo_color = t
		_tint_mats[expression] = m
	return _tint_mats[expression]


## Draws an expression on the face plane at depth z (x 0..7 across, y 0 = chin).
static func paint_face(v: Vox, e: String, z: int) -> void:
	var eye := FACE_EYE
	var hl := Color.WHITE
	var blush := FACE_BLUSH
	match e:
		"happy", "love":
			if e == "love":
				var heart := Color("ff2f6e")
				for ex in [0, 5]:
					v.put(ex, 4, z, heart, 1.4).put(ex + 2, 4, z, heart, 1.4)
					v.box(ex, 3, z, ex + 3, 4, z + 1, heart, 1.4)
					v.put(ex + 1, 2, z, heart, 1.4)
			else:
				for ex in [0, 5]:
					v.put(ex, 3, z, eye).put(ex + 1, 4, z, eye).put(ex + 2, 3, z, eye)
			v.box(2, 1, z, 6, 2, z + 1, FACE_MOUTH)
			v.box(3, 0, z, 5, 1, z + 1, FACE_TONGUE)
			v.put(0, 1, z, Color("ff7f8c")).put(7, 1, z, Color("ff7f8c"))
		"angry":
			v.put(1, 2, z, eye).put(2, 2, z, eye).put(1, 3, z, eye)
			v.put(6, 2, z, eye).put(5, 2, z, eye).put(6, 3, z, eye)
			v.put(0, 5, z, eye).put(1, 5, z, eye).put(2, 4, z, eye).put(3, 4, z, eye)
			v.put(7, 5, z, eye).put(6, 5, z, eye).put(5, 4, z, eye).put(4, 4, z, eye)
			v.put(2, 3, z, Color("ffb0a0")).put(5, 3, z, Color("ffb0a0"))
			v.box(3, 1, z, 5, 2, z + 1, FACE_MOUTH)
			v.put(2, 0, z, FACE_MOUTH).put(5, 0, z, FACE_MOUTH)
			v.put(0, 1, z, Color("e8504a")).put(7, 1, z, Color("e8504a"))
		"worried":
			for ex in [1, 5]:
				v.box(ex, 2, z, ex + 2, 4, z + 1, eye)
				v.put(ex + 1, 3, z, hl)
			v.put(1, 4, z, eye).put(2, 5, z, eye).put(6, 4, z, eye).put(5, 5, z, eye)
			v.put(3, 1, z, FACE_MOUTH).put(4, 1, z, FACE_MOUTH).put(2, 0, z, FACE_MOUTH).put(5, 0, z, FACE_MOUTH)
			v.put(7, 5, z, Color("8fd3ff"), 1.1).put(7, 4, z, Color("5cb8ff"), 1.1)
		"sleep", "blink":
			for ex in [1, 5]:
				v.box(ex, 2, z, ex + 2, 3, z + 1, eye)
			if e == "sleep":
				v.put(0, 3, z, eye).put(7, 3, z, eye)
				v.put(4, 1, z, FACE_MOUTH)
				v.put(5, 0, z, Color("bfe8ff"), 1.2)
			else:
				v.box(3, 1, z, 5, 2, z + 1, FACE_MOUTH)
			v.put(0, 1, z, blush).put(7, 1, z, blush)
		"shock":
			for ex in [1, 5]:
				v.box(ex, 2, z, ex + 2, 5, z + 1, eye)
				v.put(ex + 1, 4, z, hl)
			v.box(3, 0, z, 5, 2, z + 1, FACE_MOUTH)
		"sick":
			var lid := Color("4f6b3a")
			for ex in [1, 5]:
				v.box(ex, 2, z, ex + 2, 3, z + 1, eye)
				v.box(ex, 3, z, ex + 2, 4, z + 1, lid)
			v.put(2, 1, z, lid).put(3, 0, z, lid).put(4, 1, z, lid).put(5, 0, z, lid)
			v.put(7, 5, z, Color("8fd3ff"), 1.1)
		"none":
			pass
		_:  # neutral: big shiny eyes, little smile, rosy cheeks
			for ex in [1, 5]:
				v.box(ex, 2, z, ex + 2, 5, z + 1, eye)
				v.put(ex + 1, 4, z, hl)
			v.box(3, 1, z, 5, 2, z + 1, FACE_MOUTH)
			v.put(0, 1, z, blush).put(7, 1, z, blush)


static func _hair(v: Vox, hair: Color, style: int, skin: Color) -> void:
	var dark := hair.darkened(0.18)
	match style:
		0:  # short
			v.box(0, 6, 0, 8, 8, 7, hair).box(0, 3, 5, 8, 7, 7, hair)
			v.box(0, 4, 1, 1, 7, 5, hair).box(7, 4, 1, 8, 7, 5, hair)
			v.box(1, 6, -1, 6, 7, 0, hair)
		1:  # long
			v.box(-1, 6, -1, 9, 8, 7, hair).box(-1, 0, 4, 9, 7, 8, hair)
			v.box(-1, 0, 0, 0, 7, 4, hair).box(8, 0, 0, 9, 7, 4, hair)
			v.box(2, 6, -1, 8, 7, 0, hair)
		2:  # bun
			v.box(0, 6, 0, 8, 8, 7, hair).box(0, 3, 5, 8, 7, 7, hair)
			v.box(0, 5, 1, 1, 7, 5, hair).box(7, 5, 1, 8, 7, 5, hair)
			v.box(3, 8, 3, 6, 10, 6, hair).box(3, 8, 3, 6, 9, 6, dark)
		3:  # bald with side hair
			v.box(-1, 2, 2, 0, 5, 7, hair).box(8, 2, 2, 9, 5, 7, hair).box(0, 2, 6, 8, 5, 7, hair)
			v.put(2, 6, 1, skin.lightened(0.25)).put(3, 6, 1, skin.lightened(0.15))
		4:  # spiky
			v.box(0, 6, 0, 8, 8, 7, hair).box(0, 3, 5, 8, 7, 7, hair)
			for x in [0, 2, 4, 6]:
				v.put(x, 8, 1, hair).put(x + 1, 8, 4, hair)
			v.put(1, 9, 2, hair).put(4, 9, 3, hair).put(6, 9, 5, hair)
			v.box(1, 6, -1, 7, 7, 0, hair)
		5:  # afro
			v.box(-1, 4, -1, 9, 10, 8, hair).clear_box(0, 4, -1, 8, 6, 0)
			v.box(0, 10, 1, 8, 11, 7, hair)
		6:  # ponytail with a scrunchie
			v.box(0, 6, 0, 8, 8, 7, hair).box(0, 3, 5, 8, 7, 7, hair)
			v.box(0, 4, 1, 1, 7, 5, hair).box(7, 4, 1, 8, 7, 5, hair)
			v.box(0, 6, -1, 5, 7, 0, hair)
			v.box(3, 6, 7, 5, 8, 8, Color("ff5f8f"))
			v.box(3, 5, 8, 5, 8, 10, hair).box(3, 2, 9, 5, 5, 11, hair).put(3, 1, 10, dark)
		7:  # pigtails
			v.box(0, 6, 0, 8, 8, 7, hair).box(0, 3, 5, 8, 7, 7, hair)
			v.box(0, 4, 1, 1, 7, 5, hair).box(7, 4, 1, 8, 7, 5, hair)
			v.box(0, 6, -1, 8, 7, 0, hair).put(3, 7, 0, dark).put(4, 7, 0, dark)
			v.box(-3, 2, 2, -1, 7, 5, hair).box(9, 2, 2, 11, 7, 5, hair)
			v.box(-3, 1, 3, -1, 2, 4, dark).box(9, 1, 3, 11, 2, 4, dark)
			v.put(-1, 6, 3, Color("ff5f8f")).put(8, 6, 3, Color("ff5f8f"))
		8:  # mohawk
			var fuzz := hair.lerp(skin, 0.55)
			v.box(0, 6, 0, 8, 7, 7, fuzz).box(0, 3, 6, 8, 6, 7, fuzz)
			v.box(3, 6, -1, 5, 9, 7, hair).box(3, 9, 0, 5, 10, 6, hair).box(3, 10, 1, 5, 11, 4, hair)
			v.box(3, 4, 7, 5, 7, 8, hair)
		9:  # curly
			v.box(-1, 5, -1, 9, 8, 8, hair).box(-1, 1, 3, 9, 6, 8, hair)
			v.clear_box(0, 5, -1, 8, 6, 0)
			for x in range(-1, 9):
				for z in range(-1, 8):
					if (x + z) % 2 == 0:
						v.put(x, 8, z, hair)
					elif (x * 3 + z) % 4 == 0:
						v.put(x, 7, z, dark)
			for y in range(2, 7):
				for z in range(2, 8):
					if (y + z) % 3 == 0:
						v.put(-2, y, z, hair).put(9, y, z, hair)
			v.put(0, 6, -1, hair).put(2, 6, -1, hair).put(5, 6, -1, hair).put(7, 6, -1, hair)
		10:  # long straight, side part
			v.box(-1, 6, -1, 9, 8, 7, hair).box(-1, -2, 4, 9, 7, 8, hair)
			v.box(-1, -2, 0, 0, 7, 4, hair).box(8, -2, 0, 9, 7, 4, hair)
			v.box(3, 6, -1, 8, 7, 0, hair).box(6, 5, -1, 8, 6, 0, hair).box(0, 6, -1, 2, 7, 0, hair)
			v.box(2, 7, 0, 3, 8, 4, dark)
		11:  # buzz cut
			var buzz := hair.lerp(skin, 0.3)
			v.box(0, 6, 0, 8, 7, 7, buzz).box(0, 7, 1, 8, 8, 7, buzz)
			v.box(0, 3, 6, 8, 6, 7, buzz).box(0, 4, 2, 1, 6, 6, buzz).box(7, 4, 2, 8, 6, 6, buzz)
		12:  # bob with straight fringe
			v.box(-1, 6, -1, 9, 8, 8, hair).box(-1, 1, 0, 0, 7, 8, hair).box(8, 1, 0, 9, 7, 8, hair)
			v.box(0, 1, 6, 8, 7, 8, hair).box(0, 5, -1, 8, 6, 0, hair)
			v.box(-1, 1, 0, 0, 2, 8, dark).box(8, 1, 0, 9, 2, 8, dark)


static func _accessory(v: Vox, a: String, hair: Color, extra: Color, hc: Color) -> void:
	match a:
		"glasses":
			var g := Color("b8483a")
			v.box(0, 5, -1, 8, 6, 0, g)
			v.box(0, 2, -1, 1, 5, 0, g).box(7, 2, -1, 8, 5, 0, g).box(3, 4, -1, 5, 5, 0, g)
			v.box(-1, 4, 0, 0, 5, 4, g).box(8, 4, 0, 9, 5, 4, g)
		"sunglasses", "gold_shades":
			var rim := GOLD if a == "gold_shades" else Color("15151a")
			v.box(0, 2, -1, 8, 5, 0, Color("15151a")).box(0, 5, -1, 8, 6, 0, rim)
			v.clear_box(3, 2, -1, 5, 4, 0)
			v.put(1, 4, -1, Color("7a7a96")).put(5, 4, -1, Color("7a7a96")).put(2, 3, -1, Color("3a3a4a")).put(6, 3, -1, Color("3a3a4a"))
			v.box(-1, 4, 0, 0, 6, 4, rim).box(8, 4, 0, 9, 6, 4, rim)
		"cap":
			v.box(-1, 7, -1, 9, 9, 8, hc).box(0, 7, -4, 8, 8, -1, hc.darkened(0.15))
			v.box(3, 9, 2, 5, 10, 4, hc.lightened(0.25))
			v.box(2, 8, -2, 6, 9, -1, Color.WHITE)
		"beard":
			v.box(0, -1, -1, 8, 1, 0, hair).box(1, -2, 0, 7, -1, 4, hair)
			v.box(0, 1, -1, 2, 2, 0, hair).box(6, 1, -1, 8, 2, 0, hair)
			v.box(0, 0, 0, 1, 4, 4, hair).box(7, 0, 0, 8, 4, 4, hair)
		"moustache":
			var m := hair.darkened(0.1)
			v.box(2, 1, -1, 6, 2, 0, m).put(1, 0, -1, m).put(6, 0, -1, m)
		"crew_hat":
			# player-colour pillbox with a navy band and a gold pin
			v.box(1, 8, 1, 7, 11, 6, extra).box(1, 8, 1, 7, 9, 6, NAVY)
			v.box(2, 11, 2, 6, 12, 5, extra.lightened(0.18))
			v.put(3, 9, 0, GOLD, 1.4).put(4, 9, 0, GOLD, 1.4)
		"pilot_hat":
			var navy := Color("1b2440")
			v.box(-1, 7, -1, 9, 10, 8, navy).box(-1, 7, -1, 9, 8, 8, extra)
			v.box(0, 7, -3, 8, 8, -1, Color("15151a"))
			v.put(3, 9, -2, GOLD, 1.5).put(4, 9, -2, GOLD, 1.5)
		"headphones":
			var hp := Color("303036")
			v.box(-1, 2, 2, 0, 5, 5, hp).box(8, 2, 2, 9, 5, 5, hp).box(-1, 8, 3, 9, 9, 4, hp)
			v.box(-1, 5, 3, 0, 8, 4, hp).box(8, 5, 3, 9, 8, 4, hp)
			v.box(-2, 3, 3, -1, 5, 4, hc).box(9, 3, 3, 10, 5, 4, hc)
		"beanie":
			v.box(-1, 6, -1, 9, 8, 8, hc.darkened(0.15))
			for x in range(-1, 9, 2):
				v.box(x, 6, -1, x + 1, 8, 0, hc.darkened(0.28))
			v.box(0, 8, 0, 8, 10, 7, hc).box(1, 10, 1, 7, 11, 6, hc)
			v.box(3, 11, 2, 5, 13, 5, Color("f4f4f0"))
		"sun_hat":
			v.box(-2, 7, -2, 10, 8, 9, hc.lightened(0.08)).box(-1, 7, -3, 9, 8, -2, hc.lightened(0.08))
			v.box(1, 8, 1, 7, 11, 6, hc).box(1, 8, 1, 7, 9, 6, Color("e85d7a"))
			v.box(6, 9, 0, 8, 10, 1, Color("ff8fb0"))
		"cowboy":
			v.box(-1, 7, -2, 9, 8, 9, hc).box(-2, 8, -1, -1, 9, 8, hc).box(9, 8, -1, 10, 9, 8, hc)
			v.box(1, 8, 1, 7, 12, 6, hc).box(1, 8, 1, 7, 9, 6, hc.darkened(0.4))
			v.clear_box(3, 11, 1, 5, 12, 5)
			v.put(4, 8, 0, GOLD, 1.2)
		"fedora":
			v.box(-1, 7, -2, 9, 8, 9, hc).box(1, 8, 1, 7, 11, 6, hc).box(1, 8, 1, 7, 9, 6, GOLD)
			v.clear_box(3, 10, 2, 5, 11, 5)
		"hibiscus":
			var petal := Color("ff4f7b")
			v.box(6, 6, 0, 10, 9, 3, petal).clear_box(6, 6, 0, 7, 7, 3).clear_box(9, 8, 0, 10, 9, 3)
			v.put(8, 7, -1, Color("ffd84a"), 1.2).put(7, 8, -1, petal.lightened(0.2))
			v.box(5, 6, 3, 7, 7, 5, Color("4fae5a"))
		"flower_crown":
			var cols := [Color("ff6f9a"), Color("ffd84a"), Color("f4f4f0"), Color("9a7aff")]
			var i := 0
			for p in [Vector2i(-1, 0), Vector2i(2, -1), Vector2i(5, -1), Vector2i(8, 0), Vector2i(8, 4),
					Vector2i(5, 7), Vector2i(2, 7), Vector2i(-1, 4)]:
				v.box(p.x, 7, p.y, p.x + 2, 9, p.y + 2, cols[i % cols.size()])
				i += 1
			v.box(-1, 7, 2, 9, 8, 5, Color("4fae5a"))
		"bow":
			# two lobes and a knot, perched on the side of the head
			v.box(3, 7, 1, 5, 10, 3, hc).box(6, 7, 1, 8, 10, 3, hc)
			v.box(5, 8, 0, 6, 9, 3, hc.darkened(0.25))
			v.put(3, 9, 0, hc.lightened(0.3)).put(7, 9, 0, hc.lightened(0.3))
			v.put(4, 7, 0, hc.darkened(0.1)).put(6, 7, 0, hc.darkened(0.1))
		"earrings":
			v.put(-1, 1, 4, GOLD, 1.3).put(8, 1, 4, GOLD, 1.3)
		_:
			S2Models.accessory(v, a, hair, extra, hc)


## Torso (6x5x4). kind: plain, crew, suit, hawaii, stripe, hoodie, jacket, dress, scarf,
## backpack, cardigan, overalls, tee. extra: accent colour for the kind.
static func body(shirt: Color, kind := "plain", extra := Color.WHITE) -> Mesh:
	var key := "body3_%s_%s_%s" % [shirt.to_html(), kind, extra.to_html()]
	return Vox.cached(key, func():
		var v := Vox.new()
		v.box(0, 0, 0, 6, 5, 4, shirt)
		v.box(0, 0, 0, 6, 1, 4, shirt.darkened(0.12))  # waist shade
		match kind:
			"crew":
				# smart navy jacket: white shirt V, player-colour neck scarf with tails + hem, gold wings
				v.box(0, 0, 0, 6, 1, 4, extra.darkened(0.1))
				v.box(2, 1, 0, 4, 4, 1, WHITE).box(1, 3, 0, 5, 5, 1, WHITE)
				v.box(-1, 4, -1, 7, 5, 5, extra)
				v.box(2, 3, -1, 4, 4, 0, extra.darkened(0.12))
				v.box(3, 1, -2, 4, 3, -1, extra).box(2, 2, -2, 3, 3, -1, extra.lightened(0.15))
				v.box(0, 2, -1, 2, 3, 0, GOLD, 1.2)
				v.put(2, 0, -1, GOLD).put(3, 0, -1, GOLD)
			"suit":
				v.box(1, 2, 0, 5, 5, 1, WHITE).box(2, 1, 0, 4, 2, 1, WHITE)
				v.box(2, 1, -1, 4, 5, 0, extra).box(2, 4, -1, 4, 5, 0, extra.darkened(0.15))
				v.box(0, 1, -1, 1, 5, 0, shirt.darkened(0.22)).box(5, 1, -1, 6, 5, 0, shirt.darkened(0.22))
				v.put(5, 3, -2, extra.lightened(0.2))
			"hawaii":
				var fl := Color("f2e05a")
				for p in [Vector3i(0, 3, -1), Vector3i(4, 1, -1), Vector3i(2, 0, -1), Vector3i(1, 2, 4),
						Vector3i(4, 3, 4), Vector3i(-1, 1, 1), Vector3i(6, 3, 2)]:
					v.box(p.x, p.y, p.z, p.x + 1 + int(p.x >= 0 and p.x < 6), p.y + 1, p.z + 1, fl)
				v.box(2, 3, 0, 4, 5, 1, extra if extra != Color.WHITE else shirt.lightened(0.35))
			"stripe":
				v.box(0, 1, -1, 6, 2, 5, extra).box(0, 3, -1, 6, 4, 5, extra)
			"hoodie":
				v.box(0, 3, 3, 6, 5, 6, shirt.darkened(0.15)).box(1, 4, 5, 5, 6, 6, shirt.darkened(0.2))
				v.box(1, 0, -1, 5, 2, 0, shirt.lightened(0.15))
				v.put(2, 3, -1, Color.WHITE).put(3, 3, -1, Color.WHITE).put(2, 2, -1, Color.WHITE)
			"jacket":
				v.box(2, 0, 0, 4, 5, 1, extra).box(2, 2, -1, 4, 4, 0, extra.darkened(0.2))
				v.box(1, 1, -1, 2, 5, 0, shirt.darkened(0.15)).box(4, 1, -1, 5, 5, 0, shirt.darkened(0.15))
				v.box(0, 4, 3, 6, 6, 5, shirt)
			"dress":
				v.box(0, 1, 0, 6, 2, 4, extra)
				v.box(-1, -3, -1, 7, 1, 5, shirt).box(-1, -3, -1, 7, -2, 5, shirt.darkened(0.15))
				for p in [Vector3i(0, -1, -2), Vector3i(4, -2, -2), Vector3i(2, 3, -1), Vector3i(-2, -2, 2),
						Vector3i(7, -1, 1), Vector3i(3, -1, 5)]:
					v.put(p.x, p.y, p.z, extra)
				v.box(1, 4, -1, 5, 5, 0, shirt.lightened(0.2))
			"scarf":
				v.box(-1, 4, -1, 7, 5, 5, extra).box(0, 4, -2, 6, 5, -1, extra)
				v.box(3, 0, -2, 5, 4, -1, extra)
				v.box(3, 1, -2, 5, 2, -1, WHITE).box(3, 3, -2, 5, 4, -1, WHITE)
			"backpack":
				var strap := extra.darkened(0.35)
				v.box(1, 0, -1, 2, 5, 0, strap).box(4, 0, -1, 5, 5, 0, strap)
				v.box(0, 0, 4, 6, 5, 7, extra).box(1, 0, 7, 5, 3, 8, extra.darkened(0.15))
				v.box(0, 4, 4, 6, 5, 7, extra.lightened(0.15)).put(2, 2, 8, Color("f2c230"))
			"cardigan":
				v.box(2, 0, 0, 4, 5, 1, extra).box(1, 4, 0, 5, 5, 1, extra)
				v.put(1, 1, -1, GOLD).put(1, 3, -1, GOLD)
				v.box(4, 1, -1, 6, 2, 0, shirt.darkened(0.15))
			"overalls":
				v.box(0, 0, 0, 6, 2, 4, extra).box(1, 0, -1, 5, 3, 0, extra)
				v.box(1, 3, -1, 2, 5, 0, extra).box(4, 3, -1, 5, 5, 0, extra)
				v.put(1, 2, -2, Color("f2c230")).put(4, 2, -2, Color("f2c230"))
				v.box(1, 3, 4, 5, 5, 5, extra)
			"tee":
				v.box(2, 2, -1, 4, 4, 0, extra).put(2, 3, -1, extra.lightened(0.3))
		return v.build(S, Vector3(3, 0, 2)))


## Arm or leg (2 wide). hand: colour of the end voxel. cuff: band above the hand
## (cuff_rows tall) e.g. skin for short sleeves, player colour for crew cuffs.
static func limb(c: Color, length := 4, hand := Color.TRANSPARENT, cuff := Color.TRANSPARENT, cuff_rows := 1) -> Mesh:
	var key := "limb2_%s_%d_%s_%s_%d" % [c.to_html(), length, hand.to_html(), cuff.to_html(), cuff_rows]
	return Vox.cached(key, func():
		var v := Vox.new()
		v.box(0, 0, 0, 2, length, 2, c)
		if cuff.a > 0.0:
			v.box(0, 1, 0, 2, 1 + cuff_rows, 2, cuff)
		if hand.a > 0.0:
			v.box(0, 0, 0, 2, 1, 2, hand)
		# pivot at top center
		return v.build(S, Vector3(1, length, 1)))


static func shoe_leg(pants: Color, shoe: Color) -> Mesh:
	var key := "leg_%s_%s" % [pants.to_html(), shoe.to_html()]
	return Vox.cached(key, func():
		var v := Vox.new()
		v.box(0, 1, 0, 2, 4, 2, pants)
		v.box(0, 0, -1, 2, 1, 2, shoe)
		v.box(0, 1, 0, 2, 2, 2, pants.darkened(0.15))
		return v.build(S, Vector3(1, 4, 1)))


# ---------------------------------------------------------------- cabin props

static func seat(fabric: Color, accent: Color, screen_on := true, kind := "economy") -> Mesh:
	return Vox.cached("seat_%s_%s_%s_%s" % [fabric.to_html(), accent.to_html(), screen_on, kind], func():
		var v := Vox.new()
		var frame := Color("4a4f5a")
		match kind:
			"business":
				# shell seat: chunky cushions, privacy wings, side console
				v.box(0, 0, 0, 8, 4, 9, frame.darkened(0.2))
				v.box(0, 4, 0, 8, 7, 8, fabric)
				v.box(0, 6, 0, 8, 7, 1, fabric.lightened(0.15))
				v.box(0, 4, 8, 8, 16, 10, fabric)
				v.box(-1, 9, 7, 0, 16, 10, fabric.darkened(0.15)).box(8, 9, 7, 9, 16, 10, fabric.darkened(0.15))
				v.box(1, 13, 7, 7, 16, 8, Color("f4f4f0"))
				v.box(-1, 4, 1, 0, 9, 8, Color("2c2f36")).box(8, 4, 1, 9, 9, 8, Color("2c2f36"))
				v.box(-1, 9, 2, 0, 10, 5, accent)
				v.box(0, 2, -2, 8, 4, 0, fabric.darkened(0.2))  # leg rest
				if screen_on:
					v.box(2, 10, 10, 6, 14, 11, Color("6fb6ff"), 1.3)
				else:
					v.box(2, 10, 10, 6, 14, 11, Color("101218"))
			"luxury":
				# leather armchair: deep seat, rolled arms, button-tufted back
				var stitch := fabric.darkened(0.18)
				v.box(0, 0, 0, 8, 2, 9, Color("3a2a1e"))
				v.box(0, 2, 0, 8, 6, 9, fabric)
				v.box(0, 5, 0, 8, 6, 1, fabric.lightened(0.08))
				v.box(-1, 2, 0, 0, 9, 9, fabric.darkened(0.06)).box(8, 2, 0, 9, 9, 9, fabric.darkened(0.06))
				v.box(-1, 9, 0, 0, 10, 9, accent).box(8, 9, 0, 9, 10, 9, accent)
				v.box(0, 6, 8, 8, 16, 11, fabric)
				v.box(1, 16, 8, 7, 17, 11, fabric)
				for y in [9, 12]:
					for x in [2, 5]:
						v.put(x, y, 7, stitch)
				v.box(0, 1, -3, 8, 3, 0, fabric.darkened(0.1))  # ottoman
			_:
				# legs/frame
				v.box(1, 0, 1, 2, 4, 2, frame).box(6, 0, 1, 7, 4, 2, frame)
				v.box(1, 0, 6, 2, 4, 7, frame).box(6, 0, 6, 7, 4, 7, frame)
				v.box(0, 4, 0, 8, 5, 8, frame)
				# cushion
				v.box(0, 5, 0, 8, 7, 8, fabric)
				v.box(0, 6, 0, 8, 7, 1, fabric.lightened(0.12))
				# backrest
				v.box(0, 5, 8, 8, 15, 10, fabric)
				v.box(1, 15, 8, 7, 16, 10, fabric)
				# headrest cover
				v.box(1, 12, 7, 7, 15, 8, WHITE)
				v.box(1, 14, 7, 7, 15, 8, accent)
				# armrests
				v.box(-1, 7, 2, 0, 9, 9, frame.lightened(0.2)).box(8, 7, 2, 9, 9, 9, frame.lightened(0.2))
				# seat pocket + seatback screen
				v.box(1, 5, 10, 7, 8, 11, fabric.darkened(0.25))
				v.box(1, 9, 10, 7, 14, 11, Color("1c1f28"))
				if screen_on:
					v.box(2, 10, 10, 6, 13, 11, Color("6fb6ff"), 1.3)
				else:
					v.box(2, 10, 10, 6, 13, 11, Color("101218"))
					v.put(3, 11, 10, Color("e8433f"), 1.5)
		return v.build(S, Vector3(4, 0, 4)))


static func curtain(c: Color) -> Mesh:
	return Vox.cached("curtain_%s" % c.to_html(), func():
		var v := Vox.new()
		v.box(0, 24, 0, 2, 25, 16, Color("b7bcc4"))
		for z in 16:
			var fold := c if z % 2 == 0 else c.darkened(0.2)
			v.box(0, 4 + (z % 3), z, 1, 24, z + 1, fold)
		return v.build(S, Vector3(0.5, 0, 8)))


static func side_table() -> Mesh:
	return Vox.cached("side_table", func():
		var v := Vox.new()
		v.box(0, 0, 0, 4, 9, 4, Color("6b4228")).box(-1, 9, -1, 5, 10, 5, Color("8a5a34"))
		v.box(0, 10, 0, 1, 13, 1, Color("d8b24a")).put(0, 13, 0, Color("ffd27a"), 2.0)
		v.box(2, 10, 2, 4, 11, 4, Color("f4f4f0"))
		return v.build(S))


static func overhead_bin(open: bool) -> Mesh:
	return Vox.cached("bin_%s" % open, func():
		var v := Vox.new()
		var shell := Color("e9e7e1")
		# 2 rows long (x 0..30), 0.5 deep (z 0..9), 0.375 tall
		v.box(0, 0, 0, 30, 6, 9, shell)
		v.box(0, 0, 0, 30, 1, 9, shell.darkened(0.1))
		if open:
			v.clear_box(1, 1, 0, 29, 6, 8)
			v.box(1, 1, 1, 29, 2, 8, Color("8a8f98"))
			# lid flipped up
			v.box(0, 6, -1, 30, 10, 0, shell.lightened(0.05))
		else:
			v.box(0, 1, -1, 30, 6, 0, shell.lightened(0.05))
			v.box(13, 3, -2, 17, 4, -1, Color("6a6f78"))
		return v.build(S, Vector3(15, 0, 4.5)))


static func counter(top: Color = METAL, front: Color = Color("d7dbe0")) -> Mesh:
	return Vox.cached("counter_%s_%s" % [top.to_html(), front.to_html()], func():
		var v := Vox.new()
		v.box(0, 0, 0, 16, 14, 12, front)
		v.box(0, 14, 0, 16, 15, 12, top)
		v.box(0, 0, -1, 16, 1, 12, Color("2c2f36"))
		# drawer seams/handles
		for x in [2, 10]:
			v.box(x, 9, -1, x + 4, 10, 0, METAL_DARK)
			v.box(x, 4, -1, x + 4, 5, 0, METAL_DARK)
		v.box(7, 1, -1, 8, 14, 0, front.darkened(0.15))
		return v.build(S, Vector3(8, 0, 6)))


static func coffee_machine() -> Mesh:
	return Vox.cached("coffee_machine", func():
		var v := Vox.new()
		var body := Color("2d2f35")
		v.box(0, 0, 2, 10, 12, 8, body)
		v.box(0, 10, 0, 10, 12, 2, body)
		v.box(3, 8, 0, 7, 10, 2, METAL)
		v.box(1, 0, 0, 9, 1, 2, METAL_DARK)
		v.put(8, 11, -1, Color("ff4a3a"), 3.0)
		v.box(1, 5, 1, 9, 8, 2, Color("3a3d45"))
		v.box(2, 12, 3, 8, 13, 7, Color("6b4228"))
		return v.build(S, Vector3(5, 0, 5)))


static func oven() -> Mesh:
	return Vox.cached("oven", func():
		var v := Vox.new()
		v.box(0, 0, 0, 14, 11, 10, Color("c9ced6"))
		v.box(1, 2, -1, 10, 9, 0, Color("3a3e47"))
		v.box(2, 3, -1, 9, 8, 0, Color("1b1d22"))
		v.box(11, 2, -1, 13, 9, 0, Color("2c2f36"))
		v.put(12, 7, -2, METAL)
		v.put(12, 4, -2, METAL)
		v.box(0, 11, 0, 14, 12, 10, METAL_DARK)
		return v.build(S, Vector3(7, 0, 5)))


static func dispenser(kind: String) -> Mesh:
	return Vox.cached("disp_" + kind, func():
		var v := Vox.new()
		match kind:
			"water":
				v.box(2, 0, 2, 10, 4, 10, Color("dfe4ea"))
				v.box(3, 4, 3, 9, 13, 9, Color("8fd3ff"))
				v.box(4, 13, 4, 8, 14, 8, Color("2f7fd8"))
				v.box(5, 2, 0, 7, 3, 2, METAL_DARK)
				for i in 3:
					v.put(1 + i * 3, 4, 0, Color("bfe7ff")).put(1 + i * 3, 5, 0, Color("bfe7ff"))
			"meals":
				# stack of foil meal trays
				for i in 4:
					v.box(0, i * 2, 0, 12, i * 2 + 1, 9, Color("5b6170"))
					v.box(1, i * 2 + 1, 1, 6, i * 2 + 2, 8, Color("c8ccd2"))
					v.box(7, i * 2 + 1, 1, 11, i * 2 + 2, 4, Color("e85d5d"))
					v.box(7, i * 2 + 1, 5, 11, i * 2 + 2, 8, Color("f2c230"))
			"blankets":
				var cols := [Color("3f6fb8"), Color("c74b4b"), Color("3f6fb8"), Color("6e5aa8")]
				for i in 4:
					v.box(0, i * 2, 0, 11, i * 2 + 2, 9, cols[i])
					v.box(0, i * 2 + 1, -1, 11, i * 2 + 2, 0, cols[i].lightened(0.2))
				v.box(1, 8, 1, 6, 10, 8, WHITE)
				v.box(6, 8, 1, 10, 10, 8, WHITE.darkened(0.08))
			"trash":
				v.box(0, 0, 0, 10, 12, 10, Color("4a4f5a"))
				v.box(1, 12, 1, 9, 13, 9, Color("2a2c32"))
				v.box(0, 12, 0, 10, 13, 1, Color("6b717d"))
				v.box(3, 6, -1, 7, 7, 0, Color("7ec850"), 1.2)
			"kit":
				v.box(0, 0, 0, 10, 5, 7, Color("f2c230"))
				v.box(3, 5, 3, 7, 7, 4, Color("2a2a2a"))
				v.box(1, 5, 1, 3, 10, 3, Color("4fc56a"))
				v.box(1, 10, 1, 2, 11, 2, WHITE)
			"extinguisher":
				v.box(0, 0, 0, 4, 10, 4, Color("d93a2f"))
				v.box(1, 10, 1, 3, 12, 3, Color("2a2a2a"))
				v.box(-1, 11, 1, 1, 12, 2, Color("2a2a2a"))
			"snacks":
				v.box(0, 0, 0, 13, 3, 9, Color("b0703a"))
				v.box(1, 1, 1, 12, 3, 8, Color("7a4a25"))
				for i in 3:
					var bx := 1 + i * 4
					v.box(bx, 3, 2, bx + 3, 7, 6, Color("e8433f") if i % 2 == 0 else Color("f4f4f0"))
					v.box(bx, 7, 2, bx + 3, 8, 6, Color("fff3c4"))
			"bags":
				v.box(0, 0, 0, 14, 1, 10, Color("4a4f5a"))
				v.box(1, 1, 1, 7, 9, 9, Color("5c4a8a"))
				v.box(8, 1, 1, 13, 7, 8, Color("c7623a"))
		return v.build(S))


static func trolley(livery: Color, stock_ratio := 1.0) -> Mesh:
	var n := int(round(stock_ratio * 4))
	return Vox.cached("trolley_%s_%d" % [livery.to_html(), n], func():
		var v := Vox.new()
		var body := Color("c3c9d1")
		# long axis along z (0..13), width x (0..7), height ~ 14
		v.box(0, 1, 0, 7, 13, 13, body)
		v.box(0, 13, 0, 7, 14, 13, METAL_DARK)
		v.box(-1, 6, 0, 8, 8, 13, livery)
		v.box(-1, 3, 0, 8, 4, 13, livery.darkened(0.2))
		# door latches
		v.put(3, 10, -1, Color("2a2a2a")).put(3, 10, 13, Color("2a2a2a"))
		# wheels
		for p in [[1, 1], [5, 1], [1, 11], [5, 11]]:
			v.box(p[0], 0, p[1], p[0] + 1, 1, p[1] + 1, Color("1a1a1a"))
		# handle on +z end
		v.box(1, 12, 13, 6, 13, 14, METAL_DARK)
		# stock on top: drinks and meal trays
		var items := [Color("8fd3ff"), Color("6b4228"), Color("e85d5d"), Color("7ec850")]
		for i in n:
			v.box(1 + (i % 2) * 3, 14, 1 + (i / 2) * 3, 3 + (i % 2) * 3, 17, 3 + (i / 2) * 3, items[i])
			v.put(1 + (i % 2) * 3, 17, 1 + (i / 2) * 3, WHITE)
		if n > 0:
			v.box(1, 14, 8, 6, 15, 12, Color("c8ccd2"))
		return v.build(S))


static func toilet_room(door_open: bool) -> Mesh:
	return Vox.cached("toilet_%s" % door_open, func():
		var v := Vox.new()
		var wall := Color("e4e2dc")
		var trim := Color("9aa3ae")
		# room 16x16 footprint, walls 1 voxel thick, height 20; door on -z side
		v.box(0, 0, 0, 16, 1, 16, Color("b8c0c8"))  # floor tiles
		for x in range(0, 16, 2):
			for z in range(0, 16, 2):
				v.put(x + (z / 2) % 2, 0, z, Color("a8b0b8"))
		v.box(0, 1, 15, 16, 20, 16, wall)
		v.box(0, 1, 0, 1, 20, 16, wall)
		v.box(15, 1, 0, 16, 20, 16, wall)
		v.box(0, 19, 0, 16, 20, 16, trim)
		v.clear_box(1, 19, 1, 15, 20, 15)
		if door_open:
			v.box(1, 1, 0, 2, 18, 1, trim)
			v.box(1, 1, -8, 2, 18, 0, Color("d6d4ce"))
		else:
			v.box(1, 1, 0, 15, 18, 1, Color("d6d4ce"))
			v.box(12, 8, -1, 14, 9, 0, METAL_DARK)
		# toilet bowl (back center)
		v.box(5, 1, 10, 11, 4, 15, WHITE)
		v.box(6, 4, 10, 10, 5, 14, WHITE.darkened(0.08))
		v.box(6, 4, 11, 10, 5, 13, Color("6ab7e8"))
		v.box(5, 4, 14, 11, 9, 15, WHITE)
		# sink on right wall
		v.box(12, 8, 6, 15, 10, 10, WHITE)
		v.box(13, 9, 7, 14, 10, 9, Color("6ab7e8"))
		v.box(14, 11, 7, 15, 15, 9, Color("cfe8ff"))
		return v.build(S, Vector3(8, 0, 8)))


static func sign_light(c: Color, w := 3, h := 2) -> Mesh:
	return Vox.cached("sign_%s_%d_%d" % [c.to_html(), w, h], func():
		var v := Vox.new()
		v.box(0, 0, 0, w, h, 1, c, 3.0)
		return v.build(S, "center"))


static func cockpit_door() -> Mesh:
	return Vox.cached("cockpit_door", func():
		var v := Vox.new()
		v.box(0, 0, 0, 14, 30, 2, Color("d2d5da"))
		v.box(1, 1, -1, 13, 28, 0, Color("bfc4cb"))
		v.box(5, 18, -2, 9, 21, -1, Color("2a2c32"))
		v.box(10, 13, -2, 12, 14, -1, Color("f2c230"))
		return v.build(S))


# ---------------------------------------------------------------- items

static func item(kind: String, state := "") -> Mesh:
	return Vox.cached("item_%s_%s" % [kind, state], func():
		var v := Vox.new()
		match kind:
			"coffee":
				v.box(0, 0, 0, 4, 5, 4, WHITE)
				v.box(1, 4, 1, 3, 5, 3, Color("5a3218"))
				v.box(4, 1, 1, 5, 4, 3, WHITE)
				v.box(0, 2, -1, 4, 3, 0, Color("e8433f"))
			"water":
				v.box(0, 0, 0, 4, 5, 4, Color("bfe7ff"))
				v.box(1, 4, 1, 3, 5, 3, Color("4fb2ff"))
			"meal":
				var bun := Color("e3a14a")
				var patty := Color("6b3a1f")
				var leaf := Color("6cc04a")
				match state:
					"cold":
						bun = Color("b9c4cf")
						patty = Color("8a96a3")
						leaf = Color("a7b6c4")
					"burnt":
						bun = Color("2a221c")
						patty = Color("15110e")
						leaf = Color("2e2a22")
				v.box(0, 0, 0, 11, 1, 8, Color("4a4f5a"))
				v.box(1, 1, 1, 6, 2, 7, Color("f4f4f0"))
				v.box(1, 2, 2, 6, 3, 6, bun)
				v.box(1, 3, 2, 6, 4, 6, leaf)
				v.box(1, 4, 2, 6, 5, 6, patty)
				v.box(2, 5, 2, 5, 7, 6, bun)
				v.put(3, 7, 3, bun.lightened(0.2)).put(2, 6, 4, Color("fff3c4") if state == "" or state == "hot" else bun)
				v.box(7, 1, 1, 10, 3, 4, Color("f4f4f0"))
				v.box(7, 3, 1, 10, 4, 4, leaf if state != "burnt" else leaf)
				v.put(8, 4, 2, Color("e8433f") if state != "burnt" else patty)
				v.box(7, 1, 5, 10, 4, 7, Color("e8433f") if state != "burnt" else patty)
				v.box(7, 4, 5, 10, 5, 7, Color("f4f4f0"))
			"snack":
				for y in 6:
					for x in range(0, 6):
						for z in range(0, 6):
							if x == 0 or x == 5 or z == 0 or z == 5:
								v.put(x, y, z, Color("e8433f") if (x + z) % 2 == 0 else Color("f4f4f0"))
				v.box(1, 5, 1, 5, 6, 5, Color("fff3c4"))
				for p in [[1, 6, 1], [3, 6, 2], [2, 6, 4], [4, 6, 3], [2, 7, 2], [3, 7, 3], [4, 6, 1]]:
					v.put(p[0], p[1], p[2], Color("fff3c4") if p[1] == 6 else Color("f7d35a"))
			"blanket":
				v.box(0, 0, 0, 8, 3, 6, Color("3f6fb8"))
				v.box(0, 1, -1, 8, 2, 0, Color("6f9be0"))
				v.box(0, 3, 0, 8, 4, 2, Color("6f9be0"))
			"trash":
				v.box(0, 0, 0, 6, 6, 6, WHITE.darkened(0.1))
				v.box(1, 6, 1, 5, 7, 5, WHITE.darkened(0.2))
				v.box(2, 7, 2, 4, 8, 4, Color("e8433f"))
				v.put(5, 3, -1, Color("f2c230"))
			"bag":
				if state == "ski":
					return ski_bag(Color("3f6fb8"))
				var c := Color.from_hsv(float(state.hash() % 360) / 360.0, 0.55, 0.75) if state != "" else Color("5c4a8a")
				v.box(0, 0, 0, 9, 7, 4, c)
				v.box(3, 7, 1, 6, 8, 3, Color("2a2a2a"))
				v.box(0, 3, -1, 9, 4, 0, c.darkened(0.3))
				v.box(1, 0, 4, 2, 1, 5, Color("1a1a1a"))
			"kit":
				v.box(0, 0, 0, 6, 3, 4, Color("f2c230"))
				v.box(1, 3, 1, 2, 8, 2, Color("4fc56a"))
				v.box(3, 3, 1, 5, 5, 3, Color("f28cb1"))
			"extinguisher":
				v.box(0, 0, 0, 3, 8, 3, Color("d93a2f"))
				v.box(1, 8, 0, 2, 10, 2, Color("2a2a2a"))
				v.box(1, 9, -2, 2, 10, 0, Color("2a2a2a"))
			"wine":
				v.box(1, 0, 1, 4, 1, 4, Color("e4f2ff"))
				v.box(2, 1, 2, 3, 3, 3, Color("e4f2ff"))
				v.box(1, 3, 1, 4, 6, 4, Color("e4f2ff"))
				v.box(1, 3, 1, 4, 5, 4, Color("a8233a") if state != "bubbly" else Color("f7d35a"))
			"phone":
				v.box(0, 0, 0, 3, 1, 5, Color("1c1c24")).box(0, 1, 0, 3, 2, 5, Color("4fb6ff"), 1.2)
			"teddy":
				v.box(0, 0, 0, 4, 4, 3, Color("a0663a")).box(0, 4, 0, 4, 7, 3, Color("a0663a"))
				v.put(0, 7, 1, Color("a0663a")).put(3, 7, 1, Color("a0663a")).put(1, 5, -1, Color("1c1c24")).put(2, 5, -1, Color("1c1c24"))
			"passport":
				v.box(0, 0, 0, 4, 1, 5, Color("7a2a3a")).box(1, 1, 1, 3, 2, 2, Color("f2c230"))
			"dog":
				return dog()
			"chicken":
				return chicken()
			"beachball":
				return beachball()
			"kid":
				v.box(0, 0, 0, 5, 5, 4, Color("f28cb1")).box(0, 5, 0, 5, 9, 4, Color("f5d0b0"))
				v.put(1, 7, -1, Color("1c1c24")).put(3, 7, -1, Color("1c1c24")).box(0, 9, 0, 5, 10, 4, Color("5a3a22"))
			"baby":
				v.box(0, 0, 0, 6, 4, 4, Color("f6e7b4"))
				v.box(1, 4, 0, 5, 7, 4, Color("f5d0b0"))
				v.put(2, 5, -1, Color("1c1c24")).put(4, 5, -1, Color("1c1c24"))
			_:
				return S2Models.item(kind, state)
		return v.build(S))


# ---------------------------------------------------------------- environment

static func cloud(seed_: int) -> Mesh:
	return Vox.cached("cloud_%d" % seed_, func():
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_
		var v := Vox.new()
		var n := rng.randi_range(4, 7)
		for i in n:
			var cx := rng.randi_range(0, 14)
			var cz := rng.randi_range(0, 8)
			var r := rng.randi_range(3, 5)
			for x in range(cx - r, cx + r):
				for z in range(cz - r, cz + r):
					for y in range(0, r):
						if Vector3(x - cx, y * 1.4, z - cz).length() < r:
							v.put(x, y, z, Color("ffffff") if y > 0 else Color("e2e9f2"))
		return v.build(0.35, "center", 0.03))


static func wing(livery: Color, side := 1) -> Mesh:
	return Vox.cached("wing2_%s_%d" % [livery.to_html(), side], func():
		var v := Vox.new()
		var skin := Color("e9edf2")
		var under := Color("c9cfd8")
		# wing extends along +z (outward), swept back toward +x
		for z in 46:
			var sweep := int(z * 0.62)
			var chord := 30 - int(z * 0.42)
			v.box(sweep, 0, z, sweep + chord, 1, z + 1, under)
			v.box(sweep + 1, 1, z, sweep + chord - 3, 2, z + 1, skin)
			v.box(sweep, 1, z, sweep + 1, 2, z + 1, Color("f4f6f8"))
			v.box(sweep + chord - 4, 1, z, sweep + chord, 2, z + 1, Color("b7bec8"))  # flaps
			if z % 9 == 4:
				v.box(sweep + chord - 4, 2, z, sweep + chord - 3, 3, z + 1, Color("9aa3ae"))
		# winglet
		v.box(28, 1, 44, 40, 10, 46, livery)
		v.box(29, 9, 44, 39, 10, 46, livery.lightened(0.25))
		# engine nacelle (cylinder along x) hanging forward of the wing
		var cz := 17
		var cy := -4
		for x in range(-8, 12):
			for dz in range(-5, 6):
				for dy in range(-5, 6):
					var r := Vector2(dz, dy).length()
					if r <= 4.8:
						var c := Color("dfe4ea")
						if x < -5:
							c = livery if r > 3.2 else (Color("2a2d33") if r > 1.5 else Color("8a929e"))
						elif x > 8:
							c = Color("9aa3ae") if r > 2.5 else Color("3a3d45")
						v.put(x, cy + dy, cz + dz, c)
		# pylon
		v.box(2, -1, cz - 1, 12, 1, cz + 1, Color("c9cfd8"))
		if side < 0:
			v = v.mirrored_z()
		return v.build(SHELL, Vector3(0, 0, 0), 0.03))


## Cockpit instrument panel (glowing screens), faces +X.
static func instrument_panel() -> Mesh:
	return Vox.cached("instr_panel", func():
		var v := Vox.new()
		v.box(0, 0, 0, 6, 9, 22, Color("2a2d35"))
		v.box(0, 9, 0, 3, 10, 22, Color("1c1e24"))
		var scr := [Color("4fb6ff"), Color("5cff9a"), Color("4fb6ff"), Color("ffcf5a"), Color("4fb6ff"), Color("5cff9a")]
		for i in 6:
			var z := 1 + i * 3 + (1 if i >= 3 else 0)
			v.box(6, 5, z, 7, 8, z + 2, scr[i], 1.6)
		v.box(6, 2, 9, 7, 4, 13, Color("ff5a4a"), 1.4)
		# throttle pedestal between seats
		v.box(7, 0, 9, 13, 5, 13, Color("3a3d45"))
		v.box(9, 5, 10, 11, 7, 12, Color("1c1e24"))
		return v.build(S, Vector3(0, 0, 11)))


# ---------------------------------------------------------------- airport + events

static func ground_prop(kind: String) -> Mesh:
	return Vox.cached("gp_" + kind, func():
		var v := Vox.new()
		match kind:
			"tug":
				# low pushback tug, 3.2m long along z
				v.box(0, 1, 0, 12, 5, 26, Color("f2c230"))
				v.box(0, 0, 2, 12, 1, 24, Color("2a2a2a"))
				v.box(1, 5, 4, 11, 11, 11, Color("2a2d33"))
				v.box(2, 7, 3, 10, 10, 4, Color("8fd3ff"), 0.8)
				v.box(0, 3, 0, 12, 4, 26, Color("1a1a1a"))
				for p in [[-1, 3], [-1, 20], [12, 3], [12, 20]]:
					v.box(p[0], 0, p[1], p[0] + 1, 4, p[1] + 4, Color("15151a"))
				v.box(5, 5, 25, 7, 6, 32, Color("4a4f5a"))  # tow bar
				v.put(1, 11, 7, Color("ff9a2a"), 3.0).put(10, 11, 7, Color("ff9a2a"), 3.0)
			"cart":
				v.box(0, 2, 0, 10, 3, 16, Color("6a6f78"))
				v.box(0, 3, 0, 10, 9, 1, Color("2f4f9a")).box(0, 3, 15, 10, 9, 16, Color("2f4f9a"))
				v.box(1, 3, 2, 5, 7, 7, Color("c7623a")).box(5, 3, 3, 9, 6, 9, Color("5c4a8a")).box(2, 3, 9, 8, 8, 14, Color("3fa37a"))
				for p in [[0, 1], [0, 13], [9, 1], [9, 13]]:
					v.box(p[0], 0, p[1], p[0] + 1, 2, p[1] + 2, Color("15151a"))
			"cone":
				v.box(0, 0, 0, 4, 1, 4, Color("e86a2a")).box(1, 1, 1, 3, 4, 3, Color("e86a2a")).box(1, 2, 1, 3, 3, 3, Color("f4f4f0"))
			"sign":
				v.box(0, 0, 0, 1, 6, 1, Color("4a4f5a")).box(9, 0, 0, 10, 6, 1, Color("4a4f5a"))
				v.box(0, 6, 0, 10, 10, 1, Color("1a1a1a"))
				v.box(1, 7, -1, 5, 9, 0, Color("f2c230"), 1.2).box(6, 7, -1, 9, 9, 0, Color("f2c230"), 1.2)
		return v.build(0.125))


static func dog() -> Mesh:
	return Vox.cached("dog", func():
		var v := Vox.new()
		var fur := Color("c98a4a")
		v.box(0, 2, 0, 4, 5, 8, fur)            # body along z (head at -z)
		v.box(0, 3, -4, 4, 7, 0, fur)           # head
		v.box(1, 3, -5, 3, 5, -4, Color("e8c49a"))
		v.put(1, 4, -6, Color("1c1c24"))        # nose
		v.put(0, 6, -3, Color("1c1c24")).put(3, 6, -3, Color("1c1c24"))
		v.put(1, 5, -5, Color("1c1c24")).put(2, 5, -5, Color("1c1c24"))
		v.box(-1, 5, -2, 0, 7, 0, Color("8a5a2e")).box(4, 5, -2, 5, 7, 0, Color("8a5a2e"))  # ears
		for p in [[0, 0], [3, 0], [0, 6], [3, 6]]:
			v.box(p[0], 0, p[1], p[0] + 1, 2, p[1] + 2, fur.darkened(0.15))
		v.box(1, 5, 8, 3, 6, 11, fur)           # tail
		v.box(0, 5, 1, 4, 6, 2, Color("e8433f"))  # collar
		return v.build(S))


static func jump_seat() -> Mesh:
	return Vox.cached("jump_seat", func():
		var v := Vox.new()
		v.box(0, 6, 0, 8, 7, 5, Color("3a3f4a"))
		v.box(0, 7, 4, 8, 16, 6, Color("4a4f5a"))
		v.box(1, 9, 3, 2, 15, 4, Color("e8433f")).box(6, 9, 3, 7, 15, 4, Color("e8433f"))
		for x in range(0, 16):
			for z in range(-6, 10):
				if x == 0 or x == 15 or z == -6 or z == 9:
					v.put(x - 4, 0, z, Color("f2c230") if (x + z) % 2 == 0 else Color("2a2a2a"))
		return v.build(S, Vector3(4, 0, 2)))


static func demo_spot() -> Mesh:
	return Vox.cached("demo_spot", func():
		var v := Vox.new()
		for x in range(-6, 7):
			for z in range(-6, 7):
				var r := Vector2(x, z).length()
				if r < 6.4 and r > 4.6:
					v.put(x, 0, z, Color("4fa3ff"))
		v.box(-1, 0, -3, 1, 1, 3, Color("4fa3ff")).box(-3, 0, -1, 3, 1, 1, Color("4fa3ff"))
		return v.build(S, "bottom", 0.0))


static func idle_prop(kind: String) -> Mesh:
	return Vox.cached("idle_" + kind, func():
		var v := Vox.new()
		match kind:
			"newspaper":
				v.box(0, 0, 0, 9, 7, 1, Color("ecebe4"))
				for y in [1, 3, 5]:
					v.box(1, y, -1, 8, y + 1, 0, Color("6a6f78"))
				v.box(1, 5, -1, 4, 6, 0, Color("1c1c24"))
			"laptop":
				v.box(0, 0, 0, 8, 1, 6, Color("9aa3ae"))
				v.box(0, 1, 5, 8, 6, 6, Color("9aa3ae"))
				v.box(1, 2, 4, 7, 5, 5, Color("7fd0ff"), 1.4)
			"book":
				v.box(0, 0, 0, 6, 5, 1, Color("c74b4b")).box(1, 0, -1, 5, 5, 0, Color("f4f0e0"))
			"phone":
				v.box(0, 0, 0, 3, 5, 1, Color("1c1c24")).box(0, 1, -1, 3, 4, 0, Color("7fe0ff"), 1.6)
			"cocoa":
				v.box(0, 0, 0, 4, 4, 4, Color("e8433f")).box(1, 3, 1, 3, 4, 3, Color("8a5a2e")).box(4, 1, 1, 5, 3, 3, Color("e8433f"))
		return v.build(S))


static func chicken() -> Mesh:
	return Vox.cached("chicken", func():
		var v := Vox.new()
		var w := Color("f4f0e6")
		v.box(0, 2, 0, 4, 6, 6, w)                 # body (head at -z)
		v.box(1, 5, -2, 3, 9, 1, w)                # neck/head
		v.box(1, 9, -1, 3, 10, 1, Color("e8433f")) # comb
		v.put(1, 6, -3, Color("f2a230")).put(2, 6, -3, Color("f2a230"))  # beak
		v.put(1, 5, -2, Color("e8433f"))           # wattle
		v.put(0, 7, -1, Color("1c1c24")).put(3, 7, -1, Color("1c1c24"))
		v.box(-1, 3, 1, 0, 5, 5, w.darkened(0.08)).box(4, 3, 1, 5, 5, 5, w.darkened(0.08))  # wings
		v.box(1, 5, 6, 3, 8, 7, w.darkened(0.05))  # tail
		v.box(1, 0, 2, 2, 2, 3, Color("f2a230")).box(2, 0, 3, 3, 2, 4, Color("f2a230"))
		return v.build(S))


static func beachball() -> Mesh:
	return Vox.cached("beachball", func():
		var v := Vox.new()
		var cols := [Color("e8433f"), Color("f4f4f0"), Color("3f8fe8"), Color("f2c230")]
		for x in range(-4, 4):
			for y in range(-4, 4):
				for z in range(-4, 4):
					if Vector3(x + 0.5, y + 0.5, z + 0.5).length() < 4.2:
						var a := atan2(z + 0.5, x + 0.5)
						v.put(x, y, z, cols[int((a + PI) / TAU * 6.0) % 4])
		return v.build(S, "center"))


static func ski_bag(c: Color) -> Mesh:
	return Vox.cached("skibag_%s" % c.to_html(), func():
		var v := Vox.new()
		v.box(0, 0, 0, 20, 3, 4, c)
		v.box(0, 3, 1, 20, 4, 3, c.darkened(0.2))
		v.box(8, 3, 1, 12, 5, 3, Color("2a2a2a"))
		v.box(-1, 0, 0, 0, 3, 4, c.lightened(0.2)).box(20, 0, 0, 21, 3, 4, c.lightened(0.2))
		v.box(2, 1, -1, 18, 2, 0, Color("f4f4f0"))
		return v.build(S))


static func propeller() -> Mesh:
	return Vox.cached("propeller", func():
		var v := Vox.new()
		v.box(-1, -1, -1, 2, 2, 2, Color("e8e8e8"))
		v.box(-2, -1, -1, -1, 2, 2, Color("e8433f"))
		for i in 4:
			var a := i * PI * 0.5 + 0.3
			for r in range(2, 12):
				v.put(0, int(round(cos(a) * r)), int(round(sin(a) * r)), Color("2a2d33") if r < 10 else Color("f2c230"))
		return v.build(0.1, "center"))

class_name S2Models
extends RefCounted
## Season-2 voxel models: duty-free goods, trophy, corgi, the duty-free cart, oxygen
## masks, the evacuation slide, a karaoke-style PA mic, and royal headwear.
## Models.item() / Models._accessory() fall back to these.

const S := Models.S
const GOLD := Color("e8c04a")
const INK := Color("1c1c24")


static func item(kind: String, _state := "") -> Mesh:
	var v := Vox.new()
	match kind:
		"perfume":
			var glass := Color("ff8ac0")
			v.box(0, 0, 0, 4, 4, 3, glass).box(1, 1, -1, 3, 3, 0, glass.lightened(0.35))
			v.box(1, 4, 1, 3, 5, 2, Color("f4f0e6")).box(1, 5, 0, 3, 7, 3, GOLD)
			v.put(0, 3, -1, Color("fff3f8"), 1.0)
		"chocolate":
			v.box(0, 0, 0, 7, 2, 4, Color("6b3a1f")).box(0, 2, 0, 7, 3, 4, Color("5a2f18"))
			v.box(0, 0, 1, 7, 3, 3, Color("d8b24a")).box(3, 0, 0, 4, 3, 4, Color("d8b24a"))
			v.box(2, 3, 1, 5, 4, 3, Color("e8433f"))
		"shades":
			v.box(0, 1, 0, 8, 2, 1, INK).box(0, 0, -1, 3, 2, 0, Color("2a3550")).box(5, 0, -1, 8, 2, 0, Color("2a3550"))
			v.box(-1, 1, 0, 0, 2, 4, INK).box(8, 1, 0, 9, 2, 4, INK)
			v.put(1, 1, -2, Color("8fd3ff"))
		"plushie":
			var w := Color("f4f4f0")
			v.box(0, 0, 0, 5, 4, 4, w).box(0, 4, 0, 5, 8, 4, w)
			v.box(0, 7, 1, 1, 9, 3, INK).box(4, 7, 1, 5, 9, 3, INK)
			v.box(1, 5, -1, 2, 7, 0, INK).box(3, 5, -1, 4, 7, 0, INK).put(2, 4, -1, INK)
			v.box(-1, 1, 1, 0, 4, 3, INK).box(5, 1, 1, 6, 4, 3, INK)
			v.box(1, 0, -1, 4, 1, 0, Color("ff9ac8"))
		"trophy":
			return trophy()
		"corgi":
			return corgi()
	return v.build(S)


static func trophy() -> Mesh:
	return Vox.cached("s2_trophy", func():
		var v := Vox.new()
		v.box(0, 0, 0, 7, 2, 7, Color("4a2f1f")).box(1, 2, 1, 6, 3, 6, Color("5a3a26"))
		v.put(2, 1, -1, GOLD).put(3, 1, -1, GOLD).put(4, 1, -1, GOLD)
		v.box(3, 3, 3, 4, 6, 4, GOLD)
		v.box(1, 6, 1, 6, 7, 6, GOLD).box(0, 7, 0, 7, 12, 7, GOLD)
		v.clear_box(1, 9, 1, 6, 12, 6)
		v.box(1, 8, 1, 6, 9, 6, Color("c99a1e"))
		v.box(-2, 8, 3, 0, 9, 4, GOLD).box(-2, 9, 3, -1, 11, 4, GOLD).box(-2, 11, 3, 0, 12, 4, GOLD)
		v.box(7, 8, 3, 9, 9, 4, GOLD).box(8, 9, 3, 9, 11, 4, GOLD).box(7, 11, 3, 9, 12, 4, GOLD)
		v.put(2, 10, -1, Color("fff3a0"), 1.6).put(3, 9, -1, Color("fff3a0"), 1.0)
		return v.build(S))


static func corgi() -> Mesh:
	return Vox.cached("s2_corgi", func():
		var v := Vox.new()
		var fur := Color("e2873a")
		var wh := Color("f6efe2")
		v.box(0, 1, 0, 4, 4, 9, fur)              # long low body (head at -z)
		v.box(0, 1, 0, 4, 2, 9, wh).box(1, 2, -1, 3, 4, 1, wh)
		v.box(0, 2, -4, 4, 6, 0, fur)             # head
		v.box(1, 2, -6, 3, 4, -4, wh)             # muzzle
		v.put(1, 3, -7, INK).put(2, 3, -7, INK)    # nose
		v.put(0, 5, -5, INK).put(3, 5, -5, INK)    # eyes
		v.box(1, 5, -5, 3, 6, -4, wh)
		v.box(0, 6, -3, 1, 9, -1, fur).box(3, 6, -3, 4, 9, -1, fur)  # big ears
		v.put(0, 7, -3, Color("f4a3a3")).put(3, 7, -3, Color("f4a3a3"))
		for p in [[0, -1], [3, -1], [0, 7], [3, 7]]:
			v.box(p[0], 0, p[1], p[0] + 1, 1, p[1] + 2, wh)
		v.box(1, 3, 9, 3, 4, 10, wh)               # stubby tail
		v.box(0, 4, -1, 4, 5, 0, Color("6a1f8a"))  # royal collar
		v.put(2, 4, -2, GOLD, 1.2)
		return v.build(S))


## Royal / guard headwear for Models.head() (head space: 8 x 7 x 7, face at -z).
static func accessory(v: Vox, a: String, _hair: Color, _extra: Color, hc: Color) -> void:
	match a:
		"crown":
			v.clear_box(-2, 8, -2, 10, 14, 10)
			var velvet := Color("8a1f3a")
			v.box(0, 7, 0, 8, 9, 7, velvet).box(1, 9, 1, 7, 10, 6, velvet)
			v.box(-1, 7, -1, 9, 9, 0, GOLD).box(-1, 7, 7, 9, 9, 8, GOLD)
			v.box(-1, 7, -1, 0, 9, 8, GOLD).box(8, 7, -1, 9, 9, 8, GOLD)
			for p in [Vector2i(-1, -1), Vector2i(8, -1), Vector2i(-1, 7), Vector2i(8, 7), Vector2i(3, -1), Vector2i(4, -1), Vector2i(-1, 3), Vector2i(8, 3)]:
				v.put(p.x, 9, p.y, GOLD)
			v.put(3, 10, -1, GOLD).put(4, 10, -1, GOLD).put(4, 10, 3, GOLD).put(4, 11, 3, Color("fff3a0"), 1.2)
			v.put(3, 8, -2, Color("e8433f"), 1.3).put(4, 8, -2, Color("4fb6ff"), 1.3)
		"tiara":
			var t := hc if hc.a > 0.0 and hc != Color.WHITE else Color("e6e6f0")
			v.box(1, 7, -1, 7, 8, 1, t)
			v.put(2, 8, -1, t).put(5, 8, -1, t).put(3, 8, -1, t).put(4, 8, -1, t).put(3, 9, -1, t).put(4, 9, -1, t)
			v.put(3, 8, -2, Color("ff6fb0"), 1.3).put(4, 9, -2, Color("8fd3ff"), 1.3)
		"bearskin":
			v.clear_box(-2, 6, -2, 10, 16, 10)
			var fur := Color("17161c")
			v.box(-1, 6, -2, 9, 15, 8, fur).box(0, 15, -1, 8, 16, 7, fur)
			for x in range(-1, 9, 2):
				v.put(x, 14, -2, Color("24232b")).put(x + 1, 11, -2, Color("24232b"))
			v.box(-1, 0, 0, 0, 6, 1, GOLD).box(8, 0, 0, 9, 6, 1, GOLD).box(1, -1, 0, 7, 0, 1, GOLD)


## The duty-free cart parked in the exit row: a cream trolley with a shelf of goods.
static func duty_free_cart(livery: Color) -> Mesh:
	return Vox.cached("s2_dutyfree_" + livery.to_html(), func():
		var v := Vox.new()
		var body := Color("f4ede0")
		v.box(0, 1, 0, 14, 13, 9, body)
		v.box(0, 1, -1, 14, 13, 0, body.darkened(0.06))
		v.box(0, 5, -2, 14, 7, -1, livery).box(0, 10, -2, 14, 11, -1, Color("ff6fb0"))
		v.box(1, 2, -2, 13, 4, -1, body.darkened(0.12))
		for x in [1, 12]:
			v.box(x, 0, 1, x + 1, 1, 3, INK).box(x, 0, 6, x + 1, 1, 8, INK)
		v.box(0, 13, 0, 14, 14, 9, Color("d8b24a"))
		# goods on top: perfume bottles, chocolate boxes, sunglasses stand, a panda plushie
		for i in 3:
			v.box(1 + i * 2, 14, 1, 2 + i * 2, 17, 2, Color("ff8ac0")).put(1 + i * 2, 17, 1, GOLD)
		v.box(1, 14, 4, 6, 16, 7, Color("6b3a1f")).box(1, 16, 5, 6, 17, 6, Color("d8b24a"))
		v.box(7, 14, 3, 9, 20, 5, Color("c9c4bb")).box(6, 18, 2, 10, 19, 3, INK)
		v.put(6, 18, 1, Color("2a3550")).put(9, 18, 1, Color("2a3550"))
		v.box(10, 14, 2, 13, 17, 6, Color("f4f4f0")).box(10, 17, 3, 13, 19, 6, Color("f4f4f0"))
		v.put(10, 19, 3, INK).put(12, 19, 3, INK).put(11, 18, 2, INK)
		# price sign on a pole
		v.box(13, 13, 7, 14, 24, 8, Color("8a929e"))
		v.box(9, 21, 7, 17, 25, 8, Color("e8433f")).box(10, 22, 6, 16, 24, 7, Color("fff3c4"))
		return v.build(S, Vector3(7, 0, 4.5), 0.05))


static func oxygen_mask() -> Mesh:
	return Vox.cached("s2_mask", func():
		var v := Vox.new()
		v.box(0, 12, 0, 1, 22, 1, Color("d9e6ee"))
		v.box(-1, 9, -1, 2, 12, 2, Color("f2c230")).box(-2, 7, -2, 3, 10, 3, Color("f7d35a"))
		v.box(-1, 7, -1, 2, 8, 2, Color("ffe9a0"))
		return v.build(S, Vector3(0.5, 22, 0.5), 0.02))


static func slide() -> Mesh:
	return Vox.cached("s2_slide", func():
		var v := Vox.new()
		var y0 := Color("f7c830")
		var y1 := Color("e8a820")
		for z in 52:
			var y := -int(z * 0.72)
			v.box(0, y, z, 14, y + 2, z + 1, y0 if z % 6 < 3 else y0.lightened(0.08))
			v.box(0, y + 2, z, 2, y + 5, z + 1, y1).box(12, y + 2, z, 14, y + 5, z + 1, y1)
		return v.build(S, Vector3(7, 0, 0), 0.03))


## A karaoke-style microphone stand for the nap-time lullaby.
static func pa_mic() -> Mesh:
	return Vox.cached("s2_mic", func():
		var v := Vox.new()
		v.box(-2, 0, -2, 3, 1, 3, INK)
		v.box(0, 1, 0, 1, 17, 1, Color("8a929e"))
		v.box(0, 16, -3, 1, 17, 1, Color("8a929e"))
		v.box(-1, 15, -6, 2, 19, -3, Color("3a3f4a")).box(-1, 17, -6, 2, 19, -3, Color("c9ced6"))
		v.put(0, 18, -7, Color("ff6fb0"), 1.5)
		return v.build(S, Vector3(0.5, 0, 0.5)))

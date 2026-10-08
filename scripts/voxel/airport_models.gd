class_name AirportModels
extends RefCounted
## Voxel models for the airport around the plane: ground vehicles, parked
## airliners, jet bridges, terminal pieces, signs, trees and small props.
## Vehicles and people face -Z (Godot forward). Buildings face +Z (toward the
## camera / the apron). All meshes are cached with Vox.cached.

const V := 0.125            # vehicle / prop voxel size
const TIRE := Color("1d1e22")
const HUB := Color("8f96a0")
const GLASS := Color("23344a")
const GLASS_HI := Color("6f8fb0")
const CHASSIS := Color("2a2c31")
const WHITE := Color("f2f3f0")
const HIVIS := Color("e6ef3a")
const HIVIS_O := Color("ff8a2a")
const HEADLIGHT := Color("fff1c4")
const TAILLIGHT := Color("ff3030")
const AMBER := Color("ffa51f")

## 3x5 pixel font (M, N, W are wider). Rows top to bottom.
const FONT := {
	"0": ["###", "#.#", "#.#", "#.#", "###"], "1": [".#.", "##.", ".#.", ".#.", "###"],
	"2": ["###", "..#", "###", "#..", "###"], "3": ["###", "..#", ".##", "..#", "###"],
	"4": ["#.#", "#.#", "###", "..#", "..#"], "5": ["###", "#..", "###", "..#", "###"],
	"6": ["###", "#..", "###", "#.#", "###"], "7": ["###", "..#", ".#.", ".#.", ".#."],
	"8": ["###", "#.#", "###", "#.#", "###"], "9": ["###", "#.#", "###", "..#", "###"],
	"A": [".#.", "#.#", "###", "#.#", "#.#"], "B": ["##.", "#.#", "##.", "#.#", "##."],
	"C": [".##", "#..", "#..", "#..", ".##"], "D": ["##.", "#.#", "#.#", "#.#", "##."],
	"E": ["###", "#..", "##.", "#..", "###"], "F": ["###", "#..", "##.", "#..", "#.."],
	"G": [".##", "#..", "#.#", "#.#", ".##"], "H": ["#.#", "#.#", "###", "#.#", "#.#"],
	"I": ["###", ".#.", ".#.", ".#.", "###"], "J": ["..#", "..#", "..#", "#.#", ".#."],
	"K": ["#.#", "#.#", "##.", "#.#", "#.#"], "L": ["#..", "#..", "#..", "#..", "###"],
	"M": ["#...#", "##.##", "#.#.#", "#...#", "#...#"], "N": ["#..#", "##.#", "#.##", "#..#", "#..#"],
	"O": [".#.", "#.#", "#.#", "#.#", ".#."], "P": ["##.", "#.#", "##.", "#..", "#.."],
	"Q": [".#.", "#.#", "#.#", "##.", ".##"], "R": ["##.", "#.#", "##.", "#.#", "#.#"],
	"S": [".##", "#..", ".#.", "..#", "##."], "T": ["###", ".#.", ".#.", ".#.", ".#."],
	"U": ["#.#", "#.#", "#.#", "#.#", "###"], "V": ["#.#", "#.#", "#.#", "#.#", ".#."],
	"W": ["#...#", "#...#", "#.#.#", "##.##", "#...#"], "X": ["#.#", "#.#", ".#.", "#.#", "#.#"],
	"Y": ["#.#", "#.#", ".#.", ".#.", ".#."], "Z": ["###", "..#", ".#.", "#..", "###"],
	"-": ["...", "...", "###", "...", "..."], ">": ["#..", ".#.", "..#", ".#.", "#.."],
	"<": ["..#", ".#.", "#..", ".#.", "..#"], "^": [".#.", "###", ".#.", ".#.", ".#."],
	"/": ["..#", "..#", ".#.", "#..", "#.."], " ": ["..", "..", "..", "..", ".."],
	".": [".", ".", ".", ".", "#"],
}

const LIVERIES := [
	{"name": "SKYLARK", "top": Color("f4f5f2"), "belly": Color("c9ced6"), "tail": Color("1e4fa8"), "accent": Color("f2c230"), "engine": Color("1e4fa8"), "logo": "sun"},
	{"name": "ORANJ", "top": Color("f4f5f2"), "belly": Color("f4f5f2"), "tail": Color("ff6a13"), "accent": Color("ff6a13"), "engine": Color("ff6a13"), "logo": "stripe"},
	{"name": "BLUEJAY", "top": Color("47b0ea"), "belly": Color("f4f5f2"), "tail": Color("47b0ea"), "accent": Color("1d3f8a"), "engine": Color("47b0ea"), "logo": "dot"},
	{"name": "VERDE", "top": Color("f4f5f2"), "belly": Color("b9c2bd"), "tail": Color("1f9e6a"), "accent": Color("f7d84a"), "engine": Color("d9dee3"), "logo": "chevron"},
	{"name": "ROSSO", "top": Color("f4f5f2"), "belly": Color("c9ced6"), "tail": Color("d22c3a"), "accent": Color("d22c3a"), "engine": Color("d22c3a"), "logo": "stripe"},
	{"name": "AURORA", "top": Color("f4f5f2"), "belly": Color("3a2a6a"), "tail": Color("6a3fc8"), "accent": Color("ff7ab0"), "engine": Color("6a3fc8"), "logo": "sun"},
]


# ------------------------------------------------------------------ helpers

static func glyph(ch: String) -> Array:
	return FONT.get(ch.to_upper(), FONT[" "])


static func text_width(text: String) -> int:
	var w := 0
	for i in text.length():
		w += glyph(text[i])[0].length() + (1 if i < text.length() - 1 else 0)
	return w


## Stamp text into a vox. Pixels go to origin + col * right + (4 - row) * up.
static func stamp(v: Vox, text: String, origin: Vector3i, right: Vector3i, up: Vector3i, c: Color, energy := 0.0) -> void:
	var cx := 0
	for i in text.length():
		var g: Array = glyph(text[i])
		for r in 5:
			var row: String = g[r]
			for k in row.length():
				if row[k] == "#":
					var p: Vector3i = origin + right * (cx + k) + up * (4 - r)
					v.put(p.x, p.y, p.z, c, energy)
		cx += (g[0] as String).length() + 1


static func _wheel_pair(v: Vox, x0: int, x1: int, z: int, r := 2) -> void:
	# a wheel each side (x0 and x1 are the outer columns), centred on z
	for x in [x0, x1]:
		v.box(x, 0, z - r, x + 2, r * 2, z + r, TIRE)
		v.box(x, r - 1, z - 1, x + 2, r + 1, z + 1, HUB)


static func _cyl_z(v: Vox, cx: float, cy: float, rx: float, ry: float, z0: int, z1: int, c: Color) -> void:
	for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
		for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
			var dx := (x + 0.5 - cx) / rx
			var dy := (y + 0.5 - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				v.box(x, y, z0, x + 1, y + 1, z1, c)


static func _cyl_y(v: Vox, cx: float, cz: float, r: float, y0: int, y1: int, c: Color, hollow := 0.0) -> void:
	for x in range(int(cx - r) - 1, int(cx + r) + 2):
		for z in range(int(cz - r) - 1, int(cz + r) + 2):
			var d := Vector2(x + 0.5 - cx, z + 0.5 - cz).length()
			if d <= r and d > hollow:
				v.box(x, y0, z, x + 1, y1, z + 1, c)


static func _beacon(v: Vox, x: int, y: int, z: int, lit: bool) -> void:
	v.put(x, y, z, Color("3a3a3a")).put(x, y + 1, z, AMBER, 2.4 if lit else 1.3)


static func _lights_front_back(v: Vox, w: int, l: int, y: int, lit: bool) -> void:
	var he := 2.6 if lit else 0.0
	v.box(1, y, -1, 3, y + 2, 0, HEADLIGHT, he).box(w - 3, y, -1, w - 1, y + 2, 0, HEADLIGHT, he)
	v.box(1, y, l, 3, y + 1, l + 1, TAILLIGHT, 1.6 if lit else 0.0).box(w - 3, y, l, w - 1, y + 1, l + 1, TAILLIGHT, 1.6 if lit else 0.0)


## Low cab with windscreen at the -Z end of a vehicle (x 0..w).
static func _cab(v: Vox, w: int, z0: int, z1: int, y0: int, y1: int, body: Color) -> void:
	v.box(0, y0, z0, w, y1, z1, body)
	v.box(0, y1, z0 + 1, w, y1 + 1, z1, body.darkened(0.12))
	# windscreen + side windows
	v.box(1, y0 + (y1 - y0) / 2, z0, w - 1, y1 - 1, z0 + 1, GLASS)
	v.box(2, y1 - 2, z0, 4, y1 - 1, z0 + 1, GLASS_HI)
	for x in [0, w - 1]:
		v.box(x, y0 + (y1 - y0) / 2, z0 + 2, x + 1, y1 - 1, z1 - 2, GLASS)


# ---------------------------------------------------------------- vehicles

## Pushback tug (tow bar toward +Z, to the plane's nose wheel).
static func pushback_tug(lit := false) -> Mesh:
	return Vox.cached("ap_ptug_%s" % lit, func():
		var v := Vox.new()
		var y := Color("f2c230")
		v.box(0, 2, 0, 18, 6, 32, y)
		v.box(0, 2, 0, 18, 3, 32, CHASSIS)
		v.box(-1, 2, -1, 19, 4, 0, Color("1a1a1a"))           # bumper
		v.box(-1, 2, 32, 19, 4, 33, Color("1a1a1a"))
		for i in range(0, 18, 4):                               # hazard chevrons
			v.box(i, 4, -1, i + 2, 5, 0, Color("1a1a1a"))
		# low cab to one side with a roll cage
		v.box(1, 6, 6, 9, 9, 14, Color("3a3f48"))
		v.box(1, 9, 6, 2, 15, 7, CHASSIS).box(8, 9, 6, 9, 15, 7, CHASSIS)
		v.box(1, 9, 13, 2, 15, 14, CHASSIS).box(8, 9, 13, 9, 15, 14, CHASSIS)
		v.box(1, 15, 6, 9, 16, 14, y.darkened(0.15))
		v.box(2, 10, 6, 8, 14, 7, GLASS)
		v.box(3, 6, 10, 7, 9, 13, Color("202020"))            # seat
		# engine deck vents
		for z in range(18, 30, 2):
			v.box(10, 6, z, 17, 7, z + 1, y.darkened(0.25))
		_beacon(v, 4, 16, 10, lit)
		for p in [[-1, 6], [-1, 24], [17, 6], [17, 24]]:
			v.box(p[0], 0, p[1] - 3, p[0] + 2, 5, p[1] + 3, TIRE)
			v.box(p[0], 2, p[1] - 1, p[0] + 2, 3, p[1] + 1, HUB)
		v.box(8, 3, 32, 10, 4, 42, Color("4a4f5a"))           # tow bar
		v.box(7, 3, 41, 11, 5, 43, Color("2a2a2a"))
		_lights_front_back(v, 18, 32, 4, lit)
		return v.build(V))


## Small baggage tractor. Hitch at +Z.
static func bag_tug(body: Color, lit := false) -> Mesh:
	return Vox.cached("ap_btug_%s_%s" % [body.to_html(), lit], func():
		var v := Vox.new()
		v.box(0, 2, 0, 12, 6, 18, body)
		v.box(0, 2, 0, 12, 3, 18, CHASSIS)
		v.box(1, 6, 0, 11, 9, 6, body.darkened(0.08))          # hood
		v.box(2, 6, 9, 10, 8, 14, Color("222428"))             # seat
		v.box(2, 8, 13, 10, 12, 14, Color("222428"))
		for p in [[0, 7], [11, 7], [0, 16], [11, 16]]:         # canopy posts
			v.box(p[0], 6, p[1], p[0] + 1, 15, p[1] + 1, CHASSIS)
		v.box(-1, 15, 6, 13, 16, 18, body.lightened(0.15))
		v.box(1, 9, 7, 11, 13, 8, GLASS)
		_beacon(v, 5, 16, 12, lit)
		_wheel_pair(v, -1, 11, 4)
		_wheel_pair(v, -1, 11, 14)
		v.box(5, 3, 18, 7, 4, 21, Color("4a4f5a"))
		_lights_front_back(v, 12, 18, 6, lit)
		return v.build(V, Vector3(6, 0, 9)))


## Covered baggage cart full of bags. Tow bar at -Z.
static func bag_cart(seed: int) -> Mesh:
	return Vox.cached("ap_cart_%d" % seed, func():
		var v := Vox.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = seed * 977 + 3
		var canvas: Color = [Color("2f4f9a"), Color("2b7a5a"), Color("8a2f3a"), Color("3a3f4a")][seed % 4]
		v.box(0, 2, 0, 12, 3, 20, Color("7a808a"))
		for p in [[0, 0], [11, 0], [0, 19], [11, 19]]:
			v.box(p[0], 3, p[1], p[0] + 1, 12, p[1] + 1, Color("5a6068"))
		v.box(-1, 12, -1, 13, 13, 21, canvas)
		v.box(-1, 11, -1, 13, 12, 21, canvas.darkened(0.15))
		v.box(0, 3, 0, 12, 12, 1, canvas.darkened(0.1))          # front panel
		# rolled-up side curtains
		v.box(-1, 10, 0, 0, 11, 20, canvas.lightened(0.1)).box(12, 10, 0, 13, 11, 20, canvas.lightened(0.1))
		var cols := [Color("c7623a"), Color("5c4a8a"), Color("3fa37a"), Color("2a2a2e"), Color("d8b24a"), Color("4fa3e0"), Color("e85d5d"), Color("8a6a4a")]
		var z := 2
		while z < 18:
			var d := rng.randi_range(3, 5)
			var x := 1
			while x < 11:
				var w := rng.randi_range(3, 5)
				var h := rng.randi_range(3, 6)
				var c: Color = cols[rng.randi() % cols.size()]
				v.box(x, 3, z, mini(x + w, 11), 3 + h, mini(z + d, 19), c)
				if rng.randf() < 0.5:
					v.put(x + 1, 3 + h, z + 1, Color("1a1a1a"))  # handle
				x += w
			z += d
		v.box(5, 2, -4, 7, 3, 0, Color("4a4f5a"))
		_wheel_pair(v, 0, 10, 3)
		_wheel_pair(v, 0, 10, 16)
		return v.build(V, Vector3(6, 0, 10)))


## Container dolly carrying an LD3 container.
static func uld_dolly(seed: int) -> Mesh:
	return Vox.cached("ap_uld_%d" % seed, func():
		var v := Vox.new()
		v.box(0, 2, 0, 14, 3, 14, Color("6a6f78"))
		var c := Color("c8ccd2") if seed % 2 == 0 else Color("a9b0b8")
		v.box(1, 3, 1, 13, 15, 13, c)
		for y in range(3, 9):
			v.clear_box(0, y, 1, 1 + (9 - y) / 2, y + 1, 13)  # slanted base side
		for z in [1, 12]:
			v.box(1, 3, z, 13, 15, z + 1, c.darkened(0.12))
		v.box(3, 5, 0, 11, 13, 1, Color("2f5fa8") if seed % 3 == 0 else Color("e8433f"))
		v.box(1, 15, 1, 13, 16, 13, c.darkened(0.08))
		_wheel_pair(v, 0, 12, 3)
		_wheel_pair(v, 0, 12, 11)
		v.box(6, 2, -4, 8, 3, 0, Color("4a4f5a"))
		return v.build(V, Vector3(7, 0, 7)))


## Belt loader: conveyor rises toward +Z (the cargo hold).
static func belt_loader(lit := false) -> Mesh:
	return Vox.cached("ap_belt_%s" % lit, func():
		var v := Vox.new()
		var body := Color("e8e8e2")
		v.box(0, 2, 0, 16, 5, 52, body.darkened(0.1))
		v.box(0, 2, 0, 16, 3, 52, CHASSIS)
		v.box(0, 5, 0, 7, 11, 12, body)                        # cab / engine at the low end
		v.box(0, 11, 0, 7, 12, 12, body.darkened(0.15))
		v.box(1, 7, 0, 6, 10, 1, GLASS)
		_beacon(v, 3, 12, 6, lit)
		for z in range(8, 58):
			var y := 6 + int((z - 8) * 15.0 / 50.0)
			v.box(4, y, z, 12, y + 1, z + 1, Color("4a4e56") if z % 3 else Color("6c717a"))     # belt
			v.box(3, y, z, 4, y + 2, z + 1, Color("f2c230"))
			v.box(12, y, z, 13, y + 2, z + 1, Color("f2c230"))
			if z % 6 == 0:
				v.box(3, y + 2, z, 4, y + 5, z + 1, Color("8a8f98"))  # rail posts
				v.box(12, y + 2, z, 13, y + 5, z + 1, Color("8a8f98"))
		for z in [20, 38]:                                      # struts
			var y2 := 6 + int((z - 8) * 15.0 / 50.0)
			v.box(6, 5, z, 10, y2, z + 2, Color("8a8f98"))
		# a couple of bags riding the belt
		v.box(5, 12, 26, 10, 15, 30, Color("c7623a")).box(6, 16, 40, 11, 18, 44, Color("3fa37a"))
		_wheel_pair(v, -1, 15, 6)
		_wheel_pair(v, -1, 15, 44)
		v.box(1, 7, -1, 3, 9, 0, HEADLIGHT, 2.6 if lit else 0.0)
		return v.build(V, Vector3(8, 0, 58)))


static func fuel_truck(lit := false) -> Mesh:
	return Vox.cached("ap_fuel_%s" % lit, func():
		var v := Vox.new()
		var cab := Color("f2f3f0")
		var stripe := Color("2f9e5a")
		v.box(0, 2, 0, 20, 5, 72, CHASSIS)
		_cab(v, 20, 0, 16, 5, 22, cab)
		v.box(0, 5, 0, 20, 8, 1, Color("3a3d44"))              # grille
		v.box(0, 10, 0, 20, 12, 16, stripe)
		_beacon(v, 3, 23, 6, lit)
		_beacon(v, 16, 23, 6, lit)
		_cyl_z(v, 10.0, 14.0, 10.0, 9.0, 18, 70, Color("b8bec6"))
		_cyl_z(v, 10.0, 14.0, 10.3, 9.2, 30, 34, stripe)
		_cyl_z(v, 10.0, 14.0, 10.3, 9.2, 56, 60, stripe)
		_cyl_z(v, 10.0, 14.0, 9.0, 8.0, 70, 71, Color("b9bec4"))
		stamp(v, "FUEL", Vector3i(-1, 12, 38), Vector3i(0, 0, 1), Vector3i(0, 1, 0), stripe.darkened(0.2))
		stamp(v, "FUEL", Vector3i(20, 12, 52), Vector3i(0, 0, -1), Vector3i(0, 1, 0), stripe.darkened(0.2))
		v.box(8, 23, 20, 12, 24, 68, Color("8a8f98"))           # catwalk
		v.box(2, 5, 64, 18, 10, 72, Color("4a4f58"))             # hose reel cabinet
		_cyl_z(v, 10.0, 8.0, 3.0, 3.0, 72, 74, Color("1a1a1a"))
		v.put(10, 16, 71, Color("e8433f")).put(9, 15, 71, Color("e8433f")).put(11, 15, 71, Color("e8433f")).put(10, 14, 71, Color("e8433f"))
		for z in [6, 44, 58]:
			_wheel_pair(v, -1, 19, z, 3)
		_lights_front_back(v, 20, 72, 6, lit)
		return v.build(V))


## Catering truck chassis + cab (the box is separate so it can be raised).
static func catering_base(lit := false) -> Mesh:
	return Vox.cached("ap_catb_%s" % lit, func():
		var v := Vox.new()
		var cab := Color("f2f3f0")
		v.box(0, 2, 0, 20, 6, 60, CHASSIS)
		_cab(v, 20, 0, 14, 6, 20, cab)
		v.box(0, 6, 0, 20, 9, 1, Color("3a3d44"))
		v.box(0, 9, 2, 20, 10, 14, Color("e8433f"))
		_beacon(v, 10, 21, 7, lit)
		v.box(2, 6, 16, 18, 8, 58, Color("6a6f78"))              # lift bed
		for z in [6, 46]:
			_wheel_pair(v, -1, 19, z, 3)
		_lights_front_back(v, 20, 60, 6, lit)
		return v.build(V, Vector3(10, 0, 30)))


static func catering_box() -> Mesh:
	return Vox.cached("ap_catbox", func():
		var v := Vox.new()
		var c := Color("f4f4f0")
		v.box(0, 0, 0, 20, 22, 40, c)
		v.box(0, 0, 0, 20, 1, 40, Color("8a8f98"))
		v.box(-1, 12, 2, 0, 16, 38, Color("e8433f")).box(20, 12, 2, 21, 16, 38, Color("e8433f"))
		v.box(-1, 16, 2, 0, 17, 38, Color("f2c230")).box(20, 16, 2, 21, 17, 38, Color("f2c230"))
		stamp(v, "SKY CHEF", Vector3i(-1, 5, 6), Vector3i(0, 0, 1), Vector3i(0, 1, 0), Color("3a3f4a"))
		stamp(v, "SKY CHEF", Vector3i(20, 5, 34), Vector3i(0, 0, -1), Vector3i(0, 1, 0), Color("3a3f4a"))
		# front platform with rails (toward +Z: the aircraft door)
		v.box(2, 0, 40, 18, 1, 48, Color("8a8f98"))
		for z in range(40, 48, 2):
			v.put(2, 1, z, Color("f2c230")).put(2, 2, z, Color("f2c230")).put(17, 1, z, Color("f2c230")).put(17, 2, z, Color("f2c230"))
		v.box(2, 3, 40, 3, 4, 48, Color("f2c230")).box(17, 3, 40, 18, 4, 48, Color("f2c230"))
		v.box(5, 1, 39, 15, 18, 40, Color("c8ccd2"))             # roller door
		return v.build(V, Vector3(10, 0, 20)))


## Scissor arms (8 voxels tall; scale Y to the lift height).
static func scissor() -> Mesh:
	return Vox.cached("ap_scissor", func():
		var v := Vox.new()
		for z in 36:
			var y := int(z * 8.0 / 36.0)
			v.box(3, y, z, 4, y + 1, z + 1, Color("4a4f58")).box(16, y, z, 17, y + 1, z + 1, Color("4a4f58"))
			v.box(4, 7 - y, z, 5, 8 - y, z + 1, Color("5a606a")).box(15, 7 - y, z, 16, 8 - y, z + 1, Color("5a606a"))
		return v.build(V, Vector3(10, 0, 18), 0.0))


static func stairs_truck(lit := false) -> Mesh:
	return Vox.cached("ap_stairs_%s" % lit, func():
		var v := Vox.new()
		var body := Color("f2f3f0")
		var blue := Color("2f6fd0")
		v.box(0, 2, 0, 18, 5, 56, CHASSIS)
		_cab(v, 18, 10, 22, 5, 15, blue)
		_beacon(v, 9, 16, 16, lit)
		# stairs rise from the back (+Z) to a top platform at the front (-Z)
		for z in range(8, 56):
			var y := 21 - int((z - 8) * 16.0 / 48.0)
			v.box(3, y, z, 15, y + 1, z + 1, Color("9aa0a8") if z % 2 == 0 else Color("7a808a"))
			v.box(2, y - 2, z, 3, y + 1, z + 1, body).box(15, y - 2, z, 16, y + 1, z + 1, body)
			v.box(2, y + 1, z, 3, y + 2, z + 1, blue).box(15, y + 1, z, 16, y + 2, z + 1, blue)
			if z % 6 == 0:
				v.box(2, y + 2, z, 3, y + 7, z + 1, Color("c8ccd2")).box(15, y + 2, z, 16, y + 7, z + 1, Color("c8ccd2"))
			v.box(2, y + 7, z, 3, y + 8, z + 1, Color("f2c230")).box(15, y + 7, z, 16, y + 8, z + 1, Color("f2c230"))
		v.box(2, 21, -2, 16, 22, 8, Color("8a8f98"))             # top platform
		v.box(2, 22, -2, 3, 29, 8, Color("c8ccd2")).box(15, 22, -2, 16, 29, 8, Color("c8ccd2"))
		v.box(2, 29, -2, 3, 30, 8, Color("f2c230")).box(15, 29, -2, 16, 30, 8, Color("f2c230"))
		v.box(1, 18, -2, 17, 21, -1, Color("1a1a1a"))            # rubber bumper
		v.box(6, 5, 24, 12, 18, 30, Color("8a8f98"))             # support
		for z in [16, 48]:
			_wheel_pair(v, -1, 17, z, 3)
		_lights_front_back(v, 18, 56, 6, lit)
		return v.build(V, Vector3(9, 0, 28)))


## Follow-me car with a lit roof sign (built at half voxel size).
static func follow_me(lit := false) -> Mesh:
	return Vox.cached("ap_follow_%s" % lit, func():
		var v := Vox.new()
		var y := Color("f2c230")
		var k := Color("1a1a1a")
		for z in range(0, 72):
			for yy in range(4, 16):
				var c := y if (int(z / 4) + int(yy / 4)) % 2 == 0 else k
				v.put(0, yy, z, c).put(29, yy, z, c)
			v.box(1, 4, z, 29, 16, z + 1, y)
		v.box(0, 2, 0, 30, 4, 72, CHASSIS)
		v.box(3, 16, 18, 27, 25, 56, y)                           # cabin
		v.box(3, 18, 18, 27, 24, 19, GLASS).box(3, 18, 55, 27, 24, 56, GLASS)
		v.box(3, 18, 21, 4, 24, 53, GLASS).box(26, 18, 21, 27, 24, 53, GLASS)
		v.box(2, 25, 18, 28, 26, 56, y.darkened(0.15))
		# roof sign box: FOLLOW / ME, lit both ends and on top
		var se := 2.2 if lit else 1.2
		v.box(1, 26, 28, 29, 40, 40, k)
		stamp(v, "FOLLOW", Vector3i(2, 33, 27), Vector3i(1, 0, 0), Vector3i(0, 1, 0), y, se)
		stamp(v, "ME", Vector3i(10, 27, 27), Vector3i(1, 0, 0), Vector3i(0, 1, 0), y, se)
		stamp(v, "FOLLOW", Vector3i(27, 33, 40), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), y, se)
		stamp(v, "ME", Vector3i(19, 27, 40), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), y, se)
		stamp(v, "FOLLOW", Vector3i(5, 40, 30), Vector3i(0, 0, 1), Vector3i(1, 0, 0), y, se)
		v.box(2, 41, 32, 6, 43, 36, AMBER, 2.4 if lit else 1.3).box(24, 41, 32, 28, 43, 36, AMBER, 2.4 if lit else 1.3)
		for z in [12, 58]:
			for x in [-1, 28]:
				v.box(x, 0, z - 5, x + 3, 9, z + 5, TIRE)
				v.box(x, 3, z - 2, x + 3, 6, z + 2, HUB)
		v.box(3, 8, -1, 8, 12, 0, HEADLIGHT, 2.6 if lit else 0.4).box(22, 8, -1, 27, 12, 0, HEADLIGHT, 2.6 if lit else 0.4)
		v.box(3, 10, 72, 8, 13, 73, TAILLIGHT, 2.0 if lit else 0.0).box(22, 10, 72, 27, 13, 73, TAILLIGHT, 2.0 if lit else 0.0)
		return v.build(V * 0.5))


static func gpu() -> Mesh:
	return Vox.cached("ap_gpu", func():
		var v := Vox.new()
		v.box(0, 2, 0, 10, 10, 16, Color("e8e8e2"))
		v.box(0, 10, 0, 10, 11, 16, Color("2f6fd0"))
		for z in range(3, 14, 2):
			v.box(-1, 4, z, 0, 9, z + 1, Color("8a8f98"))
		v.box(2, 5, -1, 8, 8, 0, Color("3a3d44"))
		v.box(4, 11, 12, 6, 13, 14, Color("1a1a1a"))
		_wheel_pair(v, -1, 9, 4)
		_wheel_pair(v, -1, 9, 13)
		return v.build(V))


static func bus(lit := false) -> Mesh:
	return Vox.cached("ap_bus_%s" % lit, func():
		var v := Vox.new()
		var body := Color("2f6fd0")
		v.box(0, 2, 0, 24, 26, 96, WHITE)
		v.box(0, 2, 0, 24, 8, 96, body)
		v.box(0, 24, 0, 24, 26, 96, body.darkened(0.1))
		var win := Color("ffd58a") if lit else GLASS
		var we := 1.4 if lit else 0.0
		for z in range(4, 92):
			if z % 10 == 0:
				continue
			v.put(-1, 12, z, win, we)
			for yy in range(10, 22):
				v.put(0, yy, z, win, we).put(23, yy, z, win, we)
		v.box(2, 9, -1, 22, 22, 0, GLASS)
		for z in [14, 46, 78]:                                   # doors
			v.box(23, 4, z, 24, 22, z + 8, Color("3a4250"))
		v.box(2, 26, 30, 22, 28, 60, Color("c8ccd2"))
		for z in [12, 84]:
			_wheel_pair(v, -1, 23, z, 3)
		_lights_front_back(v, 24, 96, 5, lit)
		return v.build(V))


static func snowplough(lit := false) -> Mesh:
	return Vox.cached("ap_plough_%s" % lit, func():
		var v := Vox.new()
		var o := Color("f08a24")
		v.box(0, 3, 8, 20, 7, 64, CHASSIS)
		_cab(v, 20, 8, 22, 7, 24, o)
		v.box(0, 7, 22, 20, 16, 50, o.darkened(0.08))
		v.box(1, 16, 26, 19, 18, 46, Color("8a8f98"))
		_beacon(v, 3, 25, 12, lit)
		_beacon(v, 16, 25, 12, lit)
		# big angled V blade in front
		for x in range(-8, 28):
			var d := int(absf(x - 10) * 0.25)
			for yy in range(1, 11):
				var c := o if yy > 3 else Color("1a1a1a")
				if yy == 9 and (x / 3) % 2 == 0:
					c = WHITE
				v.put(x, yy, d, c)
			v.put(x, 1 + (x * 7) % 3, d - 1, Color("f4f8fc"))   # snow on the blade
		v.box(-8, 10, 0, 28, 12, 2, Color("eef4fa"))
		# rotating sweeper brush at the back
		_cyl_z(v, 10.0, 4.0, 3.5, 3.5, 54, 56, Color("2a2a2a"))
		for x in range(-2, 22):
			v.box(x, 0, 60, x + 1, 7, 64, Color("c8a23a") if x % 2 == 0 else Color("8a6a2a"))
		for z in [16, 44]:
			_wheel_pair(v, -1, 19, z, 4)
		v.box(2, 10, 7, 6, 12, 8, HEADLIGHT, 2.6 if lit else 0.0).box(14, 10, 7, 18, 12, 8, HEADLIGHT, 2.6 if lit else 0.0)
		return v.build(V))


## De-icing truck with its basket raised over the boom.
static func deicer(lit := false) -> Mesh:
	return Vox.cached("ap_deice_%s" % lit, func():
		var v := Vox.new()
		var c := Color("2fa37a")
		v.box(0, 2, 0, 20, 5, 64, CHASSIS)
		_cab(v, 20, 0, 14, 5, 20, c)
		_cyl_z(v, 10.0, 13.0, 9.0, 8.0, 18, 56, Color("ff8a2a"))
		_cyl_z(v, 10.0, 13.0, 9.2, 8.2, 30, 34, WHITE)
		stamp(v, "TYPE I", Vector3i(-1, 11, 36), Vector3i(0, 0, 1), Vector3i(0, 1, 0), WHITE)
		_beacon(v, 10, 21, 6, lit)
		# boom from the back, angled up and forward to a basket
		for i in 40:
			var z := 58 - i
			var y := 20 + int(i * 0.8)
			v.box(8, y, z, 12, y + 2, z + 2, Color("e8e8e2"))
		v.box(4, 50, 10, 16, 52, 22, Color("2a2c31"))
		v.box(4, 52, 10, 16, 60, 11, c).box(4, 52, 21, 16, 60, 22, c)
		v.box(4, 52, 10, 5, 60, 22, c).box(15, 52, 10, 16, 60, 22, c)
		v.box(5, 56, 10, 15, 60, 11, GLASS)
		v.box(8, 52, 6, 12, 54, 10, Color("5a606a"))           # nozzle
		v.box(9, 51, 4, 11, 53, 6, Color("1a1a1a"))
		for z in [6, 50]:
			_wheel_pair(v, -1, 19, z, 3)
		_lights_front_back(v, 20, 64, 6, lit)
		return v.build(V))


static func car(col: Color, lit := false) -> Mesh:
	return Vox.cached("ap_car_%s_%s" % [col.to_html(), lit], func():
		var v := Vox.new()
		v.box(0, 2, 0, 14, 7, 32, col)
		v.box(1, 7, 9, 13, 11, 24, col.darkened(0.05))
		v.box(1, 7, 9, 13, 10, 10, GLASS).box(1, 7, 23, 13, 10, 24, GLASS)
		v.box(0, 7, 11, 1, 10, 22, GLASS).box(13, 7, 11, 14, 10, 22, GLASS)
		v.box(1, 11, 10, 13, 12, 23, col.lightened(0.1))
		_wheel_pair(v, -1, 13, 6)
		_wheel_pair(v, -1, 13, 26)
		v.box(1, 4, -1, 4, 6, 0, HEADLIGHT, 2.6 if lit else 0.0).box(10, 4, -1, 13, 6, 0, HEADLIGHT, 2.6 if lit else 0.0)
		v.box(1, 5, 32, 4, 6, 33, TAILLIGHT, 1.8 if lit else 0.0).box(10, 5, 32, 13, 6, 33, TAILLIGHT, 1.8 if lit else 0.0)
		return v.build(V))


# ------------------------------------------------------------------ props

static func cone() -> Mesh:
	return Vox.cached("ap_cone", func():
		var v := Vox.new()
		var o := Color("ff6a1f")
		v.box(0, 0, 0, 5, 1, 5, Color("2a2a2a"))
		v.box(1, 1, 1, 4, 3, 4, o).box(1, 3, 1, 4, 4, 4, WHITE).box(2, 4, 2, 3, 6, 3, o).box(2, 5, 2, 3, 6, 3, WHITE)
		return v.build(0.09))


static func chocks() -> Mesh:
	return Vox.cached("ap_chocks", func():
		var v := Vox.new()
		var y := Color("f2c230")
		v.box(0, 0, 0, 2, 2, 6, y).box(0, 2, 1, 2, 3, 5, y)
		v.box(6, 0, 0, 8, 2, 6, y).box(6, 2, 1, 8, 3, 5, y)
		v.box(2, 1, 2, 6, 2, 4, Color("3a3a3a"))
		return v.build(V))


static func barrier(stripe: Color) -> Mesh:
	return Vox.cached("ap_barrier_%s" % stripe.to_html(), func():
		var v := Vox.new()
		for x in 16:
			v.box(x, 3, 0, x + 1, 6, 1, stripe if (x / 2) % 2 == 0 else WHITE)
		v.box(0, 0, -2, 1, 3, 3, Color("4a4f58")).box(15, 0, -2, 16, 3, 3, Color("4a4f58"))
		return v.build(V))


## Airfield sign: parts = [[text, kind], ...] where kind is mand|loc|dir|dist.
static func sign(parts: Array, lit := false) -> Mesh:
	var key := "ap_sign_%s_%s" % [str(parts), lit]
	return Vox.cached(key, func():
		var v := Vox.new()
		var x := 0
		var e := 1.6 if lit else 0.0
		var te := 2.2 if lit else 0.9
		for p in parts:
			var txt: String = p[0]
			var kind: String = p[1]
			var bg := Color("15161a")
			var fg := Color("f2c230")
			match kind:
				"mand":
					bg = Color("c8202a")
					fg = WHITE
				"dir":
					bg = Color("f2c230")
					fg = Color("15161a")
				"dist":
					fg = WHITE
			var w := text_width(txt) + 4
			v.box(x, 6, 0, x + w, 15, 3, bg, e * 0.35)
			if kind == "loc":
				v.box(x + 1, 7, 0, x + w - 1, 8, 1, fg, te).box(x + 1, 13, 0, x + w - 1, 14, 1, fg, te)
			stamp(v, txt, Vector3i(x + 2, 8, 3), Vector3i(1, 0, 0), Vector3i(0, 1, 0), fg, te)
			stamp(v, txt, Vector3i(x + w - 3, 8, -1), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), fg, te)
			x += w
		v.box(0, 15, 0, x, 16, 3, Color("2a2c31"))
		for px in [2, x - 3]:
			v.box(px, 0, 1, px + 1, 6, 2, Color("5a606a"))
		v.box(1, 0, 0, x - 1, 1, 3, Color("8a8f98"))
		return v.build(V))


## Edge light fixture: a stalk with a coloured glass dome. Used in MultiMesh
## twice (stalks, and glowing tops with the light shader).
static func light_stalk() -> Mesh:
	return Vox.cached("ap_lstalk", func():
		var v := Vox.new()
		v.box(0, 0, 0, 3, 1, 3, Color("4a4f58")).box(1, 1, 1, 2, 4, 2, Color("8a8f98")).box(0, 4, 0, 3, 5, 3, Color("3a3d44"))
		return v.build(0.08))


static func approach_bar(width_m: float) -> Mesh:
	return Vox.cached("ap_appbar_%d" % int(width_m), func():
		var v := Vox.new()
		var w := int(width_m / V)
		v.box(-1, 0, -1, 2, 14, 2, Color("e8433f"))
		v.box(-1, 14, -1, 2, 15, 2, WHITE)
		v.box(-w / 2, 14, 0, w / 2, 15, 1, Color("c8ccd2"))
		for x in range(-w / 2, w / 2, 8):
			v.box(x, 15, -1, x + 2, 16, 2, Color("3a3d44"))
		return v.build(V, Vector3(0, 0, 0.5)))


static func papi_unit() -> Mesh:
	return Vox.cached("ap_papi", func():
		var v := Vox.new()
		v.box(0, 2, 0, 10, 7, 8, Color("e8e8e2")).box(0, 0, 1, 1, 2, 2, Color("5a606a")).box(9, 0, 1, 10, 2, 2, Color("5a606a")).box(0, 0, 6, 1, 2, 7, Color("5a606a")).box(9, 0, 6, 10, 2, 7, Color("5a606a"))
		v.box(1, 7, 0, 9, 8, 8, Color("f2c230"))
		return v.build(V))


static func windsock_pole() -> Mesh:
	return Vox.cached("ap_wsp", func():
		var v := Vox.new()
		v.box(-2, 0, -2, 3, 1, 3, Color("8a8f98"))
		for y in range(1, 40):
			v.put(0, y, 0, Color("e8433f") if (y / 5) % 2 == 0 else WHITE)
		v.box(-1, 39, -1, 2, 40, 2, Color("3a3d44"))
		return v.build(V))


static func windsock_sock() -> Mesh:
	return Vox.cached("ap_wss", func():
		var v := Vox.new()
		for z in 24:
			var r := 3.2 - z * 0.08
			var c := Color("ff6a1f") if (z / 5) % 2 == 0 else WHITE
			for x in range(-4, 4):
				for y in range(-4, 4):
					var d := Vector2(x + 0.5, y + 0.5).length()
					if d <= r and d > r - 1.3:
						v.put(x, y, z, c)
		return v.build(V, Vector3(0, 0, 0)))


## Apron floodlight mast (about 16 m tall).
static func mast(lit := false) -> Mesh:
	return Vox.cached("ap_mast_%s" % lit, func():
		var v := Vox.new()
		var s := 0.25
		v.box(-2, 0, -2, 2, 1, 2, Color("8a8f98"))
		v.box(-1, 1, -1, 1, 62, 1, Color("b7bcc4"))
		v.box(-6, 62, -2, 6, 63, 2, Color("5a606a"))
		for x in range(-6, 6, 2):
			v.box(x, 63, -2, x + 2, 65, 1, Color("3a3d44"))
			v.box(x, 62, 1, x + 2, 64, 2, Color("fff4d8"), 3.0 if lit else 0.0)
		v.put(0, 65, 0, Color("e8433f"), 2.0)
		return v.build(s))


static func ils_array() -> Mesh:
	return Vox.cached("ap_ils", func():
		var v := Vox.new()
		for x in range(-40, 41, 4):
			v.box(x, 0, 0, x + 1, 10, 1, Color("c8ccd2"))
			v.box(x - 1, 10, -1, x + 2, 11, 2, Color("e8433f") if (x / 4) % 2 == 0 else WHITE)
		v.box(-40, 5, 0, 41, 6, 1, Color("8a8f98"))
		return v.build(V))


static func fence() -> Mesh:
	return Vox.cached("ap_fence", func():
		var v := Vox.new()
		for x in 32:
			if x % 8 == 0:
				v.box(x, 0, 0, x + 1, 18, 1, Color("6a707a"))
			else:
				for y in range(1, 16):
					if (x + y) % 3 == 0:
						v.put(x, y, 0, Color("9aa0a8"))
			v.put(x, 16, 0, Color("7a808a"))
		return v.build(V, Vector3(0, 0, 0.5)))


static func crate_stack(seed: int) -> Mesh:
	return Vox.cached("ap_crates_%d" % seed, func():
		var v := Vox.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		for i in 4:
			var x := rng.randi_range(0, 10)
			var z := rng.randi_range(0, 10)
			var h := rng.randi_range(3, 7)
			v.box(x, 0, z, x + 6, h, z + 6, Color("a8804a").darkened(rng.randf() * 0.2))
		v.box(0, 0, 0, 16, 1, 16, Color("8a6a4a"))
		return v.build(V))


# ---------------------------------------------------------------- nature

static func tree(kind: String, variant: int, snowy := false) -> Mesh:
	return Vox.cached("ap_tree_%s_%d_%s" % [kind, variant, snowy], func():
		var v := Vox.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = variant * 131 + kind.length()
		match kind:
			"pine":
				var h := 26 + variant * 4
				v.box(-1, 0, -1, 1, 6, 1, Color("5a3a24"))
				var green := Color("1f5a3a") if variant % 2 == 0 else Color("24603f")
				for y in range(4, h):
					var r := (h - y) * 0.36 + 0.6
					if (y % 5) == 0:
						r -= 1.0
					for x in range(-7, 8):
						for z in range(-7, 8):
							var d := Vector2(x + 0.5, z + 0.5).length()
							if d <= r:
								var c := green.darkened(0.12) if d > r - 1.0 and y % 5 < 2 else green
								if snowy and (y % 5 == 4 or y >= h - 2) and d <= r:
									c = Color("eef4fb")
								v.put(x, y, z, c)
			"palm":
				var h := 28 + variant * 3
				var lean := 0.12 + variant * 0.05
				var top := Vector3i.ZERO
				for y in h:
					var x := int(y * y * lean / h)
					v.box(x - 1, y, -1, x + 1, y + 1, 1, Color("8a6a44") if y % 3 else Color("6e5034"))
					top = Vector3i(x, y, 0)
				v.box(top.x - 1, top.y - 2, -2, top.x + 2, top.y, 1, Color("6a4a2a"))  # coconuts
				for a in 9:
					var ang := a * TAU / 9.0 + rng.randf() * 0.3
					var dir := Vector2(cos(ang), sin(ang))
					for s in 13:
						var droop := int(s * s * 0.06) - (2 if s < 4 else 0)
						var p := top + Vector3i(int(dir.x * s), 1 - droop, int(dir.y * s))
						var c := Color("3fa34a") if s % 3 else Color("2e8a3c")
						v.put(p.x, p.y, p.z, c)
						if s > 2 and s < 11:
							var side := Vector2(-dir.y, dir.x)
							v.put(p.x + int(round(side.x)), p.y - 1, p.z + int(round(side.y)), c.darkened(0.1))
			"bush":
				var c := Color("3f8a3a") if variant % 2 == 0 else Color("4d9a40")
				for x in range(-5, 6):
					for z in range(-5, 6):
						for y in range(0, 6):
							var d := Vector3(x, y * 1.4, z).length()
							if d < 5.5 - rng.randf() * 1.2:
								v.put(x, y, z, Color("eef4fb") if snowy and y >= 4 else (c if rng.randf() > 0.25 else c.darkened(0.15)))
				if kind == "bush" and variant == 3:
					for i in 6:
						v.put(rng.randi_range(-4, 4), rng.randi_range(2, 5), rng.randi_range(-4, 4), Color("ff7ab0"))
			_:  # round deciduous tree
				v.box(-1, 0, -1, 1, 10, 1, Color("6a4a30"))
				var g1 := Color("3f8a3a") if variant % 2 == 0 else Color("5a9a38")
				var cy := 15
				for x in range(-8, 9):
					for z in range(-8, 9):
						for y in range(7, 24):
							var d := Vector3(x, (y - cy) * 1.15, z).length()
							if d < 8.0 - rng.randf() * 1.5:
								var c := g1
								if y > cy + 3 and rng.randf() < 0.5:
									c = g1.lightened(0.15)
								elif y < cy - 2:
									c = g1.darkened(0.18)
								if snowy and y > cy + 4:
									c = Color("eef4fb")
								v.put(x, y, z, c)
		return v.build(0.25))


## Small ground clutter for MultiMesh scattering.
static func tuft(kind: String, variant: int) -> Mesh:
	return Vox.cached("ap_tuft_%s_%d" % [kind, variant], func():
		var v := Vox.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = variant * 7 + kind.length() * 31
		match kind:
			"grass":
				var g: Color = [Color("4f8a34"), Color("5d9a3a"), Color("6aa844"), Color("7a9a3a")][variant % 4]
				for i in 6:
					var x := rng.randi_range(-2, 2)
					var z := rng.randi_range(-2, 2)
					var h := rng.randi_range(1, 4)
					v.box(x, 0, z, x + 1, h, z + 1, g if i % 2 else g.lightened(0.12))
			"flower":
				var fc: Color = [Color("ff7ab0"), Color("f7d84a"), Color("ff6a3a"), Color("ffffff")][variant % 4]
				for i in 4:
					var x := rng.randi_range(-2, 2)
					var z := rng.randi_range(-2, 2)
					v.box(x, 0, z, x + 1, 2, z + 1, Color("4f8a34")).put(x, 2, z, fc)
			"stone":
				v.box(0, 0, 0, 2, 1, 2, Color("8a8a84")).put(1, 1, 0, Color("9a9a94"))
			"snow":
				for x in range(-4, 5):
					for z in range(-3, 4):
						var h := int(2.5 - Vector2(x * 0.6, z).length() * 0.7 + rng.randf())
						if h > 0:
							v.box(x, 0, z, x + 1, h, z + 1, Color("eef4fb") if h > 1 else Color("dbe6f2"))
			"shell":
				v.put(0, 0, 0, Color("f4e0d0")).put(1, 0, 0, Color("e8c0a8"))
		return v.build(0.0625))


## Snowbank chunk along pavement edges (about 3 m long).
static func snowbank(variant: int) -> Mesh:
	return Vox.cached("ap_sbank_%d" % variant, func():
		var v := Vox.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = variant * 19 + 5
		for x in range(0, 24):
			var hx := 3.0 + sin(x * 0.4 + variant) * 1.2 + rng.randf() * 0.8
			for z in range(-5, 6):
				var h := int(hx * (1.0 - absf(z) / 6.0) + 0.5)
				for y in h:
					var c := Color("f2f6fb") if y == h - 1 else Color("dfe8f2")
					if y < 1 and rng.randf() < 0.3:
						c = Color("9aa4b0")  # dirty slush at the base
					v.put(x, y, z, c)
		return v.build(V))


# ---------------------------------------------------------------- people

## Hi-vis ground crew character look for Rig.setup().
static func crew_look(variant: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = variant * 53 + 11
	var vest := HIVIS if variant % 3 != 1 else HIVIS_O
	return {
		"skin": Models.SKIN[rng.randi() % Models.SKIN.size()],
		"shirt": vest, "body_kind": "stripe", "body_extra": Color("e0e6ee"),
		"sleeve": Color("2a3550") if variant % 2 == 0 else vest,
		"pants": Color("2a3550"), "shoe": Color("1a1a1a"),
		"hair": Models.HAIR[rng.randi() % Models.HAIR.size()], "hair_style": rng.randi() % 3,
		"accessory": "headphones" if variant % 2 == 0 else "cap",
		"acc_color": Color("ff8a2a") if variant % 2 else Color("2a3550"),
	}


## Orange marshalling wand (pivot at the grip).
static func wand() -> Mesh:
	return Vox.cached("ap_wand", func():
		var v := Vox.new()
		v.box(0, 0, 0, 1, 2, 1, Color("1a1a1a"))
		v.box(0, -6, 0, 1, 0, 1, Color("ff6a10"), 1.7)
		return v.build(Models.S, Vector3(0.5, 2, 0.5), 0.0))


# ---------------------------------------------------------------- aircraft

## Parked / taxiing airliner, nose toward -Z, pivot at the centre on the ground.
## wide: widebody twin. lit: night (cabin windows glow, nav lights on).
static func airliner(liv: Dictionary, wide := false, lit := false) -> Mesh:
	var key := "ap_liner_%s_%s_%s" % [liv.name, wide, lit]
	return Vox.cached(key, func():
		var v := Vox.new()
		var L := 150 if wide else 124
		var R := 10.0 if wide else 8.0
		var cy := 15.0 if wide else 12.0
		var zn := 18.0 if wide else 15.0
		var zt := L - (40 if wide else 34)
		var top: Color = liv.top
		var belly: Color = liv.belly
		var accent: Color = liv.accent
		var win := Color("ffd27a") if lit else Color("1e2c44")
		var we := 1.8 if lit else 0.0
		var span := 52 if wide else 36
		var wz0 := int(L * 0.38)
		var root_chord := 30 if wide else 22
		# fuselage shell
		for z in L:
			var r := R
			var cz := cy
			if z < zn:
				var k := 1.0 - z / zn
				r = R * sqrt(maxf(0.0, 1.0 - k * k)) + 0.4
				cz = cy - k * 2.0
			elif z > zt:
				var k2 := float(z - zt) / float(L - zt)
				r = R * (1.0 - k2 * 0.8)
				cz = cy + k2 * R * 0.62
			for x in range(-int(R) - 2, int(R) + 2):
				for y in range(int(cy - R) - 2, int(cy + R) + 6):
					var d := Vector2(x + 0.5, y + 0.5 - cz).length()
					if d > r or d < r - 1.8:
						continue
					var rel := y + 0.5 - cz
					var c := top if rel > -R * 0.2 else belly
					if absf(rel + R * 0.28) < 0.7 and z > zn - 3 and z < zt + 8:
						c = accent
					if absf(rel - R * 0.28) < 0.6 and absf(x + 0.5) > r - 1.6 and z > zn + 6 and z < zt - 2 and z % 3 == 0:
						v.put(x, y, z, win, we)
						continue
					v.put(x, y, z, c)
		# cockpit windows
		for z in range(int(zn) - 6, int(zn) - 1):
			for x in range(-int(R * 0.6), int(R * 0.6)):
				var yy := int(cy + R * 0.35 - (zn - z) * 0.35)
				for y in range(yy, yy + 2):
					if v.cells.has(Vector3i(x, y, z)) or v.cells.has(Vector3i(x, y + 1, z)):
						v.put(x, y, z, Color("15202e"))
		# doors (outlines on both sides)
		for dz in [int(zn) + 3, zt - 6]:
			for y in range(int(cy - R * 0.3), int(cy + R * 0.5)):
				for sx in [-1, 1]:
					var x0 := _outer_x(v, sx, y, dz)
					if x0 != 9999:
						v.put(x0, y, dz, top.darkened(0.25))
		# airline name above the windows (both sides, reading nose to tail)
		var name: String = liv.name
		var ty := int(cy + R * 0.42)
		var cx := 0
		for i in name.length():
			var g: Array = glyph(name[i])
			for r2 in 5:
				var row: String = g[r2]
				for k in row.length():
					if row[k] != "#":
						continue
					var y := ty + (4 - r2)
					for sx in [-1, 1]:
						var z := int(zn) + 8 + cx + k if sx < 0 else int(zn) + 8 + text_width(name) - 1 - (cx + k)
						var x1 := _outer_x(v, sx, y, z)
						if x1 != 9999:
							v.put(x1, y, z, liv.tail)
			cx += row_len(g) + 1
		# wings, engines
		var wy := int(cy - R * 0.55)
		for sx in [-1, 1]:
			for s in span:
				var ax := int(R) - 2 + s
				var lead := wz0 + int(s * 0.62)
				var chord := root_chord - int(s * (root_chord - 7) / float(span))
				var y := wy + int(s * 0.09)
				var x := ax if sx > 0 else -ax - 1
				v.box(x, y, lead, x + 1, y + 1, lead + chord, Color("dfe3e8"))
				v.box(x, y - 1, lead + 1, x + 1, y, lead + chord - 2, Color("b9c0c9"))
				v.box(x, y, lead + chord - 4, x + 1, y + 1, lead + chord, Color("aab2bc"))
				if s == span - 1:
					v.box(x, y, lead, x + 1, y + 8, lead + 6, liv.tail)
					v.put(x, y, lead + 2, Color("ff2a2a") if sx < 0 else Color("2aff5a"), 3.0 if lit else 1.2)
			# engine
			var ex := int(R) + (12 if wide else 9)
			var er := 4.8 if wide else 3.4
			var ecx := float(ex) if sx > 0 else -float(ex)
			var ey := wy - er - 0.5
			var ez0 := wz0 + int((ex - R) * 0.62) - (16 if wide else 12)
			_cyl_z(v, ecx + 0.5, ey + 0.5, er, er, ez0, ez0 + (20 if wide else 15), liv.engine)
			_cyl_z(v, ecx + 0.5, ey + 0.5, er - 1.0, er - 1.0, ez0, ez0 + 1, Color("2a2d33"))
			_cyl_z(v, ecx + 0.5, ey + 0.5, er + 0.2, er + 0.2, ez0 + 1, ez0 + 3, Color("c8ccd2"))
			v.box(int(ecx) - 1, int(ey + 0.5 + er) - 1, ez0 + 6, int(ecx) + 1, wy, ez0 + 16, Color("c9ced6"))
			v.box(int(ecx), int(ey), ez0 - 1, int(ecx) + 1, int(ey) + 1, ez0, Color("8a8f98"))
		# tailplane
		var hy := int(cy + R * 0.5)
		for sx in [-1, 1]:
			var hs := 18 if wide else 13
			for s in hs:
				var x := int(R * 0.25) + s
				var lead := L - (22 if wide else 17) + int(s * 0.7)
				var chord := (13 if wide else 10) - int(s * 0.4)
				var px := x if sx > 0 else -x - 1
				v.box(px, hy, lead, px + 1, hy + 1, lead + chord, Color("dfe3e8"))
		# fin with a logo
		var fh := 24 if wide else 18
		for h in fh:
			var z0 := L - (32 if wide else 25) + int(h * 1.0)
			var z1 := L - 1 + int(h * 0.15)
			if z1 > L + 2:
				z1 = L + 2
			for z in range(z0, z1):
				var c: Color = liv.tail
				var u := float(z - z0) / maxf(1.0, z1 - z0)
				var hh := float(h) / fh
				match liv.logo:
					"sun":
						if Vector2((u - 0.45) * 2.0, (hh - 0.5) * 1.6).length() < 0.42:
							c = accent
					"stripe":
						if absf(u - hh * 0.8 - 0.1) < 0.12:
							c = WHITE
					"dot":
						if Vector2((u - 0.5) * 2.0, (hh - 0.45) * 1.6).length() < 0.32:
							c = WHITE
						elif Vector2((u - 0.5) * 2.0, (hh - 0.45) * 1.6).length() < 0.42:
							c = accent
					"chevron":
						if absf(absf(hh - 0.5) * 1.2 - (u - 0.3)) < 0.1:
							c = accent
				v.box(-1, int(cy + R * 0.55) + h, z, 1, int(cy + R * 0.55) + h + 1, z + 1, c)
		v.put(0, int(cy + R * 0.55) + fh, L - 1, WHITE, 3.0 if lit else 1.0)
		v.put(0, int(cy + R) + 1, wz0 + 6, Color("ff2020"), 3.0 if lit else 1.2)
		# landing gear
		var gy := int(cy - R) + 1
		v.box(0, 2, int(zn) + 2, 1, gy + 1, int(zn) + 3, Color("c8ccd2"))
		v.box(-1, 0, int(zn) + 1, 2, 3, int(zn) + 4, TIRE)
		for sx in [-1, 1]:
			var gx := 4 if not wide else 5
			var x := gx if sx > 0 else -gx - 1
			v.box(x, 2, wz0 + 14, x + 1, gy + 2, wz0 + 15, Color("c8ccd2"))
			v.box(x - 1, 0, wz0 + 12, x + 2, 4, wz0 + 18, TIRE)
		var sc := 0.36 if wide else 0.25
		return v.build(sc, Vector3(0, 0, L * 0.5), 0.03))


static func row_len(g: Array) -> int:
	return (g[0] as String).length()


## Outermost filled x on side sx at (y, z) or 9999.
static func _outer_x(v: Vox, sx: int, y: int, z: int) -> int:
	for i in range(14, -1, -1):
		var x := i if sx > 0 else -i - 1
		if v.cells.has(Vector3i(x, y, z)):
			return x
	return 9999


# ---------------------------------------------------------------- buildings

static func _palette(theme: String) -> Dictionary:
	match theme:
		"tropical":
			return {"wall": Color("fff3e0"), "fascia": Color("ff8f6b"), "fascia2": Color("35c4b0"), "roof": Color("e9e4da"),
				"glass": Color("7fe3e0"), "frame": Color("f4f4f0"), "base": Color("f2d7b8"), "door": Color("35a0b0")}
		"winter":
			return {"wall": Color("5a4434"), "fascia": Color("2c2f36"), "fascia2": Color("c8a46a"), "roof": Color("eef3f8"),
				"glass": Color("9fc3dc"), "frame": Color("2c2f36"), "base": Color("4a3a2e"), "door": Color("8a3a2a")}
		_:
			return {"wall": Color("d9dde2"), "fascia": Color("2c3442"), "fascia2": Color("e8433f"), "roof": Color("7a808a"),
				"glass": Color("8ccdf0"), "frame": Color("3a4250"), "base": Color("b9bec6"), "door": Color("5a6a80")}


## Terminal segment, 24 m wide (x), 20 m deep, facade toward +Z. Voxel 0.5 m.
static func terminal_segment(theme: String, lit: bool, variant: int) -> Mesh:
	return Vox.cached("ap_term_%s_%s_%d" % [theme, lit, variant], func():
		var v := Vox.new()
		var p := _palette(theme)
		var rng := RandomNumberGenerator.new()
		rng.seed = variant * 71 + 9
		var W := 48
		var D := 40
		var glass: Color = Color("ffd58a") if lit else p.glass
		var ge := 1.5 if lit else 0.55
		# ground floor (baggage hall / ops) facade
		for x in W:
			for y in 8:
				var c: Color = p.base
				if theme == "winter" and x % 2 == 0:
					c = c.darkened(0.08)
				v.put(x, y, D - 2, c)
			v.put(x, 0, D - 1, Color("5a606a"))
		# roller doors and lit windows on the ground floor
		var dx0 := 6 + (variant % 3) * 10
		v.box(dx0, 0, D - 1, dx0 + 8, 6, D, p.door)
		for y in range(0, 6, 2):
			v.box(dx0, y, D - 1, dx0 + 8, y + 1, D, p.door.darkened(0.15))
		v.box(dx0 - 1, 6, D - 1, dx0 + 9, 7, D, Color("f2c230"))
		for x in range(dx0 + 14, W - 2, 3):
			v.box(x, 3, D - 2, x + 2, 6, D - 1, Color("ffd58a") if lit else Color("3a4a5c"), 1.4 if lit else 0.0)
		# upper floor: big glass curtain wall
		for x in W:
			for y in range(8, 18):
				var mull := x % 4 == 0 or y == 8 or y == 13 or y == 17
				if mull:
					v.put(x, y, D - 1, p.frame)
				else:
					var c2: Color = glass
					var e2 := ge
					if y < 11 and rng.randf() < 0.12:
						c2 = Color("2a2430") if not lit else Color("6a4a3a")   # people inside
						e2 = 0.0 if not lit else 0.8
					elif not lit and y > 14 and (x + y) % 7 == 0:
						c2 = glass.lightened(0.35)   # sky reflections
					v.put(x, y, D - 1, c2, e2)
			v.put(x, 8, D, p.frame)   # floor slab edge
		# roof slab with an overhang + fascia band
		for x in W:
			for z in range(0, D + 3):
				v.put(x, 18, z, p.roof)
			v.put(x, 19, D + 2, p.fascia)
			v.put(x, 18, D + 2, p.fascia2 if variant % 2 == 0 and x > 6 and x < 42 else p.fascia)
			v.put(x, 19, D + 1, p.fascia)
		# roof furniture
		for i in 3:
			var rx := rng.randi_range(2, W - 10)
			var rz := rng.randi_range(4, D - 14)
			v.box(rx, 19, rz, rx + 6, 21, rz + 5, Color("a8aeb6") if theme != "winter" else Color("eef3f8"))
			v.box(rx + 1, 21, rz + 1, rx + 3, 22, rz + 3, Color("5a606a"))
		for x in range(2, W - 2):
			v.put(x, 19, 6, glass, ge)   # skylight strip
		# columns in front of the glass
		for x in range(0, W, 12):
			v.box(x, 0, D, x + 1, 18, D + 1, p.frame)
		return v.build(0.5, Vector3(24, 0, 40), 0.03))


## Big roof lettering (airport code), 0.5 m pixels, facing +Z.
static func roof_letters(text: String, col: Color, lit: bool) -> Mesh:
	return Vox.cached("ap_roofl_%s_%s_%s" % [text, col.to_html(), lit], func():
		var v := Vox.new()
		var w := text_width(text)
		v.box(-1, 0, 0, w + 1, 1, 1, Color("3a3d44"))
		stamp(v, text, Vector3i(0, 1, 0), Vector3i(1, 0, 0), Vector3i(0, 1, 0), col, 2.4 if lit else 0.0)
		return v.build(0.6, Vector3(w * 0.5, 0, 0.5)))


## Jet bridge: rotunda + column + fixed link to the terminal (toward -Z).
static func jb_rotunda(theme: String, lit: bool) -> Mesh:
	return Vox.cached("ap_jbrot_%s_%s" % [theme, lit], func():
		var v := Vox.new()
		var p := _palette(theme)
		var skin := Color("c8ccd2") if theme != "tropical" else Color("f4f4f0")
		_cyl_y(v, 0.0, 0.0, 4.5, -21, 0, Color("8a8f98"))
		_cyl_y(v, 0.0, 0.0, 13.0, 0, 22, skin)
		_cyl_y(v, 0.0, 0.0, 13.5, 22, 24, p.fascia)
		for a in 16:
			var ang := a * TAU / 16.0
			var x := int(cos(ang) * 12.6)
			var z := int(sin(ang) * 12.6)
			if a % 2 == 0:
				v.box(x, 8, z, x + 1, 16, z + 1, Color("ffd58a") if lit else Color("9fd0ee"), 1.4 if lit else 0.5)
		# fixed glass link back to the terminal
		for z in range(-60, -12):
			v.box(-10, 0, z, 10, 1, z + 1, Color("8a8f98"))
			v.box(-10, 21, z, 10, 22, z + 1, skin.darkened(0.1))
			for x in [-10, 9]:
				v.box(x, 1, z, x + 1, 21, z + 1, skin if z % 6 == 0 else (Color("ffd58a") if lit else Color("9fd0ee")), 0.0 if z % 6 == 0 else (1.3 if lit else 0.45))
			if z % 10 == 0:
				v.box(-2, -21, z, 2, 0, z + 2, Color("8a8f98"))
		return v.build(V, Vector3(0, 0, 0)))


## Outer (fixed-length) tunnel: from the rotunda toward +Z, 3..9 m.
static func jb_outer(lit: bool) -> Mesh:
	return Vox.cached("ap_jbout_%s" % lit, func():
		var v := Vox.new()
		for z in range(12, 52):
			v.box(-12, 0, z, 12, 1, z + 1, Color("7a808a"))
			v.box(-12, 21, z, 12, 23, z + 1, Color("aab0b8"))
			for x in [-12, 11]:
				v.box(x, 1, z, x + 1, 21, z + 1, Color("c3c8cf") if z % 4 else Color("aab0b8"))
				if z % 4 != 0:
					v.box(x, 10, z, x + 1, 15, z + 1, Color("ffd58a") if lit else Color("bfe6ff"), 1.4 if lit else 0.5)
		v.box(-12, 23, 20, 12, 24, 44, Color("8a8f98"))
		return v.build(V, Vector3(0, 0, 0)))


## Inner tunnel + cab + bellows + drive bogie. The door end is at z = +90 voxels.
static func jb_inner(lit: bool) -> Mesh:
	return Vox.cached("ap_jbin_%s" % lit, func():
		var v := Vox.new()
		for z in range(40, 74):
			v.box(-11, 1, z, 11, 2, z + 1, Color("7a808a"))
			v.box(-11, 20, z, 11, 21, z + 1, Color("b7bcc4"))
			for x in [-11, 10]:
				v.box(x, 2, z, x + 1, 20, z + 1, Color("cdd2d8") if z % 4 else Color("b7bcc4"))
				if z % 4 != 0:
					v.box(x, 10, z, x + 1, 15, z + 1, Color("ffd58a") if lit else Color("bfe6ff"), 1.4 if lit else 0.5)
		# cab
		for z in range(74, 86):
			v.box(-14, 0, z, 14, 1, z + 1, Color("6a707a"))
			v.box(-14, 21, z, 14, 23, z + 1, Color("aab0b8"))
			for x in [-14, 13]:
				v.box(x, 1, z, x + 1, 21, z + 1, Color("d7dbe0"))
				v.box(x, 9, z, x + 1, 17, z + 1, Color("2b3a4f") if not lit else Color("ffd58a"), 0.0 if not lit else 1.2)
		# bellows / canopy (dark accordion)
		for z in range(86, 90):
			v.box(-13, 0, z, 13, 1, z + 1, Color("3a3d44"))
			v.box(-13, 21, z, 13, 22, z + 1, Color("2a2c31") if z % 2 else Color("3a3d44"))
			for x in [-13, 12]:
				v.box(x, 1, z, x + 1, 21, z + 1, Color("2a2c31") if z % 2 else Color("3a3d44"))
		v.box(-14, 23, 76, -8, 26, 84, Color("8a8f98"))   # AC unit on the cab roof
		v.put(12, 23, 84, Color("ffa51f"), 2.0 if lit else 0.8)
		# drive column + bogie under the inner tunnel
		for x in [-8, 6]:
			v.box(x, -18, 60, x + 2, 1, 62, Color("6a707a"))
		v.box(-10, -19, 58, 10, -17, 64, Color("f2c230"))
		for x in range(-10, 10, 4):
			v.box(x, -19, 58, x + 2, -18, 64, Color("1a1a1a"))
		v.box(-10, -21, 56, -6, -17, 66, TIRE).box(6, -21, 56, 10, -17, 66, TIRE)
		return v.build(V, Vector3(0, 0, 0)))


static func control_tower(theme: String, lit: bool) -> Mesh:
	return Vox.cached("ap_tower_%s_%s" % [theme, lit], func():
		var v := Vox.new()
		var p := _palette(theme)
		var shaft := Color("e8e8e2") if theme != "winter" else Color("c8ccd2")
		v.box(-8, 0, -8, 8, 6, 8, p.wall)
		_cyl_y(v, 0.0, 0.0, 3.5, 6, 56, shaft)
		for y in range(10, 54, 6):
			v.box(-4, y, 3, 4, y + 2, 4, Color("ffd58a") if lit else GLASS, 1.2 if lit else 0.0)
		_cyl_y(v, 0.0, 0.0, 7.0, 56, 58, p.fascia)
		_cyl_y(v, 0.0, 0.0, 7.5, 58, 64, Color("6fd2b0") if lit else Color("5aa7c8"), 0.0)
		for a in 8:
			var ang := a * TAU / 8.0
			v.box(int(cos(ang) * 7.0), 58, int(sin(ang) * 7.0), int(cos(ang) * 7.0) + 1, 64, int(sin(ang) * 7.0) + 1, p.frame)
		_cyl_y(v, 0.0, 0.0, 8.0, 64, 66, p.fascia)
		v.box(-1, 66, -1, 1, 74, 1, Color("c8ccd2"))
		v.put(0, 74, 0, Color("ff2020"), 3.0)
		v.box(2, 66, 2, 5, 68, 5, Color("e8e8e2"))
		return v.build(0.5))


static func hangar(col: Color, lit: bool, label: String) -> Mesh:
	return Vox.cached("ap_hangar_%s_%s_%s" % [col.to_html(), lit, label], func():
		var v := Vox.new()
		var W := 50
		var D := 36
		for x in W:
			var h := 10 + int(7.0 * sqrt(maxf(0.0, 1.0 - pow((x - W * 0.5 + 0.5) / (W * 0.5), 2.0))))
			for z in D:
				v.put(x, h, z, Color("aab0b8") if z % 6 else Color("8a9098"))
			for y in h:
				v.put(x, y, D - 1, col if y >= 13 or x < 3 or x > W - 4 else (Color("d7dbe0") if (x / 4) % 2 == 0 else Color("c3c8cf")))
		for x in range(4, W - 4, 4):
			v.box(x, 0, D, x + 1, 13, D + 1, Color("8a8f98"))
		stamp(v, label, Vector3i(W / 2 - text_width(label) / 2, 12, D), Vector3i(1, 0, 0), Vector3i(0, 1, 0), WHITE, 1.6 if lit else 0.0)
		if lit:
			v.box(10, 11, D, 40, 12, D + 1, Color("fff1c4"), 2.0)
		return v.build(1.0, Vector3(W * 0.5, 0, D * 0.5)))


## Generic building (offices, hotel, car park) with a window grid. 1 m voxels.
static func building(w: int, d: int, h: int, col: Color, lit: bool, seed: int, roof := Color("6a707a")) -> Mesh:
	return Vox.cached("ap_bld_%d_%d_%d_%s_%s_%d_%s" % [w, d, h, col.to_html(), lit, seed, roof.to_html()], func():
		var v := Vox.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		for y in h:
			for x in w:
				for z in [0, d - 1]:
					_bwin(v, x, y, z, col, lit, rng, x % 3 != 0 and y % 3 != 0 and y > 0)
			for z in range(1, d - 1):
				for x in [0, w - 1]:
					_bwin(v, x, y, z, col, lit, rng, z % 3 != 0 and y % 3 != 0 and y > 0)
		v.box(0, h, 0, w, h + 1, d, roof)
		v.box(1, h + 1, 1, mini(w - 1, 4), h + 2, mini(d - 1, 4), Color("8a9098"))
		return v.build(1.0))


static func _bwin(v: Vox, x: int, y: int, z: int, col: Color, lit: bool, rng: RandomNumberGenerator, is_win: bool) -> void:
	if is_win:
		if lit and rng.randf() < 0.55:
			v.put(x, y, z, Color("ffd58a") if rng.randf() < 0.8 else Color("bfe6ff"), 1.5)
		else:
			v.put(x, y, z, Color("3a4a5c") if not lit else Color("1a2030"))
	else:
		v.put(x, y, z, col)


## Low fuel-farm tank.
static func tank(col: Color) -> Mesh:
	return Vox.cached("ap_tank_%s" % col.to_html(), func():
		var v := Vox.new()
		_cyl_y(v, 0.0, 0.0, 6.0, 0, 7, col)
		_cyl_y(v, 0.0, 0.0, 6.2, 2, 3, Color("e8433f"))
		_cyl_y(v, 0.0, 0.0, 4.0, 7, 8, col.darkened(0.1))
		return v.build(1.0))


## Beach umbrella + towel.
static func parasol(col: Color) -> Mesh:
	return Vox.cached("ap_para_%s" % col.to_html(), func():
		var v := Vox.new()
		v.box(0, 0, 0, 1, 14, 1, Color("e8e8e2"))
		for x in range(-6, 7):
			for z in range(-6, 7):
				var d := Vector2(x, z).length()
				if d < 6.5:
					v.put(x, 14 - int(d * 0.35), z, col if int(atan2(z, x) * 2.5 + 8) % 2 == 0 else WHITE)
		v.box(2, 0, -2, 6, 1, 7, Color("4fa3e0"))
		return v.build(V))

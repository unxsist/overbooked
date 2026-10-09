class_name CabinModels
extends RefCounted
## Detailed voxel meshes for the aircraft art pass: galley cabinetry and stations,
## seats, bins, lavatories, trolley, wings/engines and the glossy hull material.
## All props face -Z (Godot forward). Prop voxel size S, structure voxel size SHELL.

const S := Models.S
const SHELL := Models.SHELL
const WHITE := Color("f4f4f0")
const STEEL := Color("b3bbc5")
const STEEL_LIGHT := Color("d2d7dd")
const STEEL_MID := Color("9da5b0")
const STEEL_DARK := Color("7d8590")
const SEAM := Color("959daa")
const HANDLE := Color("5a616c")
const BLACK := Color("24262c")
const WARM := Color("ffb056")

static var _gloss: StandardMaterial3D
static var _satin: StandardMaterial3D


# ---------------------------------------------------------------- materials

## Glossy vertex-colour paint for the fuselage, wings and engines.
static func glossy_material() -> StandardMaterial3D:
	if _gloss == null:
		_gloss = Vox.opaque_material().duplicate()
		_gloss.roughness = 0.34
		_gloss.metallic_specular = 0.55
		_gloss.clearcoat_enabled = true
		_gloss.clearcoat = 0.6
		_gloss.clearcoat_roughness = 0.22
	return _gloss


## Brushed steel sheen for galley cabinetry.
static func satin_material() -> StandardMaterial3D:
	if _satin == null:
		_satin = Vox.opaque_material().duplicate()
		_satin.roughness = 0.5
		_satin.metallic_specular = 0.6
	return _satin


static func _with(mesh: ArrayMesh, mat: Material) -> ArrayMesh:
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i) == Vox.opaque_material():
			mesh.surface_set_material(i, mat)
	return mesh


static func glossify(mesh: ArrayMesh) -> ArrayMesh:
	return _with(mesh, glossy_material())


static func satinize(mesh: ArrayMesh) -> ArrayMesh:
	return _with(mesh, satin_material())


# ---------------------------------------------------------------- galley

## Galley base cabinet (16 x 15 x 12 voxels, front on -Z). variant: drawers, doors,
## cart (a service cart parked in its bay), oven (cart bay + latches), trash (flap).
static func counter(variant := "drawers", livery := Color("e8433f")) -> Mesh:
	return Vox.cached("cm_counter_%s_%s" % [variant, livery.to_html()], func():
		var v := Vox.new()
		v.box(0, 1, 0, 16, 14, 12, STEEL)
		# recessed toe kick
		v.box(0, 0, 1, 16, 1, 12, BLACK)
		# worktop with front nosing, back upstand and side lips
		v.box(0, 14, -1, 16, 15, 12, STEEL_LIGHT)
		v.box(0, 15, 11, 16, 16, 12, STEEL_MID)
		v.box(0, 15, 0, 1, 16, 11, STEEL_MID).box(15, 15, 0, 16, 16, 11, STEEL_MID)
		# corner posts
		v.box(0, 1, -1, 1, 14, 0, STEEL_MID).box(15, 1, -1, 16, 14, 0, STEEL_MID)
		match variant:
			"drawers":
				for y in [10, 6]:
					v.box(1, y, -1, 15, y + 1, 0, SEAM)
				for y in [12, 8, 3]:
					v.box(5, y, -2, 11, y + 1, -1, HANDLE)
				v.put(13, 12, -1, Color("e8433f")).put(13, 8, -1, Color("e8433f"))
			"doors":
				v.box(7, 1, -1, 9, 14, 0, SEAM)
				v.box(5, 6, -2, 6, 11, -1, HANDLE).box(10, 6, -2, 11, 11, -1, HANDLE)
				v.box(2, 12, -1, 5, 13, 0, Color("f2c230"))
				v.box(11, 12, -1, 14, 13, 0, Color("f2c230"))
			"cart", "oven":
				# open bay with a parked service cart: livery band, latch, handle
				v.clear_box(1, 1, -1, 15, 13, 3)
				v.box(1, 1, 3, 15, 13, 4, BLACK)
				v.box(2, 1, 1, 14, 12, 3, Color("d5dae0"))
				v.box(2, 6, 0, 14, 8, 1, livery)
				v.box(2, 5, 0, 14, 6, 1, livery.darkened(0.25))
				v.box(4, 10, 0, 12, 11, 1, STEEL_DARK)
				v.put(7, 3, 0, BLACK).put(8, 3, 0, BLACK)
				v.box(1, 13, -1, 15, 14, 0, STEEL_MID)
				# red turn-button latches holding the cart
				v.put(1, 7, -2, Color("e8433f")).put(14, 7, -2, Color("e8433f"))
			"trash":
				v.box(3, 7, -1, 13, 12, 0, STEEL_MID)
				v.box(4, 8, -2, 12, 11, -1, Color("4a515c"))
				v.box(6, 9, -3, 10, 10, -2, HANDLE)
				v.box(2, 2, -1, 14, 5, 0, SEAM)
		# back panel seams (seen through the open near side)
		for x in [4, 8, 12]:
			v.box(x, 2, 12, x + 1, 13, 13, SEAM)
		v.box(0, 13, 12, 16, 14, 13, STEEL_MID)
		return satinize(v.build(S, Vector3(8, 0, 6))))


## Galley wall unit: upper cabinetry on a wall above the counters. len in S voxels
## along +X, mounted from y0 (S voxels), front on -Z. Lit shelves with cups and trays.
static func galley_upper(len: int, livery: Color, seed_ := 0) -> Mesh:
	return Vox.cached("cm_gupper_%d_%s_%d" % [len, livery.to_html(), seed_], func():
		var v := Vox.new()
		var h := 10
		var d := 6
		v.box(0, 0, 0, len, h, d, STEEL)
		v.box(0, h, -1, len, h + 1, d, STEEL_MID)          # top cornice
		v.box(0, -1, -1, len, 0, d, STEEL_DARK)            # bottom rail
		var i := 0
		var x := 1
		while x + 6 <= len - 1:
			var kind := (i + seed_) % 4
			match kind:
				0, 2:
					# open lit shelf with stacked cups / trays
					v.clear_box(x, 1, -1, x + 6, h - 1, 4)
					v.box(x, 1, 4, x + 6, h - 1, 5, Color("ffe2b0"), 1.1)
					v.box(x, 5, 0, x + 6, 6, 4, STEEL_LIGHT)
					if kind == 0:
						for c in 3:
							v.box(x + c * 2, 1, 1, x + c * 2 + 1, 4, 3, WHITE)
							v.put(x + c * 2, 3, 1, Color("e8433f"))
						v.box(x, 6, 1, x + 6, 7, 4, Color("5b6170"))
						v.box(x + 1, 7, 1, x + 5, 8, 4, Color("e3a14a"))
					else:
						for c in 2:
							v.box(x + c * 3, 1, 1, x + c * 3 + 2, 3, 3, Color("8fd3ff"))
						v.box(x, 6, 1, x + 2, 9, 3, Color("3a1a22")).box(x + 3, 6, 1, x + 5, 8, 3, Color("f4f4f0"))
				1:
					# steel locker door with yellow latch
					v.box(x, 1, -1, x + 6, h - 1, 0, STEEL_LIGHT)
					v.box(x + 2, 4, -2, x + 4, 5, -1, Color("f2c230"))
				3:
					# compact oven with a warm window
					v.box(x, 1, -1, x + 6, h - 1, 0, Color("3a3e47"))
					v.box(x + 1, 3, -2, x + 5, 7, -1, Color("ff9a3a"), 0.9)
					v.box(x + 1, 7, -2, x + 5, 8, -1, STEEL_LIGHT)
			v.box(x + 6, 0, -1, x + 7, h, 0, SEAM)
			x += 7
			i += 1
		# livery pinstripe along the cornice
		v.box(0, h - 1, -1, len, h, 0, livery)
		return satinize(v.build(S, Vector3.ZERO, 0.04)))


static func oven() -> Mesh:
	return Vox.cached("cm_oven", func():
		var v := Vox.new()
		# 14 wide x 13 tall x 10 deep; lower cavity is open so the tray inside shows
		v.box(0, 0, 0, 14, 13, 10, STEEL)
		v.clear_box(1, 1, -1, 13, 7, 9)
		v.box(1, 1, 9, 13, 7, 10, Color("ff9440"), 1.0)     # glowing back wall
		v.box(1, 0, 1, 13, 1, 9, Color("4a3a30"))
		v.box(0, 1, 0, 1, 7, 9, Color("6b6f78")).box(13, 1, 0, 14, 7, 9, Color("6b6f78"))
		v.box(2, 3, 8, 12, 4, 9, Color("ffcf8a"), 1.4)        # heating element
		v.box(0, 7, -1, 14, 8, 0, STEEL_DARK)                 # door seal
		# upper oven: lit window, handle, control strip
		v.box(1, 8, -1, 13, 12, 0, Color("3a3e47"))
		v.box(2, 9, -2, 10, 11, -1, Color("ff8a3a"), 0.8)
		v.box(3, 10, -2, 4, 11, -1, Color("ffd59a"), 1.2)
		v.box(2, 12, -2, 10, 13, -1, STEEL_LIGHT)
		v.box(11, 8, -1, 13, 12, 0, BLACK)
		v.put(11, 11, -2, Color("5cff9a"), 2.0).put(12, 11, -2, Color("5cff9a"), 2.0)
		v.put(11, 9, -2, Color("ff5a3a"), 1.6)
		v.box(0, 13, 0, 14, 14, 10, STEEL_DARK)
		for x in range(2, 12, 2):
			v.box(x, 14, 2, x + 1, 15, 8, SEAM)
		return satinize(v.build(S, Vector3(7, 0, 5))))


static func coffee_machine() -> Mesh:
	return Vox.cached("cm_coffee", func():
		var v := Vox.new()
		var body := Color("2b2d33")
		# main body (pivot at x 5): brew head overhangs the cup spot at z 0..3
		v.box(0, 0, 3, 10, 13, 9, body)
		v.box(0, 9, 0, 10, 13, 3, STEEL_LIGHT)
		v.box(1, 9, -1, 9, 10, 0, STEEL_DARK)
		v.put(4, 8, 1, BLACK).put(5, 8, 1, BLACK)
		v.box(1, 0, 0, 9, 1, 3, STEEL_DARK)                  # drip tray
		for x in range(2, 8, 2):
			v.put(x, 1, 1, BLACK)
		# control panel lights + display
		v.box(1, 11, -1, 4, 12, 0, Color("6fe3ff"), 1.6)
		v.put(6, 11, -1, Color("5cff9a"), 2.4)
		v.put(8, 11, -1, Color("ffb23a"), 2.4)
		v.put(8, 12, -1, Color("ff4a3a"), 2.4)
		v.box(0, 13, 4, 10, 14, 9, Color("1c1e22"))
		# bean hopper on top
		v.box(6, 14, 5, 9, 17, 8, Color("d8e8f0"))
		v.box(6, 14, 5, 9, 16, 8, Color("6b4228"))
		v.box(6, 17, 5, 9, 18, 8, BLACK)
		# cup stacks on top (white with red band)
		for c in 2:
			v.box(1 + c * 2, 14, 5, 2 + c * 2, 18, 7, WHITE)
			v.put(1 + c * 2, 16, 5, Color("e8433f"))
		# two glass carafes on a warmer plate, left side
		v.box(-3, 0, 1, 0, 1, 9, BLACK)
		v.put(-2, 1, 0, Color("ff4a3a"), 2.0)
		for k in 2:
			var z := 2 + k * 4
			v.box(-3, 1, z, -1, 5, z + 2, Color("5a3218"))
			v.box(-3, 4, z, -1, 5, z + 2, Color("c9e6f2"))
			v.box(-3, 5, z, -1, 6, z + 2, BLACK)
			v.put(-1, 3, z, BLACK)
		# sugar / stirrer caddy right
		v.box(10, 0, 5, 13, 2, 8, Color("e8e2d4"))
		v.box(11, 2, 6, 12, 4, 7, Color("c8a878"))
		return satinize(v.build(S, Vector3(5, 0, 5))))


## Station top dressings (sit on a counter at y = 15 S).
static func dispenser(kind: String) -> Mesh:
	return Vox.cached("cm_disp_" + kind, func():
		var v := Vox.new()
		var piv := Vector3(6, 0, 5)
		match kind:
			"water":
				# water cooler: white base, big blue bottle, stacked cups on the left
				v.box(2, 0, 2, 10, 5, 9, Color("e8ecf0"))
				v.box(2, 5, 2, 10, 6, 9, STEEL_MID)
				v.box(5, 2, 1, 7, 4, 2, Color("2f7fd8"))
				v.put(4, 3, 1, Color("e8433f")).put(7, 3, 0, Color("2f7fd8"))
				v.box(3, 0, 0, 9, 1, 2, STEEL_DARK)
				# bottle with rounded shoulders
				v.box(3, 6, 3, 9, 13, 8, Color("7cc8f5"))
				v.box(3, 6, 3, 4, 13, 4, Color("a8dcfa")).box(8, 6, 3, 9, 13, 4, Color("a8dcfa"))
				v.clear_box(3, 12, 3, 4, 13, 4).clear_box(8, 12, 3, 9, 13, 4)
				v.clear_box(3, 12, 7, 4, 13, 8).clear_box(8, 12, 7, 9, 13, 8)
				v.box(4, 13, 4, 8, 14, 7, Color("7cc8f5"))
				v.box(5, 14, 5, 7, 15, 6, Color("2f7fd8"))
				v.box(4, 8, 2, 5, 12, 3, Color("e6f6ff"), 1.0)  # highlight
				v.box(3, 9, 3, 9, 10, 8, Color("5fb2e6"))
				# cup tower
				v.box(-2, 0, 3, 1, 8, 6, Color("e8f4fa"))
				v.box(-2, 7, 3, 1, 8, 6, Color("bfe0f0"))
			"meals":
				# open meal rack with colourful trays on runners
				v.box(0, 0, 1, 1, 12, 10, STEEL).box(11, 0, 1, 12, 12, 10, STEEL)
				v.box(0, 12, 1, 12, 13, 10, STEEL_MID)
				v.box(1, 0, 9, 11, 12, 10, STEEL_DARK)
				for i in 4:
					var y := i * 3
					v.box(1, y, 1, 11, y + 1, 9, Color("5b6170"))
					v.box(2, y + 1, 2, 6, y + 2, 8, Color("e8e4dc"))
					v.box(7, y + 1, 2, 10, y + 2, 5, Color("e3a14a"))
					v.box(7, y + 1, 6, 10, y + 2, 8, Color("6cc04a") if i % 2 == 0 else Color("e85d5d"))
				v.put(3, 13, 3, Color("4fa3ff")).box(2, 13, 5, 10, 14, 8, Color("e8e4dc"))
			"blankets":
				var cols := [Color("3f6fb8"), Color("c74b4b"), Color("3f6fb8"), Color("6e5aa8"), Color("c74b4b")]
				for i in 5:
					var c: Color = cols[i]
					v.box(0, i * 2, 1, 12, i * 2 + 2, 9, c)
					v.box(0, i * 2 + 1, 0, 12, i * 2 + 2, 1, c.lightened(0.2))
					v.box(0, i * 2, 1, 12, i * 2 + 1, 2, c.darkened(0.15))
				# pillows on top + a draped blanket
				v.box(1, 10, 2, 6, 12, 8, WHITE)
				v.box(6, 10, 2, 11, 12, 8, WHITE.darkened(0.06))
				v.box(1, 11, 4, 6, 12, 5, Color("e2ded4"))
				v.box(12, 2, 2, 13, 10, 7, Color("c74b4b"))
			"trash":
				# waste compactor: dark bin, swing flap, green arrow light
				v.box(0, 0, 1, 11, 12, 10, Color("4a4f5a"))
				v.box(0, 12, 1, 11, 13, 10, Color("6b717d"))
				v.box(2, 13, 3, 9, 14, 8, Color("2a2c32"))
				v.box(3, 13, 4, 8, 14, 7, Color("15161a"))
				v.box(2, 6, 0, 9, 10, 1, Color("5a606c"))
				v.box(3, 7, -1, 8, 8, 0, Color("7ec850"), 1.6)
				v.put(5, 8, -1, Color("7ec850"), 1.6)
				v.box(1, 1, 0, 10, 2, 1, Color("f2c230"))
				v.put(2, 1, -1, BLACK).put(5, 1, -1, BLACK).put(8, 1, -1, BLACK)
			"extinguisher":
				# red cylinder on a wall bracket, hose and gauge, with a fire panel
				v.box(1, 0, 8, 11, 10, 9, Color("d93a2f"))
				v.box(2, 1, 7, 10, 9, 8, Color("f4f0e8"))
				v.box(3, 7, 6, 9, 8, 7, Color("d93a2f"))
				v.box(4, 0, 2, 8, 11, 6, Color("d93a2f"))
				v.box(4, 2, 1, 8, 9, 2, Color("e85a4a"))
				v.box(5, 4, 1, 7, 6, 2, WHITE)
				v.box(5, 11, 3, 7, 13, 5, BLACK)
				v.box(7, 12, 3, 9, 13, 4, BLACK).box(8, 8, 2, 9, 13, 3, BLACK)
				v.put(4, 12, 4, Color("f2c230"))
				v.box(3, 1, 6, 9, 2, 7, STEEL_DARK).box(3, 8, 6, 9, 9, 7, STEEL_DARK)
			"snacks":
				# wicker basket heaped with chip bags and cookie packs
				v.box(0, 0, 1, 13, 4, 9, Color("b0703a"))
				v.box(1, 1, 2, 12, 4, 8, Color("7a4a25"))
				for x in range(0, 13, 2):
					v.put(x, 2, 0, Color("c98a4a")).put(x, 2, 9, Color("c98a4a"))
				var bags := [Color("e8433f"), Color("f2c230"), Color("3f8fe8"), Color("e8433f")]
				for i in 4:
					var bx := 1 + i * 3
					var c: Color = bags[i]
					v.box(bx, 4, 2 + (i % 2), bx + 3, 8, 5 + (i % 2), c)
					v.box(bx, 8, 2 + (i % 2), bx + 3, 9, 5 + (i % 2), c.lightened(0.35))
					v.put(bx + 1, 6, 1 + (i % 2), WHITE)
				v.box(2, 4, 6, 6, 6, 8, Color("e8c48a")).box(7, 4, 6, 11, 6, 8, Color("8a5a2e"))
				v.box(2, 6, 6, 6, 7, 8, Color("f4f0e0"))
			"bags":
				# crew closet shelf: a rail, two suitcases and a strap
				v.box(0, 0, 1, 14, 1, 10, Color("4a4f5a"))
				v.box(0, 1, 9, 14, 10, 10, Color("d8dde3"))
				v.box(1, 1, 2, 7, 10, 8, Color("5c4a8a"))
				v.box(3, 10, 4, 5, 11, 6, BLACK)
				v.box(1, 4, 1, 7, 5, 2, Color("7a66a8"))
				v.box(8, 1, 2, 13, 7, 7, Color("c7623a"))
				v.box(9, 7, 4, 12, 8, 5, BLACK)
				v.box(8, 3, 1, 13, 4, 2, Color("f2c230"))
		return satinize(v.build(S, piv)))


# ---------------------------------------------------------------- cabin

static func seat(fabric: Color, accent: Color, screen_on := true, kind := "economy") -> Mesh:
	if kind != "economy":
		return Models.seat(fabric, accent, screen_on, kind)
	return Vox.cached("cm_seat_%s_%s_%s" % [fabric.to_html(), accent.to_html(), screen_on], func():
		var v := Vox.new()
		var frame := Color("4a4f5a")
		var dark := fabric.darkened(0.22)
		# legs and base rail
		v.box(1, 0, 1, 2, 4, 2, frame).box(6, 0, 1, 7, 4, 2, frame)
		v.box(1, 0, 6, 2, 4, 7, frame).box(6, 0, 6, 7, 4, 7, frame)
		v.box(1, 0, 1, 7, 1, 2, frame.darkened(0.2))
		v.box(0, 4, 0, 8, 5, 8, frame)
		# cushion with a lighter front roll and piping
		v.box(0, 5, 0, 8, 7, 8, fabric)
		v.box(0, 6, 0, 8, 7, 1, fabric.lightened(0.15))
		v.box(0, 5, 0, 8, 6, 1, dark)
		v.put(3, 7, 3, Color("c9ced6")).put(4, 7, 3, Color("c9ced6"))  # belt buckle
		# backrest: contoured, rounded top corners
		v.box(0, 5, 8, 8, 15, 10, fabric)
		v.box(1, 15, 8, 7, 16, 10, fabric)
		v.box(0, 7, 7, 8, 11, 8, fabric.lightened(0.06))      # lumbar bolster
		v.box(0, 5, 8, 1, 15, 9, dark).box(7, 5, 8, 8, 15, 9, dark)
		# headrest cover in the airline accent with a white stripe
		v.box(1, 12, 7, 7, 15, 8, accent)
		v.box(1, 15, 8, 7, 16, 9, accent)
		v.box(1, 13, 7, 7, 14, 8, WHITE)
		# armrests with dark pads
		v.box(-1, 7, 2, 0, 8, 9, frame.lightened(0.2)).box(8, 7, 2, 9, 8, 9, frame.lightened(0.2))
		v.box(-1, 8, 2, 0, 9, 9, Color("2c2f36")).box(8, 8, 2, 9, 9, 9, Color("2c2f36"))
		# seat back: pocket with a magazine, tray table, framed screen
		v.box(1, 5, 10, 7, 8, 11, dark)
		v.box(2, 7, 10, 5, 8, 11, Color("e8e2d4"))
		v.box(1, 8, 10, 7, 9, 11, Color("3a3d45"))
		v.box(1, 9, 10, 7, 14, 11, Color("1c1f28"))
		if screen_on:
			v.box(2, 10, 10, 6, 13, 11, Color("6fb6ff"), 1.3)
			v.put(2, 12, 10, Color("ffd36a"), 1.5)
		else:
			v.box(2, 10, 10, 6, 13, 11, Color("101218"))
			v.put(3, 11, 10, Color("e8433f"), 1.5)
		return v.build(S, Vector3(4, 0, 4)))


## Overhead bin (30 x 6 x 9 S, front on -Z) with a warm lit edge and latch.
static func overhead_bin(open: bool, accent: Color) -> Mesh:
	return Vox.cached("cm_bin_%s_%s" % [open, accent.to_html()], func():
		var v := Vox.new()
		var shell := Color("eeece6")
		v.box(0, 0, 0, 30, 6, 9, shell)
		v.box(0, 0, 0, 30, 1, 9, Color("d6d3cb"))
		# passenger service unit strip underneath: warm light line along the front
		v.box(0, 0, -1, 30, 1, 0, WARM, 1.6)
		if open:
			v.clear_box(1, 1, -1, 29, 6, 8)
			v.box(1, 1, 1, 29, 2, 8, Color("8a8f98"))
			v.box(1, 1, 8, 29, 6, 9, Color("c9c7c0"))
			v.box(0, 6, -1, 30, 10, 0, shell.lightened(0.05))
			v.box(0, 9, -2, 30, 10, -1, accent)
		else:
			v.box(0, 1, -1, 30, 6, 0, shell.lightened(0.04))
			v.box(0, 5, -2, 30, 6, -1, Color("f7f6f2"))
			v.box(0, 1, -2, 30, 2, -1, Color("d9d6ce"))
			v.box(14, 2, -2, 16, 4, -1, Color("6a6f78"))
			v.box(1, 3, -2, 2, 4, -1, accent).box(28, 3, -2, 29, 4, -1, accent)
		return v.build(S, Vector3(15, 0, 4.5)))


## Static bin segment that fills gaps between interactive bins (len in S voxels).
static func bin_filler(len: int) -> Mesh:
	return Vox.cached("cm_binfill_%d" % len, func():
		var v := Vox.new()
		var shell := Color("eeece6")
		v.box(0, 0, 0, len, 6, 9, shell)
		v.box(0, 0, 0, len, 1, 9, Color("d6d3cb"))
		v.box(0, 0, -1, len, 1, 0, WARM, 1.6)
		v.box(0, 1, -1, len, 6, 0, shell.darkened(0.04))
		v.box(0, 5, -2, len, 6, -1, Color("f7f6f2"))
		for x in range(4, len - 2, 8):
			v.box(x, 2, -2, x + 1, 5, -1, Color("cfccc4"))
		return v.build(S, Vector3(len * 0.5, 0, 4.5)))


## Lavatory (16 x 20 x 16 S, door on -Z): panelled walls, folding door with the
## toilet pictogram, mirror, sink and bowl.
static func toilet_room(door_open: bool, accent: Color) -> Mesh:
	return Vox.cached("cm_toilet_%s_%s" % [door_open, accent.to_html()], func():
		var v := Vox.new()
		var wall := Color("eae8e2")
		var trim := Color("a7afba")
		var door := Color("dcdad3")
		v.box(0, 0, 0, 16, 1, 16, Color("b8c0c8"))
		for x in range(0, 16, 2):
			for z in range(0, 16, 2):
				v.put(x + (z / 2) % 2, 0, z, Color("a8b0b8"))
		v.box(0, 1, 15, 16, 20, 16, wall)
		v.box(0, 1, 0, 1, 20, 16, wall)
		v.box(15, 1, 0, 16, 20, 16, wall)
		# wall panel seams + top trim with an accent line
		for z in [5, 10]:
			v.box(0, 2, z, 1, 19, z + 1, wall.darkened(0.06))
			v.box(15, 2, z, 16, 19, z + 1, wall.darkened(0.06))
		v.box(0, 19, 0, 16, 20, 16, trim)
		v.clear_box(1, 19, 1, 15, 20, 15)
		v.box(0, 18, -1, 16, 19, 0, accent)
		# door frame
		v.box(0, 1, -1, 1, 19, 0, trim).box(15, 1, -1, 16, 19, 0, trim)
		var pict := Color("4a515c")
		if door_open:
			v.box(1, 1, -6, 2, 18, 0, door)
			v.box(1, 1, -3, 2, 18, -2, door.darkened(0.08))
		else:
			v.box(1, 1, 0, 15, 18, 1, door)
			v.box(8, 1, -1, 9, 18, 0, door.darkened(0.1))      # bi-fold hinge line
			v.box(12, 9, -1, 14, 10, 0, CabinModels.HANDLE)
			# pictogram: man + woman
			v.put(4, 14, -1, pict).box(3, 10, -1, 6, 13, 0, pict).put(3, 8, -1, pict).put(5, 8, -1, pict)
			v.put(3, 9, -1, pict).put(5, 9, -1, pict)
			v.put(10, 14, -1, pict).box(10, 11, -1, 11, 13, 0, pict).box(9, 9, -1, 12, 11, 0, pict)
			v.put(10, 8, -1, pict)
			# ventilation louvres
			for x in range(3, 13, 2):
				v.put(x, 3, -1, door.darkened(0.15))
		# toilet bowl, seat, flush button
		v.box(5, 1, 10, 11, 4, 15, WHITE)
		v.box(6, 4, 10, 10, 5, 14, WHITE.darkened(0.08))
		v.box(6, 4, 11, 10, 5, 13, Color("6ab7e8"))
		v.box(5, 4, 14, 11, 9, 15, STEEL_LIGHT)
		v.put(8, 8, 14, Color("4fa3ff"), 1.5)
		# vanity: sink, tap, mirror with warm light, paper
		v.box(12, 7, 5, 15, 10, 10, WHITE)
		v.box(13, 9, 6, 14, 10, 9, Color("6ab7e8"))
		v.box(14, 10, 7, 15, 12, 8, STEEL_DARK)
		v.box(14, 12, 5, 15, 17, 10, Color("cfe8ff"))
		v.box(14, 17, 5, 15, 18, 10, WARM, 1.5)
		v.box(1, 8, 11, 2, 10, 13, WHITE)
		return v.build(S, Vector3(8, 0, 8)))


## Service trolley (7 x 14 x 13 S, long axis Z) with livery panels and stocked top.
static func trolley(livery: Color, accent: Color, stock_ratio := 1.0) -> Mesh:
	var n := int(round(stock_ratio * 4))
	return Vox.cached("cm_trolley_%s_%s_%d" % [livery.to_html(), accent.to_html(), n], func():
		var v := Vox.new()
		var body := Color("cdd2d9")
		v.box(0, 1, 0, 7, 13, 13, body)
		v.box(0, 13, 0, 7, 14, 13, STEEL_DARK)
		v.box(-1, 13, -1, 8, 14, 14, STEEL_MID)              # tray rim
		# livery side panels with accent pinstripe
		v.box(-1, 5, 1, 8, 9, 12, livery)
		v.box(-1, 9, 1, 8, 10, 12, accent)
		v.box(-1, 3, 1, 8, 4, 12, livery.darkened(0.25))
		v.box(-1, 11, 4, 0, 12, 9, Color("f4f4f0")).box(7, 11, 4, 8, 12, 9, Color("f4f4f0"))
		# end doors with latches and brake pedal
		for z in [-1, 13]:
			v.box(1, 2, z, 6, 12, z + 1, Color("bfc5cd"))
			v.put(3, 10, z, Color("e8433f")).put(3, 4, z, Color("e8433f"))
		v.box(2, 0, -1, 5, 1, 0, Color("e8433f"))
		for p in [[0, 1], [6, 1], [0, 11], [6, 11]]:
			v.box(p[0], 0, p[1], p[0] + 1, 1, p[1] + 1, Color("1a1a1a"))
		v.box(1, 12, 13, 6, 13, 15, STEEL_DARK)                # push handle
		var items := [Color("8fd3ff"), Color("5a3218"), Color("e85d5d"), Color("7ec850")]
		for i in n:
			var x0 := 1 + (i % 2) * 3
			var z0 := 1 + (i / 2) * 3
			v.box(x0, 14, z0, x0 + 2, 17, z0 + 2, items[i])
			v.put(x0, 17, z0, WHITE)
		if n > 0:
			v.box(1, 14, 8, 6, 15, 12, Color("c8ccd2"))
			for k in mini(n, 3):
				v.box(1 + k * 2, 15, 9, 2 + k * 2, 17, 10, WHITE)
		return v.build(S))


## Cockpit instrument panel (faces +X): glare shield, screens, pedestal, overhead.
static func instrument_panel() -> Mesh:
	return Vox.cached("cm_instr", func():
		var v := Vox.new()
		v.box(0, 0, 0, 6, 9, 22, Color("2a2d35"))
		v.box(0, 9, -1, 4, 10, 23, Color("1c1e24"))
		var scr := [Color("4fb6ff"), Color("5cff9a"), Color("4fb6ff"), Color("ffcf5a"), Color("4fb6ff"), Color("5cff9a")]
		for i in 6:
			var z := 1 + i * 3 + (1 if i >= 3 else 0)
			v.box(6, 5, z, 7, 8, z + 2, Color("101218"))
			v.box(6, 5, z, 7, 7, z + 2, scr[i], 1.6)
			v.put(6, 7, z, Color("ffffff"), 1.8)
		v.box(6, 2, 9, 7, 4, 13, Color("ff5a4a"), 1.4)
		for z in [3, 18]:
			v.put(6, 3, z, Color("f2c230"), 2.0)
		# throttle pedestal between seats
		v.box(7, 0, 9, 14, 5, 13, Color("3a3d45"))
		v.box(9, 5, 10, 11, 7, 12, Color("1c1e24"))
		v.put(10, 7, 10, WHITE).put(10, 7, 11, WHITE)
		v.box(12, 5, 9, 14, 6, 13, Color("5cff9a"), 1.2)
		return v.build(S, Vector3(0, 0, 11)))


# ---------------------------------------------------------------- exterior

## Swept wing with airfoil thickness, flaps, fairings, winglet and engine.
## Extends along +Z (outward), swept toward +X; side -1 mirrors it.
static func wing(livery: Color, accent: Color, side := 1, prop := false) -> Mesh:
	return Vox.cached("cm_wing_%s_%s_%d_%s" % [livery.to_html(), accent.to_html(), side, prop], func():
		var v := Vox.new()
		var skin := Color("e9edf2")
		var under := Color("c4cad3")
		var slat := Color("d3d9e0")
		var flap := Color("bcc3cc")
		var span := 46
		for z in span:
			var t := float(z) / span
			var sweep := int(z * 0.62)
			var chord := 30 - int(z * 0.42)
			var th := 3 if t < 0.3 else (2 if t < 0.7 else 1)
			var x0 := sweep
			var x1 := sweep + chord
			v.box(x0, 0, z, x1, 1, z + 1, under)
			for y in range(1, th + 1):
				# taper the airfoil: thick near the front third, thin at the trailing edge
				var front := x0 + (y - 1) * 2
				var back := x1 - 5 - (y - 1) * 3
				if back > front:
					v.box(front, y, z, back, y + 1, z + 1, skin)
			v.box(x0, 1, z, x0 + 2, 2, z + 1, slat)
			# flaps / ailerons with segment seams
			var fc := flap if t < 0.75 else Color("b2bac4")
			v.box(x1 - 5, 1, z, x1, 2, z + 1, fc)
			v.put(x1 - 5, 1, z, Color("9aa2ad"))
			if z % 9 == 4:
				v.box(x1 - 5, 1, z, x1, 2, z + 1, Color("9aa2ad"))
			# flap track fairings (canoes) under the wing
			if z in [10, 24, 34] and not prop:
				v.box(x1 - 8, -2, z, x1 + 3, 0, z + 1, under.darkened(0.05))
				v.put(x1 + 3, -1, z, under.darkened(0.1))
		# walkway marking near the root
		v.box(8, 4, 2, 9, 5, 9, Color("c8ccd2"))
		# winglet in livery with an accent tip
		if not prop:
			for y in 9:
				var o := int(y * 0.7)
				v.box(28 + o, 1 + y, span - 2, 40 + int(y * 0.3), 2 + y, span, livery)
			v.box(34, 9, span - 2, 43, 10, span, accent)
		else:
			v.box(28, 0, span - 1, 41, 2, span + 1, livery)
		# engine nacelle along X, under the wing
		var cz := 17
		var cy := -4
		var rad := 4.8 if not prop else 3.4
		var x_front := -9
		var x_back := 12 if not prop else 18
		for x in range(x_front, x_back):
			var r := rad
			if x > x_back - 4 and not prop:
				r = rad - 1.2
			if prop and x > 10:
				r = rad - (x - 10) * 0.3
			for dz in range(-6, 7):
				for dy in range(-6, 7):
					var d := Vector2(dz, dy).length()
					if d > r:
						continue
					var c := Color("eef1f5")
					if dy < -1:
						c = Color("dde2e8")
					if x <= x_front + 1:
						# intake: livery lip ring, dark fan face, spinner
						if d > r - 1.3:
							c = livery if x == x_front else livery.darkened(0.1)
						elif x == x_front:
							continue
						elif d < 1.2:
							c = Color("e8ecf0")
						else:
							var a := atan2(dy, dz)
							c = Color("3a3e47") if int((a + PI) / TAU * 14.0) % 2 == 0 else Color("23262c")
					elif x == x_front + 4 and d > r - 1.0:
						c = accent
					elif x >= x_back - 4 and not prop:
						c = Color("9aa3ae") if d > 2.0 else Color("3a3d45")
					v.put(x, cy + dy, cz + dz, c)
		if prop:
			# spinner cone for the propeller hub, fairing up into the wing, exhaust stub
			v.box(x_front - 1, cy - 1, cz - 1, x_front, cy + 2, cz + 2, Color("e8ecf0"))
			for x in range(-6, 16):
				v.box(x, cy + 2, cz - 2, x + 1, 1, cz + 2, Color("eef1f5"))
			v.box(2, cy + 2, cz + 2, 7, cy + 3, cz + 3, Color("3a3d45"))
		else:
			# exhaust plug
			v.box(x_back, cy - 1, cz - 1, x_back + 2, cy + 2, cz + 2, Color("4a4f58"))
			v.put(x_back + 2, cy, cz, Color("3a3d45"))
			# pylon up into the wing
			for x in range(2, 16):
				v.box(x, cy + 3, cz - 1, x + 1, 2, cz + 1, Color("d5dae0"))
		if side < 0:
			v = v.mirrored_z()
		return glossify(v.build(SHELL, Vector3(0, 0, 0), 0.03, 0.6)))

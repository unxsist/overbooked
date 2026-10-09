class_name Vox
extends RefCounted
## Voxel model builder. Fill boxes into a sparse grid, then build an ArrayMesh
## with hidden-face culling, baked per-vertex ambient occlusion and subtle
## per-voxel color jitter. Emissive voxels go into separate glowing surfaces.

const AO_CURVE := [0.52, 0.70, 0.86, 1.0]

static var _mesh_cache := {}
static var _opaque_mat: StandardMaterial3D
static var _emit_mats := {}

class _Surf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()


var cells := {}  # Vector3i -> Color (alpha channel unused)
var emit := {}   # Vector3i -> float emission energy


static func cached(key: String, builder: Callable) -> Mesh:
	if not _mesh_cache.has(key):
		_mesh_cache[key] = builder.call()
	return _mesh_cache[key]


func box(x0: int, y0: int, z0: int, x1: int, y1: int, z1: int, c: Color, energy := 0.0) -> Vox:
	for x in range(x0, x1):
		for y in range(y0, y1):
			for z in range(z0, z1):
				var p := Vector3i(x, y, z)
				cells[p] = c
				if energy > 0.0:
					emit[p] = energy
				else:
					emit.erase(p)
	return self


func put(x: int, y: int, z: int, c: Color, energy := 0.0) -> Vox:
	return box(x, y, z, x + 1, y + 1, z + 1, c, energy)


func clear_box(x0: int, y0: int, z0: int, x1: int, y1: int, z1: int) -> Vox:
	for x in range(x0, x1):
		for y in range(y0, y1):
			for z in range(z0, z1):
				cells.erase(Vector3i(x, y, z))
				emit.erase(Vector3i(x, y, z))
	return self


## Mirror all voxels across the X axis center (x -> w-1-x) and merge.
func mirror_x(w: int) -> Vox:
	for p in cells.keys():
		var q := Vector3i(w - 1 - p.x, p.y, p.z)
		if not cells.has(q):
			cells[q] = cells[p]
			if emit.has(p):
				emit[q] = emit[p]
	return self


## Copy mirrored across z=0 (z -> -z-1).
func mirrored_z() -> Vox:
	var o := Vox.new()
	for p in cells:
		var q := Vector3i(p.x, p.y, -p.z - 1)
		o.cells[q] = cells[p]
		if emit.has(p):
			o.emit[q] = emit[p]
	return o


func bounds() -> AABB:
	var lo := Vector3i(1 << 20, 1 << 20, 1 << 20)
	var hi := -lo
	for p in cells:
		lo = Vector3i(mini(lo.x, p.x), mini(lo.y, p.y), mini(lo.z, p.z))
		hi = Vector3i(maxi(hi.x, p.x), maxi(hi.y, p.y), maxi(hi.z, p.z))
	return AABB(Vector3(lo), Vector3(hi - lo + Vector3i.ONE))


## pivot: "bottom" (center x/z, min y), "center", or explicit Vector3 in voxel units.
## ao: strength of the baked ambient occlusion (1 = full, 0 = none).
func build(scale := 0.1, pivot: Variant = "bottom", jitter := 0.06, ao := 1.0) -> ArrayMesh:
	var b := bounds()
	var off := Vector3.ZERO
	if pivot is Vector3:
		off = -pivot
	elif pivot == "center":
		off = -(b.position + b.size * 0.5)
	else:
		off = -Vector3(b.position.x + b.size.x * 0.5, b.position.y, b.position.z + b.size.z * 0.5)

	var groups := {}  # energy -> [verts, normals, colors, indices]
	var dirs := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
	for p in cells:
		var col: Color = cells[p]
		var en: float = emit.get(p, 0.0)
		var h := absi((p.x * 73856093) ^ (p.y * 19349663) ^ (p.z * 83492791)) % 1000
		var jf := 1.0 - jitter * 0.5 + jitter * (h / 1000.0)
		col = Color(col.r * jf, col.g * jf, col.b * jf)
		if not groups.has(en):
			groups[en] = _Surf.new()
		var g: _Surf = groups[en]
		for d in dirs:
			if cells.has(p + d):
				continue
			_add_face(g, p, d, col, off, scale, en > 0.0, ao)

	var mesh := ArrayMesh.new()
	for en in groups:
		var g: _Surf = groups[en]
		if g.v.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = g.v
		arrays[Mesh.ARRAY_NORMAL] = g.n
		arrays[Mesh.ARRAY_COLOR] = g.c
		arrays[Mesh.ARRAY_INDEX] = g.i
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, emissive_material(en) if en > 0.0 else opaque_material())
	return mesh


func _add_face(g: _Surf, p: Vector3i, d: Vector3i, col: Color, off: Vector3, scale: float, no_ao: bool, ao := 1.0) -> void:
	# axis k is the normal axis; i, j are the face plane axes
	var k := 0 if d.x != 0 else (1 if d.y != 0 else 2)
	var i := (k + 1) % 3
	var j := (k + 2) % 3
	var ei := Vector3i.ZERO
	ei[i] = 1
	var ej := Vector3i.ZERO
	ej[j] = 1
	var base := Vector3(p)
	if d[k] > 0:
		base[k] += 1.0
	var corners := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]
	var verts: Array[Vector3] = []
	var aos: Array[int] = []
	var outside := p + d
	for c in corners:
		var v := base
		v[i] += c.x
		v[j] += c.y
		verts.append((v + off) * scale)
		if no_ao:
			aos.append(3)
		else:
			var si := ei if c.x == 1 else -ei
			var sj := ej if c.y == 1 else -ej
			var s1 := int(cells.has(outside + si))
			var s2 := int(cells.has(outside + sj))
			var cc := int(cells.has(outside + si + sj))
			aos.append(0 if (s1 and s2) else 3 - (s1 + s2 + cc))
	var n := Vector3(d)
	var start := g.v.size()
	for q in 4:
		g.v.append(verts[q])
		g.n.append(n)
		var f: float = lerpf(1.0, AO_CURVE[aos[q]], ao)
		g.c.append(Color(col.r * f, col.g * f, col.b * f))
	# Choose the diagonal that avoids AO anisotropy artifacts.
	var tris: Array
	if aos[0] + aos[2] >= aos[1] + aos[3]:
		tris = [0, 1, 2, 0, 2, 3]
	else:
		tris = [1, 2, 3, 1, 3, 0]
	# Godot front faces are clockwise: flip when the winding faces the normal.
	var a: Vector3 = verts[tris[0]]
	var bb: Vector3 = verts[tris[1]]
	var cc2: Vector3 = verts[tris[2]]
	var flip := (bb - a).cross(cc2 - a).dot(n) > 0.0
	for t in range(0, 6, 3):
		if flip:
			g.i.append(start + tris[t])
			g.i.append(start + tris[t + 2])
			g.i.append(start + tris[t + 1])
		else:
			g.i.append(start + tris[t])
			g.i.append(start + tris[t + 1])
			g.i.append(start + tris[t + 2])


static func opaque_material() -> StandardMaterial3D:
	if _opaque_mat == null:
		_opaque_mat = StandardMaterial3D.new()
		_opaque_mat.vertex_color_use_as_albedo = true
		_opaque_mat.vertex_color_is_srgb = true
		_opaque_mat.roughness = 0.82
		_opaque_mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
		_opaque_mat.metallic_specular = 0.35
	return _opaque_mat


static func emissive_material(energy: float) -> ShaderMaterial:
	if not _emit_mats.has(energy):
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode unshaded;
uniform float energy = 2.0;
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c * energy;
}
"""
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("energy", energy)
		_emit_mats[energy] = m
	return _emit_mats[energy]

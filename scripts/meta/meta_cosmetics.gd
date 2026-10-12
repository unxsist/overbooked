class_name MetaCosmetics
extends RefCounted
## Applies Crew Locker cosmetics in-game:
##  - dress(index, look): the attendant's Rig look dict with the equipped uniform, hat
##    and face item of crew colour `index` (Attendant calls this before Rig.setup),
##  - decorate(rig, index): custom voxel hats/neckwear parented to the rig's head/torso,
##  - trolley_mesh(): the equipped trolley skin, plane_for(): the equipped livery.
## `override` ({slot: item id}) previews an item without equipping it (locker).

const S := Models.S


static func _pick(slot: String, index: int, override: Dictionary) -> String:
	if override.has(slot):
		return override[slot]
	return Meta.equipped(slot, index)


static func crew_color(index: int) -> Color:
	return Game.PLAYER_COLORS[posmod(index, Game.PLAYER_COLORS.size())]


## The base attendant look (same as Attendant uses), dressed in the crew's cosmetics.
static func base_look(index: int) -> Dictionary:
	var color := crew_color(index)
	return {
		"skin": [Models.SKIN[0], Models.SKIN[2], Models.SKIN[3], Models.SKIN[1]][index % 4],
		"hair": [Color("2b1d14"), Color("e8c66a"), Color("1a1a1a"), Color("a33a2a")][index % 4],
		"hair_style": [2, 0, 1, 4][index % 4],
		"shirt": Models.NAVY, "pants": Models.NAVY.darkened(0.25), "shoe": Color("15151a"),
		"body_kind": "crew", "body_extra": color, "accessory": "crew_hat", "acc_color": color, "cuff": color,
	}


static func dress(index: int, look: Dictionary, override := {}) -> Dictionary:
	var color := crew_color(index)
	var out := look.duplicate()
	var o := MetaCatalog.item(_pick("outfit", index, override))
	if not o.is_empty():
		out["shirt"] = o.shirt
		out["sleeve"] = o.shirt
		out["pants"] = o.pants
		out["body_kind"] = o.kind
		out["body_extra"] = color
		if o.kind in ["hawaii", "tee"]:
			out.erase("cuff")  # short sleeves (the rig paints skin cuffs)
		elif o.kind == "hoodie":
			out["cuff"] = o.shirt.darkened(0.2)
		else:
			out["cuff"] = color
	var h := MetaCatalog.item(_pick("hat", index, override))
	var f := MetaCatalog.item(_pick("acc", index, override))
	out["accessory"] = str(f.get("token", ""))
	out["hat"] = str(h.get("token", "crew_hat"))
	out["acc_color"] = color
	if h.has("hat_color"):
		out["hat_color"] = h.hat_color
	else:
		out.erase("hat_color")
	return out


## Add custom hat / neckwear meshes to a rig that was set up with dress().
static func decorate(rig: Rig, index: int, override := {}) -> void:
	if rig == null or rig.head == null:
		return
	for c in rig.head.get_children():
		if c.has_meta("cosmetic"):
			c.queue_free()
	for c in rig.torso.get_children():
		if c.has_meta("cosmetic"):
			c.queue_free()
	var color := crew_color(index)
	var h := MetaCatalog.item(_pick("hat", index, override))
	var hc: String = h.get("custom", "")
	if hc != "":
		var mi: MeshInstance3D
		match hc:
			"propeller":
				mi = MeshInstance3D.new()
				mi.mesh = _hat_mesh("propeller_stem", color)
				var blades := Spinner.new()
				blades.mesh = _propeller()
				blades.position = Vector3(0, 14 * S, 0.5 * S)
				mi.add_child(blades)
			"halo":
				mi = Bobber.new()
				mi.mesh = _hat_mesh("halo", color)
			_:
				mi = MeshInstance3D.new()
				mi.mesh = _hat_mesh(hc, color)
		mi.set_meta("cosmetic", true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if hc == "halo" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		rig.head.add_child(mi)
	var n := MetaCatalog.item(_pick("neck", index, override))
	var nc: String = n.get("custom", "")
	if nc != "":
		var nm := MeshInstance3D.new()
		nm.mesh = _neck_mesh(nc, color)
		nm.set_meta("cosmetic", true)
		rig.torso.add_child(nm)


class Spinner extends MeshInstance3D:
	var speed := 14.0
	func _process(dt: float) -> void:
		rotate_y(dt * speed)


class Bobber extends MeshInstance3D:
	var _t := randf() * 6.0
	func _process(dt: float) -> void:
		_t += dt
		position.y = sin(_t * 2.4) * 0.025
		rotation.y += dt * 0.6


# ------------------------------------------------------------------ voxel cosmetics
# Hats are built in the head's voxel space (8x7x7 head, face toward -Z at z=0,
# hair tops out around y=8), neckwear in the torso's (6x5x4 body, front at z=0).

static func _hat_mesh(kind: String, col: Color) -> Mesh:
	return Vox.cached("meta_hat_%s_%s" % [kind, col.to_html()], func():
		var v := Vox.new()
		var W := Color("f4f4f0")
		match kind:
			"chef":
				v.box(-1, 7, -1, 9, 9, 8, W).box(-1, 8, -1, 9, 9, 8, Color("e2e2dc"))
				v.box(-2, 9, -2, 10, 13, 9, W)
				v.box(-1, 13, -1, 9, 14, 8, W).box(1, 14, 1, 7, 15, 6, W)
				for x in [-2, 1, 4, 7]:
					v.box(x, 10, -2, x + 1, 13, -1, Color("e6e6e0"))
			"viking":
				var m := Color("aeb6c0")
				var leather := Color("7a5a32")
				var horn := Color("f2e6c0")
				v.box(-1, 6, -1, 9, 9, 8, m).box(0, 9, 0, 8, 10, 7, m).box(1, 10, 1, 7, 11, 6, m.lightened(0.15))
				v.box(-1, 6, -1, 9, 7, 8, leather)
				v.box(3, 3, -2, 5, 7, -1, m)
				for p in [Vector3i(0, 7, -2), Vector3i(4, 7, -2), Vector3i(7, 7, -2)]:
					v.put(p.x, p.y, p.z, Models.GOLD)
				v.box(-3, 8, 2, -1, 10, 5, horn).box(-4, 10, 2, -2, 12, 5, horn).box(-4, 12, 3, -3, 14, 4, horn.darkened(0.1))
				v.box(9, 8, 2, 11, 10, 5, horn).box(10, 10, 2, 12, 12, 5, horn).box(11, 12, 3, 12, 14, 4, horn.darkened(0.1))
			"party":
				var cols := [col, Color("f7c843"), col.lightened(0.3), Color("5ccb6b")]
				v.box(1, 8, 1, 7, 10, 6, cols[0]).box(2, 10, 2, 6, 12, 5, cols[1])
				v.box(3, 12, 2, 5, 14, 4, cols[2]).box(3, 14, 3, 5, 15, 4, cols[3])
				v.box(3, 15, 2, 5, 17, 4, Color("ff5f8f"))
				v.put(2, 9, 0, Color.WHITE).put(5, 11, 1, Color.WHITE).put(3, 13, 1, Color.WHITE)
			"crown":
				var g := Color("f2c230")
				v.box(0, 8, 0, 8, 10, 7, g).clear_box(1, 8, 1, 7, 10, 6)
				for p in [Vector2i(0, 0), Vector2i(7, 0), Vector2i(0, 6), Vector2i(7, 6), Vector2i(3, 0), Vector2i(4, 6), Vector2i(0, 3), Vector2i(7, 3)]:
					v.box(p.x, 10, p.y, p.x + 1, 12, p.y + 1, g)
				v.put(3, 9, -1, Color("e8433f"), 1.4).put(4, 9, -1, Color("e8433f"), 1.4)
				v.put(-1, 9, 3, Color("3f8fe8"), 1.4).put(8, 9, 3, Color("5ccb6b"), 1.4)
				v.box(1, 8, 1, 7, 9, 6, Color("a52a26"))
			"halo":
				var hg := Color("ffe27a")
				v.box(0, 11, 0, 8, 12, 7, hg, 1.6).clear_box(1, 11, 1, 7, 12, 6)
			"propeller_stem":
				v.box(3, 13, 3, 5, 14, 5, Color("2a2a30"))
		return v.build(S, Vector3(4, 0, 3.5)))


static func _propeller() -> Mesh:
	return Vox.cached("meta_propeller", func():
		var v := Vox.new()
		v.box(-5, 0, 0, -1, 1, 1, Color("e8433f")).box(1, 0, 0, 5, 1, 1, Color("3f8fe8"))
		v.box(-1, 0, -1, 1, 2, 2, Color("f7c843"))
		return v.build(S, Vector3(0, 0, 0.5)))


static func _neck_mesh(kind: String, col: Color) -> Mesh:
	return Vox.cached("meta_neck_%s_%s" % [kind, col.to_html()], func():
		var v := Vox.new()
		match kind:
			"bowtie":
				var c := col.lightened(0.1)
				v.box(0, 3, -2, 2, 5, -1, c).box(4, 3, -2, 6, 5, -1, c)
				v.box(2, 3, -2, 4, 5, -1, c.darkened(0.3))
				v.put(0, 4, -3, c.lightened(0.25)).put(5, 4, -3, c.lightened(0.25))
			"lei":
				var fl := [Color("ff5f8f"), Color("ffd84a"), Color("f4f4f0"), Color("b07aff"), Color("ff8a3a")]
				var i := 0
				for x in range(-1, 7):
					v.put(x, 4, -2, fl[i % fl.size()]).put(x, 4, 5, fl[(i + 2) % fl.size()])
					i += 1
				for z in range(-1, 5):
					v.put(-2, 4, z, fl[i % fl.size()]).put(7, 4, z, fl[(i + 3) % fl.size()])
					i += 1
				for x in range(0, 6):
					v.put(x, 3 - absi(x * 2 - 5) / 3, -3, fl[(x + 1) % fl.size()])
			"pillow":
				var pc := col.lightened(0.45)
				var st := col.lightened(0.15)
				v.box(-1, 5, 6, 7, 8, 9, pc)
				v.box(-4, 5, 0, -1, 8, 9, pc).box(7, 5, 0, 10, 8, 9, pc)
				for z in [1, 4, 7]:
					v.box(-4, 5, z, -1, 8, z + 1, st).box(7, 5, z, 10, 8, z + 1, st)
				v.box(2, 5, 6, 4, 8, 9, st)
			"medal":
				v.box(1, 3, -2, 2, 5, -1, col).box(4, 3, -2, 5, 5, -1, col)
				v.box(2, 2, -2, 4, 3, -1, col.darkened(0.2))
				v.box(2, 0, -3, 4, 2, -2, Models.GOLD, 1.2).put(2, 1, -4, Color("fff3a0"), 1.5)
		return v.build(S, Vector3(3, 0, 2)))


# ------------------------------------------------------------------ trolley skins

## The trolley mesh with the equipped skin (falls back to the regular house trolley).
static func trolley_mesh(livery: Color, accent: Color, stock_ratio := 1.0, skin := "") -> Mesh:
	if skin == "":
		skin = _pick("trolley", 0, {})
	var it := MetaCatalog.item(skin)
	var pat: String = it.get("pattern", "")
	if pat == "":
		return CabinModels.trolley(livery, accent, stock_ratio)
	var n := clampi(int(round(stock_ratio * 4)), 0, 4)
	var mesh := Vox.cached("meta_trolley_%s_%d" % [skin, n], func():
		var v := Vox.new()
		var body: Color = it.body
		var panel: Color = it.panel
		var stripe: Color = it.stripe
		v.box(0, 1, 0, 7, 13, 13, body)
		v.box(0, 13, 0, 7, 14, 13, panel.darkened(0.2))
		v.box(-1, 13, -1, 8, 14, 14, CabinModels.STEEL_MID if pat != "gold" else panel)
		match pat:
			"check":
				for y in range(4, 11):
					for z in range(1, 12):
						var c := panel if (y + z) % 2 == 0 else stripe
						v.put(-1, y, z, c).put(7, y, z, c)
			"chrome":
				v.box(-1, 5, 1, 8, 9, 12, panel).box(-1, 9, 1, 8, 10, 12, stripe)
				for z in range(1, 12, 3):
					v.box(-1, 5, z, 8, 9, z + 1, body)
			"flames":
				v.box(-1, 3, 1, 8, 4, 12, Color("2a2a30"))
				var fl := [Color("ffd84a"), Color("ff9a1a"), Color("e8433f")]
				for z in range(1, 12):
					var hgt := 2 + int(3.0 * (0.5 + 0.5 * sin(z * 1.7))) + (2 if z < 4 else 0)
					for y in range(4, 4 + hgt):
						var c2: Color = fl[clampi((y - 4) * 3 / maxi(1, hgt), 0, 2)]
						v.put(-1, y, z, c2).put(7, y, z, c2)
			"gold":
				v.box(-1, 5, 1, 8, 9, 12, panel).box(-1, 9, 1, 8, 10, 12, stripe)
				v.put(-1, 7, 6, Color("fff3c4"), 1.2).put(7, 7, 6, Color("fff3c4"), 1.2)
		v.box(-1, 11, 4, 0, 12, 9, stripe).box(7, 11, 4, 8, 12, 9, stripe)
		for z in [-1, 13]:
			v.box(1, 2, z, 6, 12, z + 1, body.darkened(0.08))
			v.put(3, 10, z, Color("e8433f")).put(3, 4, z, Color("e8433f"))
		v.box(2, 0, -1, 5, 1, 0, Color("e8433f"))
		for p in [[0, 1], [6, 1], [0, 11], [6, 11]]:
			v.box(p[0], 0, p[1], p[0] + 1, 1, p[1] + 1, Color("1a1a1a"))
		v.box(1, 12, 13, 6, 13, 15, CabinModels.STEEL_DARK)
		var items := [Color("8fd3ff"), Color("5a3218"), Color("e85d5d"), Color("7ec850")]
		for i in n:
			var x0 := 1 + (i % 2) * 3
			var z0 := 1 + (i / 2) * 3
			v.box(x0, 14, z0, x0 + 2, 17, z0 + 2, items[i])
			v.put(x0, 17, z0, Models.WHITE)
		if n > 0:
			v.box(1, 14, 8, 6, 15, 12, Color("c8ccd2"))
		return v.build(S))
	if pat in ["chrome", "gold"] and mesh is ArrayMesh:
		return CabinModels.glossify(mesh)
	return mesh


# ------------------------------------------------------------------ liveries

## Game.PLANES[key] with the equipped livery applied (colours + "airline" hull name, "id").
static func plane_for(key: String, livery_id := "") -> Dictionary:
	var p: Dictionary = Game.PLANES.get(key, Game.PLANES.values()[0]).duplicate()
	p["id"] = key
	if livery_id == "":
		livery_id = _pick("livery", 0, {})
	var it := MetaCatalog.item(livery_id)
	if it.has("livery"):
		p["livery"] = it.livery
		p["accent"] = it.accent
		p["airline"] = it.airline
	return p


## Liveries in AirportModels.airliner() format (for previews).
static func airliner_livery(livery_id: String) -> Dictionary:
	var it := MetaCatalog.item(livery_id)
	if not it.has("livery"):
		var a: Dictionary = Game.PLANES.a320
		return {"name": "OVERBOOKED", "top": Color("f4f5f2"), "belly": Color("c9ced6"), "tail": a.livery,
			"accent": a.accent, "engine": a.livery, "logo": "sun"}
	return {"name": it.airline, "top": it.top, "belly": it.belly, "tail": it.livery, "accent": it.accent,
		"engine": it.livery, "logo": it.get("logo", "sun")}

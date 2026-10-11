class_name FX
extends RefCounted
## One-shot juice effects: pixel-sprite bursts (hearts, coins, stars, sparkles,
## angry puffs) and confetti, spawned into the 3D world.

static var _mats := {}


static func _sprite_mat(icon: String) -> StandardMaterial3D:
	if _mats.has(icon):
		return _mats[icon]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.albedo_texture = Icons.tex(icon)
	m.vertex_color_use_as_albedo = true
	m.no_depth_test = true
	m.render_priority = 8
	_mats[icon] = m
	return m


## kind: hearts | coins | stars | sparkle | angry | confetti | smoke | splash
static func burst(parent: Node3D, pos: Vector3, kind := "hearts", amount := 8) -> void:
	amount = maxi(1, int(round(amount * Game.fx_mult())))
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = amount
	p.lifetime = 0.9
	p.position = pos
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 1.4
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0, -3.5, 0)
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.3
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = g
	var icon := ""
	match kind:
		"hearts": icon = "heart"
		"coins":
			icon = "coin"
			p.gravity = Vector3(0, -6, 0)
			p.initial_velocity_max = 3.2
		"stars":
			icon = "star"
			p.amount = amount + 4
		"angry":
			icon = "angry"
			p.amount = 4
			p.initial_velocity_min = 0.6
			p.initial_velocity_max = 1.2
			p.gravity = Vector3(0, 0.4, 0)
		"sparkle":
			icon = ""
	if icon != "":
		var q := QuadMesh.new()
		q.size = Vector2(0.26, 0.26)
		q.material = _sprite_mat(icon)
		p.mesh = q
	else:
		var b := BoxMesh.new()
		b.size = Vector3.ONE * 0.05
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		b.material = m
		p.mesh = b
		match kind:
			"confetti":
				p.amount = 60
				p.lifetime = 1.8
				p.spread = 60
				p.initial_velocity_min = 3.0
				p.initial_velocity_max = 5.5
				p.gravity = Vector3(0, -4.0, 0)
				p.damping_min = 1.0
				p.damping_max = 2.0
				p.angular_velocity_min = -400
				p.angular_velocity_max = 400
				p.hue_variation_min = -1.0
				p.hue_variation_max = 1.0
				p.color = Color("ff5a8a")
				p.color_ramp = null
				b.size = Vector3(0.08, 0.02, 0.05)
			"sparkle":
				p.color = Color(2.2, 2.0, 1.2)
				p.amount = 10
				p.lifetime = 0.5
				p.initial_velocity_min = 0.8
				p.initial_velocity_max = 1.6
				p.gravity = Vector3.ZERO
			"smoke":
				p.color = Color(0.85, 0.85, 0.9, 0.8)
				b.size = Vector3.ONE * 0.12
				p.gravity = Vector3(0, 0.6, 0)
				p.initial_velocity_max = 0.8
			"splash":
				p.color = Color("8fd3ff")
				p.amount = 14
				p.initial_velocity_min = 1.2
				p.initial_velocity_max = 2.4
				p.gravity = Vector3(0, -9, 0)
	parent.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)

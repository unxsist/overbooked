extends Node3D
func _ready():
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1, 4)
	add_child(cam)
	var b := Billboard.make(Icons.bubble("coffee"))
	b.position = Vector3(-1, 1, 0)
	add_child(b)
	var s := Sprite3D.new()
	s.texture = Icons.bubble("water")
	s.pixel_size = 0.03
	s.position = Vector3(1, 1, 0)
	add_child(s)
	var floor := MeshInstance3D.new()
	floor.mesh = BoxMesh.new()
	floor.scale = Vector3(6, 0.2, 6)
	add_child(floor)
	var quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2, 2)
	quad.mesh = qm
	var mat := ShaderMaterial.new()
	mat.shader = Flight.outline_shader()
	mat.render_priority = Material.RENDER_PRIORITY_MIN
	quad.material_override = mat
	quad.extra_cull_margin = 16384.0
	cam.add_child(quad)
	quad.position = Vector3(0, 0, -1)
	var l := DirectionalLight3D.new()
	add_child(l)
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/ob/bubble.png")
	get_tree().quit()

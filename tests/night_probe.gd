extends Node
func _ready():
	var main = get_parent()
	main.fade.color.a = 0.0
	Game.current_level = 2
	Game.players = [{"device": "kb0", "color": 0}]
	main._show("flight")
	var f: Flight = main.current
	await get_tree().create_timer(0.3).timeout
	f.debug_skip_to_cruise()
	await get_tree().create_timer(2.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/ob/np_a.png")
	for c in f.cabin.get_children():
		if c is MeshInstance3D and c.mesh and c.position.y < -0.5 and c.position.y > -1.0:
			c.visible = false
	f.cabin.clouds.visible = false
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/ob/np_b.png")
	get_tree().quit()

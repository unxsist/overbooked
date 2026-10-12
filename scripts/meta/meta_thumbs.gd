class_name MetaThumbs
extends Node
## Renders little 3D thumbnails of Locker items (one per frame or two) in an
## off-screen viewport and caches them for the session.
## request(key, kind, data, callback(tex)) kinds:
##   crew (data {index, override, focus: full|head|upper}), mesh (data {mesh}), airliner (data {liv}).

const SIZE := 112

static var cache := {}

var viewport: SubViewport
var world: Node3D
var camera: Camera3D
var queue: Array = []
var _busy := false
var _env: Environment


func _ready() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(SIZE, SIZE)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.audio_listener_enable_3d = false
	add_child(viewport)
	world = Node3D.new()
	viewport.add_child(world)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("c8d2ff")
	e.ambient_light_energy = 0.85
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.15
	we.environment = e
	world.add_child(we)
	_env = e
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.2
	sun.rotation_degrees = Vector3(-45, -30, 0)
	world.add_child(sun)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.environment = _env
	camera.near = 0.05
	camera.far = 100.0
	world.add_child(camera)


func request(key: String, kind: String, data: Dictionary, cb: Callable) -> void:
	if cache.has(key):
		cb.call(cache[key])
		return
	queue.append({"key": key, "kind": kind, "data": data, "cb": cb})
	if not _busy:
		_run()


func _run() -> void:
	_busy = true
	while not queue.is_empty():
		if not is_inside_tree():
			return
		var job: Dictionary = queue.pop_front()
		if cache.has(job.key):
			if job.cb.is_valid():
				job.cb.call(cache[job.key])
			continue
		var node := Node3D.new()
		world.add_child(node)
		var focus_node: Node3D = node
		var dir := Vector3(0.55, 0.35, -1.0)
		match job.kind:
			"crew":
				var idx: int = job.data.get("index", 0)
				var ov: Dictionary = job.data.get("override", {})
				var rig := Rig.new()
				node.add_child(rig)
				rig.setup(MetaCosmetics.dress(idx, MetaCosmetics.base_look(idx), ov))
				MetaCosmetics.decorate(rig, idx, ov)
				rig.look_camera = 0.0
				match job.data.get("focus", "full"):
					"head": focus_node = rig.head
					"upper": focus_node = rig.torso
				dir = Vector3(0.45, 0.25, -1.0)
			"mesh":
				var mi := MeshInstance3D.new()
				mi.mesh = job.data.mesh
				node.add_child(mi)
				dir = Vector3(0.9, 0.6, -0.8)
			"airliner":
				var am := MeshInstance3D.new()
				am.mesh = AirportModels.airliner(job.data.liv, false, false)
				node.add_child(am)
				dir = Vector3(1.0, 0.4, -0.55)
		await get_tree().process_frame
		if not is_inside_tree():
			return
		var ab := _aabb(focus_node)
		var c := ab.get_center()
		var ext := maxf(ab.size.x, maxf(ab.size.y, ab.size.z))
		camera.size = ext * (1.25 if job.kind != "airliner" else 0.95)
		camera.position = c + dir.normalized() * (ext * 3.0 + 1.0)
		camera.look_at(c, Vector3.UP)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			return
		var img := viewport.get_texture().get_image()
		var tex := ImageTexture.create_from_image(img)
		cache[job.key] = tex
		node.queue_free()
		if job.cb.is_valid():
			job.cb.call(tex)
	_busy = false


static func _aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array = [n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and cur.mesh:
			var b: AABB = cur.global_transform * cur.mesh.get_aabb()
			if first:
				out = b
				first = false
			else:
				out = out.merge(b)
		for ch in cur.get_children():
			stack.append(ch)
	return out

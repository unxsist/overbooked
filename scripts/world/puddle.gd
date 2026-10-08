class_name Puddle
extends Station
## Spilled drink. Slippery! Hold use to mop it up.

var mop := 0.0
var radius := 0.45


func _ready() -> void:
	super()
	label = "Spill"
	var v := Vox.new()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var c := Color("8a5a2e") if rng.randf() < 0.5 else Color("8fc9ef")
	for x in range(-6, 7):
		for z in range(-6, 7):
			var r := Vector2(x, z).length() + rng.randf_range(-1.2, 1.2)
			if r < 5.5:
				v.put(x, 0, z, c.lightened(0.15) if r < 2.0 else c)
	var mi := MeshInstance3D.new()
	mi.mesh = v.build(Models.S * 0.9, "bottom", 0.1)
	mi.scale.y = 0.25
	mi.position.y = 0.005
	add_child(mi)
	var icon := Billboard.make(Icons.bubble("clean", Color("e4f4ff")), 0.022)
	icon.modulate.a = 0.0  # shown as a HUD card instead
	icon.position = Vector3(0, 0.8, 0)
	add_child(icon)


func can_target(att) -> bool:
	return att.held == null


func grab(_att) -> bool:
	return false


func use(_att, dt: float) -> float:
	mop += dt
	if Engine.get_process_frames() % 25 == 0:
		Audio.play("scrub", -6.0, 0.1, 0.5)
	if mop >= 1.2:
		flight.remove_puddle(self)
		flight.add_tips(3, global_position + Vector3.UP)
		return 1.0
	return mop / 1.2

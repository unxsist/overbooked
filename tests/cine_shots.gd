extends Node
## Offscreen 1920x1080 capture of a cutscene screen (window size independent).
## godot -- --cine-shots --cine=intro|ending --at=1,2,3 --out=video_tmp/av/intro

var vp: SubViewport


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var cine := "intro"
	var at := "1"
	var out := "video_tmp/av/cine"
	for a in args:
		if a.begins_with("--cine="): cine = a.substr(7)
		if a.begins_with("--at="): at = a.substr(5)
		if a.begins_with("--out="): out = a.substr(6)
	_run.call_deferred(cine, at.split(","), out)


func _run(cine: String, times: PackedStringArray, out: String) -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(1920, 1080)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var holder := Control.new()
	holder.size = Vector2(1920, 1080)
	vp.add_child(holder)
	var scr: Control = IntroScreen.new() if cine == "intro" else EndingScreen.new()
	scr.size = Vector2(1920, 1080)
	holder.add_child(scr)
	scr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var elapsed := 0.0
	for i in times.size():
		var t := float(times[i])
		await get_tree().create_timer(t - elapsed).timeout
		elapsed = t
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.save_png("%s_%02d.png" % [out, i])
		print("shot ", i, " t=", t)
	get_tree().quit()

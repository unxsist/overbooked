class_name MetaToasts
extends CanvasLayer
## Top-centre unlock toasts (achievements, challenges, level-ups): one at a time,
## slide down with a bounce, shimmer, slide away. Lives on the Meta autoload so it
## survives screen changes; sits below the screen-fade layer.

var queue: Array = []
var current: Control
var _t := 0.0
var _hold := 0.0
var _shine := 0.0


func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS


## title: small caps line; text: main line; icon: UiKit/MetaUi icon; reward: e.g. "+250"; style: gold|green|blue
func push(title: String, text: String, icon: String, reward := "", style := "gold") -> void:
	queue.append({"title": title, "text": text, "icon": icon, "reward": reward, "style": style})


func _process(dt: float) -> void:
	_t += dt
	if current == null:
		if queue.is_empty() or _hold_for_results():
			return
		_show(queue.pop_front())
		return
	_hold -= dt
	_shine += dt
	if is_instance_valid(current) and not current.has_meta("leaving"):
		var b: Control = current.get_meta("badge")
		b.pivot_offset = b.size * 0.5
		b.rotation = sin(_shine * 7.0) * 0.12 * exp(-_shine * 1.2)
		b.scale = Vector2.ONE * (1.0 + 0.25 * exp(-_shine * 4.0))
	if _hold <= 0.0 and is_instance_valid(current) and not current.has_meta("leaving"):
		current.set_meta("leaving", true)
		var c := current
		var tw := c.create_tween().set_parallel()
		tw.tween_property(c, "position:y", -c.size.y - 30.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.tween_property(c, "modulate:a", 0.0, 0.3)
		tw.chain().tween_callback(func():
			c.queue_free()
			current = null)


## Interface setting "Unlock pop-ups: after the flight" keeps toasts queued while flying.
func _hold_for_results() -> bool:
	if Game.settings.get("ui_toasts", "top") != "results":
		return false
	var main := get_tree().root.get_node_or_null("Main")
	return main != null and main.get("current") is Flight and not main.current.phase in ["done", "failed"]


func _show(d: Dictionary) -> void:
	var col: Color = {"gold": Color("f7c843"), "green": Color("5ccb6b"), "blue": Color("4fa3ff")}.get(d.style, Color("f7c843"))
	var pc := PanelContainer.new()
	var sb := UiKit.box(Color(0.06, 0.07, 0.13, 0.95), 20, col, 4, 18)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 16
	sb.shadow_offset = Vector2(0, 8)
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	pc.add_child(h)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UiKit.box(Color(col, 0.2), 14, Color(col, 0.7), 3, 8))
	badge.add_child(MetaUi.icon_rect(d.icon, 54))
	h.add_child(badge)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	v.add_child(UiKit.label(d.title, 20, col, 0, true))
	v.add_child(UiKit.label(d.text, 32, Color.WHITE, 7))
	if d.reward != "":
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 6)
		r.alignment = BoxContainer.ALIGNMENT_CENTER
		r.add_child(MetaUi.icon_rect("miles", 34))
		var rl := UiKit.label(d.reward, 34, UiKit.GOLD, 8)
		rl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		r.add_child(rl)
		h.add_child(r)
	pc.set_meta("badge", badge)
	add_child(pc)
	current = pc
	_hold = 3.2
	_shine = 0.0
	pc.modulate.a = 0.0
	await get_tree().process_frame
	if not is_instance_valid(pc):
		return
	pc.reset_size()
	var vw := get_viewport().get_visible_rect().size.x
	var corner: bool = Game.settings.get("ui_toasts", "top") == "corner"
	if corner:
		# small, top-right, out of the way of the cabin
		pc.scale = Vector2(0.62, 0.62)
		pc.position = Vector2(vw - pc.size.x * 0.62 - 24.0, -pc.size.y - 20.0)
	else:
		pc.position = Vector2((vw - pc.size.x) * 0.5, -pc.size.y - 20.0)
		pc.pivot_offset = pc.size * 0.5
	pc.modulate.a = 1.0
	var tw := pc.create_tween()
	tw.tween_property(pc, "position:y", 20.0 if corner else 96.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Audio.play("unlock" if d.style == "gold" else "star", -3.0, 0.0)
	if d.style == "gold":
		Audio.play("cheer_small", -10.0, 0.05)

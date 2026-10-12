class_name DutyFreeCart
extends Station
## Duty-free cart parked in the exit row. GRAB takes the item on display; hold USE to
## flip through perfume / chocolate / shades / plushie. When nobody's using it, it
## shows what the most urgent shopper wants.

const ITEMS := ["perfume", "chocolate", "shades", "plushie"]
const TINT := Color("ffd6ec")

var display := 0
var sign: Billboard
var mod: Node = null
var _last_use_frame := -100
var _hold_t := 0.0
var _idle_t := 0.0


func _ready() -> void:
	super()
	label = "Duty-free"
	interact_offset = Vector3(0, 0, -0.55)
	mesh_node(S2Models.duty_free_cart(livery))
	sign = Billboard.make(Icons.bubble(ITEMS[0], TINT), 0.03)
	sign.position = Vector3(0, 1.95, -0.1)
	sign.render_priority = 6
	add_child(sign)
	var l := Label3D.new()
	l.text = tr("DUTY FREE")
	l.font = UiKit.caps_font()
	l.font_size = 22
	l.pixel_size = 0.008
	l.outline_size = 8
	l.modulate = Color("ffe9f3")
	l.outline_modulate = Color("1c1c24")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	l.position = Vector3(0, 1.55, 0.2)
	add_child(l)


func item() -> String:
	return ITEMS[display]


func set_display(i: int, sound := true) -> void:
	display = wrapi(i, 0, ITEMS.size())
	sign.texture = Icons.bubble(item(), TINT)
	sign.scale = Vector3.ONE * 1.35
	create_tween().tween_property(sign, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if sound:
		Audio.play("ui_move", -6.0, 0.1)


func can_target(att) -> bool:
	return att.pushing == null and (att.held == null or ITEMS.has(att.held.kind))


func grab(att) -> bool:
	if att.held == null:
		att.hold_item(Item.make(item()))
		Audio.play("register", -6.0, 0.05)
		_idle_t = 0.0
		return true
	if ITEMS.has(att.held.kind):
		att.release_item().queue_free()
		Audio.play("drop", -6.0)
		return true
	return false


## Hold USE: flip to the next item right away, then keep flipping every half second.
func use(att, dt: float) -> float:
	if att.held != null:
		return -1.0
	var f := Engine.get_physics_frames()
	if f - _last_use_frame > 3:
		_hold_t = 0.0
		set_display(display + 1)
	_last_use_frame = f
	_idle_t = 0.0
	_hold_t += dt
	if _hold_t >= 0.55:
		_hold_t = 0.0
		set_display(display + 1)
	return _hold_t / 0.55


func custom_prompts(att) -> Variant:
	if att.held == null:
		var shown: String = tr(Prompts.ITEM_NAMES.get(item(), item()))
		return [["grab", tr("Take {item}  (hold {key}: next)").format({"item": shown, "key": InputHub.hint(att.device, "use")})]]
	if ITEMS.has(att.held.kind):
		return [["grab", tr("Put back %s") % tr(Prompts.ITEM_NAMES.get(att.held.kind, att.held.kind))]]
	return []


func _process(dt: float) -> void:
	_idle_t += dt
	if _idle_t < 2.5 or mod == null:
		return
	var want: String = mod.most_wanted()
	if want != "" and want != item():
		set_display(ITEMS.find(want), false)
	_idle_t = 1.5

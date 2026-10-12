class_name Passenger
extends CharacterBody3D
## Passenger AI: boards, stows luggage, sits, makes requests, goes to the
## lavatory and gets very upset when the aisle is blocked.

const SCALE := 0.84
## Bubble tint per request category so players can read the cabin at a glance.
const TINT := {
	"coffee": Color("d9efff"), "water": Color("d9efff"),
	"meal": Color("ffe6c4"), "snack": Color("ffe6c4"),
	"blanket": Color("f6e2ff"), "call": Color("fff2b8"), "baby": Color("ffdcea"),
	"trash": Color("e3f3d8"), "bag": Color("e3f3d8"), "toilet": Color("e3f3d8"),
	"belt": Color("cfe3ff"), "tray": Color("cfe3ff"), "phone": Color("cfe3ff"),
	"fight": Color("ffd7d2"), "music": Color("ffd7d2"), "screen": Color("ffd7d2"), "doctor": Color("ffd7d2"),
	"snore": Color("f6e2ff"), "chatter": Color("f6e2ff"), "wake": Color("f6e2ff"),
	"wine": Color("ffe6c4"), "ring": Color("ffe4ec"), "dog": Color("ffe4ec"), "chicken": Color("ffe4ec"),
	"sit": Color("e3f3d8"), "lost": Color("fff2b8"),
	# season 2 (scripts/flight/mechanics)
	"perfume": Color("ffd6ec"), "chocolate": Color("ffd6ec"), "shades": Color("ffd6ec"), "plushie": Color("ffd6ec"),
	"haggle": Color("fff1b0"), "passport": Color("fff2b8"), "unruly": Color("ffd7d2"), "unruly2": Color("ffd7d2"),
	"fan": Color("ffd7d2"), "brace": Color("cfe3ff"), "cranky": Color("ffdcea"), "corgi": Color("ffe4ec"),
	"trophy": Color("fff1b0"),
}
## Icon used for each request type (defaults to the type name).
const ICON := {"snore": "sleep", "wake": "sleep", "unruly2": "unruly"}
## Requests resolved by holding USE on the row, with the time needed.
const HOLD := {
	"call": 0.5, "baby": 1.6, "belt": 0.5, "tray": 0.5, "phone": 0.5, "fight": 1.2,
	"snore": 0.9, "chatter": 0.9, "music": 1.4, "screen": 0.6, "wake": 0.9,
	"haggle": 2.2, "unruly": 3.2, "brace": 0.35, "cranky": 1.1,
}
## Hold-USE requests that make the cabin grumpier while unresolved (anger per second).
const NOISY := {"fight": 0.25, "snore": 0.15, "chatter": 0.15, "music": 0.5, "unruly": 0.3, "unruly2": 0.35, "cranky": 0.12}
const NOISE_SFX := {"fight": "fight", "snore": "snore", "chatter": "chatter", "music": "drunk_sing",
	"unruly": "shout", "unruly2": "shout", "cranky": "toddler_cry"}
const PATIENCE := {
	"coffee": 30.0, "water": 28.0, "meal": 38.0, "blanket": 30.0, "trash": 32.0,
	"call": 20.0, "baby": 24.0, "bag": 24.0, "toilet": 34.0, "snack": 28.0,
	"belt": 45.0, "tray": 45.0, "phone": 45.0, "fight": 22.0, "snore": 26.0, "chatter": 26.0,
	"music": 25.0, "screen": 30.0, "wine": 28.0, "ring": 40.0, "doctor": 55.0, "dog": 50.0, "chicken": 50.0,
	"sit": 20.0, "wake": 30.0, "lost": 60.0,
	"perfume": 42.0, "chocolate": 42.0, "shades": 42.0, "plushie": 42.0, "haggle": 14.0, "passport": 48.0,
	"unruly": 18.0, "unruly2": 30.0, "fan": 28.0, "brace": 60.0, "cranky": 30.0, "corgi": 45.0, "trophy": 34.0,
}
const TIPS := {
	"coffee": 9, "water": 7, "meal": 15, "blanket": 8, "trash": 5,
	"call": 6, "baby": 12, "bag": 9, "toilet": 0, "snack": 7,
	"belt": 4, "tray": 4, "phone": 4, "fight": 10, "snore": 6, "chatter": 6, "music": 8,
	"screen": 3, "wine": 10, "ring": 40, "doctor": 35, "dog": 30, "chicken": 30, "sit": 3, "wake": 4, "lost": 12,
	"perfume": 12, "chocolate": 9, "shades": 11, "plushie": 9, "passport": 14, "unruly": 18, "unruly2": 22,
	"fan": 6, "brace": 2, "cranky": 8, "corgi": 26, "trophy": 16,
}

var flight: Node
var rig: Rig
var seat: Dictionary
var row_node: SeatRow
var has_bag := false
var bag_tag := ""
var has_baby := false
var state := "walk_in"
var path: Array = []
var speed := 1.7
var request := {}
var bubble: Billboard
var pbar: Billboard
var blocked_time := 0.0
var squeeze_ignore: Node = null
var squeeze_time := 0.0
var timer := 0.0
var lerp_from := Vector3.ZERO
var lerp_to := Vector3.ZERO
var work := 0.0
var work_frame := 0
var toilet: Toilet
var emote_time := 0.0
var call_light: OmniLight3D
var collider: CollisionShape3D
var bag_mesh: MeshInstance3D
var baby_mesh: MeshInstance3D
var patience_mult := 1.0
var _grumble_cd := 0.0
var _face_dir := Vector3(-1, 0, 0)
var look := {}
var is_kid := false
var partner: Passenger = null      # fight partner
var wine_guy := false
var tipsy := 0
var wine_t := 0.0
var is_doctor := false
var doctor_waiting := false
var following: Node = null         # attendant being followed (doctor escort)
var treat_target: Passenger = null
var patient_stage := 0
var lost_item := ""                # item left behind when deplaning
var stowed_bin: OverheadBin = null
var greeted := false
var _noise_cd := 0.0
var _run_target := Vector3.ZERO
var _run_t := 0.0
var _carrier: Node = null
var is_vip := false
var idle_prop: MeshInstance3D
var idle_kind := ""
var _idle_t := 0.0
var _dozing := false
var vip_badge: Billboard
## Season-2 mechanics: a Mech module that owns this passenger's interactions while set
## (fans, unruly passengers, passport waiters...), and look overrides applied at spawn.
var mech_owner: Node = null
var look_override := {}


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	collider = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.2
	cap.height = 0.95
	collider.shape = cap
	collider.position.y = 0.48
	add_child(collider)
	rig = Rig.new()
	add_child(rig)
	look = _random_look()
	look.merge(look_override, true)
	rig.setup(look)
	rig.scale = Vector3.ONE * (SCALE * 0.68 if is_kid else SCALE) * float(look.get("size", 1.0))
	bubble = Billboard.make(Icons.bubble("question"))
	bubble.position = Vector3(0, 1.48, 0)
	bubble.visible = false
	add_child(bubble)
	pbar = Billboard.make(Icons.bar(1.0, Color("5ccb6b")))
	pbar.position = Vector3(0, 1.17, 0)
	pbar.visible = false
	add_child(pbar)
	pbar.modulate.a = 0.0  # patience shown on the HUD request card
	call_light = OmniLight3D.new()
	call_light.light_color = Color("ffb84a")
	call_light.omni_range = 1.3
	call_light.light_energy = 0.0
	call_light.position = Vector3(0, 1.4, 0)
	add_child(call_light)
	if has_bag:
		bag_mesh = MeshInstance3D.new()
		bag_mesh.mesh = Models.item("bag", bag_tag)
		bag_mesh.position = Vector3(0.22, 0.25, 0.05) if bag_tag != "ski" else Vector3(0.25, 0.1, -0.6)
		bag_mesh.rotation.y = PI * 0.5
		rig.torso.add_child(bag_mesh)
	if has_baby:
		baby_mesh = MeshInstance3D.new()
		baby_mesh.mesh = Models.item("baby")
		baby_mesh.rotation.y = PI
		rig.hold_point.add_child(baby_mesh)
		rig.carrying = true
	add_to_group("interactable")
	if is_vip:
		patience_mult *= 0.72
		vip_badge = Billboard.make(Icons.tex("star"), 0.016)
		vip_badge.position = Vector3(0.26, 1.12, 0)  # beside the head, not over the face
		vip_badge.modulate = Color(1.4, 1.2, 0.5)
		add_child(vip_badge)
		var sp := CPUParticles3D.new()
		sp.amount = 4
		sp.lifetime = 1.2
		sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		sp.emission_sphere_radius = 0.35
		sp.gravity = Vector3(0, 0.3, 0)
		sp.initial_velocity_max = 0.1
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * 0.03
		var mm := StandardMaterial3D.new()
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mm.albedo_color = Color(2.4, 2.0, 0.8)
		bm.material = mm
		sp.mesh = bm
		sp.position.y = 0.8
		add_child(sp)
	if not is_kid and not has_baby and randf() < 0.55:
		idle_kind = ["newspaper", "laptop", "book", "phone", "phone"].pick_random()
		if Game.level().get("mods", []).has("ski_bags") and randf() < 0.5:
			idle_kind = "cocoa"
		idle_prop = MeshInstance3D.new()
		idle_prop.mesh = Models.idle_prop(idle_kind)
		idle_prop.visible = false
		rig.hold_point.add_child(idle_prop)
		idle_prop.position = Vector3(-0.28, 0.05, 0.05) if idle_kind != "laptop" else Vector3(-0.25, -0.12, 0.1)
	_idle_t = randf_range(4.0, 20.0)


func _random_look() -> Dictionary:
	var lvl: Dictionary = Game.level()
	var theme := str(lvl.get("theme", "city"))
	var snowy: bool = lvl.get("mods", []).has("ski_bags")
	var r := randf()
	var look := {
		"skin": Models.SKIN.pick_random(),
		"hair": Models.HAIR.pick_random(),
		"hair_style": [0, 0, 1, 2, 3, 4, 5, 6, 7, 9, 10, 10, 11, 12].pick_random(),
		"shirt": Models.SHIRTS.pick_random(),
		"pants": Models.PANTS.pick_random(),
		"shoe": [Color("2a2a2a"), Color("f0f0f0"), Color("7a4a2a"), Color("c74b4b")].pick_random(),
		"build": ["", "", "", "slim", "wide", "wide"].pick_random(),
		"size": randf_range(0.95, 1.06),
	}
	if is_kid:
		look.shirt = [Color("f28cb1"), Color("7ec850"), Color("f2b63d"), Color("4fa3e0"), Color("e85d5d"), Color("3fc1b0")].pick_random()
		look.body_kind = ["stripe", "stripe", "overalls", "tee", "dress"].pick_random()
		look.body_extra = [Color("f4f4f0"), Color("4a6fb8"), Color("f2e05a")].pick_random()
		if look.body_kind == "overalls":
			look.body_extra = [Color("4a6fb8"), Color("c74b4b"), Color("6aa84f")].pick_random()
			look.pants = look.body_extra
		look.hair_style = [0, 1, 2, 4, 6, 7, 7, 12].pick_random()
		look.build = ""
		look.size = 1.0
		var kh := randf()
		if kh < 0.2:
			look.hat = "cap"
			look.hat_color = Models.SHIRTS.pick_random()
		elif kh < 0.35 or (snowy and kh < 0.7):
			look.hat = "beanie"
			look.hat_color = Models.SHIRTS.pick_random()
		elif kh < 0.5:
			look.hat = "hibiscus" if theme == "tropical" else "bow"
			look.hat_color = [Color("ff5f8f"), Color("e8433f"), Color("f2c230")].pick_random()
		return look
	if is_vip:
		look.body_extra = Color("d8b24a")
		look.shoe = [Color("15151a"), Color("6b3a22")].pick_random()
		look.accessory = ["gold_shades", "gold_shades", "sunglasses", "glasses"].pick_random()
		look.build = ["", "", "wide"].pick_random()
		if randf() < 0.35:
			# diva: evening dress, gold jewellery, big hat
			look.body_kind = "dress"
			look.shirt = [Color("1c1c22"), Color("6a1f2a"), Color("d8b24a"), Color("f4f0e6")].pick_random()
			look.pants = Color("1c1c22")
			look.hair_style = [1, 2, 10, 12].pick_random()
			look.facial = "earrings"
			if randf() < 0.45:
				look.hat = "sun_hat"
				look.hat_color = [Color("1c1c22"), Color("f4f0e6"), Color("e8cf8a")].pick_random()
		else:
			look.body_kind = "suit"
			look.shirt = [Color("1c1c22"), Color("f4f0e6"), Color("6a1f2a"), Color("2b3a6a")].pick_random()
			look.pants = Color("1c1c22") if look.shirt != Color("f4f0e6") else Color("f4f0e6")
			look.hair_style = [0, 3, 4, 10, 11, 12].pick_random()
			if randf() < 0.35:
				look.hat = "fedora"
				look.hat_color = [Color("1c1c22"), Color("f4f0e6"), Color("6a1f2a")].pick_random()
			if randf() < 0.25:
				look.facial = "moustache"
		return look
	if r < 0.1:
		# elderly: grey hair, specs, cardigan, a little stoop
		look.hair = Models.ELDER_HAIR.pick_random()
		look.hair_style = [0, 2, 3, 3, 9, 12].pick_random()
		look.accessory = "glasses"
		look.body_kind = "cardigan"
		look.shirt = [Color("8a6a9a"), Color("6b8a6a"), Color("c08a5a"), Color("7a8aa8"), Color("b85a5a")].pick_random()
		look.body_extra = Color("f0e8d8")
		look.pants = [Color("6b5a44"), Color("4a4a50"), Color("2f3b59")].pick_random()
		look.stoop = 0.12
		look.size = randf_range(0.92, 0.98)
		look.build = ["", "slim", "wide"].pick_random()
		if look.hair_style in [0, 3] and randf() < 0.4:
			look.facial = "moustache"
		if theme == "tropical" and randf() < 0.3:
			look.hat = "sun_hat"
			look.hat_color = Color("e8cf8a")
		return look
	if r < 0.22:
		look.body_kind = "suit"
		look.shirt = [Color("3a3f4f"), Color("2b2b33"), Color("4a3a2f"), Color("5a6478")].pick_random()
		look.pants = look.shirt
		look.body_extra = [Color("c74b4b"), Color("3f6fb8"), Color("f2c230"), Color("7ec850")].pick_random()
		look.accessory = "glasses" if randf() < 0.4 else ""
		look.hair_style = [0, 3, 10, 11, 12].pick_random()
	elif r < (0.42 if theme == "tropical" else 0.3):
		look.body_kind = "hawaii"
		look.shirt = [Color("3fc1b0"), Color("e85d5d"), Color("f28cb1"), Color("4fa3e0"), Color("f2b63d")].pick_random()
		look.accessory = "sunglasses" if randf() < 0.6 else ""
	elif r < 0.5:
		look.body_kind = ["hoodie", "jacket", "jacket"].pick_random()
		look.body_extra = [Color("f0f0f0"), Color("f2e05a"), Color("e85d5d"), Color("1c1c22")].pick_random()
		if look.body_kind == "jacket":
			look.shirt = [Color("2b2b33"), Color("4a6b8a"), Color("7a2f3a"), Color("6b5a44"), Color("3a5a3a")].pick_random()
			look.pants = [Color("2f3b59"), Color("3d3d3d")].pick_random()
		if randf() < 0.45:
			look.accessory = "headphones"
			look.acc_color = Models.SHIRTS.pick_random()
		if randf() < 0.07:
			# punk
			look.hair_style = 8
			look.hair = [Color("ff4f9a"), Color("4fd16a"), Color("4fb3ff")].pick_random()
			look.shirt = Color("1c1c22")
	elif r < 0.6:
		look.body_kind = "dress"
		look.body_extra = [Color("f4f4f0"), Color("f2e05a"), Color("1c1c22")].pick_random()
		look.hair_style = [1, 2, 6, 10, 12, 9].pick_random()
		if randf() < 0.3:
			look.facial = "earrings"
	elif r < (0.75 if snowy else 0.67):
		look.body_kind = "scarf"
		look.body_extra = [Color("e8433f"), Color("f2c230"), Color("3fc1b0"), Color("b26fd6")].pick_random()
		look.shirt = [Color("555b6e"), Color("2f3b59"), Color("6b5a44"), Color("f0f0f0")].pick_random()
	elif r < 0.75:
		look.body_kind = "backpack"
		look.body_extra = [Color("e07b39"), Color("4fa3e0"), Color("7ec850"), Color("e85d5d")].pick_random()
	elif r < 0.86:
		look.body_kind = "tee"
		look.body_extra = Models.SHIRTS.pick_random()
	elif r < 0.92:
		look.body_kind = "stripe"
		look.body_extra = Color("f0f0f0")
		look.hat = "cap"
		look.hat_color = Models.SHIRTS.pick_random()
	if not look.has("facial") and look.get("body_kind", "") != "dress":
		var fr := randf()
		if fr < 0.12:
			look.facial = "beard"
		elif fr < 0.22:
			look.facial = "moustache"
	if not look.has("accessory") and randf() < 0.14:
		look.accessory = "glasses"
	if not look.has("hat"):
		var hr := randf()
		if snowy and hr < 0.45:
			look.hat = "beanie"
			look.hat_color = Models.SHIRTS.pick_random()
		elif theme == "tropical" and hr < 0.24:
			look.hat = ["sun_hat", "hibiscus", "hibiscus", "flower_crown", "cowboy"].pick_random()
			look.hat_color = [Color("e8cf8a"), Color("f4f0e6"), Color("c08a5a")].pick_random()
		elif hr < 0.12:
			look.hat = ["beanie", "cowboy", "cap", "bow"].pick_random()
			look.hat_color = Models.SHIRTS.pick_random() if look.hat != "cowboy" else Color("8a5a34")
	return look


# ------------------------------------------------------------------ interaction (aisle)

func interact_pos() -> Vector3:
	return global_position


## Prompt lines from the Mech module that owns this passenger (null = default prompts).
func custom_prompts(att) -> Variant:
	return mech_owner.pax_prompts(self, att) if mech_owner else null


func can_target(att) -> bool:
	if mech_owner:
		return mech_owner.pax_can_target(self, att)
	if att.held == null:
		return state in ["need_bag", "running", "early_stand"]
	return _wants_held(att)


func _wants_held(att) -> bool:
	return att.held and att.held.owner_passenger == self and att.held.kind in ["phone", "teddy", "passport"] \
		and not request.is_empty() and request.type == "lost"


func grab(att) -> bool:
	if mech_owner:
		return mech_owner.pax_grab(self, att)
	if _wants_held(att):
		att.release_item().queue_free()
		fulfill()
		flight.popup(tr("My %s!") % tr(lost_item), global_position + Vector3.UP * 1.9, Color("7fe08a"))
		lost_item = ""
		return true
	if state == "running" and att.held == null:
		_carrier = att
		state = "carried"
		visible = false
		collider.disabled = true
		var it := Item.make("kid")
		it.owner_passenger = self
		att.hold_item(it)
		Audio.play("kid_giggle", -4.0)
		return true
	if state != "need_bag" or att.held:
		return false
	var it := Item.make("bag", bag_tag)
	it.owner_passenger = self
	att.hold_item(it)
	has_bag = false
	if bag_mesh:
		bag_mesh.queue_free()
		bag_mesh = null
	clear_request()
	Audio.play("pickup")
	_emote("heart", 1.0)
	_start_sit()
	return true


func use(_att, dt: float) -> float:
	if mech_owner:
		return mech_owner.pax_use(self, _att, dt)
	if state != "early_stand":
		return -1.0
	var f := add_work(dt) / 0.6
	if f >= 1.0:
		fulfill()
		_start_sit()
		return 1.0
	return f


func bag_stowed(bin: OverheadBin = null) -> void:
	stowed_bin = bin
	flight.served(self, "bag", 1.0)


## Kid delivered back to their seat by an attendant.
func return_from_carry() -> void:
	visible = true
	_carrier = null
	global_position = seat.pos
	state = "seated"
	rig.seated = true
	collider.disabled = true
	clear_request()
	_emote("heart", 1.0)


## Does this passenger accept an item that serves `t`?
func accepts(t: String) -> bool:
	if request.is_empty():
		return false
	var r: String = request.type
	if r == t:
		return true
	if r == "ring" and t == "wine":
		return true
	if r == "wine" and wine_guy and t == "water":
		return true
	return false


# ------------------------------------------------------------------ requests

## calm: the request never runs out (pre-takeoff cabin checks); it just has to get done.
func set_request(type: String, calm := false) -> void:
	var total: float = PATIENCE.get(type, 30.0) * patience_mult
	request = {"type": type, "time": total, "total": total, "calm": calm}
	var tint: Color = Color("fff1b0") if is_vip else TINT.get(type, Color.WHITE)
	bubble.texture = Icons.bubble(ICON.get(type, type), tint)
	bubble.visible = true
	bubble.scale = Vector3.ONE * 0.1
	var tw := create_tween()
	tw.tween_property(bubble, "scale", Vector3.ONE * 1.3, 0.12).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(bubble, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Audio.play("pop", -16.0, 0.25, 0.05)
	_set_idle(false)
	pbar.visible = true
	work = 0.0
	if type == "call":
		call_light.light_energy = 1.4
		Audio.play("call_bell", -2.0, 0.02)
	elif type == "baby":
		Audio.play("baby_cry", -6.0)
	rig.poke(0.6)


func clear_request() -> void:
	request = {}
	bubble.scale = Vector3.ONE
	bubble.visible = false
	pbar.visible = false
	call_light.light_energy = 0.0
	work = 0.0


func add_work(dt: float) -> float:
	var f := Engine.get_process_frames()
	if f - work_frame > 3:
		work = 0.0
	work_frame = f
	work += dt
	rig.wobble = 0.3
	return work


func complete_work() -> void:
	if request.is_empty():
		return
	if request.type == "call":
		# Reveal what they actually wanted.
		var options := ["water", "coffee", "blanket", "trash", "snack", "calm", "calm"]
		if flight.meals_available():
			options.append("meal")
		options = options.filter(func(o): return o == "calm" or flight.on_menu(o))
		var want: String = options.pick_random()
		call_light.light_energy = 0.0
		if want == "calm":
			fulfill()
			flight.popup(tr("Just lonely <3"), global_position + Vector3.UP * 1.9, Color("f59ac0"))
		else:
			flight.add_tips(2, global_position + Vector3.UP * 1.8)
			set_request(want)
		return
	match request.type:
		"fight":
			if partner and is_instance_valid(partner):
				partner.clear_request()
				partner._emote("heart", 1.0)
				flight.cabin.set_recline(partner.seat, false)
				partner.partner = null
			flight.cabin.set_recline(seat, false)
			partner = null
			flight.popup(tr("Peace restored"), global_position + Vector3.UP * 1.9, Color("7fe08a"))
		"music":
			wine_guy = false
			tipsy = 0
			flight.popup(tr("No more wine for you!"), global_position + Vector3.UP * 1.9, Color("ffd76a"))
			Audio.play("shush", -2.0)
		"wake":
			fulfill()
			Audio.play("gasp", -8.0)
			start_deplane()
			return
	fulfill()


func fulfill(with_item := "") -> void:
	if request.is_empty():
		return
	# mechanics can take over what a fulfilled request does (return true = handled)
	if request.has("on_fulfill") and request.on_fulfill.call(with_item):
		return
	var frac: float = clampf(request.time / request.total, 0.0, 1.0)
	var type: String = request.type
	clear_request()
	if type == "wine" and wine_guy:
		if with_item == "water":
			tipsy = maxi(0, tipsy - 1)
			flight.popup(tr("...fine. Water."), global_position + Vector3.UP * 1.9, Color("7fd0ff"))
			flight.add_tips(3, global_position + Vector3.UP * 1.8)
			wine_t = randf_range(9.0, 13.0)
			return
		tipsy += 1
		rig.wobble = 1.0
		wine_t = randf_range(8.0, 12.0)
		if tipsy >= 3:
			wine_t = 999.0
			get_tree().create_timer(3.0).timeout.connect(func():
				if is_instance_valid(self) and state == "seated" and request.is_empty():
					set_request("music")
					flight.popup(tr("*hic* SING ALONG!"), global_position + Vector3.UP * 1.9, Color("ff9ac8")))
	flight.served(self, type, frac)
	match type:
		"ring": flight.events.proposal_moment(self)
		"dog", "chicken": flight.events.dog_returned(self)
	if type == "water" and patient_stage == 2:
		patient_stage = 0
		flight.events.patient_recovered(self)
	_emote("heart", 1.2)
	rig.poke(1.0)
	Audio.play("happy", -4.0, 0.15)


func _expire() -> void:
	if request.has("on_expire") and request.on_expire.call():
		return
	var type: String = request.type
	flight.request_failed(self, type)
	Audio.play("grumble", -2.0, 0.15)
	rig.wobble = 1.5
	if type == "toilet":
		# still desperate: keep waiting, but with less patience
		request.total = PATIENCE.toilet * 0.5
		request.time = request.total
		return
	clear_request()
	_emote("angry", 2.0)
	match type:
		"fight":
			if partner and is_instance_valid(partner):
				partner.clear_request()
				flight.cabin.set_recline(partner.seat, false)
				partner.partner = null
			flight.cabin.set_recline(seat, false)
			partner = null
		"ring":
			flight.popup(tr("...awkward."), global_position + Vector3.UP * 1.9, Color("e8433f"))
		"doctor":
			flight.events.patient_failed(self)
		"wake":
			start_deplane()
		"music":
			# keeps singing, just louder
			get_tree().create_timer(4.0).timeout.connect(func():
				if is_instance_valid(self) and wine_guy and request.is_empty() and state == "seated":
					set_request("music"))
		"dog", "chicken":
			flight.events.dog_owner_gave_up(self)
	if type == "bag":
		# shoves the bag under the seat in front, grumbling
		has_bag = false
		if bag_mesh:
			bag_mesh.queue_free()
			bag_mesh = null
		_start_sit()


func _emote(icon: String, dur: float) -> void:
	if not request.is_empty():
		return
	bubble.texture = Icons.bubble(icon, Color("ffe4ec") if icon == "heart" else (Color("ffd7d2") if icon == "angry" else Color.WHITE))
	bubble.visible = true
	bubble.scale = Vector3.ONE * 0.65  # emotes are flavour: smaller than request chips
	emote_time = dur


# ------------------------------------------------------------------ movement

func face(dir: Vector3, dt: float) -> void:
	if dir.length() > 0.01:
		_face_dir = dir.normalized()
	rig.rotation.y = lerp_angle(rig.rotation.y, atan2(-_face_dir.x, -_face_dir.z), minf(1.0, dt * 12.0))


func walk_to(target: Vector3, dt: float) -> bool:
	var to := target - global_position
	to.y = 0.0
	var d := to.length()
	if d < 0.04:
		rig.speed = 0.0
		return true
	var dir := to / d
	face(dir, dt)
	var blocker: Node = flight.blocker_ahead(self, dir, 0.52)
	if blocker and blocker != squeeze_ignore:
		blocked_time += dt
		rig.speed = 0.0
		_on_blocked(blocker, dt)
		return false
	blocked_time = maxf(0.0, blocked_time - dt * 2.0)
	var spd := speed * (0.5 if squeeze_time > 0.0 else 1.0)
	if flight.turbulence_on:
		spd *= 0.6
	var step := minf(d, spd * dt)
	global_position += dir * step
	rig.speed = spd
	return d <= step + 0.001


func _on_blocked(blocker: Node, dt: float) -> void:
	if blocker is Trolley:
		flight.add_anger(dt * 0.55)
		if blocked_time > 1.0:
			_emote("angry", 0.5)
			rig.wobble = 0.6
			_grumble_cd -= dt
			if _grumble_cd <= 0.0:
				_grumble_cd = 3.0
				Audio.play("grumble", -8.0, 0.2)
		return
	if blocker is Attendant:
		if blocked_time > 0.45:
			_squeeze(blocker)
		return
	if blocker is FloorSpot:
		if blocked_time > 2.5:
			_squeeze(blocker)
		return
	if blocker is Pet:
		if blocked_time > 0.6:
			_squeeze(blocker)
		return
	if blocker is Passenger:
		flight.add_anger(dt * 0.05)
		var other := blocker as Passenger
		if blocked_time > 1.4 and not (other.state in ["stow", "need_bag", "deplane_bag", "treating"]):
			_squeeze(blocker)
		elif blocked_time > 4.0:
			_squeeze(blocker)


func _squeeze(other: Node) -> void:
	squeeze_ignore = other
	squeeze_time = 1.0
	blocked_time = 0.0
	if other is PhysicsBody3D:
		add_collision_exception_with(other)
	Audio.play("squeeze", -8.0, 0.2, 0.3)


func is_standing() -> bool:
	return state in ["walk_in", "at_row", "stow", "need_bag", "to_toilet", "queue", "return", "standing_up",
		"running", "following", "treating", "early_stand", "deplane_up", "deplane_bag", "deplane_walk",
		"mech_stand", "mech_walk"]


func aisle_point() -> Vector3:
	return Vector3(seat.pos.x, 0, 0)


## Fussing with bags or loitering: step toward your own row so the crew can slip past
## on the other half of the aisle (other passengers still queue behind you).
func _step_aside(dt: float) -> void:
	var want := signf(seat.pos.z) * (Cabin.AISLE_HALF - 0.26)
	global_position.z = move_toward(global_position.z, want, dt * 1.6)


func _start_sit() -> void:
	state = "sitting"
	timer = 0.0
	lerp_from = global_position
	lerp_to = seat.pos
	collider.disabled = true


func stand_for_toilet() -> void:
	if state != "seated":
		return
	state = "standing_up"
	timer = 0.0
	set_request("toilet")


func cancel_toilet() -> void:
	if state in ["to_toilet", "queue"]:
		flight.leave_queue(self)
		if not request.is_empty() and request.type == "toilet":
			clear_request()
		_emote("angry", 1.5)
		flight.add_anger(3.0)
		state = "return"
		path = [aisle_point()]


## Face follows mood (request + patience, emotes, dozing, turbulence). Cheap: the Rig
## only swaps cached face meshes when the expression actually changes.
func _update_expression() -> void:
	var e := "neutral"
	var id := get_instance_id()
	if patient_stage > 0:
		e = "sick"
	elif not request.is_empty():
		var t: String = request.type
		var f: float = request.time / maxf(0.01, request.total)
		match t:
			"doctor": e = "sick"
			"snore", "wake": e = "sleep"
			"fight", "unruly", "unruly2": e = "angry"
			"brace", "cranky": e = "worried"
			"music", "chatter": e = "happy"
			"ring": e = "love"
			_:
				if f < 0.35:
					e = "angry"
				elif f < 0.6 or (f < 0.85 and t in ["baby", "toilet", "dog", "chicken", "lost"]):
					e = "worried"
	elif emote_time > 0.0 and bubble.visible:
		var tex: Texture2D = bubble.texture
		if tex == Icons.bubble("heart", Color("ffe4ec")):
			e = "love" if id % 3 == 0 else "happy"
		elif tex == Icons.bubble("angry", Color("ffd7d2")):
			e = "angry"
		elif _dozing:
			e = "sleep"
	elif _dozing:
		e = "sleep"
	elif state == "running" or tipsy > 0:
		e = "happy"
	if e == "neutral":
		if blocked_time > 1.0:
			e = "angry"
		elif flight.turbulence_on and id % 2 == 0:
			e = "shock"
		elif (Time.get_ticks_msec() / 1000 + id) % 17 == 0:
			e = "happy"
	rig.set_expression(e)


func _physics_process(dt: float) -> void:
	_update_expression()
	if squeeze_time > 0.0:
		squeeze_time -= dt
		if squeeze_time <= 0.0:
			if squeeze_ignore and is_instance_valid(squeeze_ignore) and squeeze_ignore is PhysicsBody3D:
				remove_collision_exception_with(squeeze_ignore)
			squeeze_ignore = null
	if not request.is_empty() and flight.ticking() and not flight.seat_phase():
		if not request.get("calm", false):
			request.time -= dt
		var f: float = request.time / request.total
		var c := Color("5ccb6b") if f > 0.5 else (Color("f7c843") if f > 0.25 else Color("e8433f"))
		pbar.texture = Icons.bar(f, c)
		if f < 0.25:
			bubble.position.x = sin(Time.get_ticks_msec() * 0.04) * 0.02
		# pulse when a crew member is carrying exactly what this passenger wants
		if flight.is_wanted(request.type):
			bubble.scale = Vector3.ONE * (1.25 + 0.15 * sin(Time.get_ticks_msec() * 0.012))
		else:
			bubble.scale = Vector3.ONE
		if request.type == "baby":
			rig.wobble = 0.4
			flight.add_anger(dt * 0.12)
		if NOISY.has(request.type):
			rig.wobble = 0.5
			flight.add_anger(dt * NOISY[request.type])
			_noise_cd -= dt
			if _noise_cd <= 0.0:
				_noise_cd = randf_range(2.5, 4.0)
				Audio.play(NOISE_SFX[request.type], -8.0, 0.1, 1.0)
		if request.type == "doctor":
			rig.rotation.z = lerpf(rig.rotation.z, 0.5, dt * 3.0)
		if request.time <= 0.0:
			_expire()
	elif emote_time > 0.0:
		emote_time -= dt
		if emote_time <= 0.0 and request.is_empty():
			bubble.visible = false
	_grumble_cd = maxf(0.0, _grumble_cd - dt)

	match state:
		"walk_in":
			if path.is_empty():
				state = "at_row"
			elif walk_to(path[0], dt):
				path.pop_front()
		"at_row":
			rig.speed = 0.0
			face(Vector3(0, 0, -signf(seat.pos.z)), dt)
			if has_bag:
				if row_node.bin.has_space(bag_tag):
					state = "stow"
					timer = 1.5
				else:
					state = "need_bag"
					set_request("bag")
			else:
				_start_sit()
		"stow":
			timer -= dt
			rig.working = true
			face(Vector3(0, 0, -1), dt)
			_step_aside(dt)
			if bag_mesh:
				bag_mesh.position.y = lerpf(0.25, 1.1, clampf(1.0 - timer / 1.5, 0.0, 1.0))
			if timer <= 0.0:
				rig.working = false
				if row_node.bin.has_space(bag_tag):
					row_node.bin.add_bag(bag_tag)
					has_bag = false
					if bag_mesh:
						bag_mesh.queue_free()
						bag_mesh = null
					_start_sit()
				else:
					state = "need_bag"
					if bag_mesh:
						bag_mesh.position.y = 0.25
					set_request("bag")
		"need_bag":
			rig.speed = 0.0
			face(Vector3(-1, 0, 0), dt)
			_step_aside(dt)
		"sitting":
			timer += dt / 0.45
			global_position = lerp_from.lerp(lerp_to, clampf(timer, 0.0, 1.0))
			face(Vector3(0, 0, signf(seat.pos.z)) if timer < 0.6 else Vector3(-1, 0, 0), dt)
			rig.speed = 1.0
			if timer >= 1.0:
				state = "seated"
				rig.seated = true
				rig.speed = 0.0
				global_position = seat.pos
				flight.passenger_seated(self)
		"seated":
			face(Vector3(-1, 0, 0), dt)
			rig.position.y = 7 * Models.S - 4 * Models.S * rig.scale.y
			_update_idle(dt)
			if wine_guy and request.is_empty() and flight.phase == "cruise":
				wine_t -= dt
				if wine_t <= 0.0:
					set_request("wine")
		"standing_up":
			# wait for a gap in the aisle
			if flight.blocker_at(aisle_point(), 0.42, self) == null:
				timer += dt / 0.45
				rig.seated = false
				rig.position.y = 0.0
				collider.disabled = false
				global_position = seat.pos.lerp(aisle_point(), clampf(timer, 0.0, 1.0))
				if timer >= 1.0:
					state = "to_toilet"
					flight.join_queue(self)
		"to_toilet", "queue":
			var idx: int = flight.queue_index(self)
			if idx == 0:
				var t: Toilet = flight.free_toilet()
				if t:
					toilet = t
					flight.leave_queue(self)
					t.enter(self)
					state = "to_stall"
					path = [Vector3(t.door_pos().x, 0, global_position.z), t.door_pos(), t.seat_pos()]
					return
			var target: Vector3 = flight.queue_pos(idx)
			if walk_to(target, dt):
				state = "queue"
				face(Vector3(1, 0, 0), dt)
		"to_stall":
			if path.is_empty():
				state = "in_toilet"
				timer = randf_range(2.5, 4.0)
				rig.seated = true
				collider.disabled = true
				if not request.is_empty() and request.type == "toilet":
					var frac: float = request.time / request.total
					clear_request()
					flight.served(self, "toilet", frac)
			else:
				# ignore blockers once at the door
				var to: Vector3 = path[0] - global_position
				to.y = 0
				if to.length() < 0.05:
					path.pop_front()
				else:
					face(to, dt)
					global_position += to.normalized() * minf(to.length(), speed * dt)
					rig.speed = speed
		"in_toilet":
			timer -= dt
			face(toilet.global_transform.basis * Vector3(0, 0, -1), dt)
			if timer <= 0.0:
				toilet.leave()
				rig.seated = false
				collider.disabled = false
				global_position = toilet.door_pos()
				state = "return"
				# walk back up the free side of the aisle, past the loo queue
				var lane := Cabin.AISLE_HALF - 0.28
				path = [Vector3(flight.rear_x(), 0, lane), Vector3(seat.pos.x, 0, lane), aisle_point()]
				if flight.queue_has_people():
					path.push_front(Vector3(toilet.door_pos().x, 0, toilet.door_pos().z * 0.5))
		"return":
			if path.is_empty():
				_start_sit()
			elif walk_to(path[0], dt):
				path.pop_front()
		"running":
			_run_t -= dt
			var spd0 := speed
			speed = 2.4
			if _run_t <= 0.0 or walk_to(_run_target, dt):
				_run_t = randf_range(1.2, 2.6)
				_run_target = flight.events.random_floor_point()
				if randf() < 0.3:
					Audio.play("kid_giggle", -10.0, 0.2, 1.0)
			speed = spd0
			flight.add_anger(dt * 0.12)
			# bump into crew: they stumble
			for a in flight.attendants:
				if a.global_position.distance_to(global_position) < 0.45 and a.stumble.length() < 0.5:
					a.stumble = (a.global_position - global_position).normalized() * 2.0
		"carried":
			if _carrier and is_instance_valid(_carrier):
				global_position = _carrier.global_position
		"following":
			if following == null or not is_instance_valid(following):
				state = "return"
				path = [aisle_point()]
			else:
				var tgt: Vector3 = following.global_position - following.facing * 0.75
				if flight.cabin.in_aisle_zone(tgt):
					tgt.z = clampf(tgt.z, -0.2, 0.2)
				if global_position.distance_to(tgt) > 0.3:
					var spd1 := speed
					speed = 2.6
					walk_to(tgt, dt)
					speed = spd1
				else:
					rig.speed = 0.0
		"treating":
			timer -= dt
			rig.working = true
			if treat_target and is_instance_valid(treat_target):
				face(treat_target.seat.pos - global_position, dt)
			if timer <= 0.0:
				rig.working = false
				if treat_target and is_instance_valid(treat_target):
					flight.events.doctor_done(treat_target)
				treat_target = null
				state = "return"
				path = [aisle_point()]
		"early_stand":
			rig.speed = 0.0
			face(Vector3(-1, 0, 0), dt)
			_step_aside(dt)
		"deplane_wait":
			rig.position.y = 7 * Models.S - 4 * Models.S * rig.scale.y
		"deplane_up":
			if flight.blocker_at(aisle_point(), 0.42, self) == null:
				timer += dt / 0.45
				rig.seated = false
				rig.position.y = 0.0
				collider.disabled = false
				global_position = seat.pos.lerp(aisle_point(), clampf(timer, 0.0, 1.0))
				if timer >= 1.0:
					if lost_item != "":
						row_node.add_lost(lost_item, self)
						set_request("lost")
					if stowed_bin and stowed_bin.bags > 0:
						state = "deplane_bag"
						timer = 1.0
					else:
						_go_exit()
		"deplane_bag":
			timer -= dt
			rig.working = true
			_step_aside(dt)
			face(Vector3(0, 0, -1), dt)
			if timer <= 0.0:
				rig.working = false
				stowed_bin.take_bag()
				has_bag = true
				bag_mesh = MeshInstance3D.new()
				bag_mesh.mesh = Models.item("bag", bag_tag)
				bag_mesh.position = Vector3(0.22, 0.25, 0.05)
				bag_mesh.rotation.y = PI * 0.5
				rig.torso.add_child(bag_mesh)
				_go_exit()
		"deplane_walk":
			if not greeted and global_position.distance_to(flight.events.door_inside()) < 0.7:
				greeted = true
				flight.events.goodbye(self)
			if path.is_empty():
				flight.events.passenger_left(self)
				state = "gone"
				visible = false
				collider.disabled = true
				clear_request()
			elif walk_to(path[0], dt):
				path.pop_front()


## Begin deplaning (called in order by the flight).
func start_deplane() -> void:
	if state == "deplane_wait" or state == "seated":
		state = "deplane_up"
		timer = 0.0
		rig.rotation.z = 0.0


func _go_exit() -> void:
	state = "deplane_walk"
	var d: Vector3 = flight.events.door_inside()
	path = [aisle_point(), Vector3(d.x, 0, 0), d, d + Vector3(0, 0, -1.5)]


## Pre-takeoff / taxi-in: stand up too early, blocking the aisle.
func stand_early() -> void:
	if state != "seated":
		return
	state = "early_stand"
	rig.seated = false
	rig.position.y = 0.0
	collider.disabled = false
	global_position = aisle_point() if flight.blocker_at(aisle_point(), 0.42, self) == null else seat.pos
	set_request("sit")


## Kid event: leave the seat and run around the cabin.
func start_running() -> void:
	if state != "seated":
		return
	state = "running"
	rig.seated = false
	rig.position.y = 0.0
	collider.disabled = false
	global_position = aisle_point()
	_run_target = flight.events.random_floor_point()
	Audio.play("kid_giggle", -2.0)


## Doctor escort: follow an attendant until told where to go.
func start_following(att: Node) -> void:
	following = att
	doctor_waiting = false
	clear_request()
	state = "following"
	rig.seated = false
	rig.position.y = 0.0
	collider.disabled = false
	global_position = aisle_point()


func start_treating(patient: Passenger) -> void:
	following = null
	treat_target = patient
	state = "treating"
	timer = 4.0
	global_position = Vector3(patient.seat.pos.x, 0, 0)
	Audio.play("monitor_beep", -4.0)


# ------------------------------------------------------------------ idle life

func _set_idle(on: bool) -> void:
	if idle_prop:
		idle_prop.visible = on and not has_baby
	rig.carrying = (on and idle_prop != null) or has_baby
	if not on:
		_dozing = false
		rig.doze = false


func _update_idle(dt: float) -> void:
	if not request.is_empty() or not flight.ticking():
		return
	_idle_t -= dt
	if _idle_t <= 0.0:
		_idle_t = randf_range(6.0, 16.0)
		var quiet: bool = flight.get("events") != null and flight.events.dim() < 0.9
		if randf() < (0.45 if quiet else 0.12):
			_dozing = true
			_set_idle(false)
			_dozing = true
		else:
			_dozing = false
			_set_idle(idle_prop != null and randf() < 0.8)
	rig.doze = _dozing
	if _dozing:
		if randf() < dt * 0.15 and emote_time <= 0.0:
			_emote("sleep", 1.6)

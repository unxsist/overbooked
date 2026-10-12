class_name Challenges
extends RefCounted
## Three-star challenges: every campaign flight has three optional goals, tracked live
## by FlightTracker (via the Flight event bus) and persisted per level in the profile.
## Levels without a hand-written entry get three generated from their features, so new
## levels added to Game.LEVELS automatically have challenges.
##
## A challenge: {id, kind, n, t (request type)}; text()/icon() describe it.
## kinds: served (n requests), no_miss, max_miss (<= n misses), combo (reach xN),
##   mood (land with mood under n%), seated (whole crew in jump seats for landing),
##   no_fire, loo_wait (nobody waits more than n s in the loo queue), vip (serve n VIPs),
##   vip_streak (n VIPs in a row), type (serve n of request type t), no_spill, no_slip,
##   on_time (push back before the departure slot), captain (n captain's coffees),
##   fast (n lightning-fast serves), no_flung.

const HAND := {
	"ams_lhr": [{"kind": "served", "n": 10}, {"kind": "no_miss"}, {"kind": "seated"}],
	"ams_bcn": [{"kind": "no_fire"}, {"kind": "combo", "n": 4}, {"kind": "loo_wait", "n": 20}],
	"lhr_nce": [{"kind": "vip", "n": 6}, {"kind": "type", "t": "ring", "n": 1}, {"kind": "mood", "n": 25}],
	"bcn_jfk": [{"kind": "no_spill"}, {"kind": "type", "t": "baby", "n": 3}, {"kind": "combo", "n": 5}],
	"jfk_mia": [{"kind": "type", "t": "dog", "n": 1}, {"kind": "on_time"}, {"kind": "served", "n": 25}],
	"mia_sxm": [{"kind": "type", "t": "chicken", "n": 1}, {"kind": "no_slip"}, {"kind": "mood", "n": 40}],
	"mia_las": [{"kind": "type", "t": "doctor", "n": 1}, {"kind": "vip_streak", "n": 5}, {"kind": "combo", "n": 6}],
	"osl_tos": [{"kind": "no_slip"}, {"kind": "loo_wait", "n": 20}, {"kind": "captain", "n": 1}],
	"ams_nrt": [{"kind": "combo", "n": 8}, {"kind": "max_miss", "n": 2}, {"kind": "mood", "n": 25}],
}

## Kinds that can complete mid-flight (get a toast); the rest are judged at the end.
const LIVE := ["served", "combo", "vip", "vip_streak", "type", "on_time", "captain", "fast"]
## Counted challenges scale with crew size (more crew, more requests).
const SCALED := ["served", "vip", "fast"]

## Display templates (translated in text()).
# i18n-const: TYPE_NAMES
const TYPE_NAMES := {
	"ring": "Serve bubbly to the proposal", "dog": "Return the escaped dog", "chicken": "Return the loose chicken",
	"doctor": "Get the doctor to the patient", "baby": "Soothe %d crying babies", "meal": "Serve %d hot meals",
	"coffee": "Serve %d coffees", "blanket": "Hand out %d blankets", "wine": "Pour %d glasses of wine",
	"trash": "Collect %d bags of trash", "screen": "Fix %d screens",
}
const TYPE_ICONS := {"ring": "ring", "dog": "dog", "chicken": "chicken", "doctor": "doctor", "baby": "baby",
	"meal": "meal", "coffee": "coffee", "blanket": "blanket", "wine": "wine", "trash": "trash", "screen": "screen"}


## The three challenges of a level (hand-written or generated), with ids filled in.
static func for_level(lvl: Dictionary) -> Array:
	var id: String = lvl.get("id", "")
	var list: Array = HAND.get(id, [])
	if list.is_empty():
		list = generate(lvl)
	var out: Array = []
	for c in list:
		var d: Dictionary = c.duplicate()
		d["id"] = cid(d)
		out.append(d)
	return out


## Stable id used to persist completion, e.g. "combo_4", "type_ring_1".
static func cid(c: Dictionary) -> String:
	var s: String = c.kind
	if c.has("t"):
		s += "_" + str(c.t)
	if c.has("n"):
		s += "_" + str(c.n)
	return s


## Three sensible challenges from what a level contains (deterministic per level id).
static func generate(lvl: Dictionary) -> Array:
	var pool: Array = []
	var big: Array = lvl.get("big", []).map(func(b): return b[1] if b is Array and b.size() > 1 else "")
	var small: Array = lvl.get("small", [])
	var mods: Array = lvl.get("mods", [])
	var idx := 0
	for i in Game.LEVELS.size():
		if Game.LEVELS[i].get("id", "") == lvl.get("id", ""):
			idx = i
	# event goals first: they're the most fun
	for pair in [["pet", "dog"], ["chicken", "chicken"], ["doctor", "doctor"]]:
		if big.has(pair[0]):
			pool.append({"kind": "type", "t": pair[1], "n": 1})
	if small.has("proposal"):
		pool.append({"kind": "type", "t": "ring", "n": 1})
	if mods.has("vip") or mods.has("vip_all"):
		pool.append({"kind": "vip_streak", "n": 4} if mods.has("vip_all") else {"kind": "vip", "n": 5})
	if not lvl.get("turbulence", []).is_empty():
		pool.append({"kind": "no_spill"})
	if lvl.get("meals", false):
		pool.append({"kind": "no_fire"})
	if lvl.get("dirty_loos", false):
		pool.append({"kind": "loo_wait", "n": 20})
	if int(lvl.get("babies", 0)) > 0:
		pool.append({"kind": "type", "t": "baby", "n": 2})
	if small.has("coffee"):
		pool.append({"kind": "captain", "n": 1})
	var combo_n := clampi(4 + idx / 2, 4, 8)
	pool.append({"kind": "combo", "n": combo_n})
	pool.append({"kind": "mood", "n": 30})
	pool.append({"kind": "on_time"})
	pool.append({"kind": "seated"})
	pool.append({"kind": "fast", "n": 8})
	# deterministic shuffle by level id, then one per kind
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(lvl.get("id", "x")))
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var out: Array = []
	var kinds := {}
	for c in pool:
		if out.size() >= 3:
			break
		if kinds.has(c.kind):
			continue
		kinds[c.kind] = true
		out.append(c)
	return out


## Goal count for this crew size.
static func goal(c: Dictionary, crew := -1) -> int:
	var n: int = int(c.get("n", 1))
	if crew < 0:
		crew = maxi(1, Game.players.size())
	if SCALED.has(c.kind):
		n = int(round(n * (1.0 + 0.35 * (clampi(crew, 1, 4) - 1))))
	return n


## Display text of a challenge (translated).
static func text(c: Dictionary, crew := -1) -> String:
	var n := goal(c, crew)
	match c.kind:
		"served": return I18n.t("Serve %d requests") % n
		"no_miss": return I18n.t("Don't miss a single request")
		"max_miss": return I18n.t("Miss no more than %d requests") % n
		"combo": return I18n.t("Reach a x%d combo") % n
		"mood": return I18n.t("Land with the cabin mood under %d%%") % n
		"seated": return I18n.t("Whole crew in jump seats for landing")
		"no_fire": return I18n.t("Never burn a meal")
		"loo_wait": return I18n.t("Nobody waits %d s for the loo") % n
		"vip": return I18n.t("Serve %d VIPs") % n
		"vip_streak": return I18n.t("Serve %d VIPs in a row") % n
		"type":
			var t: String = str(c.get("t", ""))
			if not TYPE_NAMES.has(t):
				return "Serve %d %s" % [n, t]
			var s: String = I18n.t(TYPE_NAMES[t])
			return s % n if s.contains("%d") else s
		"no_spill": return I18n.t("Don't spill a single drink")
		"no_slip": return I18n.t("Nobody slips or trips")
		"on_time": return I18n.t("Push back on time")
		"captain": return I18n.t("Bring the captain his coffee") if n <= 1 else I18n.t("Bring the captain %d coffees") % n
		"fast": return I18n.t("Serve %d requests lightning fast") % n
		"no_flung": return I18n.t("Nobody gets flung down the aisle")
	return str(c.kind)


static func icon(c: Dictionary) -> String:
	match c.kind:
		"served", "fast": return "heart"
		"no_miss", "max_miss": return "check"
		"combo": return "fire"
		"mood": return "heart"
		"seated", "no_flung": return "seat"
		"no_fire": return "meal"
		"loo_wait": return "toilet"
		"vip", "vip_streak": return "crown"
		"type": return TYPE_ICONS.get(c.get("t", ""), "star")
		"no_spill": return "water"
		"no_slip": return "clean"
		"on_time": return "plane"
		"captain": return "captain"
	return "star"

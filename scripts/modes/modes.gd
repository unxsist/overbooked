class_name Modes
extends RefCounted
## Endless Shift + Daily Flight: level generation from the campaign building
## blocks, launching, and the local leaderboards (user://overbooked_scores.json).
##
## A mode flight is a normal Flight running from `Game.custom_level`; the level
## dict carries "mode" ("endless" / "daily"). When the flight announces itself on
## `Game.flight_started`, a director node is attached (EndlessDirector or
## DailyDirector) which drives the mode and records the score when it ends.

const SCORES_PATH := "user://overbooked_scores.json"
const BOARD_SIZE := 10

## Daily twists: id -> [icon, title, description] (title/description translated at display)
# i18n-const: TWISTS
const TWISTS := {
	"vip_all": ["crown", "VIP charter", "Everyone on board is a VIP: double tips, zero patience."],
	"loo_rush": ["toilet", "Loo rush", "Everyone needs the loo. Twice. Keep the lavatories clean!"],
	"babies": ["baby", "Nursery flight", "Babies. So many babies."],
	"bumpy": ["storm", "Bumpy ride", "Turbulence all flight long. Hold on to those drinks."],
	"party": ["ball", "Party plane", "Beach balls, runaway kids and a thirsty wine guy."],
	"rush": ["fire", "Rush hour", "More requests at once, and they keep coming faster."],
	"zoo": ["dog", "Animal farm", "A dog AND a chicken got loose. Somebody grab them!"],
	"short_fuse": ["angry", "Short fuses", "Everyone is grumpy today: much less patience."],
	"big_night": ["doctor", "Triple trouble", "Three big events on one flight."],
	"ski": ["ski", "Ski trip", "Everyone brought giant ski bags. Plan those bins!"],
}

## Planes that work for the endless cabin (the private jet is too small to keep busy).
const ENDLESS_PLANES := ["a320", "a321", "a320biz", "regional", "prop"]
const DAILY_PLANES := ["a320", "a320", "a321", "a320biz", "regional", "prop", "bizjet"]
const SMALL_KINDS := ["coffee", "recline", "kid", "wine", "snore", "proposal", "bins"]
## Month / weekday names are translation keys ("May||short" = the abbreviated month).
# i18n-const: MONTHS, MONTHS_LONG, WEEKDAYS, TITLE_ADJ, TITLE_ADJ_NIGHT, TITLE_NOUN
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May||short", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const MONTHS_LONG := ["January", "February", "March", "April", "May", "June", "July", "August",
	"September", "October", "November", "December"]
const WEEKDAYS := ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
## Daily flight names: "The <adj> <noun>".
const TITLE_ADJ := ["Morning", "Midnight", "Golden", "Lazy", "Wild", "Rusty", "Lucky", "Sleepy", "Rowdy", "Silver"]
const TITLE_ADJ_NIGHT := ["Midnight", "Red-Eye", "Moonlight", "Sleepy", "Starlight"]
const TITLE_NOUN := ["Express", "Hopper", "Shuttle", "Clipper", "Special", "Connection", "Cruiser", "Run", "Flyer", "Comet"]

static var _data := {}
static var _loaded := false
static var _hooked := false


# ------------------------------------------------------------------ launching

## Hook the flight bus once, so mode flights get their director.
static func hook() -> void:
	if _hooked:
		return
	_hooked = true
	Game.flight_started.connect(func(f: Node): Modes._on_flight_started(f))


static func _on_flight_started(f: Node) -> void:
	var lvl: Dictionary = f.lvl
	match str(lvl.get("mode", "")):
		"endless":
			var d := EndlessDirector.new()
			f.add_child(d)
			d.setup(f)
		"daily":
			var d2 := DailyDirector.new()
			f.add_child(d2)
			d2.setup(f)


## Prepare Game for an endless shift (call before goto("flight")).
static func prepare_endless() -> void:
	hook()
	Game.custom_level = endless_level()
	Game.last_result = {}


## Prepare Game for today's daily flight (call before goto("flight")).
static func prepare_daily(day := "") -> void:
	hook()
	if day == "":
		day = today()
	Game.custom_level = daily_level(day)
	Game.last_result = {}
	# same manifest shuffle for everyone on this day (as far as the frame timing allows)
	seed(_day_seed(day))


static func prepare(mode: String) -> void:
	if mode == "daily":
		prepare_daily()
	else:
		prepare_endless()


# ------------------------------------------------------------------ dates

static func today() -> String:
	return Time.get_date_string_from_system()


## "Monday 12 October"
static func long_date(day: String) -> String:
	var parts := day.split("-")
	if parts.size() < 3:
		return day
	var unix := Time.get_unix_time_from_datetime_string(day + "T12:00:00")
	var wd: int = Time.get_datetime_dict_from_unix_time(int(unix)).weekday
	return I18n.t("{weekday} {day} {month}").format({"weekday": I18n.t(WEEKDAYS[wd]), "day": int(parts[2]),
		"month": I18n.t(MONTHS_LONG[clampi(int(parts[1]) - 1, 0, 11)])})


## "12 Oct"
static func short_date(day: String) -> String:
	var parts := day.split("-")
	if parts.size() < 3:
		return day
	return I18n.t("{day} {month}").format({"day": int(parts[2]), "month": I18n.t(MONTHS[clampi(int(parts[1]) - 1, 0, 11)])})


## Seconds until the next local midnight (the next daily flight).
static func seconds_to_next_daily() -> int:
	var t := Time.get_time_dict_from_system()
	return 86400 - (int(t.hour) * 3600 + int(t.minute) * 60 + int(t.second))


static func fmt_clock(sec: float) -> String:
	var s := int(maxf(0.0, sec))
	return "%d:%02d" % [s / 60, s % 60]


static func fmt_hms(sec: int) -> String:
	sec = maxi(0, sec)
	return "%02d:%02d:%02d" % [sec / 3600, (sec / 60) % 60, sec % 60]


static func _day_seed(day: String) -> int:
	return absi(("overbooked-daily-" + day).hash())


# ------------------------------------------------------------------ level generation

## Season-2 event kinds that can join any flight's mix (big events run by the
## flight's MechDirector modules). Only kinds whose module actually exists are used.
const S2_BIG := ["unruly", "pilot"]


static func s2_kinds(wanted: Array) -> Array:
	var mods := {}
	for c in ProjectSettings.get_global_class_list():
		if str(c.get("class", "")) == "MechDirector":
			var scr: Variant = load(str(c.path))
			if scr is Script:
				mods = (scr as Script).get_script_constant_map().get("MODULES", {})
	var out: Array = []
	for k in wanted:
		if mods.has(k) and ResourceLoader.exists(str(mods[k])):
			out.append(k)
	return out


static func _pick(rng: RandomNumberGenerator, list: Array) -> Variant:
	return list[rng.randi() % list.size()]


static func _shuffled(rng: RandomNumberGenerator, list: Array) -> Array:
	var out := list.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp: Variant = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


static func _theme_for(code: String) -> String:
	if code in ["OSL", "TOS"]:
		return "winter"
	if code in ["MIA", "SXM"]:
		return "tropical"
	return "city"


static func _weather_for(rng: RandomNumberGenerator, theme: String, time: String) -> String:
	match theme:
		"winter":
			return "snow" if rng.randf() < 0.6 else "clear"
		"tropical":
			return "rain" if rng.randf() < 0.45 else "clear"
	var r := rng.randf()
	if r < 0.55:
		return "clear"
	if r < 0.8 or time == "day":
		return "rain"
	return "storm"


static func _music_for(plane: String, theme: String, time: String, mods: Array) -> String:
	if mods.has("party"):
		return "flight_party"
	if plane == "bizjet":
		return "flight_lounge"
	if theme == "winter":
		return "flight_arctic"
	if time == "night":
		return "flight_night"
	if theme == "tropical":
		return "flight_tropical"
	if time == "sunset":
		return "flight_riviera"
	return "flight"


static func _route(rng: RandomNumberGenerator) -> Array:
	var codes: Array = Game.AIRPORTS.keys()
	var a: String = _pick(rng, codes)
	var b: String = a
	while b == a:
		b = _pick(rng, codes)
	return [a, b]


## A fresh endless shift: random plane & conditions. The EndlessDirector ramps it up in waves.
static func endless_level(rng_seed := -1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	if rng_seed >= 0:
		rng.seed = rng_seed
	else:
		rng.randomize()
	var plane: String = _pick(rng, ENDLESS_PLANES)
	var route := _route(rng)
	var time: String = _pick(rng, ["day", "day", "sunset", "night"])
	var theme := _theme_for(route[1])
	var weather := _weather_for(rng, theme, time)
	var mods: Array = []
	if plane == "a320biz":
		mods.append("vip")
	if plane == "prop":
		mods.append("tilt")
	# i18n-keys: title, blurb
	return {
		"id": "endless", "mode": "endless", "title": "Endless Shift", "from": route[0], "to": route[1],
		"plane": plane, "time": time, "theme": theme, "weather": weather,
		"load": 0.85, "boarding_interval": 1.0, "bag_chance": 0.6,
		"cruise_time": 1.0e9, "meals": true, "turbulence": [],
		"babies": rng.randi_range(1, 2), "max_requests": 3, "request_interval": [5.0, 8.0], "toilet_interval": [14.0, 20.0],
		"menu": ["water", "coffee", "snack", "call", "trash"], "dirty_loos": true,
		"stars": [99999999, 99999999, 99999999], "big": s2_kinds(S2_BIG).map(func(k): return [99.0, k]), "small": [],
		"new": [], "music": _music_for(plane, theme, time, mods), "mods": mods,
		"blurb": "One shift that never lands. Every wave brings more requests, less patience and new trouble.",
	}


## Today's daily flight, generated deterministically from the date.
static func daily_level(day: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = _day_seed(day)
	var plane: String = _pick(rng, DAILY_PLANES)
	var route := _route(rng)
	var time: String = _pick(rng, ["day", "day", "sunset", "night"])
	var theme := _theme_for(route[1])
	var weather := _weather_for(rng, theme, time)
	var cruise := float(rng.randi_range(20, 28) * 5)  # 100..140 s
	var lvl := {
		"id": "daily_" + day, "mode": "daily", "day": day, "from": route[0], "to": route[1],
		"plane": plane, "time": time, "theme": theme, "weather": weather,
		"load": snappedf(rng.randf_range(0.6, 0.74), 0.01), "boarding_interval": snappedf(rng.randf_range(1.2, 1.6), 0.05),
		"bag_chance": snappedf(rng.randf_range(0.7, 0.85), 0.05),
		"cruise_time": cruise, "meals": true, "turbulence": [],
		"babies": rng.randi_range(0, 2), "max_requests": rng.randi_range(4, 5),
		"request_interval": [snappedf(rng.randf_range(2.8, 3.3), 0.1), snappedf(rng.randf_range(4.6, 5.2), 0.1)],
		"toilet_interval": [snappedf(rng.randf_range(7.0, 9.0), 0.5), snappedf(rng.randf_range(10.5, 13.0), 0.5)],
		"dirty_loos": true, "big": [], "small": [], "new": [], "mods": [],
	}
	if plane == "bizjet":
		lvl["load"] = 1.0
		lvl["babies"] = 0
		lvl["boarding_interval"] = 2.2
	if plane == "a320biz":
		lvl.mods.append("vip")
	if plane == "prop":
		lvl.mods.append("tilt")
	if theme == "winter" and rng.randf() < 0.5:
		lvl.mods.append("ski_bags")
	if weather == "storm":
		lvl["turbulence"] = [snappedf(cruise * 0.3, 1.0), snappedf(cruise * 0.7, 1.0)]
	elif rng.randf() < 0.5:
		lvl["turbulence"] = [snappedf(cruise * rng.randf_range(0.35, 0.6), 1.0)]
	# events: a handful of small ones and one or two big ones
	var small: Array = ["coffee"]
	for k in _shuffled(rng, SMALL_KINDS.filter(func(x): return x != "coffee")).slice(0, rng.randi_range(3, 4)):
		small.append(k)
	lvl["small"] = small
	var bigs: Array = ["doctor", "wifi", "pet", "chicken"]
	bigs.append_array(s2_kinds(S2_BIG))
	if time == "night":
		bigs.append("aurora")
	bigs = _shuffled(rng, bigs)
	var n_big := 1 if rng.randf() < 0.5 else 2
	if n_big == 1:
		lvl["big"] = [[snappedf(rng.randf_range(0.4, 0.6), 0.05), bigs[0]]]
	else:
		lvl["big"] = [[snappedf(rng.randf_range(0.25, 0.35), 0.05), bigs[0]], [snappedf(rng.randf_range(0.62, 0.72), 0.05), bigs[1]]]
	# the day's twists
	var pool: Array = TWISTS.keys()
	if plane == "bizjet":
		pool.erase("babies")
		pool.erase("vip_all")
	if lvl.mods.has("ski_bags"):
		pool.erase("ski")
	var twists: Array = _shuffled(rng, pool).slice(0, 1 if rng.randf() < 0.45 else 2)
	if twists.has("bumpy") and twists.has("loo_rush"):
		twists.erase("loo_rush")  # nobody can get up in turbulence anyway
	for tw in twists:
		_apply_twist(lvl, tw, rng)
	lvl["twists"] = twists
	lvl["music"] = _music_for(plane, theme, time, lvl.mods)
	# targets: roughly campaign-like tips per second of cruise, a bit more for the busier twists
	var k := 1.0 + 0.08 * twists.size()
	lvl["stars"] = [int(cruise * 3.1 * k), int(cruise * 5.0 * k), int(cruise * 6.9 * k)]
	var adj: Array = TITLE_ADJ_NIGHT if time == "night" else TITLE_ADJ
	# generated text: translated here (the same picks in every language, only the words differ)
	var a: String = _pick(rng, adj)
	var nn: String = _pick(rng, TITLE_NOUN)
	lvl["title"] = I18n.t("The {adj} {noun}").format({"adj": I18n.t(a), "noun": I18n.t(nn)})
	var blurb := I18n.t("Today's route, the same for every crew.")
	for tw in twists:
		blurb += " " + I18n.t(str(TWISTS[tw][2]))
	lvl["blurb"] = blurb
	return lvl


static func _apply_twist(lvl: Dictionary, tw: String, rng: RandomNumberGenerator) -> void:
	match tw:
		"vip_all":
			lvl.mods.erase("vip")
			lvl.mods.append("vip_all")
		"loo_rush":
			lvl["toilet_interval"] = [3.5, 6.0]
		"babies":
			lvl["babies"] = 6
			lvl["bag_chance"] = minf(lvl.bag_chance, 0.7)
		"bumpy":
			var cr: float = lvl.cruise_time
			var turb: Array = []
			var t := 12.0
			while t < cr - 12.0:
				turb.append(t)
				t += 24.0
			lvl["turbulence"] = turb
		"party":
			if not lvl.mods.has("party"):
				lvl.mods.append("party")
			for k in ["kid", "wine", "proposal"]:
				if not lvl.small.has(k):
					lvl.small.append(k)
		"rush":
			lvl["max_requests"] += 2
			lvl["request_interval"] = [snappedf(lvl.request_interval[0] * 0.7, 0.1), snappedf(lvl.request_interval[1] * 0.7, 0.1)]
		"zoo":
			lvl["big"] = [[0.3, "pet"], [0.7, "chicken"]]
		"short_fuse":
			lvl["patience"] = 0.78
		"big_night":
			var kinds: Array = _shuffled(rng, ["doctor", "wifi", "pet", "chicken"])
			lvl["big"] = [[0.2, kinds[0]], [0.5, kinds[1]], [0.78, kinds[2]]]
		"ski":
			lvl.mods.append("ski_bags")
			lvl["bag_chance"] = 0.95


# ------------------------------------------------------------------ scores

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_data = {"endless": [], "daily": {}}
	if not FileAccess.file_exists(SCORES_PATH):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SCORES_PATH))
	if d is Dictionary:
		if d.get("endless") is Array:
			_data.endless = d.endless
		if d.get("daily") is Dictionary:
			_data.daily = d.daily


static func _save() -> void:
	var f := FileAccess.open(SCORES_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_data, "\t"))


static func _sorted(list: Array) -> Array:
	var out := list.duplicate()
	out.sort_custom(func(a, b): return int(a.get("score", 0)) > int(b.get("score", 0)))
	return out


static func endless_board() -> Array:
	_load()
	return _sorted(_data.endless).slice(0, BOARD_SIZE)


## All-time daily board: each day's best run.
static func daily_board() -> Array:
	_load()
	var out: Array = []
	for day in _data.daily:
		var b: Variant = _data.daily[day].get("best")
		if b is Dictionary:
			out.append(b)
	return _sorted(out).slice(0, BOARD_SIZE)


static func board(mode: String) -> Array:
	return daily_board() if mode == "daily" else endless_board()


## {attempts, best (Dictionary or null)} for one day.
static func daily_record(day := "") -> Dictionary:
	_load()
	if day == "":
		day = today()
	var d: Variant = _data.daily.get(day)
	if d is Dictionary:
		return d
	return {"attempts": 0, "best": null}


static func best(mode: String) -> Dictionary:
	var b := board(mode)
	return b[0] if not b.is_empty() else {}


## The crew that's flying right now: [[name, color index], ...]
static func crew() -> Array:
	var out: Array = []
	for p in Game.players:
		var c := int(p.get("color", 0))
		out.append([Game.PLAYER_NAMES[c % Game.PLAYER_NAMES.size()], c])
	if out.is_empty():
		out.append([Game.PLAYER_NAMES[0], 0])
	return out


static func _rank_of(list: Array, ts: float) -> int:
	for i in list.size():
		if absf(float(list[i].get("ts", -1.0)) - ts) < 0.001:
			return i + 1
	return 0


## Store a finished run and return {rank, new_record, prev_best, board} (rank 0 = not on the board).
static func record(mode: String, entry: Dictionary) -> Dictionary:
	_load()
	entry["ts"] = Time.get_unix_time_from_system()
	entry["date"] = today()
	entry["crew"] = crew()
	entry["size"] = entry.crew.size()
	var prev := best(mode)
	var prev_score := int(prev.get("score", -1))
	var out := {}
	if mode == "daily":
		var day: String = entry.get("day", today())
		var rec := daily_record(day).duplicate(true)
		rec["attempts"] = int(rec.get("attempts", 0)) + 1
		var old: Variant = rec.get("best")
		out["day_prev"] = int(old.score) if old is Dictionary else -1
		out["day_best"] = old == null or not (old is Dictionary) or int(entry.score) > int(old.score)
		if out.day_best:
			rec["best"] = entry
		out["attempts"] = rec.attempts
		_data.daily[day] = rec
	else:
		_data.endless.append(entry)
		_data.endless = _sorted(_data.endless).slice(0, 50)
	_save()
	var b := board(mode)
	out["rank"] = _rank_of(b, entry.ts)
	if mode == "daily":
		var day_best: Variant = daily_record(str(entry.get("day", today()))).get("best")
		out["day_rank"] = _rank_of(b, float(day_best.ts)) if day_best is Dictionary else 0
	out["prev_best"] = prev_score
	out["new_record"] = int(entry.score) > prev_score and prev_score >= 0
	out["first"] = prev_score < 0
	out["board"] = b
	out["ts"] = entry.ts
	return out


## Dev helper: forget all mode scores (not used by the game itself).
static func reset_scores() -> void:
	_data = {"endless": [], "daily": {}}
	_loaded = true
	_save()

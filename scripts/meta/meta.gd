extends Node
## Autoload "Meta": the persistent meta-progression profile.
##  - Air Miles (currency) earned after every flight (campaign, endless, daily),
##  - airline level (from lifetime miles), lifetime stats,
##  - Crew Locker cosmetics (owned + equipped per crew colour / airline-wide),
##  - Hangar upgrades (tiers), achievements, per-flight challenge completion.
## Stored as the "meta" key of Game's save file (Game.meta is this same dictionary).
## Test runs (--bot, --test-flight, --meta-demo...) work on a copy and never persist.
##
## Hooks: on Game.flight_started a FlightTracker is added to the flight; when the
## flight emits `finished`, award() turns the result into miles/stats/achievements and
## stores the breakdown in Game.last_result.meta (shown by MetaRewards on the results
## screen). Screens that show results without a Flight can call Meta.award(result).

signal changed
signal achievement_unlocked(id: String)

const DEFAULT := {
	"miles": 0, "lifetime": 0, "stats": {}, "owned": {}, "equip": {}, "upgrades": {}, "ach": {},
	"challenges": {}, "daily_claimed": "", "welcome": false, "seen": {},
}

var data := {}
var test_mode := false
var toasts: MetaToasts
var tracker: FlightTracker
var _prev_best := -1   # best stars on this level before the current flight (-1 unknown)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	for a in ["--bot", "--test-flight", "--meta-demo", "--video", "--ai-flight", "--showcase", "--scene-shot", "--night-probe"]:
		if args.has(a):
			test_mode = true
	_load()
	toasts = MetaToasts.new()
	add_child(toasts)
	Game.flight_started.connect(_on_flight_started)
	if args.has("--meta-demo"):
		_demo()
	else:
		_welcome()
		if not check_achievements().is_empty():
			save()  # otherwise the same unlock would toast again on every launch
	for a in args:
		if a.begins_with("--meta-shot="):
			_dev_shots(a.get_slice("=", 1), args)


# ------------------------------------------------------------------ storage

func _load() -> void:
	var src = Game.get("meta")
	var d: Dictionary = src if src is Dictionary else {}
	if test_mode:
		d = d.duplicate(true)
	for k in DEFAULT:
		if not d.has(k) or typeof(d[k]) != typeof(DEFAULT[k]):
			# JSON may turn ints into floats; keep numbers, replace anything else
			if d.has(k) and DEFAULT[k] is int and d[k] is float:
				d[k] = int(d[k])
			else:
				d[k] = DEFAULT[k].duplicate(true) if DEFAULT[k] is Dictionary else DEFAULT[k]
	for k in d.stats:
		if k != "playtime":
			d.stats[k] = int(d.stats[k])
	for k in d.upgrades:
		d.upgrades[k] = int(d.upgrades[k])
	data = d
	if not test_mode and src is Dictionary:
		Game.set("meta", data)
	elif not test_mode:
		Game.set("meta", data)


func save() -> void:
	changed.emit()
	if not test_mode:
		Game.save_progress()


## Players who already had campaign progress before Air Miles existed get back pay.
func _welcome() -> void:
	if data.welcome:
		return
	data.welcome = true
	var stars := Game.total_stars()
	if stars > 0:
		var bonus := stars * MetaCatalog.MILES_NEW_STAR
		_add_miles(bonus)
		var t := get_tree().create_timer(1.6)
		t.timeout.connect(func(): toasts.push(tr("WELCOME TO AIR MILES"), I18n.tn("Back pay for your %d star", "Back pay for your %d stars", stars) % stars, "coin", "+%s" % MetaCatalog.fmt(bonus), "gold"))
	save()


# ------------------------------------------------------------------ miles & level

func miles() -> int:
	return int(data.miles)


func lifetime() -> int:
	return int(data.lifetime)


func _add_miles(n: int) -> void:
	data.miles = int(data.miles) + n
	data.lifetime = int(data.lifetime) + n
	data.stats["miles_earned"] = int(data.stats.get("miles_earned", 0)) + n


func airline_level() -> int:
	return MetaCatalog.level_for(lifetime())


## [level, fraction to next, miles into level, miles needed for next] (max level: frac 1).
static func level_info(life: int) -> Array:
	var lv := MetaCatalog.level_for(life)
	var L: Array = MetaCatalog.LEVELS
	if lv >= L.size():
		return [lv, 1.0, 0, 0]
	var a: int = L[lv - 1]
	var b: int = L[lv]
	return [lv, clampf(float(life - a) / float(b - a), 0.0, 1.0), life - a, b - a]


## The airline's name: from the equipped livery.
func airline_name() -> String:
	var it := MetaCatalog.item(equipped("livery"))
	return str(it.get("airline", "OVERBOOKED"))


# ------------------------------------------------------------------ stats

func stat(k: String) -> float:
	return float(data.stats.get(k, 0))


func _bump(k: String, n: Variant) -> void:
	if k == "playtime":
		data.stats[k] = float(data.stats.get(k, 0.0)) + float(n)
	else:
		data.stats[k] = int(data.stats.get(k, 0)) + int(n)


func _max_stat(k: String, v: int) -> void:
	data.stats[k] = maxi(int(data.stats.get(k, 0)), v)


# ------------------------------------------------------------------ cosmetics

func owns(id: String) -> bool:
	var it := MetaCatalog.item(id)
	if it.is_empty():
		return false
	if it.rarity == "default":
		return true
	if it.has("ach") and has_ach(it.ach):
		return true
	return data.owned.has(id)


func owned_count() -> int:
	var n := 0
	for id in MetaCatalog.ITEMS:
		if MetaCatalog.ITEMS[id].rarity != "default" and owns(id):
			n += 1
	return n


## "owned" | "buy" | "poor" (can't afford) | "level" (airline level too low) | "ach" (achievement reward)
func item_state(id: String) -> String:
	if owns(id):
		return "owned"
	var it := MetaCatalog.item(id)
	if it.has("ach"):
		return "ach"
	if airline_level() < int(it.get("lvl", 1)):
		return "level"
	if miles() < int(it.price):
		return "poor"
	return "buy"


func buy(id: String) -> bool:
	if item_state(id) != "buy":
		return false
	data.miles = miles() - int(MetaCatalog.item(id).price)
	data.owned[id] = true
	check_achievements()
	save()
	return true


func _equip_key(slot: String, crew: int) -> String:
	return str(crew) if MetaCatalog.slot_def(slot).get("crew", false) else "airline"


## Equipped item id for a slot (crew colour index for crew slots).
func equipped(slot: String, crew := 0) -> String:
	var e: Dictionary = data.equip.get(_equip_key(slot, crew), {})
	var id: String = e.get(slot, "")
	if id == "" or not owns(id):
		return MetaCatalog.slot_def(slot).get("default", "")
	return id


func equip(slot: String, id: String, crew := 0) -> void:
	if not owns(id):
		return
	var k := _equip_key(slot, crew)
	if not data.equip.has(k):
		data.equip[k] = {}
	data.equip[k][slot] = id
	save()


# ------------------------------------------------------------------ upgrades

func upgrade_tier(id: String) -> int:
	return int(data.upgrades.get(id, 0))


func upgrade_value(id: String) -> float:
	var u := MetaCatalog.upgrade(id)
	var t := upgrade_tier(id)
	if u.is_empty() or t <= 0:
		return 0.0
	return float(u.tiers[mini(t, u.tiers.size()) - 1].v)


func total_upgrades() -> int:
	var n := 0
	for k in data.upgrades:
		n += int(data.upgrades[k])
	return n


## "max" | "buy" | "poor" | "level"
func upgrade_state(id: String) -> String:
	var u := MetaCatalog.upgrade(id)
	var t := upgrade_tier(id)
	if t >= u.tiers.size():
		return "max"
	if airline_level() < int(u.get("lvl", 1)):
		return "level"
	if miles() < int(u.tiers[t].price):
		return "poor"
	return "buy"


func buy_upgrade(id: String) -> bool:
	if upgrade_state(id) != "buy":
		return false
	var u := MetaCatalog.upgrade(id)
	var t := upgrade_tier(id)
	data.miles = miles() - int(u.tiers[t].price)
	data.upgrades[id] = t + 1
	check_achievements()
	save()
	return true


# ------------------------------------------------------------------ achievements & challenges

func has_ach(id: String) -> bool:
	return data.ach.has(id)


func challenge_done(level_id: String, cid: String) -> bool:
	return data.challenges.get(level_id, {}).has(cid)


## Completed challenges of a campaign level as [bool, bool, bool] (in display order).
func challenge_flags(lvl: Dictionary) -> Array:
	var out: Array = []
	for c in Challenges.for_level(lvl):
		out.append(challenge_done(lvl.id, c.id))
	return out


func challenges_completed() -> int:
	var n := 0
	for lvl in Game.LEVELS:
		for f in challenge_flags(lvl):
			if f:
				n += 1
	return n


func _special(id: String) -> bool:
	match id:
		"all_three":
			return Game.LEVELS.all(func(l): return int(Game.progress.get(l.id, 0)) >= 3)
		"all_challenges":
			return challenges_completed() >= Game.LEVELS.size() * 3
		"longhaul":
			return int(Game.progress.get("ams_nrt", 0)) >= 1
		"fashion":
			return owned_count() >= 10
		"fleet":
			return total_upgrades() >= 10
		"full_crew":
			return int(data.stats.get("full_crew", 0)) >= 1
	return false


## Unlock everything whose condition is met; returns the new ids. Rewards are paid at once.
## toast: show the unlock toasts now (otherwise the caller shows them later).
func check_achievements(toast := true) -> Array:
	var out: Array = []
	for _pass in 2:  # a reward can push "Mile High" over the line
		for a in MetaCatalog.ACHIEVEMENTS:
			if has_ach(a.id):
				continue
			var ok := false
			if a.has("stat"):
				ok = stat(a.stat) >= float(a.n)
			else:
				ok = _special(a.id)
			if ok:
				data.ach[a.id] = int(Time.get_unix_time_from_system())
				_add_miles(int(a.get("miles", 0)))
				out.append(a.id)
				achievement_unlocked.emit(a.id)
	if toast:
		for id in out:
			toast_achievement(id)
	return out


# ------------------------------------------------------------------ toasts

func toast_achievement(id: String) -> void:
	var a := MetaCatalog.achievement(id)
	var sub: String = tr(a.name)
	if a.has("item"):
		sub = tr("{achievement}  ·  Unlocked: {item}").format({"achievement": sub, "item": tr(str(MetaCatalog.item(a.item).get("name", "")))})
	toasts.push(tr("ACHIEVEMENT UNLOCKED"), sub, a.icon, "+%s" % MetaCatalog.fmt(int(a.get("miles", 0))), "gold")


func toast_challenge(c: Dictionary, crew: int, is_new: bool) -> void:
	toasts.push(tr("CHALLENGE COMPLETE"), Challenges.text(c, crew), Challenges.icon(c),
		"+%d" % MetaCatalog.MILES_CHALLENGE if is_new else "", "green")


# ------------------------------------------------------------------ flights

func _on_flight_started(f: Node) -> void:
	if f == null or not "lvl" in f or not f.has_signal("finished"):
		return
	tracker = FlightTracker.new()
	f.add_child(tracker)
	tracker.setup(f)
	_prev_best = int(Game.progress.get(str(f.lvl.get("id", "")), 0)) if Game.custom_level.is_empty() else -1
	f.finished.connect(func(r): _on_flight_finished(r), CONNECT_ONE_SHOT)


func _on_flight_finished(result: Dictionary) -> void:
	var res: Dictionary = Game.last_result if not Game.last_result.is_empty() else result
	if res.has("meta"):
		return
	var sm := {}
	if is_instance_valid(tracker):
		sm = tracker.summary(bool(res.get("failed", false)))
	award(res, sm)
	# achievement toasts: shown by MetaRewards when the results screen gets there;
	# if no results screen picks them up, show them anyway after a moment
	get_tree().create_timer(7.0).timeout.connect(func():
		var m: Dictionary = res.get("meta", {})
		if not m.get("toasted", false):
			m["toasted"] = true
			for id in m.get("achievements", []):
				toast_achievement(id))


## Turn a finished flight's result into Air Miles, stats, challenge completion and
## achievements. Stores the breakdown in result.meta and returns it. Safe to call
## once per result (later calls return the stored breakdown).
func award(res: Dictionary, sm := {}) -> Dictionary:
	if res.has("meta"):
		return res.meta
	var mode := str(res.get("mode", ""))
	if mode == "campaign":
		mode = ""
	if mode == "" and not Game.custom_level.is_empty():
		mode = str(Game.custom_level.get("mode", "custom"))
	# an endless shift always ends with the mood boiling over: that's not a diversion
	var failed := bool(res.get("failed", false)) and mode != "endless"
	var campaign := mode == ""
	var lid := str(res.get("level_id", ""))
	var tips := int(res.get("tips", 0))
	var stars := 0 if failed else int(res.get("stars", 0))
	var life_before := lifetime()
	var lines: Array = []   # [label (translated, display only), miles, icon]
	lines.append([tr("Diverted: consolation") if failed else tr("Tips earned"), int(round(tips * (MetaCatalog.MILES_DIVERTED_RATE if failed else 1.0))), "coin"])
	if stars > 0:
		lines.append([I18n.tn("%d star", "%d stars", stars) % stars, stars * MetaCatalog.MILES_PER_STAR, "star"])
	if campaign and not failed:
		var prev: int = _prev_best if _prev_best >= 0 else int(Game.progress.get(lid, 0))
		if res.get("first_clear", false):
			lines.append([tr("First clear!"), MetaCatalog.MILES_FIRST_CLEAR, "plane"])
		if stars > prev:
			lines.append([I18n.tn("New best: +%d star", "New best: +%d stars", stars - prev) % (stars - prev), (stars - prev) * MetaCatalog.MILES_NEW_STAR, "star"])
	# challenges
	var chs: Array = []
	var new_ch := 0
	if campaign and lid != "":
		chs = sm.get("challenges", [])
		if chs.is_empty():
			var lvl := {}
			for l in Game.LEVELS:
				if l.id == lid:
					lvl = l
			for c in Challenges.for_level(lvl):
				chs.append({"id": c.id, "text": Challenges.text(c), "icon": Challenges.icon(c), "done": false})
		for c in chs:
			c["was"] = challenge_done(lid, c.id)
			c["new"] = c.done and not c.was
			if c.new:
				new_ch += 1
				if not data.challenges.has(lid):
					data.challenges[lid] = {}
				data.challenges[lid][c.id] = true
		if new_ch > 0:
			lines.append([I18n.tn("Challenge completed", "Challenges completed", new_ch), new_ch * MetaCatalog.MILES_CHALLENGE, "check"])
	if mode == "endless" and int(res.get("wave", 0)) > 0:
		lines.append([tr("Reached wave %d") % int(res.wave), int(res.wave) * 40, "storm"])
	if mode == "daily" and not failed:
		var today := Time.get_date_string_from_system()
		if data.daily_claimed != today:
			data.daily_claimed = today
			lines.append([tr("Daily flight bonus"), MetaCatalog.MILES_DAILY, "sun"])
	var sub := 0
	for l in lines:
		sub += int(l[1])
	var ff := upgrade_value("frequent")
	if ff > 0.0 and sub > 0:
		lines.append([tr("Frequent Flyer +%d%%") % int(round(ff * 100)), int(round(sub * ff)), "coin"])
	var total := 0
	for l in lines:
		total += int(l[1])
	_add_miles(total)
	# lifetime stats
	var st: Dictionary = sm.get("stats", {})
	var ty: Dictionary = sm.get("types", {})
	_bump("flights", 1)
	_bump("diverted" if failed else "clears", 1)
	_bump("tips", tips)
	_bump("served", st.get("served", res.get("served", 0)))
	_bump("missed", st.get("missed", res.get("missed", 0)))
	for k in ["vip", "spills", "slips", "trips", "flung", "fires", "loos", "bags", "dashes", "captain", "trick"]:
		_bump(k, st.get(k, 0))
	_bump("playtime", st.get("playtime", 0.0))
	for pair in [["coffee", "coffee"], ["meal", "meals"], ["baby", "babies"], ["ring", "proposals"], ["dog", "dogs"],
			["chicken", "chickens"], ["doctor", "doctors"]]:
		_bump(pair[1], ty.get(pair[0], 0))
	_max_stat("max_combo", int(sm.get("max_combo", 0)))
	_bump("challenges", new_ch)
	if not failed:
		if int(res.get("missed", 0)) == 0 and int(res.get("served", 0)) > 0:
			_bump("perfect", 1)
		if stars >= 3:
			_bump("stars3", 1)
		if sm.get("landing_clean", false):
			_bump("landings_seated", 1)
		if float(res.get("anger", 100.0)) < 15.0:
			_bump("blissful", 1)
		if Game.players.size() >= 4:
			_bump("full_crew", 1)
	if mode == "endless":
		_bump("endless", 1)
	elif mode == "daily":
		_bump("daily", 1)
	var achs := check_achievements(false)
	var ach_miles := 0
	for id in achs:
		ach_miles += int(MetaCatalog.achievement(id).get("miles", 0))
	_prev_best = -1
	var meta := {
		"miles": total + ach_miles, "flight_miles": total, "ach_miles": ach_miles, "lines": lines,
		"challenges": chs, "achievements": achs, "mode": mode,
		"life_before": life_before, "life_after": lifetime(), "balance": miles(),
		"level_before": MetaCatalog.level_for(life_before), "level_after": airline_level(),
	}
	res["meta"] = meta
	save()
	return meta


# ------------------------------------------------------------------ dev

## --meta-demo: a filled-in profile (in memory only) and a sample result, for screenshots.
func _demo() -> void:
	data.miles = 6420
	data.lifetime = 16850
	data.welcome = true
	for id in ["uni_sky", "uni_retro", "hat_cap", "hat_beanie", "hat_cowboy", "acc_shades", "neck_bowtie", "neck_lei", "trolley_picnic", "livery_tulip"]:
		data.owned[id] = true
	data.stats = {"flights": 23, "clears": 21, "diverted": 2, "tips": 11840, "served": 612, "missed": 41, "vip": 37,
		"coffee": 88, "meals": 51, "babies": 9, "perfect": 3, "stars3": 6, "max_combo": 8, "challenges": 11,
		"bags": 140, "loos": 19, "captain": 7, "landings_seated": 9, "spills": 14, "slips": 3, "trips": 6,
		"flung": 2, "fires": 1, "dashes": 433, "playtime": 7420.0, "miles_earned": 16850, "proposals": 1, "dogs": 1}
	data.upgrades = {"sneakers": 2, "espresso": 1, "seats": 1, "mop": 3, "coffee_pot": 1, "oven": 3, "trolley": 2, "bins": 2}
	data.equip = {"0": {"outfit": "uni_retro", "hat": "hat_cowboy", "acc": "acc_shades", "neck": "neck_bowtie"},
		"1": {"outfit": "uni_sky", "hat": "hat_beanie", "neck": "neck_lei"}, "airline": {"livery": "livery_tulip", "trolley": "trolley_picnic"}}
	data.challenges = {"ams_lhr": {"served_10": true, "no_miss": true, "seated": true}, "ams_bcn": {"combo_4": true}}
	check_achievements(false)
	if Game.last_result.is_empty():
		var lvl: Dictionary = Game.LEVELS[2]
		Game.current_level = 2
		var chs: Array = []
		var flags := [true, true, false]
		var cl := Challenges.for_level(lvl)
		for i in cl.size():
			chs.append({"id": cl[i].id, "text": Challenges.text(cl[i]), "icon": Challenges.icon(cl[i]), "done": flags[i]})
		Game.last_result = {"failed": false, "tips": 612, "stars": 2, "thresholds": Game.star_thresholds(lvl, 1),
			"served": 38, "missed": 2, "anger": 22.0, "level_id": lvl.id, "first_clear": false, "new_best": true,
			"breakdown": [["Service tips", 300], ["VIP service", 150], ["Combo bonus", 62], ["Happy cabin bonus", 62], ["Crew seated for landing", 25]]}
		_prev_best = 1
		award(Game.last_result, {"challenges": chs, "stats": {"served": 38, "vip": 12}, "types": {"ring": 1}, "max_combo": 6})


## Dev: --meta-shot=<screen> --meta-out=<prefix> --at=2,5 renders a screen into a fixed
## 1920x1080 SubViewport (independent of the window size a tiling WM gives us), saves
## PNGs, then quits.
func _dev_shots(screen: String, args: PackedStringArray) -> void:
	var out := "video_tmp/meta/" + screen
	var times: PackedStringArray = ["3"]
	for a in args:
		if a.begins_with("--meta-out="):
			out = a.get_slice("=", 1)
		elif a.begins_with("--at="):
			times = a.get_slice("=", 1).split(",")
	await get_tree().create_timer(0.3).timeout
	var main := get_tree().root.get_node_or_null("Main")
	if main == null:
		return
	main._show(screen)
	var sv := SubViewport.new()
	sv.size = Vector2i(1920, 1080)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var cur: Node = main.current
	main.remove_child(cur)
	sv.add_child(cur)
	remove_child(toasts)
	sv.add_child(toasts)
	if args.has("--meta-toast"):
		toast_achievement("combo8")
		toast_challenge({"kind": "combo", "n": 4}, 1, true)
	var el := 0.0
	for i in times.size():
		var at := float(times[i])
		await get_tree().create_timer(maxf(0.01, at - el)).timeout
		el = at
		await RenderingServer.frame_post_draw
		sv.get_texture().get_image().save_png("%s_%02d.png" % [out, i])
		print("meta shot ", out, " ", i)
	get_tree().quit()

extends Node
## Global game state: joined players, campaign data, settings and save progress.

const SAVE_PATH := "user://overbooked_save.json"

const PLAYER_COLORS := [
	Color("e8433f"), Color("3f8fe8"), Color("f2c230"), Color("4fc56a"),
]
# i18n-const: PLAYER_NAMES
const PLAYER_NAMES := ["Red", "Blue", "Gold", "Green"]

# Player-facing data below is translated at display time; tools/i18n.py harvests it:
# i18n-keys: name, region, title, blurb, rules
## Aircraft types. seat_w: seat width in metres. biz_rows: first N rows are wide
## 2-per-side business seats (only for 3-per-side cabins).
const PLANES := {
	"regional": {
		"name": "Puddle Jumper E-175", "seats_side": 2, "rows": 6, "exit_row": 3, "toilets": 1,
		"seat_w": 0.6, "livery": Color("2f7fd8"), "accent": Color("f2c230"),
	},
	"a320": {
		"name": "Overbooked A320neo", "seats_side": 3, "rows": 7, "exit_row": 4, "toilets": 2,
		"seat_w": 0.6, "livery": Color("e8433f"), "accent": Color("f2c230"),
	},
	"a320biz": {
		"name": "Overbooked A320 Club", "seats_side": 3, "rows": 7, "exit_row": 4, "toilets": 2,
		"seat_w": 0.6, "biz_rows": 2, "livery": Color("1f2a4d"), "accent": Color("d8b24a"),
	},
	"a321": {
		"name": "Sunwing A321 Party Bus", "seats_side": 3, "rows": 8, "exit_row": 4, "toilets": 2,
		"seat_w": 0.6, "livery": Color("13a6a0"), "accent": Color("ff7ab0"),
	},
	"bizjet": {
		"name": "Gulfstream G-Whiz", "seats_side": 1, "rows": 5, "exit_row": 3, "toilets": 1,
		"seat_w": 1.0, "livery": Color("1c1c22"), "accent": Color("d8b24a"),
	},
	"prop": {
		"name": "Coconut Air ATR-72", "seats_side": 2, "rows": 5, "exit_row": 3, "toilets": 1,
		"seat_w": 0.6, "livery": Color("f2a230"), "accent": Color("2fb3a8"),
	},
	# --- season 2 liveries (same cabin layouts; style = interior palette, airline = hull name)
	"a320_sakura": {
		"name": "Sakura Air A320neo", "seats_side": 3, "rows": 7, "exit_row": 4, "toilets": 2,
		"seat_w": 0.6, "livery": Color("d94f7c"), "accent": Color("ffd1e0"), "airline": "SAKURA AIR",
	},
	"a321_xlr": {
		"name": "Overbooked A321XLR", "seats_side": 3, "rows": 8, "exit_row": 4, "toilets": 2,
		"seat_w": 0.6, "livery": Color("1f6f8b"), "accent": Color("f2c230"), "airline": "OVERBOOKED",
	},
	"a320_kids": {
		"name": "Little Wings A320", "seats_side": 3, "rows": 7, "exit_row": 4, "toilets": 2,
		"seat_w": 0.6, "livery": Color("ffb02e"), "accent": Color("4fb3ff"), "style": "party", "airline": "LITTLE WINGS",
	},
	"royal": {
		"name": "Crown Air A320 Royal", "seats_side": 3, "rows": 7, "exit_row": 4, "toilets": 2,
		"seat_w": 0.6, "biz_rows": 3, "livery": Color("4a1f6a"), "accent": Color("d8b24a"), "style": "club", "airline": "CROWN AIR",
	},
	"a321_team": {
		"name": "Goal Air A321 Champions", "seats_side": 3, "rows": 8, "exit_row": 4, "toilets": 2,
		"seat_w": 0.6, "livery": Color("1f9e4a"), "accent": Color("f7d34a"), "style": "party", "airline": "GOAL AIR",
	},
}

## Airports shown on the route map: code -> [city, longitude, latitude]
# i18n-const: AIRPORTS
const AIRPORTS := {
	"AMS": ["Amsterdam", 4.76, 52.31], "LHR": ["London", -0.45, 51.47],
	"BCN": ["Barcelona", 2.08, 41.30], "NCE": ["Nice", 7.21, 43.66],
	"JFK": ["New York", -73.78, 40.64], "MIA": ["Miami", -80.29, 25.79],
	"SXM": ["St. Maarten", -63.11, 18.04], "LAS": ["Las Vegas", -115.15, 36.08],
	"OSL": ["Oslo", 11.10, 60.19], "TOS": ["Tromsø", 18.92, 69.68],
	"NRT": ["Tokyo", 140.39, 35.77],
	# season 2: around the world
	"ICN": ["Seoul", 126.45, 37.46], "HKG": ["Hong Kong", 113.91, 22.31],
	"SIN": ["Singapore", 103.99, 1.36], "SYD": ["Sydney", 151.18, -33.95],
	"AKL": ["Auckland", 174.79, -37.01], "DXB": ["Dubai", 55.36, 25.25],
	"MLE": ["Malé", 73.53, 4.19], "NBO": ["Nairobi", 36.93, -1.32],
	"CPT": ["Cape Town", 18.60, -33.97], "GRU": ["São Paulo", -46.47, -23.43],
}

## Campaign seasons (map tabs): [first level index, last level index].
const SEASONS := [
	{"name": "SEASON 1", "region": "Europe & the Americas", "levels": [0, 8]},
	{"name": "SEASON 2", "region": "Around the World", "levels": [9, 17]},
]

## Everything the campaign teaches, in roughly the order it's introduced.
## id -> [icon, title, how-to (GRAB / USE are swapped for the players' keys)]
# i18n-const: MECHANICS
const MECHANICS := {
	"serve": ["coffee", "Drinks & snacks", "Press GRAB at the galley to take water, coffee or popcorn, then press GRAB at the passenger's row to serve it."],
	"bags": ["bag", "Luggage", "A bag that won't fit blocks the aisle. Press GRAB to take it, then GRAB a bin with space."],
	"call": ["call", "Call bells", "Hold USE at the row to find out what they actually want."],
	"safety": ["belt", "Safety first", "Before takeoff: hold USE on the blue spots for the safety demo, and hold USE on rows with seatbelts, trays or phones."],
	"jumpseat": ["sit", "Crew, seats!", "For takeoff and landing, stand on a yellow jump seat or get flung down the aisle."],
	"meal": ["meal", "Hot burgers", "Take a cold tray from the meal cart, put it in the oven (press GRAB), and take it out before it burns!"],
	"trolley": ["trolley", "The trolley", "Press GRAB to push the trolley, hold USE at a row to serve straight from it. Careful: it blocks the whole aisle!"],
	"trash": ["trash", "Trash", "Press GRAB at the row to collect trash, then drop it in a trash bin or into the trolley."],
	"toilet": ["toilet", "Dirty loos", "After a few visits the loo gets dirty and the queue grows. Hold USE on it to clean."],
	"throw": ["coffee", "Throwing", "Tap USE while carrying something to throw it to a teammate, or to a passenger who wants it!"],
	"vip": ["crown", "VIPs", "Gold-star VIPs tip double, but have very little patience. Serve them first!"],
	"blanket": ["blanket", "Blankets", "Blankets are on the shelf in the galley. Press GRAB to take one and bring it over."],
	"wine": ["wine", "Wine & bubbly", "Hold USE at the water station to pour a glass. Too much wine and someone starts singing..."],
	"recline": ["fight", "Seat fights", "Recline wars and armrest battles: hold USE at the row to make peace."],
	"proposal": ["ring", "Proposals", "Someone's proposing! Bring them a glass of bubbly for a cabin-wide 'awww'."],
	"captain": ["captain", "Captain's coffee", "The captain wants coffee: brew one and bring it to the cockpit door."],
	"turbulence": ["fire", "Turbulence", "Everyone stumbles and drinks spill. Spills are slippery: hold USE on them to mop."],
	"baby": ["baby", "Crying babies", "A crying baby upsets the whole cabin. Hold USE at their row to soothe it."],
	"snore": ["sleep", "Snorers & chatterboxes", "They annoy everyone nearby. Hold USE at their row to nudge them."],
	"wifi": ["screen", "Screen outage", "Every screen dies at once. Hold USE on the cockpit door to reboot the system."],
	"party": ["beachball", "Beach balls", "Party plane! Press GRAB to catch the beach balls and bin them."],
	"kid": ["kid", "Runaway kids", "Dash and press GRAB to catch the kid, then GRAB their row to sit them back down."],
	"bins": ["bag", "Bursting bins", "Turbulence pops bins open and bags tumble into the aisle. Press GRAB to pick them up and stow them."],
	"pet": ["dog", "Escaped pets", "Dash and press GRAB to catch the animal, then bring it back to its owner's row."],
	"tilt": ["tilt", "Tilting floor", "The little prop plane leans in gusts and everyone slides. Hold your course!"],
	"chicken": ["chicken", "A chicken?!", "Somehow there's a chicken. Dash and press GRAB to catch it, then return it to its owner."],
	"doctor": ["doctor", "Medical emergency", "Press GRAB at the doctor's row (green cross) to escort them, then GRAB the patient's row. Then bring water."],
	"ski": ["ski", "Ski bags", "Ski bags take two bin slots. Plan your bins!"],
	"aurora": ["aurora", "Northern lights", "Everyone stands up to look. Hold USE on them to sit them back down."],
	# --- season 2
	"dutyfree": ["perfume", "Duty-free", "They want perfume, chocolate, shades or a plushie. GRAB it at the duty-free cart in the exit row (hold USE there to switch items), then GRAB their row."],
	"haggle": ["haggle", "Haggling", "After the sale, hold USE at their row and LET GO when your bar is in the gold zone. Too long and they walk away!"],
	"passport": ["passport", "Lost passports", "No passport, no flight! Find it (it glints: galley floor or by a seat), GRAB it and bring it to the passenger at the door before they're offloaded."],
	"unruly": ["unruly", "Unruly passenger", "Hold USE to calm them down. Two crew holding USE together is way faster. If they get up, they'll shove you!"],
	"pilot": ["captain", "Pilot loo break", "Stand on the red guard spot at the cockpit while the captain is out, and keep a lavatory clean and free for him."],
	"celebrity": ["celeb", "Celebrity on board", "Fans leave their seats for selfies. Hold USE on a fan to send them back. The star's diva requests tip big!"],
	"brace": ["brace", "Brace! Brace!", "Emergency! Hold USE at every row to put passengers in the brace position, stow loose bags and dock the trolley before the countdown ends."],
	"evacuate": ["slide", "Evacuation", "Hold USE on the door to blow the slide. Hold USE on anyone trying to take their bags. Faster = bigger bonus!"],
	"toddlers": ["kid", "Toddler takeover", "Kids everywhere! Catch runaways (dash + GRAB, then GRAB their row) and hold USE at rows to calm cranky ones."],
	"lullaby": ["lullaby", "Nap time", "Hold USE on the PA mic by the cockpit to sing a lullaby: every cranky kid nods off."],
	"royals": ["crown", "Royal etiquette", "Royals wear a rank number. Always serve rank 1 before 2, 2 before 3... Out of order is a scandal!"],
	"corgi": ["corgi", "Royal corgis", "A corgi escaped! Dash and GRAB it, then GRAB the Queen's row to return it."],
	"guards": ["guard", "Royal guards", "Guards block the aisle. Hold USE on one to ask him to step aside."],
	"chant": ["chant", "Chants!", "When the team chants, the cabin goes wild: tips x1.5, but misses hurt double. Sit down anyone standing on their seat."],
	"trophy": ["trophy", "The trophy", "GRAB the trophy from whoever has it and bring it to whoever wants it. NEVER drop it!"],
	"kitbags": ["bag", "Kit bags", "Giant kit bags take two bin slots. Plan your bins!"],
}

## Campaign flights: each one introduces a few mechanics ("new") and the pressure ramps up.
## time: day | sunset | night ; theme (airport look): city | tropical | winter
## weather: clear | rain | snow | storm ; mods: special rules for the flight
## menu: request types passengers ask for ; dirty_loos: lavatories get dirty
## big: [[cruise fraction, event]] ; small: wildcard event pool
const LEVELS := [
	{
		"id": "ams_lhr", "title": "The Puddle Jump", "from": "AMS", "to": "LHR",
		"plane": "regional", "time": "day", "theme": "city", "weather": "clear",
		"load": 0.7, "boarding_interval": 2.0, "bag_chance": 0.6,
		"cruise_time": 75.0, "meals": false, "turbulence": [],
		"babies": 0, "max_requests": 3, "request_interval": [5.0, 8.0], "toilet_interval": [14.0, 20.0],
		"menu": ["water", "coffee", "snack", "call"], "dirty_loos": false,
		"stars": [130, 220, 310], "big": [], "small": [],
		"new": ["serve", "bags", "call", "safety", "jumpseat"],
		"tutorial": true, "music": "flight", "mods": [],
		"blurb": "Your first day on the job. A quick hop over the North Sea. The captain will talk you through it.",
	},
	{
		"id": "ams_bcn", "title": "Sunny Side Up", "from": "AMS", "to": "BCN",
		"plane": "a320", "time": "day", "theme": "city", "weather": "clear",
		"load": 0.55, "boarding_interval": 1.6, "bag_chance": 0.75,
		"cruise_time": 100.0, "meals": true, "turbulence": [],
		"babies": 0, "max_requests": 3, "request_interval": [3.6, 6.0], "toilet_interval": [9.0, 14.0],
		"menu": ["water", "coffee", "snack", "call", "meal", "trash"], "dirty_loos": true,
		"stars": [260, 430, 600], "big": [], "small": ["coffee"],
		"new": ["meal", "trolley", "trash", "toilet", "captain", "throw"],
		"music": "flight", "mods": [],
		"blurb": "Holiday crowd heading south. Hot burgers in the oven, the trolley in the aisle, and a captain who needs his coffee.",
	},
	{
		"id": "lhr_nce", "title": "Riviera Club", "from": "LHR", "to": "NCE",
		"plane": "a320biz", "time": "sunset", "theme": "city", "weather": "clear",
		"load": 0.62, "boarding_interval": 1.5, "bag_chance": 0.75,
		"cruise_time": 110.0, "meals": true, "turbulence": [],
		"babies": 0, "max_requests": 4, "request_interval": [3.2, 5.4], "toilet_interval": [8.0, 13.0],
		"menu": ["water", "coffee", "snack", "call", "meal", "trash", "blanket"], "dirty_loos": true,
		"stars": [320, 530, 740], "big": [], "small": ["coffee", "proposal", "wine", "recline"],
		"new": ["vip", "blanket", "wine", "recline", "proposal"],
		"music": "flight_riviera", "mods": ["vip"],
		"blurb": "Club class to the Côte d'Azur at golden hour. VIPs tip big but wait for nobody. Someone's proposing.",
	},
	{
		"id": "bcn_jfk", "title": "The Red-Eye", "from": "BCN", "to": "JFK",
		"plane": "a320", "time": "night", "theme": "city", "weather": "storm",
		"load": 0.62, "boarding_interval": 1.3, "bag_chance": 0.85,
		"cruise_time": 130.0, "meals": true, "turbulence": [45.0, 100.0],
		"babies": 2, "max_requests": 4, "request_interval": [2.9, 4.8], "toilet_interval": [7.0, 10.5],
		"dirty_loos": true,
		"stars": [400, 650, 900], "big": [[0.6, "wifi"]],
		"small": ["coffee", "snore", "recline", "wine"],
		"new": ["turbulence", "baby", "snore", "wifi"],
		"music": "flight_night", "mods": [],
		"blurb": "Night flight across a stormy Atlantic. Lights low, babies crying, lightning outside, and then the screens die.",
	},
	{
		"id": "jfk_mia", "title": "Spring Break", "from": "JFK", "to": "MIA",
		"plane": "a321", "time": "day", "theme": "tropical", "weather": "clear",
		"load": 0.62, "boarding_interval": 1.1, "bag_chance": 0.85,
		"cruise_time": 120.0, "meals": true, "turbulence": [80.0],
		"babies": 1, "max_requests": 5, "request_interval": [3.0, 4.9], "toilet_interval": [7.0, 11.0],
		"dirty_loos": true,
		"stars": [460, 740, 1020], "big": [[0.5, "pet"]],
		"small": ["kid", "wine", "wine", "bins", "proposal", "snore", "coffee"],
		"new": ["party", "kid", "bins", "pet"],
		"music": "flight_party", "mods": ["party"],
		"blurb": "A plane full of college kids, two wine guys, beach balls, a runaway dog and a LOT of luggage.",
	},
	{
		"id": "mia_sxm", "title": "Island Hopper", "from": "MIA", "to": "SXM",
		"plane": "prop", "time": "day", "theme": "tropical", "weather": "rain",
		"load": 0.8, "boarding_interval": 1.8, "bag_chance": 0.6,
		"cruise_time": 95.0, "meals": false, "turbulence": [35.0, 70.0],
		"babies": 1, "max_requests": 4, "request_interval": [3.2, 5.4], "toilet_interval": [9.0, 14.0],
		"dirty_loos": true,
		"stars": [260, 440, 620], "big": [[0.45, "chicken"]],
		"small": ["coffee", "kid", "snore", "bins"],
		"new": ["tilt", "chicken"],
		"music": "flight_tropical", "mods": ["tilt"],
		"blurb": "A rattly propeller plane through tropical squalls. The floor tilts. A chicken got on somehow.",
	},
	{
		"id": "mia_las", "title": "High Roller", "from": "MIA", "to": "LAS",
		"plane": "bizjet", "time": "night", "theme": "city", "weather": "clear",
		"load": 1.0, "boarding_interval": 2.4, "bag_chance": 0.5,
		"cruise_time": 100.0, "meals": true, "turbulence": [],
		"babies": 0, "max_requests": 4, "request_interval": [2.4, 4.0], "toilet_interval": [12.0, 18.0],
		"dirty_loos": true,
		"stars": [380, 620, 860], "big": [[0.3, "doctor"], [0.7, "pet"]],
		"small": ["wine", "wine", "proposal", "coffee", "recline"],
		"new": ["doctor"],
		"music": "flight_lounge", "mods": ["vip_all"],
		"blurb": "A private jet full of millionaires and one very small dog. Everyone is a VIP. Nobody is patient. Is there a doctor on board?",
	},
	{
		"id": "osl_tos", "title": "Northern Lights", "from": "OSL", "to": "TOS",
		"plane": "regional", "time": "night", "theme": "winter", "weather": "snow",
		"load": 0.8, "boarding_interval": 1.7, "bag_chance": 0.85,
		"cruise_time": 100.0, "meals": false, "turbulence": [60.0],
		"babies": 1, "max_requests": 4, "request_interval": [3.0, 5.0], "toilet_interval": [9.0, 14.0],
		"dirty_loos": true,
		"stars": [300, 500, 700], "big": [[0.45, "aurora"]],
		"small": ["coffee", "kid", "snore", "bins"],
		"new": ["ski", "aurora"],
		"music": "flight_arctic", "mods": ["ski_bags"],
		"blurb": "Ski season above the Arctic Circle. Huge ski bags, cocoa-loving passengers, and an aurora worth standing up for.",
	},
	{
		"id": "ams_nrt", "title": "The Long Haul", "from": "AMS", "to": "NRT",
		"plane": "a321", "time": "sunset", "theme": "city", "weather": "clear",
		"load": 0.66, "boarding_interval": 1.2, "bag_chance": 0.85,
		"cruise_time": 160.0, "meals": true, "turbulence": [45.0, 120.0],
		"babies": 2, "max_requests": 5, "request_interval": [2.6, 4.4], "toilet_interval": [6.0, 9.5],
		"dirty_loos": true,
		"stars": [560, 900, 1240], "big": [[0.25, "doctor"], [0.55, "wifi"], [0.8, "pet"]],
		"small": ["coffee", "kid", "snore", "recline", "wine", "proposal", "bins"],
		"new": [],
		"music": "flight_epic", "mods": ["vip"],
		"blurb": "Eleven hours to Tokyo, squeezed into one shift. Everything you've learned, all at once.",
	},
	# ================================================================ SEASON 2: around the world
	# boss: big intro card + special rules (see scripts/flight/mechanics/)
	{
		"id": "nrt_icn", "title": "Duty-Free Dash", "from": "NRT", "to": "ICN", "season": 2,
		"plane": "a320_sakura", "time": "day", "theme": "city", "weather": "clear",
		"load": 0.6, "boarding_interval": 1.4, "bag_chance": 0.8,
		"cruise_time": 110.0, "meals": true, "turbulence": [],
		"babies": 1, "max_requests": 4, "request_interval": [3.2, 5.2], "toilet_interval": [8.0, 12.0],
		"dirty_loos": true,
		"stars": [400, 660, 930], "big": [], "small": ["coffee", "recline", "snore", "wine"],
		"new": ["dutyfree", "haggle"],
		"music": "flight", "mods": ["dutyfree"],
		"blurb": "Season 2 takes off from Tokyo. The duty-free cart is open: perfume, chocolate, shades and plushies. Haggle well and the tips roll in.",
	},
	{
		"id": "icn_hkg", "title": "Paper Trail", "from": "ICN", "to": "HKG", "season": 2,
		"plane": "a320", "time": "sunset", "theme": "city", "weather": "rain",
		"load": 0.64, "boarding_interval": 1.35, "bag_chance": 0.85,
		"cruise_time": 115.0, "meals": true, "turbulence": [70.0],
		"babies": 1, "max_requests": 4, "request_interval": [3.0, 5.0], "toilet_interval": [8.0, 12.0],
		"dirty_loos": true,
		"stars": [360, 600, 840], "big": [], "small": ["coffee", "kid", "wine", "bins", "snore"],
		"new": ["passport"],
		"music": "flight_riviera", "mods": ["dutyfree", "passports"],
		"blurb": "Rainy sunset over the Yellow Sea. Somebody always loses their passport at the gate. Today it's two somebodies.",
	},
	{
		"id": "hkg_sin", "title": "Air Rage", "from": "HKG", "to": "SIN", "season": 2,
		"plane": "a321_xlr", "time": "night", "theme": "tropical", "weather": "storm",
		"load": 0.62, "boarding_interval": 1.25, "bag_chance": 0.85,
		"cruise_time": 125.0, "meals": true, "turbulence": [55.0, 112.0],
		"babies": 1, "max_requests": 5, "request_interval": [3.0, 4.8], "toilet_interval": [7.0, 11.0],
		"dirty_loos": true,
		"stars": [480, 790, 1120], "big": [[0.28, "unruly"], [0.68, "unruly"]],
		"small": ["coffee", "snore", "recline", "wine"],
		"new": ["unruly"],
		"music": "flight_night", "mods": ["dutyfree"],
		"blurb": "A stormy red-eye to Singapore, and one passenger who has had ENOUGH. Calm him down together before he starts shoving.",
	},
	{
		"id": "sin_syd", "title": "Nature Calls", "from": "SIN", "to": "SYD", "season": 2,
		"plane": "a320", "time": "night", "theme": "city", "weather": "clear",
		"load": 0.66, "boarding_interval": 1.2, "bag_chance": 0.85,
		"cruise_time": 130.0, "meals": true, "turbulence": [95.0],
		"babies": 1, "max_requests": 5, "request_interval": [2.9, 4.7], "toilet_interval": [6.5, 10.0],
		"dirty_loos": true,
		"stars": [440, 730, 1040], "big": [[0.33, "pilot"], [0.75, "wifi"]],
		"small": ["coffee", "kid", "wine", "unruly", "snore"],
		"new": ["pilot"],
		"music": "flight_night", "mods": ["dutyfree", "passports"],
		"blurb": "Eight hours over the Indian Ocean and the captain drank a LOT of coffee. Someone guard that cockpit door.",
	},
	{
		"id": "syd_akl", "title": "Nap Time Express", "from": "SYD", "to": "AKL", "season": 2,
		"plane": "a320_kids", "time": "day", "theme": "tropical", "weather": "clear",
		"load": 0.72, "kid_ratio": 0.62, "boarding_interval": 1.2, "bag_chance": 0.5,
		"cruise_time": 120.0, "meals": false, "turbulence": [],
		"babies": 3, "max_requests": 5, "request_interval": [3.0, 4.8], "toilet_interval": [4.5, 7.0],
		"dirty_loos": true,
		"stars": [540, 900, 1270], "big": [[0.5, "naptime"]],
		"small": ["kid", "kid", "kid", "coffee", "snore"],
		"new": ["toddlers", "lullaby"],
		"music": "flight_tropical", "mods": ["toddlers"],
		"boss": {"name": "TODDLER TAKEOVER", "icon": "kid", "rules": ["A whole kindergarten is flying to Auckland", "Runaways, criers and potty breaks nonstop", "Nap time is mandatory: sing them to sleep"]},
		"blurb": "BOSS FLIGHT. A kindergarten trip across the Tasman. Runaway toddlers, potty emergencies and one very important nap.",
	},
	{
		"id": "dxb_mle", "title": "Starstruck", "from": "DXB", "to": "MLE", "season": 2,
		"plane": "a320biz", "time": "sunset", "theme": "tropical", "weather": "clear",
		"load": 0.66, "boarding_interval": 1.3, "bag_chance": 0.8,
		"cruise_time": 120.0, "meals": true, "turbulence": [85.0],
		"babies": 1, "max_requests": 5, "request_interval": [2.9, 4.6], "toilet_interval": [7.0, 11.0],
		"dirty_loos": true,
		"stars": [510, 850, 1200], "big": [], "small": ["coffee", "proposal", "wine", "recline", "unruly"],
		"new": ["celebrity"],
		"music": "flight_riviera", "mods": ["vip", "celebrity", "dutyfree"],
		"blurb": "A world-famous pop star is flying to the Maldives, and half the cabin wants a selfie. The star wants champagne. Now.",
	},
	{
		"id": "dxb_nbo", "title": "Royal Flush", "from": "DXB", "to": "NBO", "season": 2,
		"plane": "royal", "time": "day", "theme": "city", "weather": "clear",
		"load": 0.7, "boarding_interval": 1.4, "bag_chance": 0.7,
		"cruise_time": 125.0, "meals": true, "turbulence": [],
		"babies": 0, "max_requests": 4, "request_interval": [3.0, 4.8], "toilet_interval": [8.0, 12.0],
		"dirty_loos": true,
		"stars": [600, 990, 1400], "big": [], "small": ["coffee", "wine", "snore"],
		"new": ["royals", "corgi", "guards"],
		"music": "flight_lounge", "mods": ["royals"],
		"boss": {"name": "THE ROYAL FAMILY", "icon": "crown", "rules": ["Serve the royals strictly by rank: 1, 2, 3, 4", "The Queen's corgis WILL escape", "Guards in the aisle: ask them to step aside"]},
		"blurb": "BOSS FLIGHT. The royal family's safari holiday. Strict etiquette, loose corgis and two guards who will not move unless asked very nicely.",
	},
	{
		"id": "nbo_cpt", "title": "Mayday!", "from": "NBO", "to": "CPT", "season": 2,
		"plane": "a320", "time": "sunset", "theme": "city", "weather": "rain",
		"load": 0.66, "boarding_interval": 1.25, "bag_chance": 0.85,
		"cruise_time": 120.0, "meals": true, "turbulence": [28.0],
		"babies": 1, "max_requests": 5, "request_interval": [2.9, 4.7], "toilet_interval": [7.0, 11.0],
		"dirty_loos": true,
		"stars": [290, 480, 680], "big": [[0.55, "emergency"]],
		"small": ["coffee", "kid", "wine", "bins"],
		"new": ["brace", "evacuate"],
		"music": "flight_epic", "mods": ["emergency", "dutyfree"],
		"blurb": "A routine hop down to Cape Town. Totally routine. Nothing will go wrong. (Something will go wrong: know your brace positions.)",
	},
	{
		"id": "cpt_gru", "title": "Champions!", "from": "CPT", "to": "GRU", "season": 2,
		"plane": "a321_team", "time": "night", "theme": "city", "weather": "clear",
		"load": 0.7, "boarding_interval": 1.15, "bag_chance": 0.9,
		"cruise_time": 150.0, "meals": true, "turbulence": [55.0, 118.0],
		"babies": 1, "max_requests": 4, "request_interval": [2.9, 4.6], "toilet_interval": [6.5, 10.0],
		"dirty_loos": true,
		"stars": [600, 980, 1360], "big": [],
		"small": ["coffee", "kid", "snore", "recline"],
		"new": ["chant", "trophy", "kitbags"],
		"music": "flight_party", "mods": ["team", "kit_bags", "passports"],
		"boss": {"name": "THE CHAMPIONS", "icon": "trophy", "rules": ["They just won the cup. They will not stop chanting", "Pass the trophy around: NEVER drop it", "Champagne gets sprayed. Giant kit bags take 2 bin slots"]},
		"blurb": "SEASON FINALE, BOSS FLIGHT. The champions fly home across the Atlantic with the cup, giant kit bags and a LOT of champagne.",
	},
]

## Star thresholds scale with crew size: more crew means more (and faster) requests.
const STAR_CREW_MULT := [1.0, 1.35, 1.65, 1.9]


static func star_thresholds(lvl: Dictionary, crew: int) -> Array:
	var m: float = STAR_CREW_MULT[clampi(crew, 1, 4) - 1]
	return lvl.stars.map(func(v): return int(v * m))


## Joined players: [{device, color}], AI crew also {ai: true, skill: rookie|pro|ace}
var players: Array = []
var progress := {}  # level id -> best stars
var best_tips := {}
## Mechanics whose coach tip the crew has already seen (id -> true), so tips show once.
var seen := {}
## Meta progression profile (Air Miles, locker, hangar, achievements); owned by the Meta autoload.
var meta := {}
var current_level := 0
## Last flight result: {failed, tips, stars, thresholds, served, missed, anger,
##   breakdown: [[label, amount], ...], level_id}
var last_result := {}
## Emitted whenever a setting changes so live scenes (flight, HUD, audio) can follow.
signal settings_changed
## Every flight announces itself here once built (meta systems hook its signals).
signal flight_started(flight: Node)

## Non-campaign flights (endless shift, daily flight) set this; level() returns it.
var custom_level := {}
## Where the crew check-in screen continues to: "map" (campaign) or "modes".
var after_join := "map"

const DEFAULT_SETTINGS := {
	# display
	"window_mode": "windowed", "vsync": true, "fps_cap": 0, "hud_scale": 1.0, "show_fps": false,
	# graphics
	"preset": "high", "pixel": 2, "outline": true, "shadows": 2, "ssao": true, "bloom": true,
	"fog": true, "particles": 1.0, "weather_fx": true, "aa": 0,
	# audio
	"master": 1.0, "music": 0.7, "sfx": 1.0, "voice": 1.0, "ambience": 0.8, "mute_unfocused": true,
	# interface: HUD layout modules ("hud_layout" is a preset over them, see UI_PRESETS)
	"hud_layout": "classic", "ui_status": "panels", "ui_orders": "tickets", "ui_bubbles": "cards",
	"ui_prompts": "pills", "ui_objective": "pill", "ui_banners": "big", "ui_toasts": "top",
	"ui_checklist": "panel", "ui_popups": "all",
	# gameplay ("language": "" follows the system language, else en / nl / de / fr / es)
	"language": "", "relaxed": false, "coach": true, "bubble_size": 1.0, "control_hints": "auto",
	# accessibility
	"shake": 1.0, "flash": 1.0, "colorblind": false, "toggle_hold": false, "game_speed": 1.0, "high_contrast": false,
	# controls: device -> action -> [[keycode, location], ...] overrides
	"binds": {},
}
## HUD layout presets: the original plus three decluttered proposals.
## Changing a single module by hand switches the layout to "custom".
const UI_PRESETS := {
	"classic": {"ui_status": "panels", "ui_orders": "tickets", "ui_bubbles": "cards", "ui_prompts": "pills",
		"ui_objective": "pill", "ui_banners": "big", "ui_toasts": "top", "ui_checklist": "panel", "ui_popups": "all", "control_hints": "auto"},
	"minimal": {"ui_status": "capsule", "ui_orders": "none", "ui_bubbles": "icons", "ui_prompts": "keycap",
		"ui_objective": "toast", "ui_banners": "slim", "ui_toasts": "results", "ui_checklist": "compact", "ui_popups": "less", "control_hints": "never"},
	"dock": {"ui_status": "dock", "ui_orders": "dock", "ui_bubbles": "icons", "ui_prompts": "dock",
		"ui_objective": "dock", "ui_banners": "slim", "ui_toasts": "corner", "ui_checklist": "dock", "ui_popups": "less", "control_hints": "never"},
	"focus": {"ui_status": "auto", "ui_orders": "urgent", "ui_bubbles": "focus", "ui_prompts": "fade",
		"ui_objective": "fade", "ui_banners": "slim", "ui_toasts": "corner", "ui_checklist": "compact", "ui_popups": "all", "control_hints": "auto"},
}
## Graphics presets (anything changed by hand switches the preset to "custom").
const GRAPHICS_PRESETS := {
	"low": {"pixel": 3, "shadows": 0, "ssao": false, "bloom": false, "fog": false, "particles": 0.5, "aa": 0},
	"medium": {"pixel": 2, "shadows": 1, "ssao": false, "bloom": true, "fog": false, "particles": 1.0, "aa": 0},
	"high": {"pixel": 2, "shadows": 2, "ssao": true, "bloom": true, "fog": true, "particles": 1.0, "aa": 0},
	"ultra": {"pixel": 2, "shadows": 3, "ssao": true, "bloom": true, "fog": true, "particles": 1.5, "aa": 1},
}
const SHADOW_SIZES := [0, 2048, 4096, 8192]

var settings := DEFAULT_SETTINGS.duplicate(true)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang="):
			I18n.forced = a.substr(7)  # dev: screenshot a language without saving it
	load_progress()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hud="):
			set_setting("hud_layout", a.substr(6))  # dev: screenshot a HUD layout (not saved)
	apply_settings()
	# AI crew members (players with "ai": true) get their brains when a flight starts
	flight_started.connect(func(f: Node): CrewAI.on_flight_started(f))


func level() -> Dictionary:
	if not custom_level.is_empty():
		return custom_level
	return LEVELS[current_level]


func plane(lvl := {}) -> Dictionary:
	if lvl.is_empty():
		lvl = level()
	return PLANES[lvl.plane]


func airport_pos(code: String) -> Vector2:
	var a: Array = AIRPORTS[code]
	return Vector2(a[1], a[2])


func is_unlocked(i: int) -> bool:
	if i == 0:
		return true
	return progress.get(LEVELS[i - 1].id, 0) >= 1


## Index into SEASONS for a campaign level index (season 2 unlocks once season 1's finale is cleared).
func season_of(i: int) -> int:
	for s in SEASONS.size():
		if i >= SEASONS[s].levels[0] and i <= SEASONS[s].levels[1]:
			return s
	return 0


func total_stars() -> int:
	var t := 0
	for k in progress:
		t += int(progress[k])
	return t


func record_result(stars: int, tips: int) -> void:
	var id: String = level().id
	progress[id] = maxi(int(progress.get(id, 0)), stars)
	best_tips[id] = maxi(int(best_tips.get(id, 0)), tips)
	save_progress()


func apply_settings() -> void:
	I18n.apply(str(settings.get("language", "")))
	Audio.music_volume = 1.0
	Audio.sfx_volume = 1.0
	Audio.set_volumes(settings.master, settings.music, settings.sfx, settings.voice, settings.ambience)
	if DisplayServer.get_name() != "headless":
		var want: int = {"windowed": DisplayServer.WINDOW_MODE_WINDOWED, "borderless": DisplayServer.WINDOW_MODE_FULLSCREEN,
			"fullscreen": DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN}.get(settings.window_mode, DisplayServer.WINDOW_MODE_WINDOWED)
		var cur := DisplayServer.window_get_mode()
		if cur != want and not (want == DisplayServer.WINDOW_MODE_WINDOWED and cur in [DisplayServer.WINDOW_MODE_MAXIMIZED, DisplayServer.WINDOW_MODE_MINIMIZED]):
			DisplayServer.window_set_mode(want)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if settings.vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(settings.fps_cap)
	var sh: int = SHADOW_SIZES[clampi(int(settings.shadows), 0, 3)]
	if sh > 0:
		RenderingServer.directional_shadow_atlas_set_size(sh, true)
	settings_changed.emit()


## Change one setting; graphics options flip the preset to "custom", picking a preset applies it.
func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	if key == "hud_layout" and UI_PRESETS.has(value):
		for k in UI_PRESETS[value]:
			settings[k] = UI_PRESETS[value][k]
	elif UI_PRESETS.classic.has(key):
		settings.hud_layout = "custom"
		for pn in UI_PRESETS:
			var same := true
			for k in UI_PRESETS[pn]:
				if settings.get(k) != UI_PRESETS[pn][k]:
					same = false
			if same:
				settings.hud_layout = pn
	if key == "preset" and GRAPHICS_PRESETS.has(value):
		for k in GRAPHICS_PRESETS[value]:
			settings[k] = GRAPHICS_PRESETS[value][k]
	elif GRAPHICS_PRESETS.high.has(key):
		settings.preset = "custom"
		for pn in GRAPHICS_PRESETS:
			var match_all := true
			for k in GRAPHICS_PRESETS[pn]:
				if settings[k] != GRAPHICS_PRESETS[pn][k]:
					match_all = false
			if match_all:
				settings.preset = pn
	apply_settings()


## Particle amount multiplier from the graphics settings.
func fx_mult() -> float:
	return float(settings.get("particles", 1.0))


func save_progress() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"progress": progress, "best_tips": best_tips, "settings": settings, "seen": seen, "meta": meta}))


func load_progress() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if data is Dictionary:
		progress = data.get("progress", {})
		best_tips = data.get("best_tips", {})
		var sn = data.get("seen", {})
		if sn is Dictionary:
			seen = sn
		var mt = data.get("meta", {})
		if mt is Dictionary:
			meta = mt
		var s = data.get("settings", {})
		if s is Dictionary:
			for k in s:
				if DEFAULT_SETTINGS.has(k):
					# JSON turns ints into floats; keep the default's type
					settings[k] = int(s[k]) if DEFAULT_SETTINGS[k] is int and (s[k] is float or s[k] is int) else s[k]
			if s.get("fullscreen", false) and not s.has("window_mode"):
				settings.window_mode = "borderless"  # older saves


func add_player(device: String) -> int:
	for p in players:
		if p.device == device:
			return -1
	if players.size() >= 4:
		return -1
	var used := players.map(func(p): return p.color)
	var c := 0
	while used.has(c):
		c += 1
	players.append({"device": device, "color": c})
	return players.size() - 1


func remove_player(device: String) -> void:
	players = players.filter(func(p): return p.device != device)


## Add an AI crew member to the next open seat: {"device": "aiN", "ai": true, "skill": ...}.
## Returns its index in players, or -1 when the crew is full.
func add_ai_player(skill := "pro") -> int:
	var n := 0
	while players.any(func(p): return p.device == "ai%d" % n):
		n += 1
	var i := add_player("ai%d" % n)
	if i >= 0:
		players[i]["ai"] = true
		players[i]["skill"] = skill
	return i


static func is_ai_player(p: Dictionary) -> bool:
	return p.get("ai", false)


## Joined humans (AI crew members excluded).
func human_players() -> Array:
	return players.filter(func(p): return not p.get("ai", false))

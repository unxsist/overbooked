class_name MetaCatalog
extends RefCounted
## Data for the meta layer: cosmetics (Crew Locker), hangar upgrades, achievements,
## airline levels and the miles economy. Pure data + tiny helpers; the live profile
## is the `Meta` autoload (scripts/meta/meta.gd).

# ------------------------------------------------------------------ economy

## Miles per flight: 1 mile per $1 of tips (25% if diverted), plus bonuses below.
const MILES_PER_STAR := 60          # every star earned on a flight
const MILES_NEW_STAR := 150         # each star better than your previous best (campaign)
const MILES_FIRST_CLEAR := 300
const MILES_CHALLENGE := 250        # first completion of a flight challenge
const MILES_DAILY := 300            # first daily flight of the day
const MILES_DIVERTED_RATE := 0.25

## Airline level from lifetime miles earned.
## Display text in this file (translated at display time with tr()):
## name (RARITY, SLOTS, ITEMS, UPGRADES, ACHIEVEMENTS), desc (ITEMS, UPGRADES, ACHIEVEMENTS),
## txt (UPGRADES tiers), LEVEL_TITLES, STATS labels. Not translated: "airline" hull names.
# i18n-keys: name, desc, txt
# i18n-const: LEVEL_TITLES, STATS
const LEVELS := [0, 1500, 4000, 7500, 12000, 18000, 25000, 34000, 45000, 60000]
const LEVEL_TITLES := ["Startup Airline", "Regional Carrier", "Holiday Charter", "National Carrier",
	"Continental", "Intercontinental", "Five-Star Airline", "Global Alliance", "Sky Empire", "Legend of the Skies"]

const RARITY := {
	"default": {"name": "Standard", "col": Color("9aa3b5")},
	"common": {"name": "Common", "col": Color("b9c4dc")},
	"rare": {"name": "Rare", "col": Color("4fa3ff")},
	"epic": {"name": "Epic", "col": Color("c27bff")},
	"legendary": {"name": "Legendary", "col": Color("ffb02e")},
}

# ------------------------------------------------------------------ cosmetics

## Locker categories. crew: equipped per crew colour (P1-P4); otherwise airline-wide.
const SLOTS := [
	{"id": "outfit", "name": "Uniform", "icon": "shirt", "crew": true, "default": "uni_navy"},
	{"id": "hat", "name": "Hat", "icon": "hat", "crew": true, "default": "hat_crew"},
	{"id": "acc", "name": "Face", "icon": "glasses", "crew": true, "default": "acc_none"},
	{"id": "neck", "name": "Neckwear", "icon": "bowtie", "crew": true, "default": "neck_none"},
	{"id": "trolley", "name": "Trolley", "icon": "trolley", "crew": false, "default": "trolley_house"},
	{"id": "livery", "name": "Livery", "icon": "plane", "crew": false, "default": "livery_factory"},
]

## id -> {slot, name, rarity, price, desc, lvl (airline level needed), ach (unlocked by achievement), ...look data}
## Outfit: kind (Models.body kind), shirt, pants. "P" colours mean "this crew member's colour".
## Hat: token (Models.head accessory) and/or custom (MetaCosmetics mesh), hat_color.
## Face: token. Neck: custom. Trolley: body, panel, stripe, pattern. Livery: see liv.
const ITEMS := {
	# ---- uniforms
	"uni_navy": {"slot": "outfit", "name": "Classic Navy", "rarity": "default", "price": 0,
		"desc": "The Overbooked house uniform: navy jacket, crew-colour scarf, gold wings.",
		"kind": "crew", "shirt": Color("1f2a4d"), "pants": Color("172038")},
	"uni_charcoal": {"slot": "outfit", "name": "Charcoal Suit", "rarity": "common", "price": 400,
		"desc": "Sharp, serious, slightly intimidating. Passengers sit down faster. (They don't.)",
		"kind": "crew", "shirt": Color("3a3d48"), "pants": Color("24262d")},
	"uni_burgundy": {"slot": "outfit", "name": "Burgundy Blazer", "rarity": "common", "price": 500,
		"desc": "Old-school European flag carrier chic.",
		"kind": "crew", "shirt": Color("6e2032"), "pants": Color("3a141d")},
	"uni_sky": {"slot": "outfit", "name": "Sky Blue", "rarity": "common", "price": 500,
		"desc": "Bright and breezy, like a cloudless departure.",
		"kind": "crew", "shirt": Color("4f8fd8"), "pants": Color("1f2a4d")},
	"uni_hoodie": {"slot": "outfit", "name": "Off-Duty Hoodie", "rarity": "rare", "price": 800, "lvl": 2,
		"desc": "Technically against regulations. Extremely comfy.",
		"kind": "hoodie", "shirt": Color("5a6276"), "pants": Color("2f3b59")},
	"uni_white": {"slot": "outfit", "name": "Captain White", "rarity": "rare", "price": 1200, "lvl": 3,
		"desc": "Crisp white jacket. Do NOT stand near the coffee machine.",
		"kind": "crew", "shirt": Color("eeeeea"), "pants": Color("2a2f45")},
	"uni_retro": {"slot": "outfit", "name": "Retro '70s", "rarity": "rare", "price": 1300, "lvl": 3,
		"desc": "Tangerine and mustard, straight from the golden age of flying.",
		"kind": "crew", "shirt": Color("e07b39"), "pants": Color("a8812c")},
	"uni_aloha": {"slot": "outfit", "name": "Aloha Shirt", "rarity": "rare", "price": 1400, "lvl": 4,
		"desc": "Island Hopper standard issue. Comes with a permanent holiday mood.",
		"kind": "hawaii", "shirt": Color("2fb3a8"), "pants": Color("d8c9a0")},
	"uni_tux": {"slot": "outfit", "name": "Tuxedo", "rarity": "epic", "price": 2400, "lvl": 5,
		"desc": "For the High Roller run. The tie matches your crew colour.",
		"kind": "suit", "shirt": Color("1c1c22"), "pants": Color("15151a")},
	"uni_gold": {"slot": "outfit", "name": "Golden Jacket", "rarity": "legendary", "price": 0, "ach": "all_three",
		"desc": "Awarded to crews with three stars on every campaign flight.",
		"kind": "crew", "shirt": Color("d8a83a"), "pants": Color("1c1c22")},
	# ---- hats
	"hat_crew": {"slot": "hat", "name": "Crew Pillbox", "rarity": "default", "price": 0,
		"desc": "The classic pillbox hat in your crew colour.", "token": "crew_hat"},
	"hat_none": {"slot": "hat", "name": "No Hat", "rarity": "default", "price": 0,
		"desc": "Let the hair breathe.", "token": ""},
	"hat_cap": {"slot": "hat", "name": "Ball Cap", "rarity": "common", "price": 300,
		"desc": "Ground-crew style cap in your crew colour.", "token": "cap"},
	"hat_beanie": {"slot": "hat", "name": "Bobble Beanie", "rarity": "common", "price": 450,
		"desc": "For the Northern Lights run. Bobble included.", "token": "beanie"},
	"hat_sun": {"slot": "hat", "name": "Sun Hat", "rarity": "common", "price": 550,
		"desc": "Wide straw brim with a pink band. Very Riviera.", "token": "sun_hat", "hat_color": Color("ecd9a0")},
	"hat_flowers": {"slot": "hat", "name": "Flower Crown", "rarity": "rare", "price": 700, "lvl": 2,
		"desc": "Festival season, all year round.", "token": "flower_crown"},
	"hat_fedora": {"slot": "hat", "name": "Fedora", "rarity": "rare", "price": 900, "lvl": 2,
		"desc": "Mysterious. Smells faintly of airport lounge.", "token": "fedora", "hat_color": Color("3a3d48")},
	"hat_cowboy": {"slot": "hat", "name": "Ten-Gallon Hat", "rarity": "rare", "price": 1000, "lvl": 3,
		"desc": "Yeehaw, ladies and gentlemen, we are now cruising at 35,000 feet.", "token": "cowboy", "hat_color": Color("8a5a2e")},
	"hat_pilot": {"slot": "hat", "name": "Captain's Cap", "rarity": "rare", "price": 1400, "lvl": 4,
		"desc": "The captain is going to want that back.", "token": "pilot_hat"},
	"hat_chef": {"slot": "hat", "name": "Chef's Toque", "rarity": "epic", "price": 1900, "lvl": 4,
		"desc": "For the burger-flipping galley master.", "custom": "chef"},
	"hat_viking": {"slot": "hat", "name": "Viking Helmet", "rarity": "epic", "price": 2200, "lvl": 5,
		"desc": "Conquer the overhead bins. Horns may hit the ceiling.", "custom": "viking"},
	"hat_propeller": {"slot": "hat", "name": "Propeller Beanie", "rarity": "epic", "price": 2800, "lvl": 6,
		"desc": "It spins. Of course it spins.", "token": "beanie", "custom": "propeller"},
	"hat_party": {"slot": "hat", "name": "Party Hat", "rarity": "epic", "price": 0, "ach": "proposal",
		"desc": "Unlocked by serving bubbly to a mid-air proposal.", "custom": "party"},
	"hat_crown": {"slot": "hat", "name": "Royal Crown", "rarity": "legendary", "price": 0, "ach": "vip50",
		"desc": "Unlocked by treating 50 VIPs like royalty.", "custom": "crown"},
	"hat_halo": {"slot": "hat", "name": "Angel Halo", "rarity": "legendary", "price": 0, "ach": "flawless",
		"desc": "Unlocked by finishing a flight without missing a single request.", "custom": "halo"},
	# ---- face
	"acc_none": {"slot": "acc", "name": "Nothing", "rarity": "default", "price": 0, "desc": "Just your lovely face.", "token": ""},
	"acc_glasses": {"slot": "acc", "name": "Reading Glasses", "rarity": "common", "price": 250,
		"desc": "For reading the safety card. Again.", "token": "glasses"},
	"acc_moustache": {"slot": "acc", "name": "Moustache", "rarity": "common", "price": 350,
		"desc": "Distinguished. Possibly glued on.", "token": "moustache"},
	"acc_shades": {"slot": "acc", "name": "Aviators", "rarity": "rare", "price": 600,
		"desc": "Classic pilot shades. Instant cool.", "token": "sunglasses"},
	"acc_gold": {"slot": "acc", "name": "Gold Shades", "rarity": "epic", "price": 2000, "lvl": 5,
		"desc": "Gold-rimmed shades. Las Vegas approved.", "token": "gold_shades"},
	# ---- neckwear
	"neck_none": {"slot": "neck", "name": "Uniform Scarf", "rarity": "default", "price": 0, "desc": "Just the standard crew scarf.", "custom": ""},
	"neck_bowtie": {"slot": "neck", "name": "Bow Tie", "rarity": "common", "price": 400,
		"desc": "Bow ties are cool.", "custom": "bowtie"},
	"neck_lei": {"slot": "neck", "name": "Flower Lei", "rarity": "rare", "price": 800, "lvl": 2,
		"desc": "Aloha! Welcome to the islands.", "custom": "lei"},
	"neck_pillow": {"slot": "neck", "name": "Neck Pillow", "rarity": "epic", "price": 1700, "lvl": 4,
		"desc": "Ready for a power nap between call bells.", "custom": "pillow"},
	"neck_medal": {"slot": "neck", "name": "Safety Medal", "rarity": "legendary", "price": 0, "ach": "seated10",
		"desc": "Unlocked by landing with the whole crew strapped in 10 times.", "custom": "medal"},
	# ---- trolleys (airline-wide)
	"trolley_house": {"slot": "trolley", "name": "House Colours", "rarity": "default", "price": 0,
		"desc": "The trolley in your aircraft's livery.", "pattern": ""},
	"trolley_picnic": {"slot": "trolley", "name": "Picnic Check", "rarity": "rare", "price": 1000, "lvl": 2,
		"desc": "Red and white gingham. Smells like sandwiches.", "pattern": "check",
		"body": Color("f4f0e6"), "panel": Color("d83a3a"), "stripe": Color("f4f0e6")},
	"trolley_chrome": {"slot": "trolley", "name": "Chrome Cart", "rarity": "rare", "price": 1500, "lvl": 3,
		"desc": "Polished to a mirror shine. Fingerprints are a firing offence.", "pattern": "chrome",
		"body": Color("e8ecf2"), "panel": Color("9aa7b8"), "stripe": Color("5c6878")},
	"trolley_flames": {"slot": "trolley", "name": "Hot Rod", "rarity": "epic", "price": 2400, "lvl": 5,
		"desc": "Racing flames. Adds at least 10 km/h. (Visually.)", "pattern": "flames",
		"body": Color("1c1c22"), "panel": Color("1c1c22"), "stripe": Color("ff9a1a")},
	"trolley_gold": {"slot": "trolley", "name": "Golden Service", "rarity": "legendary", "price": 0, "ach": "combo8",
		"desc": "Unlocked by reaching a x8 service combo.", "pattern": "gold",
		"body": Color("f2c94a"), "panel": Color("c99a1e"), "stripe": Color("fff3c4")},
	# ---- liveries (airline-wide; recolour every aircraft + airline name on the hull)
	"livery_factory": {"slot": "livery", "name": "Factory Paint", "rarity": "default", "price": 0,
		"desc": "Each aircraft keeps its original paint scheme."},
	"livery_tulip": {"slot": "livery", "name": "Tulip Air", "rarity": "rare", "price": 1300, "lvl": 2,
		"desc": "Dutch orange with a royal blue tail stripe.", "airline": "TULIP AIR",
		"livery": Color("ff7a1a"), "accent": Color("1d3f8a"), "top": Color("f4f5f2"), "belly": Color("f4f5f2"), "logo": "stripe"},
	"livery_fjord": {"slot": "livery", "name": "Fjord Air", "rarity": "rare", "price": 1300, "lvl": 2,
		"desc": "Pine green and cream, built for snowy runways.", "airline": "FJORD AIR",
		"livery": Color("1f7a5a"), "accent": Color("f2e6c0"), "top": Color("f4f5f2"), "belly": Color("c9d4cc"), "logo": "chevron"},
	"livery_flamingo": {"slot": "livery", "name": "Flamingo Jet", "rarity": "rare", "price": 1800, "lvl": 3,
		"desc": "Hot pink and teal. Miami never looked so good.", "airline": "FLAMINGO",
		"livery": Color("ff5f9a"), "accent": Color("2fc8b8"), "top": Color("f4f5f2"), "belly": Color("ffd0e2"), "logo": "dot"},
	"livery_midnight": {"slot": "livery", "name": "Midnight Express", "rarity": "epic", "price": 2400, "lvl": 4,
		"desc": "Deep navy with silver trim. The red-eye in style.", "airline": "MIDNIGHT",
		"livery": Color("1a2350"), "accent": Color("c8d0dc"), "top": Color("2a3366"), "belly": Color("141a3c"), "logo": "sun"},
	"livery_royal": {"slot": "livery", "name": "Regal Airways", "rarity": "legendary", "price": 3800, "lvl": 7,
		"desc": "Imperial purple with gold leaf. Champagne in every seat pocket.", "airline": "REGAL",
		"livery": Color("5a2a9a"), "accent": Color("e8c04a"), "top": Color("f4f5f2"), "belly": Color("3a1a6a"), "logo": "sun"},
	"livery_gold": {"slot": "livery", "name": "Golden Skies", "rarity": "legendary", "price": 0, "ach": "all_challenges",
		"desc": "Unlocked by completing every campaign challenge.", "airline": "GOLDEN SKIES",
		"livery": Color("d8a83a"), "accent": Color("1c1c22"), "top": Color("f6e7b0"), "belly": Color("1c1c22"), "logo": "chevron"},
}

# ------------------------------------------------------------------ hangar upgrades

## Each upgrade: tiers of {price, v (effect value), txt}. Effects stay small (<= ~15%,
## cleaning 25%) so the campaign keeps its bite.
const UPGRADES := [
	{"id": "sneakers", "name": "Crew Sneakers", "icon": "shoe", "lvl": 1,
		"desc": "Cushioned soles with real grip. Your crew walks a little faster.",
		"tiers": [{"price": 500, "v": 0.04, "txt": "+4% walking speed"}, {"price": 1200, "v": 0.08, "txt": "+8% walking speed"},
			{"price": 2400, "v": 0.12, "txt": "+12% walking speed"}]},
	{"id": "seats", "name": "Comfier Seats", "icon": "seat", "lvl": 1,
		"desc": "Memory foam cushions and a little more legroom. Passengers wait a bit longer before getting cross.",
		"tiers": [{"price": 600, "v": 0.04, "txt": "+4% passenger patience"}, {"price": 1400, "v": 0.08, "txt": "+8% passenger patience"},
			{"price": 2800, "v": 0.12, "txt": "+12% passenger patience"}]},
	{"id": "espresso", "name": "Turbo Espresso", "icon": "coffee", "lvl": 1,
		"desc": "A shiny Italian coffee machine. Brews faster.",
		"tiers": [{"price": 400, "v": 0.05, "txt": "Coffee brews 5% faster"}, {"price": 900, "v": 0.10, "txt": "Coffee brews 10% faster"},
			{"price": 1800, "v": 0.15, "txt": "Coffee brews 15% faster"}]},
	{"id": "coffee_pot", "name": "Second Coffee Pot", "icon": "coffee", "lvl": 3,
		"desc": "A spare pot on the hot plate: the machine starts the next coffee as soon as you take one.",
		"tiers": [{"price": 1500, "v": 1.0, "txt": "Auto-brews the next cup"}]},
	{"id": "oven", "name": "Smart Oven", "icon": "meal", "lvl": 2,
		"desc": "A smarter galley oven: burgers stay hot for longer before they burn.",
		"tiers": [{"price": 500, "v": 0.6, "txt": "Burgers burn 0.6 s later"},
			{"price": 1100, "v": 1.2, "txt": "Burn 1.2 s later + warning chime"},
			{"price": 2200, "v": 1.8, "txt": "Burn 1.8 s later, heats 10% faster"}]},
	{"id": "trolley", "name": "Bigger Trolley", "icon": "trolley", "lvl": 2,
		"desc": "Extra shelf space: the trolley carries more of every drink and meal.",
		"tiers": [{"price": 600, "v": 1.0, "txt": "+1 of each item"}, {"price": 1500, "v": 2.0, "txt": "+2 of each item"}]},
	{"id": "bins", "name": "Roomier Bins", "icon": "bag", "lvl": 2,
		"desc": "Better luggage storage, so fewer bags end up blocking the aisle.",
		"tiers": [{"price": 700, "v": 1.0, "txt": "Crew closet holds 2 more bags"}, {"price": 2000, "v": 2.0, "txt": "+ every bin holds 1 more bag"}]},
	{"id": "mop", "name": "Microfibre Mops", "icon": "clean", "lvl": 1,
		"desc": "Better cleaning kit: lavatories and spills get cleaned faster.",
		"tiers": [{"price": 400, "v": 0.10, "txt": "Cleaning 10% faster"}, {"price": 900, "v": 0.18, "txt": "Cleaning 18% faster"},
			{"price": 1800, "v": 0.25, "txt": "Cleaning 25% faster"}]},
	{"id": "frequent", "name": "Frequent Flyer Deal", "icon": "coin", "lvl": 2,
		"desc": "A loyalty partnership with the airport lounge. Earn more Air Miles from every flight.",
		"tiers": [{"price": 1000, "v": 0.05, "txt": "+5% Air Miles"}, {"price": 2500, "v": 0.10, "txt": "+10% Air Miles"},
			{"price": 5000, "v": 0.15, "txt": "+15% Air Miles"}]},
]

# ------------------------------------------------------------------ achievements

## id -> {name, desc, icon, miles, hidden, stat/n (lifetime counter goal), item (unlocked cosmetic)}
## Achievements without stat/n are awarded by Meta when their condition happens.
const ACHIEVEMENTS := [
	{"id": "first_flight", "name": "Wheels Up", "desc": "Finish your first flight.", "icon": "plane", "miles": 100, "stat": "clears", "n": 1},
	{"id": "frequent", "name": "Frequent Flyer", "desc": "Finish 10 flights.", "icon": "plane", "miles": 300, "stat": "clears", "n": 10},
	{"id": "fifty", "name": "Seasoned Crew", "desc": "Finish 50 flights.", "icon": "captain", "miles": 800, "stat": "clears", "n": 50},
	{"id": "served100", "name": "Hundred Club", "desc": "Serve 100 requests.", "icon": "heart", "miles": 200, "stat": "served", "n": 100},
	{"id": "served1000", "name": "Service With a Smile", "desc": "Serve 1,000 requests.", "icon": "heart", "miles": 600, "stat": "served", "n": 1000},
	{"id": "three_star", "name": "Gold Standard", "desc": "Earn three stars on a flight.", "icon": "star", "miles": 200, "stat": "stars3", "n": 1},
	{"id": "all_three", "name": "Three-Star General", "desc": "Earn three stars on every campaign flight.", "icon": "star", "miles": 1000, "item": "uni_gold"},
	{"id": "flawless", "name": "Not a Drop Missed", "desc": "Finish a flight without missing a single request.", "icon": "check", "miles": 250, "stat": "perfect", "n": 1, "item": "hat_halo"},
	{"id": "combo8", "name": "Combo King", "desc": "Reach a x8 service combo.", "icon": "fire", "miles": 300, "stat": "max_combo", "n": 8, "item": "trolley_gold"},
	{"id": "blissful", "name": "Zen Cabin", "desc": "Land with a blissful cabin (mood under 15%).", "icon": "sleep", "miles": 200, "stat": "blissful", "n": 1},
	{"id": "seated10", "name": "Strapped In", "desc": "Land with the whole crew in jump seats 10 times.", "icon": "seat", "miles": 400, "stat": "landings_seated", "n": 10, "item": "neck_medal"},
	{"id": "proposal", "name": "Wedding Planner", "desc": "Serve bubbly to a mid-air proposal.", "icon": "ring", "miles": 200, "stat": "proposals", "n": 1, "item": "hat_party"},
	{"id": "vip50", "name": "VIP Treatment", "desc": "Serve 50 VIPs.", "icon": "crown", "miles": 400, "stat": "vip", "n": 50, "item": "hat_crown"},
	{"id": "barista", "name": "Barista", "desc": "Serve 100 coffees.", "icon": "coffee", "miles": 300, "stat": "coffee", "n": 100},
	{"id": "burgers", "name": "Burger Flipper", "desc": "Serve 50 hot meals.", "icon": "meal", "miles": 300, "stat": "meals", "n": 50},
	{"id": "loos", "name": "Loo Crew", "desc": "Clean 25 dirty lavatories.", "icon": "toilet", "miles": 250, "stat": "loos", "n": 25},
	{"id": "bags", "name": "Overhead Overachiever", "desc": "Stow 100 bags in the overhead bins.", "icon": "bag", "miles": 250, "stat": "bags", "n": 100},
	{"id": "captain", "name": "Captain's Favourite", "desc": "Bring the captain his coffee 10 times.", "icon": "captain", "miles": 250, "stat": "captain", "n": 10},
	{"id": "dog", "name": "Good Boy!", "desc": "Return an escaped dog to its owner.", "icon": "dog", "miles": 200, "stat": "dogs", "n": 1},
	{"id": "doctor", "name": "Is There a Doctor?", "desc": "Escort a doctor to a patient.", "icon": "doctor", "miles": 200, "stat": "doctors", "n": 1},
	{"id": "babies", "name": "Baby Whisperer", "desc": "Soothe 20 crying babies.", "icon": "baby", "miles": 250, "stat": "babies", "n": 20},
	{"id": "longhaul", "name": "Long Haul Legend", "desc": "Clear The Long Haul to Tokyo.", "icon": "moon", "miles": 400},
	{"id": "challenger", "name": "Challenger", "desc": "Complete 10 flight challenges.", "icon": "check", "miles": 400, "stat": "challenges", "n": 10},
	{"id": "all_challenges", "name": "Overachiever", "desc": "Complete every campaign challenge.", "icon": "check", "miles": 1500, "item": "livery_gold"},
	{"id": "fashion", "name": "Fashion Icon", "desc": "Own 10 Crew Locker items.", "icon": "shirt", "miles": 300},
	{"id": "fleet", "name": "Fleet Manager", "desc": "Buy 10 hangar upgrades.", "icon": "gear", "miles": 400},
	{"id": "full_crew", "name": "Full Crew", "desc": "Fly with a crew of four.", "icon": "heart", "miles": 200},
	{"id": "overtime", "name": "Overtime", "desc": "Work an endless shift.", "icon": "storm", "miles": 150, "stat": "endless", "n": 1},
	{"id": "daily3", "name": "Daily Grind", "desc": "Fly 3 daily flights.", "icon": "sun", "miles": 300, "stat": "daily", "n": 3},
	{"id": "mile_high", "name": "Mile High", "desc": "Earn 25,000 Air Miles in total.", "icon": "coin", "miles": 500, "stat": "miles_earned", "n": 25000},
	# hidden (silly) ones
	{"id": "spill10", "name": "Butterfingers", "desc": "Spill 10 drinks.", "icon": "water", "miles": 150, "stat": "spills", "n": 10, "hidden": true},
	{"id": "slip5", "name": "Slip 'n Slide", "desc": "Slip on a spill 5 times.", "icon": "clean", "miles": 150, "stat": "slips", "n": 5, "hidden": true},
	{"id": "flung", "name": "Human Cannonball", "desc": "Get flung down the aisle during takeoff or landing.", "icon": "fight", "miles": 100, "stat": "flung", "n": 1, "hidden": true},
	{"id": "fire", "name": "Hot Mess", "desc": "Set an oven on fire.", "icon": "fire", "miles": 100, "stat": "fires", "n": 1, "hidden": true},
	{"id": "diverted", "name": "Reykjavik Calling", "desc": "Get a flight diverted.", "icon": "storm", "miles": 100, "stat": "diverted", "n": 1, "hidden": true},
	{"id": "chicken", "name": "Why Did the Chicken...", "desc": "Return a loose chicken to its owner.", "icon": "chicken", "miles": 200, "stat": "chickens", "n": 1, "hidden": true},
	{"id": "zoomies", "name": "Zoomies", "desc": "Dash 500 times.", "icon": "shoe", "miles": 150, "stat": "dashes", "n": 500, "hidden": true},
	{"id": "trick", "name": "Nice Throw!", "desc": "Land 10 trick shots to passengers.", "icon": "ball", "miles": 150, "stat": "trick", "n": 10, "hidden": true},
]

## Lifetime stats shown in the Logbook: [key, label, icon]
const STATS := [
	["clears", "Flights completed", "plane"], ["diverted", "Flights diverted", "storm"],
	["miles_earned", "Air Miles earned", "coin"], ["tips", "Tips collected", "coin"],
	["served", "Requests served", "heart"], ["missed", "Requests missed", "angry"],
	["vip", "VIPs served", "crown"], ["coffee", "Coffees served", "coffee"],
	["meals", "Hot meals served", "meal"], ["babies", "Babies soothed", "baby"],
	["perfect", "Flawless flights", "check"], ["stars3", "Three-star flights", "star"],
	["max_combo", "Best combo", "fire"], ["challenges", "Challenges completed", "check"],
	["bags", "Bags stowed", "bag"], ["loos", "Lavatories cleaned", "toilet"],
	["captain", "Captain's coffees", "captain"], ["landings_seated", "Seated landings", "seat"],
	["spills", "Drinks spilled", "water"], ["slips", "Slips on spills", "clean"],
	["trips", "Trips over bags", "bag"], ["flung", "Flung down the aisle", "fight"],
	["fires", "Oven fires", "fire"], ["dashes", "Dashes", "shoe"],
	["playtime", "Time on duty", "sun"],
]


# ------------------------------------------------------------------ helpers

static func item(id: String) -> Dictionary:
	return ITEMS.get(id, {})


static func slot_def(slot: String) -> Dictionary:
	for s in SLOTS:
		if s.id == slot:
			return s
	return {}


static func items_for(slot: String) -> Array:
	var out: Array = []
	for id in ITEMS:
		if ITEMS[id].slot == slot:
			out.append(id)
	return out


static func upgrade(id: String) -> Dictionary:
	for u in UPGRADES:
		if u.id == id:
			return u
	return {}


static func achievement(id: String) -> Dictionary:
	for a in ACHIEVEMENTS:
		if a.id == id:
			return a
	return {}


static func level_for(lifetime: int) -> int:
	var lv := 1
	for i in LEVELS.size():
		if lifetime >= LEVELS[i]:
			lv = i + 1
	return lv


## Translated airline level title (display only).
static func level_title(lv: int) -> String:
	return I18n.t(LEVEL_TITLES[clampi(lv - 1, 0, LEVEL_TITLES.size() - 1)])


## Thousands separators: 12345 -> "12,345".
static func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	# thousands separator per language: 12,092 / 12.092 / 12 092
	var sep: String = {"nl": ".", "de": ".", "es": ".", "fr": "\u00a0"}.get(I18n.lang(), ",")
	while s.length() > 3:
		out = sep + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

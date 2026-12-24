# Overbooked ✈️

![Drinks and snacks at 11 kilometres](docs/screenshots/05_spring_break_party.png)

A chaotic co-op game for one to four players, inspired by Overcooked, in which you are the cabin crew. Board the
passengers, stow their bags, close the bins, serve drinks and hot meals from the galley or the trolley,
clean the lavatories, survive turbulence, and land with a happy cabin.

Voxel art, rendered at low resolution through a pixel-outline post-process, with real-time
lighting: sun shafts through the windows, volumetric fog, glowing call lights, oven fires
and night-flight mood lighting.

## How it grew

**8 October 2026: the first version.** Nine flights, six aircraft, drinks, meals, bags, toilets and storms. It
played, but you could hardly see what a passenger wanted.

![The first version](docs/history/2026-10-08-first.png)

**8 October: readable requests.** A card above every passenger and station says what is wanted and which key does
it. Clear, but the cabin disappeared behind the cards.

![Request cards everywhere](docs/history/2026-10-08-cards.png)

**9 October: an airy cabin.** The cards shrank to small bubbles that open when you walk up to them, the art got
another round, and the keys were changed so two people fit on one laptop. That is the picture at the top.

**11 October: a reason to come back.** Coach tips, challenges, progression, and settings with graphics presets,
accessibility options and remappable keys.

**12 October: a second season.** Nine more flights with their own rules and boss flights, AI crew members, an endless
shift and a daily flight, five languages, and music that follows the mood of the cabin.

**13 October: a calmer screen.** Three proposals for the layout of the on-screen information, to choose from in the
settings.

## What works, and what doesn't yet

Works: all eighteen flights, alone, together or with AI crew, plus endless and daily. An autopilot flies the
flights as a test.

Open: the choice between the three screen layouts. Playing together is on one computer only, not over a network,
and the captain speaks English in every language. Last worked on in October 2026.

## Download a build

The [releases page](../../releases) has the game for Linux, Windows and macOS (universal: Intel and Apple Silicon),
with sound. The macOS app is ad-hoc signed, not notarised: after unzipping, right-click `Overbooked.app` and
choose Open, or run `xattr -cr Overbooked.app` once.

## About the sound

The music, sound effects and announcements were made with ElevenLabs. Its terms allow them inside a finished
game but not as loose files, so they are in the builds and not in this repository. From this source the game
runs the same, in silence.

## Run

Requires **Godot 4.7** (Forward+ renderer recommended).

```sh
godot --path .            # play
godot -e --path .         # open in the editor
```

## The campaign (2 seasons, 18 flights)

Each flight introduces a few new mechanics and turns up the pressure a little: more open
requests at once, faster requests, less patient passengers. The boarding pass on the route map
lists what's **new on this flight**, the flight opens with a "new on this flight" card, and the
first time each new thing actually happens a short **coach tip** slides in with your real keys
and an arrow pointing at what to use (the passenger it's about gets their patience topped up).
Tips show once; switch **Coach tips** off and on again in Settings to replay them.

| # | Flight | Aircraft | New on this flight |
|---|---|---|---|
| 1 | AMS → LHR *The Puddle Jump* | E-175 regional | Guided training: drinks & snacks, luggage, call bells, safety demo, jump seats |
| 2 | AMS → BCN *Sunny Side Up* | A320 | Hot burgers, the trolley, trash, dirty loos, captain's coffee, throwing |
| 3 | LHR → NCE *Riviera Club* | A320 with club class | VIPs, blankets, wine & bubbly, seat fights, a proposal |
| 4 | BCN → JFK *The Red-Eye* | A320 | Night storm turbulence, crying babies, snorers, screen outage |
| 5 | JFK → MIA *Spring Break* | A321 "party bus" | Beach balls, runaway kids, bursting bins, an escaped dog |
| 6 | MIA → SXM *Island Hopper* | ATR-72 propeller | The floor tilts in gusts, a loose chicken |
| 7 | MIA → LAS *High Roller* | Private jet | All VIPs, a medical emergency |
| 8 | OSL → TOS *Northern Lights* | E-175 regional | Giant ski bags, the aurora makes everyone stand up |
| 9 | AMS → NRT *The Long Haul* | A321 | Final exam: everything at once |

### Season 2: Around the World

Clearing *The Long Haul* unlocks Season 2. The route map has a tab per season (**up / down**
switches seasons, **left / right** picks a flight); the camera swings over to Asia, Oceania, the
Middle East, Africa and South America. Boss flights (◆ on the map) open with a boss card and
have their own rules.

| # | Flight | Aircraft | New on this flight |
|---|---|---|---|
| 10 | NRT → ICN *Duty-Free Dash* | Sakura Air A320 | Duty-free sales + haggling |
| 11 | ICN → HKG *Paper Trail* | A320 | Lost passports at the gate |
| 12 | HKG → SIN *Air Rage* | A321XLR | Unruly passengers (co-op calm-down) |
| 13 | SIN → SYD *Nature Calls* | A320 | The pilot's loo break |
| 14 | SYD → AKL *Nap Time Express* | Little Wings A320 | **Boss: Toddler Takeover**: runaways, criers, a lullaby |
| 15 | DXB → MLE *Starstruck* | A320 Club | A celebrity, selfie-hunting fans, diva requests |
| 16 | DXB → NBO *Royal Flush* | Crown Air A320 | **Boss: The Royal Family**: rank etiquette, corgis, guards |
| 17 | NBO → CPT *Mayday!* | A320 | Emergency landing: brace, then evacuate down the slide |
| 18 | CPT → GRU *Champions!* | Goal Air A321 | **Boss: The Champions**: chants, the trophy, champagne, kit bags |

Season 2 mechanics:

- **Duty-free**: shoppers want perfume, chocolate, sunglasses or a panda plushie from the cart in
  the exit row (GRAB takes the item on display, hold **Use** there to flip to the next one). After
  the sale, **haggle**: hold **Use** at their row and let go while the bar is in the gold zone for
  a big tip. Hold too long and they walk away from the tip.
- **Lost passports**: during boarding a passenger turns up at the door without a passport. It's on
  board somewhere (galley floor, rear galley or by a seat; it glints). Bring it to them before
  they're offloaded. Boarding can't finish while they wait.
- **Unruly passenger**: shouting in their seat (hold **Use** at the row; two crew is twice as
  fast). Ignore them and they get up and rage in the aisle, shoving crew who squeeze past, until
  someone talks them down (two crew holding **Use** together get a teamwork bonus).
- **Pilot loo break**: stand on the red guard spot at the cockpit door the whole time the captain
  is out, and keep a lavatory clean and free for him. He walks the aisle like anyone else (and gets
  stuck behind the trolley).
- **Celebrity**: fans leave their seats to crowd the aisle around the star with camera flashes;
  hold **Use** on a fan to send them back. The star's diva requests tip big.
- **Emergency landing**: an engine bangs, the masks drop, alarms. Before the countdown ends,
  brace every row (hold **Use** at the row), stow the bags that fell out of the bins and dock the
  trolley. After a hard landing: hold **Use** on the door to blow the slide, hold **Use** on anyone
  stopping for their bags; the faster the evacuation, the bigger the bonus.
- **Toddlers (boss)**: a cabin of kids: runaways, cranky criers (hold **Use** at the row), potty
  breaks. At nap time a karaoke mic appears in the galley: hold **Use** to sing the cabin to sleep.
- **Royal family (boss)**: royals wear their rank; serve rank 1 before 2 before 3... or it's a
  breach of etiquette. The Queen's corgis escape (dash + GRAB, return them to her row), and two
  guards stand in the aisle (hold **Use** to ask one to step aside; they swap posts now and then).
- **Sports team (boss)**: chants roll through the cabin (tips x1.5, misses hurt double, some climb
  on their seats), champagne gets sprayed (slippery), giant kit bags take two bin slots, and the
  trophy gets passed around: take it from whoever has it to whoever wants it. Never drop it.

## Endless Shift & Daily Flight

Pick **Endless & Daily** on the title screen. Both keep a local top-10 leaderboard (score, crew
colours, crew size, date) in `user://overbooked_scores.json`.

- **Endless Shift**: a random plane and sky, a short boarding, then "wheels up" straight into a
  cruise that never ends. A new **wave** starts every 50 seconds: more open requests, faster
  requests, less patience, turbulence, the campaign's wildcard events and (from wave 3) big events.
  The shift is over when the cabin mood boils over. Score = tips + wave bonuses + $1 per second survived.
- **Daily Flight**: one full flight (boarding to deplaning) generated from the date, the same for
  every crew that day: route, plane, time, weather, events and one or two **twists** (VIP charter,
  loo rush, nursery flight, bumpy ride, party plane, rush hour, animal farm, short fuses...).
  Fly it as often as you like; your best run of the day counts on the daily leaderboard.

## Controls (1-4 players, local co-op)

| Action | Keyboard A | Keyboard B | Gamepad |
|---|---|---|---|
| Move | WASD | Arrow keys or IJKL | Left stick / D-pad |
| Grab / drop / serve | Space | `.` (or Enter) | A |
| Use (hold) / throw (tap while carrying) | E (or F) | `/` (or Right Shift) | X |
| Dash / shove trolley | Shift (or C) | `,` | B / RB |
| Pause | Esc | P (or Backspace) | Start |

Both keyboard layouts work on laptop and Mac keyboards (no right Ctrl or numpad needed), so two
people can share one keyboard: one on WASD, the other on the arrows with `, . /` next to them.

On the Crew Check-in screen, press **Grab** on each keyboard half or gamepad to join.

### AI crew members

Short on friends? Fill empty seats with AI flight attendants on the Crew Check-in screen:
press **Use** to add an AI crew member to the open seat (or click it), left/right to pick a
seat, up/down (or click a chip) to set its skill, and **Use** again (or the X) to send it home.
A human who joins when all four seats are taken replaces the last AI.

- **Rookie** reacts slowly and sometimes dawdles, **Pro** keeps up, **Ace** is quick and dashes.
- AI attendants wear a floating **AI** tag (colour and pips show the skill) and an AI chip in the HUD.
- They play with the same controls as you and never fight you for a task: they leave anything
  you're standing at or carrying an item for, step out of your way when idle, hand back the
  trolley when you're stuck behind it, and go for the most urgent work near them.
- They count as full crew, so the cabin gets busier and star targets scale like for humans.

Test runs: `godot -- --ai-flight --level=1 --players=2 --humans=1 --real-ai --skill=pro`
(`--human-bots` plays the humans with a selfish stand-in; `--join-ai-test` drives the check-in screen).

## Settings

Open **Settings** from the title screen, or mid-flight from the pause menu. Changes apply live
(behind the overlay when you're in a flight) and are saved when you leave. Navigate with the
keyboard, a gamepad (LB/RB switch tabs) or the mouse; **Use** resets a row to its default.

- **Display**: windowed / borderless / exclusive fullscreen, V-Sync, frame-rate cap, HUD size, FPS counter.
- **Graphics**: Low / Medium / High / Ultra presets, or tune pixel size (Chunky / Classic / Crisp),
  pixel outlines, shadows, ambient occlusion, bloom, volumetric light, FXAA, particle amount and
  weather effects. Each option shows its performance impact.
- **Audio**: master, music, sound effects, captain announcements and cabin ambience (each its own
  mixer bus), plus mute-in-background.
- **Gameplay**: language, relaxed mode, coach tips, request bubble size, when to show control hints.
- **Accessibility**: screen shake, flash intensity (lightning and screen flashes), a
  colorblind-friendly palette for request bubbles and patience bars, HUD size.
- **Controls**: remap every key of both keyboard layouts (conflicting keys swap), or reset them.

## Languages

English, Nederlands, Deutsch, Français and Español. Pick one under **Settings > Gameplay > Language**
(the default, "System default", follows the OS language and falls back to English). The settings screen switches instantly; other screens follow as you open them.
The captain's voice announcements stay in English.

- Translations live in `assets/i18n/strings.csv` (columns `keys,en,nl,de,fr,es,_where`), imported by
  Godot as one `Translation` per language (listed under `internationalization/locale/translations`).
  Keys are the English source text, so anything untranslated falls back to English.
- Code uses `tr("...")` (or `I18n.t()` in static functions, `I18n.tn()` for plurals) and translates
  const data at display time; `tools/i18n.py` collects the keys (`extract`), reports gaps (`stats`) and
  checks placeholders, `GRAB`/`USE` tokens and line breaks (`check`). See `scripts/core/i18n.gd`.
- Dev: `godot -- --lang=de ...` forces a language for one run (not saved), e.g. for screenshots.

## Air Miles, Locker, Hangar & Logbook

Every flight (campaign, endless shift or daily flight) pays out **Air Miles**: one per $1 of tips,
plus bonuses for stars, new personal bests, first clears, flight challenges, the daily flight and
achievements. The results screen counts them up and fills your **airline level** bar
(Startup Airline ... Legend of the Skies); higher levels unlock more items and upgrades.

- **Three-star challenges**: every campaign flight has three optional goals (e.g. "Reach a x4 combo",
  "Never burn a meal", "Nobody waits 20 s for the loo"), shown on the boarding pass and ticked off
  on the results screen. A toast pops up when one completes mid-flight.
- **Crew Locker**: buy and equip uniforms, hats, face items and neckwear for each crew colour
  (P1-P4), plus airline-wide trolley skins and plane liveries (colours + airline name on the hull).
  Live 3D preview; some items are achievement rewards.
- **Hangar**: small gameplay upgrades in tiers (crew sneakers, comfier seats, turbo espresso, a
  second coffee pot, smart oven, bigger trolley, roomier bins, microfibre mops, frequent flyer deal),
  plus your airline's livery and fleet.
- **Logbook**: 38 achievements (some hidden), lifetime stats and per-flight records.

## How a flight works

1. **Boarding**: passengers walk in from the jet bridge and stow their bags. When a bin is full
   they block the aisle. **Grab** their bag and put it in a bin with space, or in the crew closet.
2. **Pushback prep**: hold **Use** on the door, **Grab** open bins to close them, and dock the trolley.
3. **Pushback & taxi**: a tug pushes the plane back, then you taxi to the runway past taxiway signs
   and lights. Meanwhile, do the **safety demo** (hold **Use** on the blue spots in the aisle) and fix
   a few unbuckled seatbelts, tray tables and phones (hold **Use** on those rows). These checks
   don't time out, but the captain **holds short of the runway** until they're done, and every
   few seconds of waiting makes the cabin grumpier.
4. **Crew, seats!**: stand on a yellow **jump seat** before the takeoff roll. Anyone left standing
   is flung down the aisle, spilling whatever they're holding, and so is an unparked trolley.
5. **Service**, in acts announced by the captain: drinks & snacks, then the meal service, then free
   time, then quiet time with dimmed lights. Plus wildcard events (pick depends on the flight):
   - **Captain's coffee**: bring coffee to the cockpit door before he gets passive-aggressive.
   - **Recline & armrest wars**: hold **Use** to restore peace before it spreads.
   - **Kid on the loose**: catch the running kid (**Grab**) and return them to their seat.
   - **The wine guy**: wine is poured at the bar (hold **Use** on the water station). Three glasses
     and he starts singing; serve water instead, or hold **Use** to cut him off.
   - **Snorers & chatterboxes**: hold **Use** to nudge them.
   - **Mid-air proposal**: bring a glass of bubbly for a cabin-wide "awww" and big tips.
   - **Bins burst in turbulence**: bags tumble into the aisle; they trip crew and block passengers.
   - **Big events**:
     - **"Is there a doctor on board?"**: find the doctor (green cross), escort them to the
       patient, then bring water.
     - **Escaped dog**: chase it down and return it to its owner.
     - **Entertainment outage**: every screen dies and call bells go off; reboot the system at the
       cockpit door.
   - Plus coffee, burgers in the oven (don't burn them!), call bells, babies, toilets, trolley runs
     and turbulence.
6. **Descent**: collect the trash, dock the trolley and get everyone seated.
7. **Seats for landing → touchdown**: strap in again. The plane bounces down and the reverse thrust
   shoves loose things forward.
8. **Taxi to the gate**: sit down passengers who stand up too early (hold **Use** on them).
9. **Deplaning**: open the door. Everyone rushes for their bags. Stand by the door to wave goodbye
   (tips), return items left on seats to their owners before they walk out, and wake the sleeper.

Tap **Use** while carrying something to **throw** it: teammates catch it, and so do passengers
who want it ("Nice throw!"). Drinks splash if they hit the floor. **VIPs** (gold star) tip 2.2×
but have little patience.

Requests come at a brisk pace, with a cap on how many can be open at once
(more crew, more requests), so the cabin stays busy without drowning you. Each request shows as
a small bubble with a patience bar over the passenger; walk up to it and it expands to say what
they want and which key does what.

Passengers fiddling with bags step to one side of the aisle so the crew can slip past (other
passengers still queue behind them), and the loo queue hugs one side of the aisle too. The trolley
fills the aisle completely: nobody gets past it.

Fast service earns tips and combos, and tips earn stars. The end-of-flight breakdown adds a
happy-cabin bonus, a flawless-service bonus and a crew-seated-for-landing bonus. If the **Cabin Mood** meter fills up,
the flight diverts to Reykjavik.

## Project layout

- `scripts/core`: autoloads (input for 4 devices, audio, game/campaign state and saves)
- `scripts/voxel`: voxel mesh builder (baked AO), procedural models, pixel-art icons
- `scripts/world`: cabin builder and interactable stations (galley, oven, bins, toilets, trolley…)
- `scripts/actors`: character rig, attendants (players) and passenger AI
- `scripts/ai/crew_ai.gd`: AI crew members (`CrewAI`): play through virtual InputHub devices, claim tasks,
  yield to humans; started for every `{"ai": true}` player via `Game.flight_started`
- `scripts/flight`: level controller (phases, scheduling, scoring, camera) and `events.gd`
  (cruise acts, wildcard and big events, taxi tasks, deplaning)
- `scripts/flight/mechanics`: season-2 mechanic modules (duty-free, passports, unruly, pilot break,
  celebrity, emergency landing, toddlers, royals, sports team). `director.gd` picks the modules a
  flight needs from its mods/events and forwards the flight, coach, HUD, bot and AI-crew hooks.
- `scripts/world/airport.gd`: the airport the plane drives over (a painted layout along the
  simulated taxi route, lights, gates, tug). The plane stays put; the airport moves.
- `scripts/ui`: title, crew check-in, route map, HUD and results
- `shaders/`: pixel outline post-process (Forward+ and Compatibility variants)
- `assets/audio`: where sound effects, announcements and music belong (not in this repository)

## Dev tooling

```sh
tools/check.sh                                                   # parse/import check
godot --headless -- --test-flight --level=1 --bot --speed=3      # autopilot plays a flight
godot --headless -- --test-flight --level=1 --control-test       # physical input test
godot --headless -- --test-flight --level=1 --bot --lazy --short --systems  # rare systems
godot -- --shots=/tmp/shot --at=3 [--screen=map|join|results|modes]     # screenshots
godot -- --test-flight --mode=endless --bot --speed=4 --wave-len=15   # endless shift (short waves)
godot -- --test-flight --mode=daily --bot --short --results-shot=video_tmp/r  # daily + results screenshot
# add --shot-1080 to any screenshot run to render at a fixed 1920x1080 whatever the window size
godot -- --test-flight --level=1 --bot --short --phase-shots      # taxi/takeoff/landing shots
godot -- --mech-shot --what=dutyfree   # season-2 mechanic screenshots (passport|unruly|pilot|celebrity|
                                       #   emergency|evac|royals|toddlers|team|boss_royals|map) -> video_tmp/content
godot -- --test-flight --level=9 --bot --mech=unruly,pilot   # force-enable mechanic modules on any flight
godot --write-movie out.avi --fixed-fps 30 -- --video             # record a gameplay video (AI crew)
godot -- --cine-shots --cine=intro --at=1.3,4.2,6.4 --out=video_tmp/intro   # boot intro frames (offscreen 1080p)
godot -- --cine-shots --cine=ending --at=4,9,18 --out=video_tmp/ending      # season ending + credits frames
godot -- --no-intro                                              # skip the boot intro
godot -- --lang=fr --shot-1080 --screen=map --shots=video_tmp/fr --at=3   # any run in another language
python3 tools/i18n.py extract && python3 tools/i18n.py check     # refresh translation keys, check them
godot -- --test-flight --level=3 --bot --lazy --trace-music      # log adaptive-music states, stings, captain lines
```

Local export: `godot --headless --export-release "Linux" export/linux/Overbooked.x86_64` (needs the 4.7.2
export templates). The **Build game** action does the same for all three systems, by hand, and without sound.

## Credits and licence

Voxel art, code and levels were made for this game; sound with [ElevenLabs](https://elevenlabs.io); engine
[Godot](https://godotengine.org); fonts Pixelify Sans and Silkscreen (SIL Open Font License). Airports are real, airlines are made up. No licence chosen yet: all rights reserved.

The history was tidied before publishing: times, generated audio and working notes were left out.

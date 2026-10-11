# Overbooked ✈️

A chaotic Overcooked-style co-op game where you're the cabin crew. Board the passengers,
stow their bags, close the bins, serve drinks and hot meals from the galley or the trolley,
clean the lavatories, survive turbulence, and land with a happy cabin.

Voxel art, rendered at low resolution through a pixel-outline post-process, with real-time
lighting: sun shafts through the windows, volumetric fog, glowing call lights, oven fires
and night-flight mood lighting.

## Download a build

Every push runs the **Build game** GitHub Action (`.github/workflows/build.yml`). It exports Linux,
Windows and macOS (universal: Intel + Apple Silicon) builds with Godot 4.7.2, smoke-tests the Linux
build by letting the AI crew fly a short flight, and packages `Overbooked-linux` (.tar.gz),
`Overbooked-windows` (.zip) and `Overbooked-macos` (.zip).
Builds of `master` are published to the rolling **[latest release](../../releases/tag/latest)**
(Releases page → "Latest build"); builds of other branches and pull requests are attached to their
Actions run as short-lived artifacts.

The macOS app is ad-hoc signed, not notarized, so Gatekeeper will block the first launch. After
unzipping, either right-click `Overbooked.app` > Open, or run `xattr -cr Overbooked.app` once.

Local export: `godot --headless --export-release "Linux" export/linux/Overbooked.x86_64`
(needs the 4.7.2 export templates).

## Run

Requires **Godot 4.7** (Forward+ renderer recommended).

```sh
godot --path .            # play
godot -e --path .         # open in the editor
```

## The campaign (9 flights, 6 aircraft)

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
- **Gameplay**: relaxed mode, coach tips, request bubble size, when to show control hints.
- **Accessibility**: screen shake, flash intensity (lightning and screen flashes), a
  colorblind-friendly palette for request bubbles and patience bars, HUD size.
- **Controls**: remap every key of both keyboard layouts (conflicting keys swap), or reset them.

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

Requests arrive at an Overcooked-style pace: there's a cap on how many can be open at once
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
- `scripts/flight`: level controller (phases, scheduling, scoring, camera) and `events.gd`
  (cruise acts, wildcard and big events, taxi tasks, deplaning)
- `scripts/world/airport.gd`: the airport the plane drives over (a painted layout along the
  simulated taxi route, lights, gates, tug). The plane stays put; the airport moves.
- `scripts/ui`: title, crew check-in, route map, HUD and results
- `shaders/`: pixel outline post-process (Forward+ and Compatibility variants)
- `assets/audio`: sound effects, captain announcements and music (not in this repository)

## Dev tooling

```sh
tools/check.sh                                                   # parse/import check
godot --headless -- --test-flight --level=1 --bot --speed=3      # autopilot plays a flight
godot --headless -- --test-flight --level=1 --control-test       # physical input test
godot --headless -- --test-flight --level=1 --bot --lazy --short --systems  # rare systems
godot -- --shots=/tmp/shot --at=3 [--screen=map|join|results]     # screenshots
godot -- --test-flight --level=1 --bot --short --phase-shots      # taxi/takeoff/landing shots
godot --write-movie out.avi --fixed-fps 30 -- --video             # record a gameplay video (AI crew)
```

<h1 align="center"><img src="docs/banner-2x.png" width="100%" alt="SendIt: the SEND IT wordmark beside the lime Voltage GT driving away down a night expressway into city traffic. Thread the gap, bank the combo. Free for Mac, Windows and Linux. Open source, Godot 4, 28 cars, 5 modes."></h1>

<p align="center">
  <b>A night-highway traffic racer. Thread the gaps, chain the combo, bank it before you wreck.</b><br>
  Five game modes, 28 cars to unlock and tune, 108 kinds of traffic and police, rain, fog, dusk and neon nights, tunnels, a bridge and a police force that wants a word. Free, open source, Godot 4.
</p>

<p align="center">
  <a href="https://github.com/jedbrnth-eng/sendit/actions/workflows/ci.yml"><img src="https://github.com/jedbrnth-eng/sendit/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/jedbrnth-eng/sendit/releases/latest"><img src="https://img.shields.io/github/v/release/jedbrnth-eng/sendit?label=release" alt="Latest release"></a>
  <a href="https://github.com/jedbrnth-eng/sendit/releases"><img src="https://img.shields.io/github/downloads/jedbrnth-eng/sendit/total?label=downloads&color=ff2d95" alt="Total downloads"></a>
  <img src="https://img.shields.io/badge/macOS%20%C2%B7%20Windows%20%C2%B7%20Linux-supported-555555" alt="macOS, Windows and Linux">
  <img src="https://img.shields.io/badge/Godot-4.7-478CBF?logo=godotengine&logoColor=white" alt="Godot 4.7">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue" alt="GPL-3.0 license"></a>
</p>

<p align="center">
  <a href="#download-no-terminal-needed">Download</a> ·
  <a href="#how-to-play">How to play</a> ·
  <a href="#controls">Controls</a> ·
  <a href="#screenshots">Screenshots</a> ·
  <a href="#performance">Performance</a> ·
  <a href="#faq">FAQ</a> ·
  <a href="#how-it-works">How it works</a> ·
  <a href="#build-from-source">Build</a>
</p>

<p align="center">
  <a href="docs/demo.mp4"><img src="docs/demo.webp" alt="SendIt 0.4.0 gameplay: the KORRA R4 threading traffic in the rain, the BLAZE SS through a tunnel and a toll plaza on a neon night, a police escape in the NOCTURN, and the SOLANO GT crossing the cable-stayed bridge at dusk" width="860"></a><br>
  <sub>Rendered by the game itself (version 0.4.0, highest graphics settings, autopilot driving). The preview above is 16 seconds at 15 fps. <a href="docs/demo.mp4">Watch the 36-second video with sound</a>: it adds the title, the mode select, the new cars in the garage, a fog run and a level-up crate.</sub>
</p>

> **Status: early release (0.5.0).** New in 0.5.0: **online multiplayer** (PLAY WITH FRIENDS: Score Duel, Drag Run and Knockout for up to 8 players, live ghosts, series, ratings; see [docs/MULTIPLAYER.md](docs/MULTIPLAYER.md)). New in 0.4.0: 23 new cars (28 in the garage), 79 new traffic and police models, five game modes (Endless, Police Escape, Time Attack, Zen Cruise, Daily Challenge) with contracts and achievements, level-up crates, rain, fog, dusk and neon nights, road works, tunnels, a bridge and a toll plaza, and a lot more speed and crash effects. Playable start to finish, but expect rough edges. Issues and pull requests are welcome.

---

<p align="center">
  <a href="https://github.com/jedbrnth-eng/sendit/releases/latest/download/SendIt-macOS.zip"><img src="https://img.shields.io/badge/%E2%AC%87%20Download%20for%20Mac-Free-ff2d95?style=for-the-badge&logo=apple&logoColor=white" alt="Download SendIt for Mac, free" height="52"></a>
  &nbsp;
  <a href="https://github.com/jedbrnth-eng/sendit/releases/latest/download/SendIt-Windows-x86_64.zip"><img src="https://img.shields.io/badge/%E2%AC%87%20Download%20for%20Windows-Free-ff2d95?style=for-the-badge&logo=windows&logoColor=white" alt="Download SendIt for Windows, free" height="52"></a>
  &nbsp;
  <a href="https://github.com/jedbrnth-eng/sendit/releases/latest/download/SendIt-Linux-x86_64.tar.gz"><img src="https://img.shields.io/badge/%E2%AC%87%20Download%20for%20Linux-Free-ff2d95?style=for-the-badge&logo=linux&logoColor=white" alt="Download SendIt for Linux, free" height="52"></a><br>
  <sub>Free · about 455 to 490 MB · macOS 12+ (Apple Silicon or Intel) · Windows 10+ (64-bit) · Linux (x86-64)</sub>
</p>

## Download (no terminal needed)

SendIt isn't signed with a developer certificate or notarized yet, so Mac and Windows show a one-time warning. The steps below explain how to open it.

**Mac**
1. Click **Download for Mac**. If your browser doesn't unzip `SendIt-macOS.zip`, double-click it.
2. Open the **SendIt-0.5.0-macOS** folder inside, then drag **SendIt.app** onto **Applications** (or leave the app in that folder).
3. Open it. macOS will say it can't verify the app. Click **Done**, open **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to SendIt, then confirm. You only do this once.

**Windows**
1. Click **Download for Windows**, then right-click the zip and choose **Extract All**.
2. Open the new folder and double-click **SendIt.exe**.
3. If Windows says "Windows protected your PC", click **More info**, then **Run anyway**.

**Linux**
```bash
tar xzf SendIt-Linux-x86_64.tar.gz
cd SendIt-*-Linux-x86_64
./SendIt.x86_64
```

### Or install with one command (Mac and Linux)

Open **Terminal** (on a Mac: press `⌘ Space`, type `Terminal`, press Return), paste this line and press Return:

```bash
curl -fsSL https://raw.githubusercontent.com/jedbrnth-eng/sendit/main/install.sh | bash
```

It downloads the latest release, **verifies it against the published checksum**, installs it (to Applications on a Mac, to `~/.local/share/sendit` on Linux) and opens it. On Linux, launch it again with `~/.local/share/sendit/SendIt.x86_64`; this installer does not add an app-menu entry. On a Mac it also clears the download flag, so there is no Open Anyway step. Want to read it first? It's [install.sh](install.sh), about 70 lines.

<sub>Every release lists a `SHA256SUMS` file so you can check your download (`shasum -a 256 -c SHA256SUMS`). You need a GPU with Vulkan 1.2 drivers on Windows and Linux (any PC from the last several years); Macs use Metal. Only tested on an Apple M4 Max so far, so [tell us](https://github.com/jedbrnth-eng/sendit/issues/new/choose) how it runs on your machine.</sub>

## How to play

Pick a mode first:

- **Endless:** the classic. Three minutes, three wrecks, highest banked score wins.
- **Police Escape:** a cop is on you from GO. Every escape brings a hotter chase; survive four minutes for a bonus per wave.
- **Time Attack:** 60 seconds. Checkpoint gates add time, and every gap adds a quarter second.
- **Zen Cruise:** no police and no wreck limit, five minutes of driving.
- **Daily Challenge:** the date picks the traffic, so everyone drives the same road that day. Your first run of the day is the ranked one.

**Or race your friends online** (press `F` on the title, pad **X**, or tap PLAY WITH FRIENDS): up to 8 drivers on the same road, each other's cars as live ghosts. **Score Duel** (two minutes, top score), **Drag Run** (first to 5 km, cops out) and **Knockout** (lowest banked score is cut every 30 seconds), in series of 1, 3 or 5 rounds with a podium, a rating and head-to-head records. Mac, Windows, Linux and iPhone all play together; over the internet use a free playit.gg UDP tunnel or Tailscale. See [docs/MULTIPLAYER.md](docs/MULTIPLAYER.md).

Then drive fast down the highway and slip through the gaps between cars.

- **Thread gaps.** Pass traffic above 80 km/h with a close clearance to score. The faster and tighter the pass, the more it's worth, and squeezing between two cars (a **SPLIT**) pays extra.
- **Chain the combo.** Each gap in a row raises your multiplier. The combo points stay *live* while the 3-second window is open.
- **Bank it.** When the window runs out without a wreck, the points are banked for good. A wreck wipes whatever is still live and costs a life.
- **Watch for the police.** Pass a patrol car above 140 km/h and it gives chase, often two at once, with backup arriving every few seconds. Chasers weave through traffic, box you in and shove: just before a shove the cop's light bar strobes white and the siren whoops, so steer away. From heat 3 a rolling roadblock forms up across the road ahead, always leaving one lane open. At higher heat an interceptor SUV and a pursuit coupe join in. Slow down with a cop on top of you and you're **BUSTED**; keep your foot down and fill **EVADE** to escape for a bonus (the full bonus only after a 20-second chase). Check your mirrors: their frames flash red and blue when a lit cop is behind you.
- **Mind the shoulder.** Cones, barrels, debris, signs, water barriers and broken-down cars sit on the hard shoulder. Hit one and it's a wreck, and gaps don't score while you ride the shoulder.

**Level up between runs.** Every run pays XP and credits for your banked score, gaps, distance, best combo, police escapes and a clean run, plus three run goals at a time. Three contracts at a time ("near-miss 5 buses", "bank a x8 combo") and 33 achievements pay extra. Every level you gain earns a **crate**: a level that unlocks a car always holds that car, any other level rolls a part you don't own yet. Levels unlock 92 items: 27 more cars (the Naga XR pickup is free at level 3, the last car comes at level 45) plus paint colours, finishes, wraps, rims, headlights, underglow, exhaust flames, engine tones and number plates; spend credits to buy them, then fit them to each car in the garage. Every round has a fresh random layout of traffic and hazards, and its own weather: clear night, rain, fog, dusk or neon city (pick one in Settings if you have a favourite).

When the round ends, the **replay cam** shows your best gaps from trackside cameras before the results.

Your level, credits, garage and personal best are saved on your computer and shown on the title screen.

## Controls

| Key | Action |
|---|---|
| `W` / `↑` | Throttle |
| `S` / `↓` | Brake |
| `A` `D` / `←` `→` | Steer |
| `Space` | Handbrake |
| `C` | Change camera (chase, hood) |
| `M` | Mirrors: cycles OFF, TOP (rear-view only), SIDES (side mirrors only) and ALL |
| `R` | Restart the run; on the results screen, watch the replay again |
| `Enter` / `Space` / `Esc` | Skip the replay |
| `F11` or `Alt`+`Enter` | Fullscreen (saved, same as the setting) |
| `Esc` | Pause menu during a run (resume, settings, restart, quit to title); Settings on the title screen. A run also pauses by itself when you switch to another app |
| `F` | Title screen: PLAY WITH FRIENDS (online lobby) |
| `1`-`4` | Online race: emotes (GG, SEND IT, TOO SLOW, NICE LINE); the d-pad too |
| Any other key | Title screen: go to car select |

**Car select and garage:** `A` `D` or arrows to change car or item, `Q` `E` to switch tabs (CAR, PAINT, WHEELS, LIGHTS, EXTRAS), `W` `S` to pick a row, `Enter` to buy or fit an item (or drive, on the CAR tab), `Space` to drive from any tab, `Esc` to go back.

Gamepads work too: right and left trigger for throttle and brake, left stick to steer, **A** for handbrake, **Y** for camera, **Start** to restart, **Back** to pause. In menus, the d-pad or stick moves, **A** accepts, **B** goes back, **LB** and **RB** switch garage tabs. Keyboard controls can be rebound in Settings.

## Screenshots

<table>
  <tr>
    <td><img src="docs/screenshots/rain.jpg" alt="Rain: the KORRA R4 on a soaked road with long lamp streaks and rain leaning into the camera"></td>
    <td><img src="docs/screenshots/tunnel.jpg" alt="Neon night: the BLAZE SS in a lit tunnel with tiled walls and ceiling lights"></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/bridge.jpg" alt="Dusk: the SOLANO GT on the cable-stayed bridge under a sunset sky"></td>
    <td><img src="docs/screenshots/neon.jpg" alt="Neon city: the BLAZE SS at the toll plaza under magenta haze and billboards"></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/police-escape.jpg" alt="Police Escape: the NOCTURN with a police car close behind and the pursuit panel showing"></td>
    <td><img src="docs/screenshots/fog.jpg" alt="Fog: the VESPER R in grey fog with traffic fading into it"></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/title.jpg" alt="Title screen: the SEND IT wordmark over the cinematic attract camera"></td>
    <td><img src="docs/screenshots/modes.jpg" alt="Mode select: Endless, Police Escape, Time Attack, Zen Cruise and Daily Challenge, with contracts"></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/car-select.jpg" alt="Car select: the BLAZE SS on the neon turntable with its stat bars"></td>
    <td><img src="docs/screenshots/garage.jpg" alt="Garage PAINT tab: the RAIJIN recoloured with a bought paint"></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/crate.jpg" alt="Level-up crate: a crate bursting open to reveal the RAIJIN"></td>
    <td><img src="docs/screenshots/results.jpg" alt="Results card after a run: banked score, XP and credits"></td>
  </tr>
</table>

<sub>All images are unedited frames rendered by the game (version 0.4.0). Driving shots are autopilot runs, so the car is not always at full speed; the crate and results shots use a fresh profile, the other menu shots a test profile with everything unlocked.</sub>

<details>
<summary>All 28 garage cars</summary>

<p align="center">
  <img src="docs/garage-cars.jpg" alt="Contact sheet of all 28 garage cars at night, rear three-quarter view, each labelled with its name, from the VOLTAGE GT to the FERRO 72" width="860">
</p>

</details>

<details>
<summary>The whole traffic and police fleet: 108 models, rear three-quarter view</summary>

<p align="center">
  <img src="docs/fleet.jpg" alt="Contact sheet of every traffic and police model at night: sedans, hatchbacks, SUVs, pickups, vans, coupes, estates, buses, a coach, trucks, wreckers, fire engines, tankers, flatbeds, a camper van and the police cars" width="860">
</p>

Rendered with `tools/wheel_sheet.tscn`. The tests also audit every traffic model's wheels numerically.

</details>

## Performance

**0.4.0 was not re-measured here.** The new cars, world and effects were checked for draw cost and frame time by their own pull requests on one busy machine, so the figures below are from 0.3.1 and are a floor, not a promise. What was measured for 0.3.1, and only that: **CPU time per frame**, headless (no rendering), on an **Apple M4 Max MacBook Pro** running from source with `tools/ab_cpu.py`. Autopilot drove 3,600 frames on seed 7 with a forced police pursuit (`--pursuit=90`), 5 runs per build, interleaved (0.3.0, 0.3.1, 0.3.0, ...). The machine was heavily loaded by other work (load average 13 to 21), so treat the numbers as a rough guide.

| Build | CPU time per frame (median of 5) | Fastest run |
|---|---|---|
| 0.3.0 | 4.97 ms | 4.02 ms |
| 0.3.1 | 3.12 ms | 2.15 ms |

That is about 37% less CPU work per frame (which change saved how much was not measured separately). The two builds do not drive exactly the same run (0.3.1 changes the police and the cars, so the end-of-run `RUN_STATS` differ slightly), so this is a comparison of the same scenario, not of identical frames. **Not measured for 0.3.1:** GPU or render frame time, draw calls and hitches (the 0.3.0 figures in its release notes are not re-measured here). Mirror cost: only one mirror view is drawn per frame, and 0.3.1 starts with the top mirror only.

The game is **GPU-heavy by design**: Forward+ rendering, 2× MSAA, glow, screen-space reflections, SSAO, volumetric fog and dense traffic. **AUTO quality** (on by default) steps graphics down one tier if the slowest frames stay over 25 ms for 5 seconds. On a slower GPU, open **Settings** (`Esc` on the title screen) and try the **LOW** quality preset (it turns the mirrors off), set **Mirrors** to TOP or OFF, or lower shadows, glow and draw distance. I haven't measured any other hardware yet, so if you try it, please [open an issue](https://github.com/jedbrnth-eng/sendit/issues/new/choose) with your frame rate.

## Sound

0.3.1 replaces most of the audio with sounds synthesized by SendIt's own scripts in `tools/audio/`: a layered engine with three characters (V8, turbo straight-six, rotary) and load and overrun loops, road loops (tyre roll, rumble strip, shoulder grit, barrier scrape), crashes graded by severity, score and menu sounds, and police sirens, shove whoops and roadblock air horns. The recorded pass-bys, tyre squeal, road roar and wind are kept. Everything runs through separate buses with ducking under crashes and a limiter on the master.

It was checked with measurements (loudness, peaks, clicks) and an automatic classifier, **not by ear on a range of speakers**, and some sounds still read as synthetic. Judge it by ear: [listen to 0.3.0](docs/audio-demo/scenario_before.ogg) and [listen to 0.3.1](docs/audio-demo/scenario_after.ogg) playing the same 60-second scenario, or see [`docs/audio-audit.md`](docs/audio-audit.md) for the numbers.

## What's inside

- **A streamed highway.** A 4+4 lane road generated as you drive, with sign gantries, sodium lamp pools, wet-road reflections and a procedural glass skyline matched to a Shanghai night HDRI. Every 3.6 km it runs through road works, two tunnels, a toll plaza and a lit cable-stayed bridge, with message signs and billboards along the way.
- **Five looks.** Clear night, rain (lamp streaks on a soaked road, spray and drops on the lens), fog, dusk and neon city. AUTO picks one per run.
- **Game feel.** Speed streaks and blur, near-miss pop-ups and call-outs, slow-mo on the biggest misses, crash debris and sparks, tyre smoke, a police light wash, and synthesized menu and run music. Each effect has a switch in Settings > GAME FEEL.
- **Traffic with manners.** 84 cars at a time follow each other with the Intelligent Driver Model, change lanes only when there's room, and get knocked aside when you hit them.
- **Police with a plan.** Patrols and parked cops, a chase brain that weaves, boxes and shoves (with a white-strobe and whoop warning first), rolling roadblocks from heat 3, heat levels that bring in faster units, and difficulty that ramps up quickly with distance.
- **Hazards on the hard shoulder.** Cones, drum barrels, tyres, crates, pallets, planks, ladders, chevron signs, warning triangles, water and Jersey barriers and broken-down cars, laid out from each round's seed.
- **A Thai roadside.** Palms, bus shelters, motorbike-taxi stands, spirit-house shrines, food stalls, parked tuk-tuks, neon shop signs in Thai and English, bare expressway piers and lane-signal gantries beyond the barriers.
- **Mirrors.** A rear-view mirror and two side mirrors (`M` cycles OFF, TOP, SIDES and ALL; new settings start with TOP). The frame flashes red and blue when a lit police car is behind you.
- **Replay cam.** At the end of a round the game replays up to four of your best gaps from trackside cameras, with a slow-motion moment and a caption. Press `R` on the results screen to watch it again, or turn it off in Settings.
- **28 drivable cars** with their own handling, hitbox, camera and engine sound, one new car every few levels from the **Voltage GT** (the all-rounder, level 1) and the wrapped **Naga XR** street pickup (free at level 3) up to the **SOLANO GT** (level 40) and **ORRIN GT** (level 45). Hot hatches, seventies muscle, nineties coupes, grand tourers and a mid-engine hypercar. The Rotor FX is built by the Blender scripts in `tools/blender/`; the rest were made with Meshy (owned or CC0 community models) and cleaned up by the scripts in `tools/meshy/`. Every car takes every garage part.
- **A garage and progression.** Levels, XP, credits, run goals, contracts, 33 achievements, level-up crates and 102 garage items (10 starters, 92 to earn, cars included), each car with its own loadout, saved to `profile.cfg`.
- **Settings.** Volume (master, music, effects), weather, game-feel effects, a quality preset or separate shadows, glow and draw distance, mirrors and mirror size, replay on or off, fullscreen, field of view, starting camera and keyboard rebinding, saved to `settings.cfg`.
- **108 traffic and police models** (sedans to fire engines, tankers and a camper van; eight police cars from patrol saloons to interceptor SUVs at heat 3 and 4) with glowing lamps and flares, rolling and steering wheels, and a synthesized engine with gears and a redline, plus recorded pass-by audio (see [Sound](#sound)).
- **Collisions that follow the car's angle.** Contacts use rotated, body-sized boxes, so a car turned mid lane-change hits where it looks like it should, and a car you hit stays solid.
- **Online multiplayer.** Up to 8 drivers over ENet (UDP port 24778): same seeded road, live ghost cars, a synced 3-2-1-GO, live places and a rival ticker, three race types, series points, a podium, an Elo rating and head-to-head records saved on your machine. A headless net smoke (host plus clients on one machine) runs in the gate.
- **Smooth by design.** Physics interpolation, a camera that follows the interpolated car, ramped keyboard steering and eased lane changes, each covered by tests.

## How it works

```
Boot (input map, launch args, Settings) ─► Main ─► Highway (streams road + city around the player)
                                             ├──► ShoulderHazards (seeded per round) · RoadsideProps (PropKit)
                                             ├──► PlayerCar (CarCatalog + CarStyle) ── ChaseCamera / hood cam
                                             ├──► TrafficManager ── IDM following, lane changes, oriented-box contacts
                                             │      └─► PassRules ─► GapScorer ─► RunSession ─► BestStore
                                             ├──► PoliceManager ── patrols, chase brain, Pursuit (heat, EVADE / BUSTED), PoliceFleet
                                             ├──► Mirrors (rear-view + side SubViewports) · ReplayRecorder ─► ReplayDirector
                                             ├──► RunReward ─► Profile (XP, credits, unlocks, goals) ─► ProfileStore
                                             └──► Title · CarSelect (garage) · HUD · Pause / Settings · Results · Audio
```

- **Scenes are built in code**, so every change shows up in a diff. [`scenes/main.tscn`](scenes/main.tscn) is a single node.
- **`CarModel`** normalises any glTF car: it scales to a target length, finds where the tyres touch the road, adds lamp lenses and flares, and rigs each wheel with a spin pivot (single tyres and whole-axle meshes both work).
- **`GapScorer`**, **`PassRules`**, **`RunReward`**, **`XpCurve`**, **`UnlockCatalog`** and **`Settings`** are pure logic with no nodes, so scoring, rewards and settings are unit-tested directly.
- **Audio** is mixed in a bus layout (engine, road, siren, effects, UI, music) with ducking and a limiter on the master.

## Testing

`tools/gate.sh` is the one command that matters. It imports the project, runs **481 unit tests** headless, drives the car on autopilot for 600 frames, then races real headless multiplayer peers against each other over localhost (`tools/net_smoke.sh`: every peer must agree on every result), and fails on any `SCRIPT ERROR` or `ERROR` line. CI runs it on every push and pull request; the Release workflow runs it again, exports all three platforms, and launches each exported build on its own operating system before publishing.

Notable tests: scoring maths and pass validity, mirror modes and per-car mirror anchors, the replay recorder (bounded memory, 30 Hz sampling, it never changes the run) and its highlight picker, Meshy model budgets (triangles, file size, our own material names, no brand words), rotated-box contacts (including the struck-car exploit), shoulder hazards, XP and credit caps, unlocks and goals, profile and settings save files (including a corrupt file), traffic and highway streaming, police rules and chase brain, handling and smoothness guarantees, audio loop import settings (a past click bug), a wheel-rig audit of every traffic model at every spin angle, and a licence check that every asset is credited.

## Build from source

You need [Godot 4.7](https://godotengine.org/download) (standard build, not .NET).

```bash
git clone https://github.com/jedbrnth-eng/sendit.git
cd sendit
godot --path .                 # play
tools/gate.sh                  # tests + headless smoke run
scripts/export.sh              # build the three downloads into dist/ (needs the export templates; macOS build needs a Mac)
```

The first launch imports about 150 MB of assets, which takes a minute. See [CONTRIBUTING.md](CONTRIBUTING.md) for launch arguments, the project layout and how to capture before/after frames.

## FAQ

**Is it safe? Windows and macOS warn me.**
The warnings appear because the download isn't code-signed or notarized (that costs money each year). The source is all here, every release is built by the public [Release workflow](.github/workflows/release.yml), and `SHA256SUMS` lets you check your download. The one-line installer verifies it for you.

**It won't start, or it's slow.**
It needs Vulkan 1.2 drivers on Windows and Linux (Metal on a Mac). Update your graphics driver first. If it's still slow or crashes, open a bug report and include your GPU and frame rate.

**Where is my progress saved? How do I reset it?**
In Godot's per-user data folder: `~/Library/Application Support/Godot/app_userdata/SendIt` on a Mac, `%APPDATA%\Godot\app_userdata\SendIt` on Windows, `~/.local/share/godot/app_userdata/SendIt` on Linux. `best.cfg` is your personal best, `profile.cfg` your level, credits, unlocks and loadouts, `garage.cfg` your last car and `settings.cfg` your settings. Delete a file to reset it (Settings also has a reset button for the settings).

**Does it work with a controller?**
Yes. See [Controls](#controls).

**Can I mod it or use the assets?**
The code is GPL-3.0. Each asset keeps its own licence, listed in [CREDITS.md](CREDITS.md) (mostly CC0; the Blender-built Rotor FX is original work under GPL-3.0, and the Meshy-made cars and props are owned by the project and released under GPL-3.0). The Voltage GT is modified from a CC BY 4.0 model and needs attribution.

**Is there multiplayer or more tracks?**
Not yet. 0.4 is one highway with five weather looks, 28 cars with a garage, and five single-player modes. Ideas are welcome as [feature requests](https://github.com/jedbrnth-eng/sendit/issues/new/choose).

## Privacy

SendIt is an offline single-player game: no account, no analytics, no telemetry and no network requests. The only files it writes are `best.cfg`, `profile.cfg`, `garage.cfg` and `settings.cfg` in Godot's per-user data folder.

## Project layout

```
scripts/       game code (core, world, vehicle, traffic, police, score, progress, ui, audio)
assets/        models, textures, HDRIs, audio, fonts and icon (every file credited in CREDITS.md)
tests/         unit tests (run by tools/gate.sh)
tools/         gate, capture, perf, probes, asset scripts, the Blender car generators (tools/blender) and the Meshy clean-up pipeline (tools/meshy)
install.sh     one-line installer for macOS and Linux (checksum-verified)
scripts/ci/    pinned Godot install, exported-build smoke tests, installer test, Windows exe check
.github/       CI and Release workflows, issue and PR templates
```

## Credits

Cars, city kit, textures, HDRIs, recorded sounds and fonts come from CC0 and openly licensed packs by Kenney, Quaternius, Poly Haven, ambientCG, BigSoundBank and others. The Voltage GT is modified from *CarConcept* by Eric Chadwick (© 2024 Darmstadt Graphics Group GmbH), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The Rotor FX is an original model made for SendIt in Blender. The Naga XR, Kaze RT and Kaiju R, the two new police cars and the shoulder and roadside props were generated with Meshy on the owner's paid Pro plan (whose terms give the customer ownership of the output, so they are not CC0), cleaned up by the SendIt scripts in `tools/meshy`, checked for real logos, and released under this repository's GPL-3.0. The newer garage cars, most traffic and police models and the road-works props are CC0 community models from Meshy, credited per model. The full list with links and licences is in [`CREDITS.md`](CREDITS.md). Most of the sound is synthesized by the scripts in `tools/audio/` and dedicated to the public domain (CC0) by the owner. All brands in the game are fictional.

## License

SendIt is free software under the [GNU GPL v3.0](LICENSE), © 2026 Jed Brown. You can use it, study it, change it and share it. If you pass it on, modified or not, you must keep the copyright and credit to Jed Brown, release your full source under GPL-3.0 too, and say what you changed. Cars, sounds, fonts and other third-party assets keep their own licenses, listed in [`CREDITS.md`](CREDITS.md).

Want to improve it? Please send your changes here as a pull request instead of making a separate copy ([CONTRIBUTING.md](CONTRIBUTING.md)). The SendIt name and icon are not covered by the license, so a fork needs its own.

# Changelog

## [Unreleased]

## [0.5.0] - 2026-12-20

Online multiplayer: race up to seven friends on the same road, on Mac, Windows, Linux and iPhone.

### Added
- **Online multiplayer: PLAY WITH FRIENDS.** Press `F` on the title (pad X, or the touch button). One player hosts a room on a UDP port (default 24778), up to seven friends join by `host:port` (hostnames work, so a playit.gg tunnel or Tailscale name is fine; the last address is remembered; a wrong version is turned away with a clear message). Everyone drives the same seeded road with their own traffic and police; rivals are live ghosts (their own car and paint, see-through, a glow pool in their grid colour, a name tag with their place). GO is synced to the host's clock. Three race types: **Score Duel** (2:00, top banked score), **Drag Run** (first to 5 km, police on) and **Knockout** (lowest banked score cut every 30 s; cut drivers spectate). Series of 1, 3 or 5 rounds with 10-6-4-3-2-1 points, a podium with every driver's numbers, ready-up and an auto-start between rounds, and a rematch. Live place and gap HUD, rival ticker (lead changes, passes, wrecks, cuts), a red pulse in the final 10 s, four emotes (1-4 / d-pad / touch). Online runs don't pause (Esc shows a menu over the running race) and never end on wrecks. A host who leaves lets everyone finish the round alone; a driver who drops is DNF. Rating (Elo), rounds, wins and head-to-head per rival are kept in `multiplayer.cfg`; each round pays normal run XP plus a placing bonus capped at 1000 XP a day. See `docs/MULTIPLAYER.md`.
- `tools/net_smoke.sh`, run by `tools/gate.sh`: real headless host and clients on 127.0.0.1 race a two-round duel (one client sending junk packets), a knockout, a drag run, a host who quits, a wrong-version join and a join to nobody; every peer must agree on every result. `--mp-demo=N` races N offline bot ghosts for captures and `tools/perf.sh`.
- The iOS build asks for Local Network access (needed to join a friend on the same Wi-Fi).

## [0.4.0] - 2026-12-15

23 new cars (28 in the garage), 79 new traffic and police models, five game modes, weather, tunnels and a bridge, level-up crates, and a lot more feel.

### Security
- **Releases carry a build attestation**: a record, signed through GitHub, that the three downloads were built by the release workflow from a given commit. Check one with `gh attestation verify SendIt-macOS.zip --repo jedbrnth-eng/sendit`.
- The release workflow accepts only a plain `x.y.z` in `VERSION` and passes values to its scripts through the environment.

### Added
- **23 new garage cars, 28 in all.** ZENKO R3, OKARI GT, HALO S, VESPER R, KORRA R4, SOREN GT, TAMA RR, MAPLE 76, RUCKER 70, RAIJIN, PYRA SS, VANTOR GT, HAKONE GT, CALDER 73, ARGENT 55, BRAWN SR, FERRO 72, BLAZE SS, NOCTURN, HARLAN HC, AERIS GT, SOLANO GT and ORRIN GT, unlocking from level 4 to level 45 with one car per level. Each has its own handling, hitbox, camera and engine character, and every one takes every garage part. They are Meshy community models (CC0) cleaned up by `tools/meshy`, with fictional names and every real badge, plate and wordmark painted out. `docs/garage-cars.jpg` shows them all.
- **79 new traffic and police models, 108 in all.** Sedans, hatchbacks, SUVs, pickups, vans, coupes, estates, an MPV, a microcar, a taxi, a school bus, city buses and a coach, a semi tractor, wreckers, fire engines, tankers, flatbeds, a box truck and a camper van. Work trucks keep to the slow lane and are rare. Six new police cars: a white and a night-livery SUV (heat 3 and 4), an eighties sheriff car, a city sedan, a chequered patrol saloon and a state trooper.
- **Weather and time of day.** Each run picks one of five looks: **clear night**, **rain** (a soaked road with long lamp streaks, rain that leans into the camera, spray behind cars and drops on the lens), **fog** (dense from about 100 m), **dusk** (a sunset sky with the city lights on) and **neon city** (magenta haze, cyan lamps, more billboards). Settings > WEATHER sets AUTO or a fixed look; `--weather=<id>` forces one. The wet-road streaks are drawn in the road shader, so they also show on LOW.
- **More road to look at.** A 3.6 km pattern streams with the road: **road works** with flashing lamps, an excavator, a dump truck and a tower crane; **tunnels** with tiled walls, ceiling lights and jet fans; a lit **cable-stayed bridge** over a river; an electronic **toll plaza**; amber **message signs** that match the weather ("WET ROAD / REDUCE SPEED", "SEND IT? / MAYBE DON'T"); lit **billboards** for fictional brands; a denser skyline and broadleaf trees among the palms.
- **Game feel.** The view widens with speed and kicks on near misses, wind streaks and a radial blur at speed, a floating `+points` pop-up on the car you just passed, call-outs (NEAR MISS, CLOSE!, THREAD THE NEEDLE!, INSANE!), a combo meter that swells and flashes, a short slow-mo on the biggest misses, debris, glass and sparks on crashes, tyre smoke on hard steering, a red and blue glow from the screen edges with a cop close behind, and screen wipes and a cinematic title camera between menus. Every effect has a switch in Settings > GAME FEEL (`--fx=off|lite|full` for all of them).
- **Music.** Two synthesized loops, one for the menus and one for the run, crossfading between screens, on the existing MUSIC VOLUME slider. Pass-bys now glide in pitch as cars go by.
- **Game modes.** After the title you now pick how to play: **Endless** (the classic three-minute run), **Police Escape** (a cop is on you from GO at heat 2; every escape brings a hotter chase and more roadblocks; survive 4:00 for a bonus per wave), **Time Attack** (60 seconds; checkpoint gates across the road add time, each gap adds a quarter second), **Zen Cruise** (no police, no wreck limit, five minutes) and the **Daily Challenge** (the date picks the seed, so everyone drives the same traffic that day; your first run of the day is the ranked one, later runs are practice; daily best and streak kept). Each mode keeps its own best. `--mode=endless|police|time|zen|daily`, `--screen=modes`, `--ta-start=<s>`, `--daily-date=YYYY-MM-DD`.
- **Contracts and a career ladder.** Three contracts at a time ("near-miss 5 buses", "bank a x8 combo", "escape a heat 4 pursuit", ...) whose progress carries over between runs; a finished one pays XP and credits and a new one takes its slot. 33 achievements in bronze, silver and gold with drawn icons. Both show on the mode select and on the results card, with what this run added. Contract and achievement XP counts toward levels and crates. Older saves load fine and start a fresh career (profile version 3).
- **Juice hooks** for HUD, camera and audio work: `main.events` (`RunEvents`) emits `near_miss(kind)` (car, truck, bus, cop, oncoming), `close_shave`, `split_gap`, `combo_tier_changed` (x2, x4, x6, x8, x10), `combo_banked`, `combo_wiped`, `checkpoint`. Gap scoring maths is unchanged (a test replays 300 passes with and without the hooks).
- **Level-up crates.** Every level you gain now earns a crate. Open it from the results card, the title screen or the garage (C or pad Y, or the CRATES button on touch): it drops in, shakes, glows in its rarity colour and bursts open. A level that unlocks a car always holds that car, free (cars are never left to luck). Any other level rolls a part you don't own yet (paint, finish, wrap, rims, lights, flames, engine tone, plate), common to legendary, up to five levels early; with nothing left it pays credits, and a part you bought before opening pays half its price back. What a crate holds is rolled when you earn it and saved with it, so reloading never rerolls it. Saves from before crates get one welcome crate. No real money: crates only come from levelling up. `--crate-demo=<item id>|credits|next` shows a demo crate (never saved).
- **A run pauses when you switch away.** Alt-tab or click another app during the countdown or a run and the pause menu comes up instead of the car driving on into traffic. Coming back does not resume by itself: pick RESUME when you are ready. The title screen, the results and autopilot runs are not paused. `--no-focus-pause` turns it off (for filming); `tools/probe_focus_pause.gd` checks it headless.

### Changed
- **Bought colours look like the swatch.** The paint shader recoloured in linear light but measured each car's texture in sRGB, so a new paint came out darker and dustier than the colour you paid for (hot pink on a dark car looked worst). Both are linear now.
- **Lamps sit on the body and the glass is clean.** Generated headlight and tail-light strips follow the car's own surface instead of hanging off the bounding box (some floated up to 60 cm in front of the bumper), flares sit on the lens, and windows are picked by texture samples that agree across each face, so the black "teeth" round windscreens and the smears on roofs are gone. Two traffic models that still looked wrong up close (a van and a box truck with no back wall) were pulled.
- **Screens fit together.** The PURSUIT panel no longer sits under the touch BRAKE pad, the police lights are one effect instead of two stacked ones, Zen Cruise shows no wreck counter, and each mode gets its own results header (SURVIVED, OUT OF TIME, CRUISE OVER, TIME UP).

### Fixed
- **Paint, wraps and rims did nothing on most cars.** Only the Voltage GT and Naga XR took garage parts: on the KAZE RT, KAIJU R, ROTOR FX, ZENKO R3, OKARI GT, HALO S and VESPER R a bought paint, finish, wrap, rim, headlight colour, underglow, flame colour, engine tone or plate style changed nothing. Every car now takes every part: the garage reads the paint and rim surfaces from the model itself, and on the scanned cars a new paint recolours the baked texture (shading and panel lines stay; light trim like white skirts and roof stripes takes the paint too, so Midnight Black is black all over). A car that truly can't take a part shows it greyed out instead of selling it. Metal-flake finishes (Pearl, Metallic, Glitter) no longer show black specks.
- **Run goals no car could finish.** Drag keeps every car below its listed top speed (the Voltage GT's 310 is about 267 km/h on the road, the fastest car about 274), so "Hit 285 km/h" could never be met and "Hit 270 km/h" only in the Kaze RT. A goal leaves its slot only when it is met, so one of the three goal slots could be stuck for good: from level 19 unless you drove the Kaze RT, from level 25 in any car. Speed goals are now 220, 230, 238, 244 and 248 km/h and the longest distance goal is 10 km instead of 12 (a perfect, empty-road run in the slowest car covers about 12.7 km); a test drives every garage car flat out and fails if a goal is out of reach. Saves holding one of the old targets get the current one for their level.

### Known gaps
- The downloads are about twice the size of 0.3.1's (about 455 to 490 MB instead of 210 to 240 MB), mostly from the new cars, traffic and props.
- The world, weather and game-feel changes were measured for frame cost only on one machine (Apple M4 Max), and those runs were taken while other work was running. If it runs slow for you, try the LOW preset or turn SPEED EFFECTS and PARTICLES to LITE, and please tell us your GPU and frame rate.
- The music and the new effects were checked with measurements and by looking at captured frames. How they feel is your call.
- The phone build (touch, tilt and wheel steering) is in the code but not released yet. This release is for Mac, Windows and Linux.

## [0.3.1] - 2026-10-29

Much harder police, four mirror modes, smoother streaming, new sound, and the Naga X is retired.

### Added
- **Mirror modes:** `M` now cycles OFF, TOP ONLY, SIDES ONLY and ALL, and Settings shows the same four. Settings files from 0.3.0 are migrated (REAR becomes TOP ONLY, ALL stays ALL). `--mirrors=off|top|sides|all` (`rear` still works and means `top`).
- **Police shoves are telegraphed:** before every shove the cop's light bar strobes white and the siren whoops (0.9 s of warning early in a run, 0.5 s at full difficulty).
- **Rolling roadblocks** from heat 3: two or three units form up across the road about 400 m ahead and roll at 115 to 135 km/h, always leaving one lane open. Once you are past a unit it joins the chase or stands down.
- **AUTO quality** (Settings, on by default): if the slowest 5% of frames stay over 25 ms for 5 seconds during a run, graphics step down one tier. It never steps back up by itself and never turns mirrors back on; the settings menu says when it has stepped down.
- **New sound:** a layered engine with three characters (V8, turbo straight-six, rotary), each with load and overrun loops at seven RPM points, gear shifts, overrun pops, turbo and blow-off; new road loops (tyre roll, rumble strip, shoulder grit, barrier scrape); crashes graded by severity; synthesized score, menu and police sounds (wail, yelp and phaser sirens, shove whoops, roadblock air horns). See "Sound" in the README and `docs/audio-audit.md`.
- `tools/ab_cpu.py` (load-robust CPU-time and draw-count A/B between checkouts), `tools/perf.sh` now reports frame-time percentiles (`PERF_DIST`), scene size (`PERF_STRUCT`) and per-mirror draw counts, plus `tools/hitch_report.py`, `tools/probe_police_pressure` with `tools/police_pressure.py`, `tools/probe_prewarm`, `tools/probe_stream_cost`, `tools/probe_traffic_cost`, the audio tools in `tools/audio/` and `tools/audio_scenario.tscn`.
- Launch arguments: `--roadblock=<frame>`, `--no-bake`, `--traffic-brute`, `--auto-quality` (AUTO quality also in autopilot and capture runs, where it is off by default), `--perf-csv=<path>`, `--perf-sys`, `--perf-headless`. `TESTS_ONLY=<name>` runs only matching test files.

### Changed
- **The police are much harder.** Patrols are closer together and spot you from further away, chasers are faster than a 230 km/h cruise (every garage car still outruns them flat out), two can chase from the first pursuit, backup comes every 10 seconds early in a run and every 3.5 seconds at full difficulty with up to five chasers, and difficulty ramps twice as fast (full at 4.5 km instead of 9 km). Getting busted is easier: a chaser within 12 to 14 m while you are under 35 to 55 km/h. Escaping takes a clean, fast getaway.
- **Escape bonus:** an escape pays the full bonus only after 20 seconds of chase; quicker escapes pay a share (at least a quarter).
- **Mirror defaults:** new settings start with the top mirror only (it was all three). The LOW preset turns mirrors off; MEDIUM and HIGH use the top mirror. Mirror views no longer draw the moon's shadow cascades.
- **The Naga XR is now the free level-3 pickup** (it was level 20 for 10,000 credits). Saves that used the Naga X move to the Naga XR: last car, loadout, plate and owned car. If a save has both, the Naga XR's own data wins.
- **Smoother streaming:** identical roadside furniture in each new road chunk is merged into shared meshes instead of one node per piece (meshes over 2,000 triangles keep their own instance so level of detail and culling still work). Models for traffic, police, hazards and props are loaded and built a few at a time on the main thread during the first seconds of a round instead of the first time they appear (skipped in headless runs).
- Traffic finds the car ahead with a sorted index instead of checking every pair; the results are identical (a test steps both versions side by side).
- **Audio mix:** separate engine, road, siren, effects, UI and music buses, ducking under crashes, and a limiter on the master. One-shots ship as Ogg Vorbis; loops stay 16-bit PCM with importer loop points. The recorded pass-bys, tyre squeal, road roar and wind are kept; the old engine loops, Kenney one-shots and siren recordings are gone.
- The `PERF` line no longer counts hitches itself; `PERF_DIST` reports frames over 20, 25, 33 and 50 ms with percentiles.
- The test runner fails when it runs zero tests, and `tools/gate.sh` logs go to a per-checkout temp folder.
- CREDITS.md has rows for every sound set, and a new test (`test_licenses.gd`) fails if any file under `assets/` has no row or a row matches no file.

### Removed
- **The Naga X** (the Blender-built pickup from 0.2.0), with its model, wrap texture, generator script and screenshot. The garage now has five cars.

### Fixed
- Part throttle could sit on the rev limiter (the engine treated exactly 80% throttle as full throttle).
- Two tracked Python cache files under `tools/blender/` were removed (they are now ignored).

### Known gaps
- The new sounds are synthesized and were checked with measurements and an automatic classifier, not by ear on a range of speakers. Some still read as synthetic (the rumble strip, the traffic hum, some crash layers). Feedback is welcome.
- The police tuning was checked with autopilot probes, not with a group of players. It may feel too hard; tell us.
- Performance was only measured on one machine (Apple M4 Max) while other work was running. See the README for what was and was not measured.

## [0.3.0] - 2026-10-27

Mirrors, a replay of your best gaps, a new pickup, rebuilt cars and a Thai roadside.

### Added
- **Mirrors:** a rear-view mirror (top centre, bigger in the hood cam) and two side mirrors, flipped like real mirrors. A lit police car behind you makes the mirror frame flash red and blue. `M` cycles OFF, REAR and ALL during a run; Settings has **Mirrors** and **Mirror Size**. Only one mirror view is drawn per frame (with all three on, the rear-view updates every second frame and each side mirror every fourth).
- **Replay cam:** when a round ends, the game replays up to four of your best gaps from trackside cameras with a slow-motion moment, letterbox bars and a caption (points, clearance, speed, SPLIT). Any of `Enter`, `Space`, `Esc` or the pad's **A** skips it. Press `R` (pad **X**) on the results screen to watch it again. Settings has a **Replay** on/off switch.
- **Naga XR**, a new widebody street pickup with a full printed wrap that can be repainted. It unlocks at level 20 for 10,000 credits.
- **Thai roadside:** palms, bus shelters, motorbike-taxi stands, spirit-house shrines, food stalls, parked tuk-tuks, neon shop signs in Thai and English, bare expressway piers and lane-signal gantries beyond the barriers. It is visual only and doesn't affect collisions.
- **Police variants:** from heat 3 an interceptor SUV joins the chase, and from heat 4 a pursuit coupe. Both are fictional, with no badges. The low-heat fleet is unchanged.
- `tools/meshy/`: the scripts that turned Meshy output into game assets (orient, scale, cut and rebuild the wheels, decimate, rebake, paint out lettering, build materials). They read the API key from a file outside the repository and never store it.
- `tools/perf.sh` (frame cost on the real renderer, vsync off), `tools/probe_mirrors`, `tools/probe_roadside`, `tools/probe_police_variants` and `tools/make_maxed_profile.gd` (a level-50 test profile). Launch arguments: `--mirrors=off|rear|all`, `--replay-at-end`, `--replay-test`.

### Changed
- **Kaze RT and Kaiju R have new models**, made with Meshy and cleaned up for the game. Their handling, unlock level and garage id are unchanged, so saved garages still work. The Kaiju R's hitbox is 2 cm narrower (1.18 m) to match the new body. The old Blender generators are still in `tools/blender/`.
- **Shoulder hazards have new models** (two kinds of cone, drum barrel, tyre, crate, pallet, plank pile, ladder, water barrier, Jersey barrier, chevron A-frame, warning triangle and a broken-down sedan). Their collision boxes and the seeded layout are unchanged.
- The HUD combo cluster moves down below the rear-view mirror when the mirror is shown.
- Performance: small roadside and hazard props are not drawn beyond 350 to 500 m (they were a few pixels there but still a draw call each), repeated neon-sign parts share one mesh, and the replay recorder caches each car's model key instead of rebuilding it for every car on every sample. Measured on an M4 Max at 1080p, 0.3.0 with all mirrors runs at about 9.1 ms a frame, against 8.3 ms for 0.2.0 (see the README).
- The `PERF` line now counts frames over 25 ms and 50 ms, and `tools/wheel_sheet.tscn` includes the new police cars.
- The new assets are Meshy Pro output, owned by the project owner and released under the repository's GPL-3.0. They are listed as such in CREDITS.md (not CC0).

### Fixed
- Short freezes (66 to 70 ms) in long pursuits: the first build of each new police car took about 100 ms, and the first load of each prop 10 to 60 ms. Both are now done when the round starts.
- `tools/wheel_sheet.tscn` printed script errors after its last model while quitting.

## [0.2.0] - 2026-10-26

A garage, a reason to keep playing, a settings menu, four new cars and a hazardous hard shoulder.

### Added
- **Garage and car select** between the title and the run: a turntable preview with stat bars, and five tabs (CAR, PAINT, WHEELS, LIGHTS, EXTRAS) for paint colour, finish and wraps, rims, headlight colour, underglow, exhaust flames, engine tone and a number plate (custom text is filtered). Each car keeps its own loadout. Keyboard and gamepad.
- **Four new cars**, each with its own handling, hitbox, camera and engine pitch: **Naga X** (slammed widebody street pickup: heavy, wide, tough), **Kaze RT** (fastback coupe: the pack's top speed), **Kaiju R** (boxy AWD coupe: planted, hard to kill) and **Rotor FX** (light, twitchy and fragile). All are fictional and generated by the Blender scripts in `tools/blender/`.
- **Progression:** XP and credits after every run (banked score, gaps, distance, best combo, police escapes, a clean run), levels up to 50, 79 garage items (10 free starters, 69 to earn or buy), three run goals at a time, and a level-up banner with the new unlocks on the results screen. The title screen shows your level, the next unlock and your goals. Saved in `profile.cfg`.
- **Settings menu** (Esc on the title screen, or Settings in the pause menu): master, music and effects volume; a LOW / MEDIUM / HIGH quality preset or separate shadows, glow and draw distance; fullscreen; field of view; starting camera; keyboard rebinding; reset to defaults. Saved in `settings.cfg` and applied at start-up.
- **Pause menu** (Esc or the pad's Back button during a run): resume, settings, restart, quit to title.
- **Shoulder hazards:** cones, barrels, debris, signs, water barriers and broken-down cars on the hard shoulder. Hitting one is a wreck, like hitting traffic. Parked police avoid them.
- `tools/film_hazard_crash.gd` films a scripted shoulder-hazard crash for the demo video; `tools/wheel_sheet.tscn` now includes the garage cars.
- Launch arguments for testing and captures: `--car=<id>`, `--screen=select`, `--menu=settings|pause`, `--settings-file`, `--garage-file`, `--profile-file`, `--loadout`, `--plate`, `--windowed`.

### Changed
- **The hero car is now the Voltage GT,** rebuilt from the CarConcept model (CC BY 4.0, credited in game and in CREDITS.md): lighter mesh, lime and black paint, an aero kit.
- **Every round gets a fresh random seed,** restarts included, so traffic and hazards differ each time. `--seed=<n>` still pins a round; autopilot and capture runs default to seed 7.
- **Collisions follow the cars' rotation:** contacts use rotated, body-sized boxes instead of axis-aligned ones, so a car that is turned at an angle hits (or misses) where it looks like it should.
- **Esc now pauses** the run instead of leaving it. Quit to the title from the pause menu.
- **Fullscreen has one setting:** `F11` and `Alt`+`Enter` still toggle it, and now update and save the same value the settings menu shows.
- License changed from MIT to GPL-3.0 for all new work. Versions released before this change stay available under MIT.

### Fixed
- After hitting a car you could drive on through it at its speed (the hit only counted once). Struck cars now stay solid.
- Gap points could be farmed: driving on the shoulder no longer scores gaps, and each car pays for a limited number of passes (a chasing police car re-arms).
- A run that quit right after a gap (capture and proof runs) could print a script error: the world now stops before the audio is freed.


## [0.1.0] - 2026-10-23

First public release.

### Added
- **The game:** a night-highway traffic-weaving racer. Three minutes, three wrecks, a streamed 4+4 lane highway under a neon skyline, and 84 cars of traffic with lane changes and following behaviour.
- **Gap scoring:** thread the gaps at speed to build a combo and multiplier; a combo banks when its 3-second window runs out, and a wreck wipes whatever is still live. Close passes and splits score extra.
- **Police pursuits:** patrol and parked cops, chase AI that weaves, boxes and rams, a heat level, an EVADE / BUSTED meter, and an escape bonus.
- **Cars and sound:** a hero car and 27 traffic and police models with glowing lamps, spinning and steering wheels, and engine, tyre, wind, pass-by, crash and siren audio.
- **Title screen, HUD, results screen** and a saved personal best.
- **Controls:** keyboard and gamepad; `F11` or `Alt`+`Enter` for fullscreen.
- **Downloads** for macOS (Apple Silicon and Intel), Windows (x86-64) and Linux (x86-64), built and smoke-tested by the Release workflow, with `SHA256SUMS`.
- **One-line installer** (`install.sh`) for macOS and Linux that verifies the download against `SHA256SUMS`; tested against each release build in CI.
- Windows exe now carries its own icon and Properties (SendIt, not "Godot Engine"), checked in CI.
- `--no-hud` and `--cam=hood` launch flags for clean promo captures.
- 107 unit tests plus a headless 600-frame autopilot smoke run (`tools/gate.sh`), run by CI on every push.

### Fixed
- Rear tyres of pickups, trucks, taxis and some cars were turned 90 degrees (lying along the car) because models that ship both rear tyres as one mesh had their axle misread; a test now audits every traffic model at every spin angle.
- Front wheels of the Hatchback never steered because its model name contains "back".
- "1 GAPS" on the HUD is now "1 GAP".

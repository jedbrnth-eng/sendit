# Contributing to SendIt

Thanks for taking a look. SendIt is an arcade racer written in GDScript for Godot 4.7, with no add-ons: single player, plus online races with friends over ENet (`scripts/net/`, [docs/MULTIPLAYER.md](docs/MULTIPLAYER.md)).

Everyone taking part is expected to follow the [Code of Conduct](CODE_OF_CONDUCT.md).

## Run it
```
godot --path .                        # play
godot --path . -- --autodrive         # let the autopilot drive (attract mode, useful for profiling)
```
Launch arguments go after `--`: `--screen=title|modes|select|run|results|drive`, `--mode=endless|police|time|zen|daily` (game mode; `--ta-start=<s>` sets the Time Attack clock, `--daily-date=YYYY-MM-DD` pretends it is that day), `--car=<id>` (voltage, naga_xr, kaze, kaiju, rotor; the retired `naga` is read as `naga_xr`), `--seed=<n>` (default: a fresh seed every round), `--autodrive`, `--pursuit=<m>` (force a police pursuit), `--wreck-at=<physics frames>`, `--run-seconds=<s>`, `--quit-after=<physics frames>`, `--cam=hood|rear|side|front|wheel` (camera proof shots), `--no-hud` (clean promo frames), `--no-focus-pause` (a run you drive normally pauses when the game loses focus; this keeps it going, for filming), `--menu=settings|pause`, `--garage-tab=<TAB>` (with `--garage-row`, `--garage-step`), `--loadout=<item ids>`, `--plate=<text>`, `--windowed`, `--mirrors=off|top|sides|all` (override the mirror setting; `rear` means `top`), `--replay-at-end` (play the end-of-round replay in autopilot and capture runs too), `--replay-test` (also quit when it ends), `--perf-hitches` (print every frame over 25 ms, tagged with what ran in it), `--roadblock=<frame>` (force a rolling roadblock), `--touch` / `--no-touch` (show or hide the phone touch controls; see [docs/IOS.md](docs/IOS.md)), `--screen=crate` (open your level-up crates), `--crate-demo=<item id>|credits|next` (a demo crate on a copy of the profile, never saved; it opens by itself after `--crate-autoopen=<s>`, default 1), `--no-bake` and `--traffic-brute` (switch off chunk baking or the traffic index, for A/B runs). `--settings-file`, `--garage-file`, `--profile-file` and `--best-file` point the save files somewhere else, so probes and captures never touch your own progress. Multiplayer (see [docs/MULTIPLAYER.md](docs/MULTIPLAYER.md)): `--mp-host[=port]` opens a room (default port 24778), `--mp-join=host:port` joins one, `--mp-name=NAME`, `--mp-type=duel|drag|knockout`, `--mp-rounds=1|3|5`, `--mp-file=<path>` (the multiplayer save); proof runs add `--mp-autoready`, `--mp-expect=N` (the host starts once N are in and ready), `--mp-round-s=`, `--mp-ko-s=`, `--mp-drag-m=`, `--mp-exit-after=N`, `--mp-host-quit-at=<s>`, `--mp-fake-version=`, `--mp-fuzz`, and `--mp-demo=N` (an offline online round against N bot ghosts, no network; `--mp-demo-cut-me` makes you the first knockout cut). They are parsed in `scripts/core/boot.gd` and `scripts/core/launch_args.gd`.

## Test
```
tools/gate.sh        # import + unit tests + 600-frame headless autopilot run + net smoke; must print GATE: PASS
tools/net_smoke.sh duel knockout   # just these multiplayer phases (headless peers on 127.0.0.1)
```
Unit tests live in `tests/test_*.gd` (one `func test_*` per behaviour) and run headless via `tests/run_tests.gd`. The gate also fails on any `SCRIPT ERROR` or `ERROR` line in the smoke run, so a script error hidden behind a passing test still fails CI.

For anything visual, look at a frame from the real renderer, not just a passing test:
```
tools/capture.sh /tmp/before 300,900 7        # PNGs at physics frames 300 and 900, seed 7
tools/capture.sh /tmp/after  300,900 7        # then compare the same seed and frames
godot --path . res://tools/wheel_sheet.tscn -- --out=/tmp/wheels   # rear view of every traffic model and garage car
```
Frame cost on the real renderer: `tools/perf.sh 1500 7 --pursuit=90 --mirrors=all` prints the `PERF` line (vsync off, average frame time, draw calls) and `PERF_DIST` (frame-time percentiles and hitch counts); `PERF_RUNS=3` repeats it and prints medians. On a busy machine, compare CPU time and draw counts instead of wall time: `tools/ab_cpu.py 5 3600 "old|../other-checkout|--seed=7" "new|.|--seed=7"` runs the variants interleaved (add `--render` for the real renderer). Single runs are noisy, so check the load average first.

`TESTS_ONLY=mirrors godot --headless --path . -s tests/run_tests.gd` runs only the test files whose names contain `mirrors`.

Sound: the generated sound sets are made by `tools/audio/synth_*.py` (Python with numpy and scipy, deterministic) and encoded by `tools/audio/encode_oneshots.py`; `tools/audio/audit_assets.py` measures every file and `tools/audio_scenario.tscn` with `tools/audio/render_scenario.py` renders a fixed 60-second scenario through the game's own mixer. Loops must stay 16-bit PCM with importer loop points (`tools/audio/set_loop_imports.py`); a test checks it.

Gameplay probes live in `tools/probe_*.gd`; run them through `tools/run_probe.py`, which fails on a timeout, a script error or a missing completion marker (each probe's header has its command line). `tools/film_hazard_crash.gd` films a scripted shoulder-hazard crash for the demo video.

Demo video (`docs/demo.mp4`, `docs/demo.webp`): the game records itself with Godot's movie writer, one shot per command, then ffmpeg cuts and joins the shots (the README preview is cut to 560 px, 15 fps and encoded with `img2webp`). The 0.4.0 video used a 1280x720 window, a settings file with shadows, glow and draw distance on HIGH, `auto_quality=false` (so slow recording frames never step the quality down) and replay off, and a fully unlocked test profile (`tools/make_maxed_profile.gd`), for example:
```
godot --path . --resolution 1280x720 --write-movie /tmp/neon/f.avi --fixed-fps 30 -- \
  --autodrive --windowed --no-focus-pause --quit-after=5400 --settings-file=/tmp/max.cfg --profile-file=/tmp/profile.cfg \
  --car=blaze --seed=3 --weather=neon
```
`--quit-after` counts physics frames (120 per second). The other shots: `--car=korra --seed=5 --weather=rain`, `--mode=police --car=nocturn --seed=11 --weather=clear`, `--car=solano --seed=4 --weather=dusk` (the bridge is about 64 s in), `--car=vesper --seed=9 --weather=fog`, `--screen=title --seed=11`, `--screen=modes`, `--screen=select --car=<id>` and `--screen=crate --crate-demo=car_raijin` on a fresh profile. Keep the MP4 under about 10 MB and the README preview under about 4 MB.

## Layout
```
scripts/core/      boot (input map, launch args), main (wiring), road geometry constants, app info
scripts/world/     highway streaming, night environment, sky, procedural city towers
scripts/vehicle/   player car, camera, CarModel (normalises any GLB: scale, ground, lamps, wheels), autopilot
scripts/traffic/   traffic manager (IDM following, lane changes), traffic cars
scripts/police/    patrols, chase brain, pursuit state, light bars
scripts/score/     gap scorer, pass rules, run session, personal best
scripts/progress/  XP curve, run rewards, unlock catalog, goals, profile and its save file, plate text filter
scripts/ui/        title, car select / garage, settings and pause menus, HUD, results, speedometer, logo
scripts/audio/     engine model and profiles, car audio, sound banks, sirens, mixer
scripts/perf/      main-thread prewarm, AUTO quality governor, frame-time stats
scripts/replay/    replay recorder, highlight picker, replay director
scripts/net/       multiplayer: session (ENet, lobby, start, ranking), wire rules, rival ghosts, the online round
tests/             unit tests     tools/   capture, gate, probes, asset scripts, Blender car generators (tools/blender)
```
Scenes are built in code so changes show up in diffs. Use the constants in `road_spec.gd` instead of hard-coding lane positions.

## Assets and licences
Only **CC0**, **CC-BY 4.0** (with credit), **SIL OFL** fonts and **GPL-3.0-compatible** code (MIT, BSD, Apache-2.0, GPL-3.0) are accepted: no NC/ND licences, no ripped game assets, and no real car brands, logos or model names in files, signs or the UI. Every new asset gets a row in [`CREDITS.md`](CREDITS.md) in the same commit; `tests/test_release_metadata.gd` fails if an asset folder has no credit row or a licence is not on the list.

## Pull requests
Branch from `main`, keep each PR to one concern, make sure CI passes, and fill in the PR template. For a bug fix, add the test that fails without it. Open an issue first for a large change so we can agree on the approach.

## License of your contribution
SendIt is free software under the [GNU GPL v3.0](LICENSE). By opening a pull request you agree to two things:

1. Your contribution is licensed under GPL-3.0, the same terms everyone gets.
2. The maintainer (Jed Brown) may also offer SendIt, including your contribution, under other terms, such as a paid App Store version.

You keep the copyright in what you wrote. Nothing is signed over.

Why the second point: Apple's App Store terms don't fit the GPL, so without it your change could never ship in the App Store build, and every past contributor would have to be found and asked first.

How to agree: add a sign-off line to each commit with `git commit -s`, which says you wrote the change or have the right to submit it, as in the [Developer Certificate of Origin](https://developercertificate.org), and that you agree to the two points above.

If you want something changed, send it here instead of starting a separate copy. Forks are allowed, but under the GPL a fork has to stay GPL-3.0, keep the original copyright and credit, publish its full source and say what it changed. It also needs its own name and icon, because the SendIt name and icon are not covered by the license.

## File headers
Every source file starts with this header, so credit survives if a single file is copied. Add it to new files:
```
# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit
```

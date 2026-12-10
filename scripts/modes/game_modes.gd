# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name GameModes
## The five ways to play, picked on the mode select screen after the title (scripts/ui/mode_select.gd).
## Pure data + static helpers, no nodes: unit-tested by tests/test_modes.gd. The live per-mode logic
## sits in ModeRunner (scripts/modes/mode_runner.gd).
##
##   endless  the classic 3-minute run: gaps, combos, police when you speed past them
##   police   POLICE ESCAPE: starts in a pursuit at heat 2, every escape brings a hotter one,
##            roadblocks come faster; survive the clock (PoliceEscape)
##   time     TIME ATTACK: a short clock; checkpoint gates add seconds, gaps add a little (TimeAttack)
##   zen      ZEN CRUISE: no police, no wreck limit, longer clock; just thread traffic
##   daily    DAILY CHALLENGE: endless rules on a seed made from the date, so everyone gets the same
##            traffic; the first run of the day is the ranked one (DailyChallenge)
##
## Launch arg (after `--`): --mode=<id> picks the mode directly (captures, probes).

const IDS := ["endless", "police", "time", "zen", "daily"]
const DEFAULT := "endless"

## name, tag (one line under the card title), blurb, accent colour, rules.
## rules: duration_s, max_wrecks, police (spawn cops at all), hot_start (pursuit at GO).
const DEFS := {
	"endless": {"name": "ENDLESS", "tag": "THE CLASSIC", "color": Color(1.0, 0.82, 0.35),
		"blurb": "Three minutes of night highway.\nChain gaps, bank the combo,\nlose the cops if they see you.",
		"duration_s": 180.0, "max_wrecks": 3, "police": true, "hot_start": false},
	"police": {"name": "POLICE ESCAPE", "tag": "START HOT", "color": Color(1.0, 0.24, 0.32),
		"blurb": "You start with a cop on your tail.\nEvery escape brings a hotter chase\nand more roadblocks. Survive 4:00.",
		"duration_s": 240.0, "max_wrecks": 3, "police": true, "hot_start": true},
	"time": {"name": "TIME ATTACK", "tag": "BEAT THE CLOCK", "color": Color(0.3, 0.88, 1.0),
		"blurb": "60 seconds on the clock.\nEvery checkpoint gate adds time,\nevery gap adds a little more.",
		"duration_s": 60.0, "max_wrecks": 3, "police": false, "hot_start": false},
	"zen": {"name": "ZEN CRUISE", "tag": "NO COPS, NO RUSH", "color": Color(0.55, 1.0, 0.6),
		"blurb": "No police. No wreck limit.\nFive minutes to find your line\nthrough the traffic.",
		"duration_s": 300.0, "max_wrecks": 0, "police": false, "hot_start": false},
	"daily": {"name": "DAILY CHALLENGE", "tag": "SAME ROAD FOR EVERYONE", "color": Color(1.0, 0.24, 0.52),
		"blurb": "Today's traffic, seeded by the date.\nYour first run of the day is\nthe ranked one. Make it count.",
		"duration_s": 180.0, "max_wrecks": 3, "police": true, "hot_start": false},
}

## The mode the next run uses (survives scene reloads: restart keeps the mode).
static var current := DEFAULT


static func has(id: String) -> bool:
	return DEFS.has(id)


static func def(id: String) -> Dictionary:
	return DEFS.get(id, DEFS[DEFAULT])


static func set_current(id: String) -> void:
	current = id if has(id) else DEFAULT


## --mode=<id> from the launch args wins over the menu pick (proof runs).
static func from_args(args: Dictionary) -> String:
	var m := String(args.get("mode", ""))
	return m if has(m) else ""


## max_wrecks 0 = unlimited (RunSession ends on wrecks only when wrecks >= max_wrecks, so a
## very large number stands in for "never").
static func session_wrecks(id: String) -> int:
	var n := int(def(id).max_wrecks)
	return n if n > 0 else 1 << 20


static func police_enabled(id: String) -> bool:
	return bool(def(id).police)


## The seed the round uses: the date's seed in the daily, otherwise the normal round seed.
static func round_seed(id: String, base_seed: int, date_key: String) -> int:
	if id == "daily":
		return DailyChallenge.seed_for(date_key)
	return base_seed


## Index step with wrap-around (mode select left/right).
static func step(index: int, dir: int) -> int:
	return posmod(index + dir, IDS.size())

# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name Achievements
## The career ladder: 33 achievements in three tiers (bronze, silver, gold), each read off a career
## total (Career "totals"). Unlocking pays once (XP + credits by tier) and is kept in the profile.
## Icons are drawn in code by ModeBadges (scripts/ui/mode_badges.gd) from the `icon` name.
## Pure, unit-tested by tests/test_contracts.gd.

enum { BRONZE, SILVER, GOLD }
const TIER_XP := [100, 250, 500]
const TIER_CR := [250, 500, 1000]
const TIER_NAMES := ["BRONZE", "SILVER", "GOLD"]

## [id, name, description, icon, stat (Career totals key), target, tier]
const LIST := [
	["first_run", "FIRST NIGHT OUT", "Finish a run", "road", "runs", 1, BRONZE],
	["runs_25", "REGULAR", "Finish 25 runs", "road", "runs", 25, SILVER],
	["runs_100", "NIGHT SHIFT", "Finish 100 runs", "road", "runs", 100, GOLD],
	["gaps_100", "THREADER", "Thread 100 gaps", "needle", "gaps", 100, BRONZE],
	["gaps_1000", "NEEDLEWORK", "Thread 1,000 gaps", "needle", "gaps", 1000, SILVER],
	["gaps_5000", "EYE OF THE NEEDLE", "Thread 5,000 gaps", "needle", "gaps", 5000, GOLD],
	["bus_10", "BUS STOP", "Near-miss 10 buses", "bus", "bus", 10, BRONZE],
	["bus_100", "ROUTE MASTER", "Near-miss 100 buses", "bus", "bus", 100, GOLD],
	["truck_50", "HAULER HUGGER", "Near-miss 50 trucks", "truck", "truck", 50, SILVER],
	["oncoming_25", "WRONG SIDE", "Near-miss 25 oncoming cars", "oncoming", "oncoming", 25, BRONZE],
	["oncoming_250", "HEAD ON", "Near-miss 250 oncoming cars", "oncoming", "oncoming", 250, GOLD],
	["close_50", "PAINT SWAP", "50 passes under half a metre", "close", "close", 50, SILVER],
	["close_500", "ZERO CLEARANCE", "500 passes under half a metre", "close", "close", 500, GOLD],
	["split_25", "SPLIT DECISION", "Thread 25 split gaps", "split", "split", 25, SILVER],
	["mult_4", "ON A ROLL", "Bank a x4 combo", "flame", "max_mult", 4, BRONZE],
	["mult_8", "HOT STREAK", "Bank a x8 combo", "flame", "max_mult", 8, SILVER],
	["mult_10", "MAXED OUT", "Bank a x10 combo", "flame", "max_mult", 10, GOLD],
	["score_25k", "FIVE FIGURES", "Bank 25,000 in one run", "star", "best_score", 25000, BRONZE],
	["score_100k", "SIX FIGURES", "Bank 100,000 in one run", "star", "best_score", 100000, GOLD],
	["kmh_240", "TERMINAL", "Hit 240 km/h", "speed", "max_kmh", 240, SILVER],
	["km_100", "LONG HAUL", "Drive 100 km in total", "map", "km", 100, SILVER],
	["escape_1", "GHOSTED", "Escape a pursuit", "siren", "escapes", 1, BRONZE],
	["escapes_25", "SLIPPERY", "Escape 25 pursuits", "siren", "escapes", 25, SILVER],
	["heat_5", "MOST WANTED", "Escape a heat 5 pursuit", "shield", "max_heat", 5, GOLD],
	["survive_police", "OUTLAW", "Survive a Police Escape run", "shield", "police_survived", 1, SILVER],
	["gates_10", "GATE CRASHER", "Pass 10 time attack gates", "clock", "gates", 10, BRONZE],
	["gates_run_8", "AGAINST THE CLOCK", "Pass 8 gates in one time attack", "clock", "best_gates", 8, GOLD],
	["zen_50", "ZEN MASTER", "Cruise 50 km in Zen", "leaf", "zen_km", 50, SILVER],
	["daily_1", "DAILY DRIVER", "Play a Daily Challenge", "calendar", "daily_plays", 1, BRONZE],
	["daily_streak_7", "SEVEN NIGHTS", "Play the Daily 7 days in a row", "calendar", "daily_streak", 7, GOLD],
	["contracts_10", "CONTRACTOR", "Finish 10 contracts", "contract", "contracts_done", 10, SILVER],
	["clean_1", "CLEAN SHEET", "Run the clock out with zero wrecks", "sparkle", "clean_runs", 1, BRONZE],
	["all_modes", "FULL CARD", "Finish a run in every mode", "crown", "modes_played", 5, SILVER],
]


static func count() -> int:
	return LIST.size()


static func get_def(id: String) -> Array:
	for a in LIST:
		if a[0] == id:
			return a
	return []


static func has(id: String) -> bool:
	return not get_def(id).is_empty()


static func xp_for(id: String) -> int:
	var a := get_def(id)
	return int(TIER_XP[int(a[6])]) if not a.is_empty() else 0


static func credits_for(id: String) -> int:
	var a := get_def(id)
	return int(TIER_CR[int(a[6])]) if not a.is_empty() else 0


## 0..1 progress of an achievement against the totals.
static func fraction(a: Array, totals: Dictionary) -> float:
	return clampf(float(totals.get(a[4], 0)) / float(a[5]), 0.0, 1.0)


## Ids met by `totals` and not in `unlocked` (in LIST order).
static func newly_met(totals: Dictionary, unlocked: Dictionary) -> Array:
	var out := []
	for a in LIST:
		if not unlocked.has(a[0]) and float(totals.get(a[4], 0)) >= float(a[5]):
			out.append(a[0])
	return out


## The locked achievement closest to done (for the results screen's "next up" line); [] when all done.
static func next_up(totals: Dictionary, unlocked: Dictionary) -> Array:
	var best: Array = []
	var bf := -1.0
	for a in LIST:
		if unlocked.has(a[0]):
			continue
		var f := fraction(a, totals)
		if f > bf:
			bf = f
			best = a
	return best

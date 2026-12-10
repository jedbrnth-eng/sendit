# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name RunEvents extends RefCounted
## Juice hooks for HUD effects, camera and audio: one place to listen to what happened in the run,
## with the details GapScorer's own signals do not carry (what you passed, combo tiers). It only
## listens and counts; GapScorer's maths is untouched (it is a 1:1 port). main.gd owns one instance
## (`main.events`), bound to the scorer, and calls on_gap() for every scored pass.
## Unit-tested by tests/test_run_events.gd.
##
## Signals (all emitted only for scored, in-run events):
##   near_miss(kind, clearance_m, points)   kind: KINDS ("car", "truck", "bus", "cop", "oncoming")
##   close_shave(kind, clearance_m)          a near miss under CLOSE_M
##   split_gap(points)                       threaded between two cars
##   combo_tier_changed(tier, multiplier)    tier rises at TIER_MULTS (x2, x4, x6, x8, x10); back to
##                                           0 when the combo banks or wipes
##   combo_banked(points, count, tier)       the combo paid out (tier = the tier it reached)
##   combo_wiped(points_lost, tier)          a crash took it
##   checkpoint(index, bonus_s)              time attack gate (ModeRunner)
##   contract_done(contract)                 a contract finished this run (results screen)
##   achievement_unlocked(id)                an achievement unlocked this run (results screen)

signal near_miss(kind: String, clearance_m: float, points: int)
signal close_shave(kind: String, clearance_m: float)
signal split_gap(points: int)
signal combo_tier_changed(tier: int, multiplier: float)
signal combo_banked(points: int, count: int, tier: int)
signal combo_wiped(points_lost: int, tier: int)
signal checkpoint(index: int, bonus_s: float)
signal contract_done(contract: Dictionary)
signal achievement_unlocked(id: String)

const KINDS := ["car", "truck", "bus", "cop", "oncoming"]
## Combo multiplier needed for each tier (tier 0 = no combo / x1).
const TIER_MULTS := [1.0, 2.0, 4.0, 6.0, 8.0, 10.0]
const CLOSE_M := 0.5
const BUS_LEN_M := 8.0     # buses and coaches are 8.4-10.3 m long
const TRUCK_LEN_M := 5.9   # trucks, semis, vans 6-7 m; cars and pickups are under 5.5 m

var tier := 0
## Per-run counts (contracts, achievements, results).
var counts := {"car": 0, "truck": 0, "bus": 0, "cop": 0, "oncoming": 0, "close": 0, "split": 0}
var max_tier := 0           # highest tier reached by a combo that BANKED
var max_bank_mult := 1.0    # highest multiplier of a banked combo
var closest_m := INF
var _scorer: GapScorer


## What a passed vehicle counts as. oncoming wins (it is the dangerous one), then cops, then size.
static func kind_of(length_m: float, oncoming: bool, is_cop: bool) -> String:
	if oncoming:
		return "oncoming"
	if is_cop:
		return "cop"
	if length_m >= BUS_LEN_M:
		return "bus"
	if length_m >= TRUCK_LEN_M:
		return "truck"
	return "car"


static func tier_for(mult: float) -> int:
	var t := 0
	for i in TIER_MULTS.size():
		if mult >= TIER_MULTS[i] - 0.001:
			t = i
	return t


## The multiplier a combo of n scored passes ends on (GapScorer: +step per pass, capped). Read from
## the scorer's own fields so a retune there flows through.
static func mult_after(n: int, step := 0.25, cap := 10.0) -> float:
	return minf(cap, 1.0 + step * n)


func bind_scorer(s: GapScorer) -> void:
	_scorer = s
	s.gap_scored.connect(_on_scored)
	s.banked.connect(_on_banked)
	s.wiped.connect(_on_wiped)


## main.gd: a pass that scored `points` (> 0). length_m: the vehicle's length.
func on_gap(length_m: float, oncoming: bool, is_cop: bool, clearance_m: float, split: bool, points: int) -> void:
	if points <= 0:
		return
	var k := kind_of(length_m, oncoming, is_cop)
	counts[k] = int(counts[k]) + 1
	closest_m = minf(closest_m, clearance_m)
	near_miss.emit(k, clearance_m, points)
	if clearance_m < CLOSE_M:
		counts.close = int(counts.close) + 1
		close_shave.emit(k, clearance_m)
	if split:
		counts.split = int(counts.split) + 1
		split_gap.emit(points)


func _on_scored(_points: int, _applied: float, _clear: float, _split: bool) -> void:
	# After on_pass the scorer's multiplier is the one the NEXT gap will get: that is the tier.
	var t := tier_for(_scorer.multiplier)
	if t != tier:
		tier = t
		combo_tier_changed.emit(tier, _scorer.multiplier)


func _on_banked(points: int, n: int) -> void:
	var m := mult_after(n, _scorer.multiplier_step, _scorer.max_multiplier) if _scorer else mult_after(n)
	max_bank_mult = maxf(max_bank_mult, m)
	var reached := tier
	max_tier = maxi(max_tier, reached)
	combo_banked.emit(points, n, reached)
	_reset_tier()


func _on_wiped(lost: int) -> void:
	combo_wiped.emit(lost, tier)
	_reset_tier()


func _reset_tier() -> void:
	if tier != 0:
		tier = 0
		combo_tier_changed.emit(0, 1.0)

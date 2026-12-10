# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends RefCounted
## RunEvents (scripts/modes/run_events.gd): the juice signals, and proof that binding them leaves
## GapScorer's maths exactly as it was.

var runner


func _passes() -> Array:
	# speed, clearance, split, crash-before
	var out := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in 300:
		out.append([rng.randf_range(60.0, 260.0), rng.randf_range(-0.2, 3.0), rng.randf() < 0.2, rng.randf() < 0.04, rng.randf_range(0.0, 3.5)])
	return out


func _play(s: GapScorer, list: Array, ev: RunEvents) -> Array:
	var trace := []
	for p in list:
		if p[3]:
			s.on_crash()
		var pts := s.on_pass(p[0], p[1], p[2])
		if ev:
			ev.on_gap(4.5, false, false, p[1], p[2], pts)
		s.tick(p[4])
		trace.append([pts, s.combo_points, s.banked_total, s.multiplier, s.best_combo])
	return trace


func test_scorer_maths_unchanged_with_events_bound() -> void:
	var list := _passes()
	var plain := _play(GapScorer.new(), list, null)
	var s := GapScorer.new()
	var ev := RunEvents.new()
	ev.bind_scorer(s)
	var with_ev := _play(s, list, ev)
	runner.check(JSON.stringify(plain) == JSON.stringify(with_ev), "identical scoring trace with RunEvents bound")


func test_kind_of() -> void:
	runner.check(RunEvents.kind_of(4.6, false, false) == "car", "sedan")
	runner.check(RunEvents.kind_of(6.8, false, false) == "truck", "truck")
	runner.check(RunEvents.kind_of(5.4, false, false) == "car", "pickup counts as a car")
	runner.check(RunEvents.kind_of(8.6, false, false) == "bus", "city bus")
	runner.check(RunEvents.kind_of(10.3, false, false) == "bus", "coach")
	runner.check(RunEvents.kind_of(8.6, true, false) == "oncoming", "oncoming wins")
	runner.check(RunEvents.kind_of(4.9, false, true) == "cop", "cop")
	# Every traffic model the game spawns gets a kind; buses really are buses.
	for m in TrafficManager.MODELS:
		var k := RunEvents.kind_of(float(m[1]), false, false)
		runner.check(k in RunEvents.KINDS, "kind for %s" % m[0])
		if String(m[0]).get_file().begins_with("bus_") or String(m[0]).get_file().begins_with("coach_"):
			runner.check(k == "bus", "%s is a bus" % String(m[0]).get_file())


func test_tiers() -> void:
	runner.check(RunEvents.tier_for(1.0) == 0 and RunEvents.tier_for(1.75) == 0, "x1 = tier 0")
	runner.check(RunEvents.tier_for(2.0) == 1 and RunEvents.tier_for(4.0) == 2 and RunEvents.tier_for(10.0) == 5, "tier steps")
	runner.check(is_equal_approx(RunEvents.mult_after(28), 8.0) and is_equal_approx(RunEvents.mult_after(99), 10.0), "x8 after 28 passes, capped at x10")


func test_signals_fire() -> void:
	var s := GapScorer.new()
	var ev := RunEvents.new()
	ev.bind_scorer(s)
	var got := {"near": [], "tiers": [], "banked": [], "wiped": [], "close": 0, "split": 0}
	ev.near_miss.connect(func(k, _c, _p): got.near.append(k))
	ev.combo_tier_changed.connect(func(t, _m): got.tiers.append(t))
	ev.combo_banked.connect(func(p, n, t): got.banked.append([p, n, t]))
	ev.combo_wiped.connect(func(l, t): got.wiped.append([l, t]))
	ev.close_shave.connect(func(_k, _c): got.close += 1)
	ev.split_gap.connect(func(_p): got.split += 1)
	for i in 12:  # 12 passes: x1 -> x4 (tier 0 -> 1 -> 2)
		var pts := s.on_pass(200.0, 0.3, i == 0)
		ev.on_gap(9.0 if i < 2 else 4.5, false, false, 0.3, i == 0, pts)
	runner.check(got.near.size() == 12 and got.near[0] == "bus" and got.near[5] == "car", "near_miss with kinds")
	runner.check(got.close == 12 and got.split == 1, "close shaves + split")
	runner.check(got.tiers == [1, 2], "tier rose to x2 then x4 (%s)" % [got.tiers])
	s.tick(5.0)
	runner.check(got.banked.size() == 1 and int(got.banked[0][1]) == 12 and int(got.banked[0][2]) == 2, "banked with its tier")
	runner.check(got.tiers.back() == 0, "tier back to 0 after the bank")
	runner.check(ev.max_tier == 2 and is_equal_approx(ev.max_bank_mult, 4.0), "run max tier / mult")
	for i in 5:
		s.on_pass(200.0, 1.0)
	s.on_crash()
	runner.check(got.wiped.size() == 1, "wiped fired")
	runner.check(ev.max_tier == 2, "a wiped combo does not count as banked")
	runner.check(int(ev.counts.bus) == 2 and int(ev.counts.car) == 10, "counts by kind")


func test_zero_point_pass_is_ignored() -> void:
	var ev := RunEvents.new()
	var n := [0]
	ev.near_miss.connect(func(_k, _c, _p): n[0] += 1)
	ev.on_gap(4.5, false, false, 0.2, false, 0)
	runner.check(n[0] == 0 and int(ev.counts.car) == 0, "no event for a pass that did not score")

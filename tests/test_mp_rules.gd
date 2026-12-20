# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends RefCounted
## Multiplayer race rules (scripts/modes/mp_rules.gd): race types, ranking per type, knockout cuts,
## series points and standings, live order, HUD gap text.

var runner


func test_types_are_defined() -> void:
	runner.check(MpRules.IDS == ["duel", "drag", "knockout"], "three race types")
	for id in MpRules.IDS:
		var d := MpRules.def(id)
		for k in ["name", "tag", "color", "blurb", "police", "metric"]:
			runner.check(d.has(k), "%s has %s" % [id, k])
	runner.check(MpRules.police("drag") and not MpRules.police("duel") and not MpRules.police("knockout"), "cops only in the drag")
	runner.check(MpRules.def("bogus").name == "SCORE DUEL", "unknown -> duel")
	runner.check(MpRules.duration_s("duel", 4) == 120.0, "duel 2:00")
	runner.check(MpRules.duration_s("duel", 4, 15.0) == 15.0, "proof clock override")
	runner.check(MpRules.duration_s("knockout", 4) == 30.0 * 3 + 5.0, "knockout: a cut per extra racer, plus slack")
	runner.check(MpRules.duration_s("drag", 2) == MpRules.DRAG_CAP_S, "drag safety cap")
	runner.check(MpRules.step("knockout", 1) == "duel" and MpRules.step("duel", -1) == "knockout", "type cycle wraps")
	runner.check(MpRules.step_rounds(5, 1) == 1 and MpRules.step_rounds(1, 1) == 3, "rounds cycle 1/3/5")


func test_points_table() -> void:
	var want := [10, 6, 4, 3, 2, 1, 0, 0]
	for i in 8:
		runner.check(MpRules.points_for(i + 1) == want[i], "P%d pays %d" % [i + 1, want[i]])
	runner.check(MpRules.points_for(0) == 0 and MpRules.points_for(9) == 0, "out of range pays 0")


func _f(score: int, dist := 0.0, t := -1.0, combo := 0) -> Dictionary:
	return {"score": score, "best_combo": combo, "top_kmh": 250.0, "wrecks": 0, "dist": dist, "finish_t": t, "reason": "time"}


func test_duel_ranks_by_score_with_dnf_last() -> void:
	var finals := {1: _f(5000), 2: _f(9000), 3: _f(7000)}
	var rows := MpRules.rank("duel", finals, [1, 2, 3, 4])
	runner.check(rows.map(func(r): return r.id) == [2, 3, 1, 4], "score order, the silent racer last")
	runner.check(rows[3].status == "DNF" and rows[3].points == 0, "DNF scores no points")
	runner.check(rows[0].points == 10 and rows[1].points == 6 and rows[2].points == 4, "points by place")
	runner.check(rows[0].place == 1 and rows[3].place == 4, "places numbered")


func test_duel_tie_breaks_on_combo_then_id() -> void:
	var rows := MpRules.rank("duel", {1: _f(5000, 0, -1, 100), 2: _f(5000, 0, -1, 900), 3: _f(5000, 0, -1, 900)}, [3, 2, 1])
	runner.check(rows.map(func(r): return r.id) == [2, 3, 1], "best combo first, then lower id")


func test_drag_finishers_by_time_then_distance() -> void:
	var finals := {1: _f(0, 5000, 80.5), 2: _f(0, 5000, 78.2), 3: _f(0, 4100), 4: _f(0, 4600)}
	var rows := MpRules.rank("drag", finals, [1, 2, 3, 4])
	runner.check(rows.map(func(r): return r.id) == [2, 1, 4, 3], "fastest finisher first, then furthest")
	runner.check(rows[0].status == "FIN" and rows[2].status == "", "FIN only for finishers")


func test_knockout_order_follows_the_cuts() -> void:
	var finals := {1: _f(100), 2: _f(9000), 3: _f(50), 4: _f(4000)}
	var rows := MpRules.rank("knockout", finals, [1, 2, 3, 4], [3, 1, 4])
	runner.check(rows.map(func(r): return r.id) == [2, 4, 1, 3], "survivor, then reverse cut order")
	runner.check(rows[0].status == "WIN" and rows[1].status == "OUT", "WIN / OUT")
	# a racer who never reported and was never cut sits at the bottom, not on top
	var rows2 := MpRules.rank("knockout", {1: _f(1), 2: _f(2)}, [1, 2, 3], [1])
	runner.check(rows2[0].id == 2 and rows2[2].id == 3 and rows2[2].status == "DNF", "silent racer last")


func test_unfinished_knockout_has_no_winner() -> void:
	var rows := MpRules.rank("knockout", {1: _f(10), 2: _f(30), 3: _f(20)}, [1, 2, 3], [])
	runner.check(rows.map(func(r): return r.id) == [2, 3, 1], "by score")
	for r in rows:
		runner.check(r.status != "WIN", "nobody WIN without the last cut")


func test_knockout_pick_is_lowest_and_deterministic() -> void:
	runner.check(MpRules.knockout_pick({1: 500, 2: 100, 3: 900}, [1, 2, 3]) == 2, "lowest banked")
	runner.check(MpRules.knockout_pick({1: 100, 2: 100, 3: 900}, [1, 2, 3]) == 2, "tie: highest id goes")
	runner.check(MpRules.knockout_pick({1: 100, 2: 0}, [1, 2, 3]) == 3, "no score reported counts as 0 (3 ties 2)")
	runner.check(MpRules.knockout_pick({1: 100}, [1]) == -1, "one left: no cut")
	runner.check(MpRules.cut_index(29.9) == 0 and MpRules.cut_index(30.0) == 1 and MpRules.cut_index(61.0) == 2, "cut index")
	runner.check(is_equal_approx(MpRules.next_cut_in(12.0), 18.0), "next cut in")


func test_series_standings() -> void:
	var table := {}
	MpRules.add_round(table, MpRules.rank("duel", {1: _f(10), 2: _f(20), 3: _f(30)}, [1, 2, 3]))
	MpRules.add_round(table, MpRules.rank("duel", {1: _f(30), 2: _f(20), 3: _f(10)}, [1, 2, 3]))
	runner.check(table[1].points == 14 and table[3].points == 14 and table[2].points == 12, "points add up")
	runner.check(table[1].wins == 1 and table[1].rounds == 2, "wins and rounds")
	runner.check(MpRules.series_order(table) == [1, 3, 2], "points, then wins, then id")


func test_live_order() -> void:
	var e := [{"id": 1, "score": 10, "progress": 300.0, "out": false}, {"id": 2, "score": 50, "progress": 100.0, "out": false},
		{"id": 3, "score": 90, "progress": 900.0, "out": true}]
	runner.check(MpRules.live_order("duel", e, [3]) == [2, 1, 3], "score race: cut players last")
	runner.check(MpRules.live_order("drag", e, [3]) == [1, 2, 3], "drag: metres")
	var d := [{"id": 1, "score": 0, "progress": 5000.0, "out": false, "finish_t": 70.0},
		{"id": 2, "score": 0, "progress": 5100.0, "out": false, "finish_t": 65.0},
		{"id": 3, "score": 0, "progress": 5300.0, "out": false, "finish_t": -1.0}]
	runner.check(MpRules.live_order("drag", d) == [2, 1, 3], "finishers by time beat a non-finisher further on")


func test_gap_text_and_result_line() -> void:
	runner.check(MpRules.gap_text("duel", 1240.0) == "+1,240", "points gap")
	runner.check(MpRules.gap_text("drag", -85.4) == "-85 M", "metres gap")
	var rows := MpRules.rank("duel", {1: _f(10), 2: _f(20)}, [1, 2])
	runner.check(MpRules.result_line(1, "duel", rows, {1: "JED B", 2: "SNIPZ"}) == "MP_RESULTS round=1 type=duel rows=1.SNIPZ:20:-:10,2.JED_B:10:-:6",
		"one parseable line")

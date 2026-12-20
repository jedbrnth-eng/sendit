# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends RefCounted
## Multiplayer rating, head-to-head and the placing bonus (scripts/modes/mp_rating.gd), and the
## multiplayer save (scripts/progress/mp_store.gd).

var runner


func test_elo_moves_the_right_way() -> void:
	var r := {1: 1000, 2: 1000}
	var win := MpRating.update(1, r, {1: 1, 2: 2})
	var loss := MpRating.update(2, r, {1: 1, 2: 2})
	runner.check(win == 1016 and loss == 984, "even 1v1: +16 / -16 (K 32), got %d / %d" % [win, loss])
	runner.check(MpRating.update(1, {1: 1400, 2: 1000}, {1: 1, 2: 2}) < 1400 + 8, "beating a much weaker rival pays little")
	runner.check(MpRating.update(1, {1: 1000, 2: 1400}, {1: 1, 2: 2}) > 1000 + 24, "an upset pays a lot")
	runner.check(MpRating.update(1, r, {1: 1}) == 1000, "solo: no change")
	runner.check(MpRating.update(1, {1: 5000}, {1: 1, 2: 2}) <= MpRating.MAX, "clamped")


func test_elo_k_is_split_across_rivals() -> void:
	var r := {1: 1000, 2: 1000, 3: 1000, 4: 1000, 5: 1000, 6: 1000, 7: 1000, 8: 1000}
	var places := {1: 1, 2: 2, 3: 3, 4: 4, 5: 5, 6: 6, 7: 7, 8: 8}
	var first := MpRating.update(1, r, places)
	var last := MpRating.update(8, r, places)
	runner.check(first == 1016 and last == 984, "8-player win moves like a 1v1 win, got %d / %d" % [first, last])
	runner.check(MpRating.update(4, r, places) > 1000 and MpRating.update(5, r, places) < 1000, "middle of the pack")


func test_head_to_head() -> void:
	var h := {}
	MpRating.record_h2h(h, 1, {1: 1, 2: 2, 3: 3}, {2: "SNIPZ", 3: "RATSKN"})
	MpRating.record_h2h(h, 1, {1: 3, 2: 1, 3: 2}, {2: "SNIPZ", 3: "RATSKN"})
	runner.check(h["SNIPZ"] == [1, 1] and h["RATSKN"] == [1, 1], "one win and one loss each")
	runner.check(MpRating.h2h_text(h["SNIPZ"]) == "1-1" and MpRating.h2h_text("junk") == "0-0", "text")
	for i in 60:
		MpRating.record_h2h(h, 1, {1: 1, 100 + i: 2}, {100 + i: "R%d" % i})
	runner.check(h.size() <= 40, "kept small")


func test_placing_bonus_is_capped_per_day() -> void:
	runner.check(MpRating.place_bonus(1, 4) == MpRating.BONUS_MAX and MpRating.place_bonus(4, 4) == 0, "first..last")
	runner.check(MpRating.place_bonus(1, 1) == 0, "solo pays no bonus")
	runner.check(MpRating.capped_bonus(200, 900, "2026-12-19", "2026-12-19") == 100, "cap reached mid-round")
	runner.check(MpRating.capped_bonus(200, 1000, "2026-12-19", "2026-12-19") == 0, "cap spent")
	runner.check(MpRating.capped_bonus(200, 1000, "2026-12-18", "2026-12-19") == 200, "a new day resets it")
	# Farming: 100 won rounds in a day pay at most DAILY_CAP in bonus.
	var used := 0
	for i in 100:
		used += MpRating.capped_bonus(MpRating.place_bonus(1, 8), used, "d", "d")
	runner.check(used == MpRating.DAILY_CAP, "farming stops at the cap (%d)" % used)


func test_mp_store_round_trip_and_junk() -> void:
	var path := OS.get_cache_dir().path_join("sendit_test_mp_store.cfg")
	var s := MpStore.new()
	s.name = "JED"
	s.rating = 1234
	s.h2h = {"SNIPZ": [3, 1]}
	s.last_address = "friend.example.org:24778"
	s.port = 25000
	runner.check(s.save_to(path) == OK, "saved")
	var l := MpStore.load_from(path)
	runner.check(l.name == "JED" and l.rating == 1234 and l.h2h["SNIPZ"] == [3, 1] and l.port == 25000
		and l.last_address == "friend.example.org:24778", "round trip")
	var cf := ConfigFile.new()
	cf.set_value("mp", "rating", "lots")
	cf.set_value("mp", "port", 80)
	cf.set_value("mp", "h2h", {"<b>": [1, 2], "OK": "nope"})
	cf.set_value("mp", "wins", {})
	cf.save(path)
	var j := MpStore.load_from(path)
	runner.check(j.rating == MpRating.START and j.port == NetProtocol.DEFAULT_PORT and j.h2h.is_empty() and j.wins == 0,
		"junk falls back to defaults")
	DirAccess.remove_absolute(path)
	runner.check(MpStore.load_from(path).rating == MpRating.START, "missing file: defaults")

# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends RefCounted
## Game modes (scripts/modes/): the mode table, the daily seed and attempt rules, Time Attack gates
## and clock, Police Escape waves and roadblocks.

var runner


func test_every_mode_is_defined() -> void:
	runner.check(GameModes.IDS.size() == 5, "five modes")
	for id in GameModes.IDS:
		var d := GameModes.def(id)
		for k in ["name", "tag", "blurb", "color", "duration_s", "max_wrecks", "police", "hot_start"]:
			runner.check(d.has(k), "%s has %s" % [id, k])
		runner.check(float(d.duration_s) > 0.0, "%s has a clock" % id)
	runner.check(GameModes.def("nope").name == "ENDLESS", "unknown mode -> endless")
	runner.check(not GameModes.police_enabled("zen") and GameModes.police_enabled("police"), "zen has no police")
	runner.check(GameModes.session_wrecks("zen") > 1000 and GameModes.session_wrecks("endless") == 3, "zen: no wreck limit")
	runner.check(bool(GameModes.def("police").hot_start), "police escape starts hot")


func test_mode_args_and_current() -> void:
	runner.check(GameModes.from_args({"mode": "time"}) == "time", "--mode=time")
	runner.check(GameModes.from_args({"mode": "bogus"}) == "", "bad --mode ignored")
	runner.check(GameModes.from_args({}) == "", "no --mode")
	var keep := GameModes.current
	GameModes.set_current("zen")
	runner.check(GameModes.current == "zen", "set_current")
	GameModes.set_current("bogus")
	runner.check(GameModes.current == "endless", "bad id -> endless")
	GameModes.current = keep
	runner.check(GameModes.step(0, -1) == 4 and GameModes.step(4, 1) == 0, "mode select wraps")


func test_daily_seed_is_stable_and_differs_by_day() -> void:
	var a := DailyChallenge.seed_for("2026-12-10")
	runner.check(a == DailyChallenge.seed_for("2026-12-10"), "same day, same seed")
	runner.check(a != DailyChallenge.seed_for("2026-12-11"), "next day, new seed")
	runner.check(a >= 0 and a <= 0x7FFFFFFF, "positive 31-bit seed")
	# Pinned value: the FNV-1a maths must not drift (every player has to get the same road).
	runner.check(a == (_fnv("sendit-daily:2026-12-10") & 0x7FFFFFFF), "seed is FNV-1a of the key")
	runner.check(GameModes.round_seed("daily", 99, "2026-12-10") == a, "daily round uses the date seed")
	runner.check(GameModes.round_seed("endless", 99, "2026-12-10") == 99, "other modes keep the round seed")
	var seen := {}
	for d in range(1, 29):
		seen[DailyChallenge.seed_for("2026-02-%02d" % d)] = true
	runner.check(seen.size() == 28, "28 days -> 28 different seeds")


func _fnv(s: String) -> int:
	var h := 2166136261
	for b in s.to_utf8_buffer():
		h = ((h ^ b) * 16777619) & 0xFFFFFFFF
	return h


func test_daily_keys() -> void:
	runner.check(DailyChallenge.key_for({"year": 2026, "month": 3, "day": 7}) == "2026-03-07", "key format")
	runner.check(DailyChallenge.is_key("2026-12-10") and not DailyChallenge.is_key("2026-13-01") \
		and not DailyChallenge.is_key("hello") and not DailyChallenge.is_key("2026/12/10"), "key check")
	runner.check(DailyChallenge.days_between("2026-12-31", "2027-01-01") == 1, "across the year")
	runner.check(DailyChallenge.days_between("2026-02-28", "2026-03-01") == 1, "across February")
	runner.check(DailyChallenge.is_key(DailyChallenge.today_key()), "today has a valid key")


func test_daily_one_ranked_attempt_per_day() -> void:
	var st := DailyChallenge.empty_state()
	runner.check(DailyChallenge.begin(st, "2026-12-10"), "first run of the day is ranked")
	runner.check(not DailyChallenge.begin(st, "2026-12-10"), "second run of the day is practice")
	var r := DailyChallenge.submit(st, "2026-12-10", 12000, true)
	runner.check(r.ranked and r.new_best and r.best == 12000, "ranked score recorded")
	var p := DailyChallenge.submit(st, "2026-12-10", 99000, false)
	runner.check(not p.ranked and int(st.best) == 12000 and DailyChallenge.today_score(st, "2026-12-10") == 12000,
		"a practice run never changes the daily score")
	runner.check(int(st.streak) == 1, "streak 1")
	DailyChallenge.begin(st, "2026-12-11")
	runner.check(int(st.streak) == 2, "next day: streak 2")
	DailyChallenge.begin(st, "2026-12-14")
	runner.check(int(st.streak) == 1, "a missed day resets the streak")
	runner.check(int(st.plays) == 3, "plays counted")


func test_daily_abandoned_ranked_run_scores_zero_and_stays_used() -> void:
	var st := DailyChallenge.empty_state()
	DailyChallenge.begin(st, "2026-12-10")
	runner.check(DailyChallenge.today_score(st, "2026-12-10") == 0, "started = scored 0 until it finishes")
	runner.check(DailyChallenge.attempted(st, "2026-12-10"), "restarting does not give a new ranked run")


func test_daily_keeps_last_30_days() -> void:
	var st := DailyChallenge.empty_state()
	for d in 40:
		var key := DailyChallenge.key_for(Time.get_date_dict_from_unix_time(1767225600 + d * 86400))
		DailyChallenge.begin(st, key)
	runner.check((st.scores as Dictionary).size() == DailyChallenge.DAYS_KEPT, "trimmed to 30 days")
	runner.check(int(st.streak) == 40, "40 days in a row")


func test_time_attack_gates_add_time_and_get_further() -> void:
	var ta := TimeAttack.new()
	runner.check(ta.update(TimeAttack.FIRST_GATE_M - 1.0).is_empty(), "no gate before the first one")
	var g := ta.update(TimeAttack.FIRST_GATE_M)
	runner.check(g.size() == 1 and int(g[0].index) == 0 and is_equal_approx(float(g[0].bonus_s), TimeAttack.BONUS_S), "gate 1 pays the full bonus")
	runner.check(ta.update(TimeAttack.FIRST_GATE_M + 5.0).is_empty(), "a gate counts once")
	var last := TimeAttack.FIRST_GATE_M
	var gap_prev := 0.0
	for i in range(1, 12):
		var at := TimeAttack.gate_at_m(i)
		runner.check(at - last > gap_prev, "gate %d is further than the gap before" % i)
		gap_prev = at - last
		last = at
		runner.check(TimeAttack.bonus_for(i) <= TimeAttack.bonus_for(i - 1) and TimeAttack.bonus_for(i) >= TimeAttack.MIN_BONUS_S, "bonus shrinks to a floor")
	# A huge jump crosses several gates at once (all paid).
	var ta2 := TimeAttack.new()
	runner.check(ta2.update(TimeAttack.gate_at_m(3)).size() == 4, "4 gates crossed in one tick")
	runner.check(is_equal_approx(ta2.time_added, TimeAttack.bonus_for(0) + TimeAttack.bonus_for(1) + TimeAttack.bonus_for(2) + TimeAttack.bonus_for(3)), "time added adds up")


func test_time_attack_ends() -> void:
	# Even flat out (250 km/h, every gap a bonus at one per second), the clock runs out.
	var ta := TimeAttack.new()
	var t := TimeAttack.START_S
	var dist := 0.0
	var elapsed := 0.0
	while t > 0.0 and elapsed < 3600.0:
		dist += 250.0 / 3.6
		for g in ta.update(dist):
			t += float(g.bonus_s)
		t += ta.on_gap()
		t -= 1.0
		elapsed += 1.0
	runner.check(t <= 0.0, "time attack ends even for a perfect driver (lasted %d s, %d gates)" % [int(elapsed), ta.gates])
	runner.check(ta.gates >= 5, "a perfect driver reaches several gates (%d)" % ta.gates)


func test_police_escape_waves() -> void:
	var pe := PoliceEscape.new()
	var a := pe.tick(0.1, false, true, false)
	runner.check(int(a.start_heat) == 0, "nothing before GO")
	pe.begin()
	a = pe.tick(0.1, false, true, false)
	runner.check(int(a.start_heat) == PoliceEscape.START_HEAT, "GO starts a pursuit at heat 2")
	a = pe.tick(0.1, true, false, false)
	runner.check(int(a.start_heat) == 0, "no second start while chasing")
	pe.on_escaped()
	runner.check(pe.wave == 1, "escape = wave cleared")
	a = pe.tick(1.0, false, false, false)
	runner.check(int(a.start_heat) == 0, "cooldown: waits")
	var started := 0
	for i in 80:
		a = pe.tick(0.1, false, true, false)
		if int(a.start_heat) > 0:
			started = int(a.start_heat)
			break
	runner.check(started == PoliceEscape.START_HEAT + 1, "next wave one heat hotter (%d)" % started)
	runner.check(PoliceEscape.heat_for_wave(20) == Pursuit.MAX_HEAT, "heat capped")


func test_police_escape_roadblocks_escalate() -> void:
	runner.check(PoliceEscape.roadblock_every(3) < PoliceEscape.roadblock_every(0), "roadblocks come faster")
	runner.check(PoliceEscape.roadblock_every(99) >= PoliceEscape.ROADBLOCK_MIN_S, "with a floor")
	runner.check(PoliceEscape.roadblock_units(0) == 2 and PoliceEscape.roadblock_units(99) == RoadSpec.LANES - 1, "units grow, one lane always open")
	var pe := PoliceEscape.new()
	pe.begin()
	pe.tick(0.1, false, true, false)
	var n := 0
	var t := 0.0
	while t < 60.0:
		var a := pe.tick(0.1, true, false, false)
		if int(a.roadblock) > 0:
			n += 1
		t += 0.1
	runner.check(n >= 2, "two or more roadblocks in a minute of chase (%d)" % n)
	var pe2 := PoliceEscape.new()
	pe2.begin()
	var m := 0
	for i in 600:
		if int(pe2.tick(0.1, true, false, true).roadblock) > 0:
			m += 1
	runner.check(m == 0, "never a second roadblock while one is up")
	var pe3 := PoliceEscape.new()
	pe3.begin()
	var asked := 0
	var t3 := 0.0
	while asked == 0 and t3 < 60.0:
		asked = int(pe3.tick(0.1, true, false, false).roadblock)
		t3 += 0.1
	pe3.roadblock_failed()
	var retry := 0.0
	while int(pe3.tick(0.1, true, false, false).roadblock) == 0 and retry < 60.0:
		retry += 0.1
	runner.check(retry <= PoliceEscape.RETRY_S + 0.15 and pe3.roadblocks == 1, "a roadblock that could not form retries in 2 s (%.1f)" % retry)
	runner.check(PoliceEscape.survive_bonus(3) > PoliceEscape.survive_bonus(0), "survival pays more per wave")


## Integration fix: the results header and the wreck counters follow the mode.
func test_results_header_and_wreck_counters_follow_the_mode() -> void:
	runner.check(ResultsScreen.header_text("time", "police") == "SURVIVED", "Police Escape survived")
	runner.check(ResultsScreen.header_text("time", "endless") == "TIME UP", "endless time up")
	runner.check(ResultsScreen.header_text("time", "daily") == "TIME UP", "daily time up")
	runner.check(ResultsScreen.header_text("time", "time") == "OUT OF TIME", "time attack")
	runner.check(ResultsScreen.header_text("time", "zen") == "CRUISE OVER", "zen")
	runner.check(ResultsScreen.header_text("wrecks", "police") == "WRECKED OUT", "wrecked out wins")
	runner.check(ResultsScreen.header_text("busted", "police") == "BUSTED", "busted wins")
	runner.check(not Hud.show_wreck_pips(GameModes.session_wrecks("zen")), "Zen: no WRECKS LEFT pips")
	for m in ["endless", "police", "time", "daily"]:
		runner.check(Hud.show_wreck_pips(GameModes.session_wrecks(m)), "%s: wreck pips" % m)


## Phone results: the side columns follow the safe area (desktop keeps 44 / 1356).
func test_results_columns_follow_the_safe_area() -> void:
	var desk := Rect2(0, 0, 1920, 1080)
	runner.check(ModeResults.column_x(desk, false) == 44.0 and ModeResults.column_x(desk, true) == 1356.0,
		"desktop columns unchanged")
	var vp := Vector2(2868.0 * 1080.0 / 1320.0, 1080)
	var safe := MobileSafeArea.from_insets(vp, "145,0,145,26")
	var l := ModeResults.column_x(safe, false)
	var r := ModeResults.column_x(safe, true)
	runner.check(l >= safe.position.x and r + ModeResults.COL_W <= safe.end.x, "phone: both columns in the safe area")
	# The big score (168 px, ~4 digits + comma, ~560 px wide) is centred; the columns must clear it.
	var cx := vp.x * 0.5
	runner.check(l + ModeResults.COL_W < cx - 300.0 and r > cx + 300.0, "phone: columns clear the centred score")

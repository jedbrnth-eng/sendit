# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends RefCounted
## Contracts, achievements and the career record (scripts/progress/contracts.gd, achievements.gd,
## career.gd, career_store.gd): rolls, progress, payouts, the ladder, save round trip, hostile
## values and old saves (version 1 and 2) loading into version 3.

var runner
const DIR := "user://test_career"


func _path(n: String) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var p := "%s/%s.cfg" % [DIR, n]
	for f in [p, p + ".tmp", p + ".corrupt"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	return p


func _run(extra := {}) -> Dictionary:
	var r := {"mode": "endless", "score": 12000, "gaps": 40, "distance_m": 5200.0, "best_combo": 4000,
		"escapes": 0, "max_escape_heat": 0, "wrecks": 1, "reason": "time", "max_kmh": 231.0,
		"counts": {"car": 30, "truck": 4, "bus": 3, "cop": 1, "oncoming": 2, "close": 6, "split": 2},
		"max_bank_mult": 6.25, "gates": 0, "survived": false, "daily_ranked": false}
	for k in extra:
		r[k] = extra[k]
	return r


func _profile() -> Profile:
	var p := Profile.new()
	p.goal_seed = 11
	p.crate_seed = 12
	Career.ensure(p)
	return p


func test_contracts_roll_three_different_kinds() -> void:
	var p := _profile()
	var list: Array = p.career.contracts
	runner.check(list.size() == 3, "three contracts")
	var kinds := {}
	for c in list:
		kinds[c.kind] = true
		runner.check(Contracts.KINDS.has(c.kind) and int(c.target) > 0 and int(c.progress) == 0, "valid contract %s" % c.kind)
	runner.check(kinds.size() == 3, "three different kinds")
	var a := Contracts.roll(5, 7, 10, [])
	runner.check(JSON.stringify(a) == JSON.stringify(Contracts.roll(5, 7, 10, [])), "deterministic roll")


func test_contract_progress_sum_and_max() -> void:
	var bus := Contracts.make("bus", 1)  # near-miss 5 buses
	var a := Contracts.advance(bus, _run())
	runner.check(int(a.progress) == 3 and not Contracts.is_done(a), "3 of 5 buses")
	var b := Contracts.advance(a, _run())
	runner.check(int(b.progress) == 5 and Contracts.is_done(b), "carried over: 5 of 5 (capped)")
	var mult := Contracts.make("combo_mult", 2)  # x8
	var m := Contracts.advance(mult, _run())
	runner.check(int(m.progress) == 6, "max kind keeps the best run (x6)")
	m = Contracts.advance(m, _run({"max_bank_mult": 2.0}))
	runner.check(int(m.progress) == 6, "a worse run does not lower it")
	m = Contracts.advance(m, _run({"max_bank_mult": 8.0}))
	runner.check(Contracts.is_done(m), "x8 banked: done")
	runner.check(Contracts.amount("gates", _run({"gates": 4})) == 0 and Contracts.amount("gates", _run({"gates": 4, "mode": "time"})) == 4,
		"gate contracts only count in time attack")
	runner.check(Contracts.amount("zen_km", _run({"mode": "zen"})) == 5, "zen km floor")
	runner.check(Contracts.amount("police_survive", _run({"mode": "police", "survived": true})) == 1, "survived police escape")
	runner.check(Contracts.text("police_survive", 1) == "Survive a Police Escape run" and Contracts.text("daily", 2) == "Play the Daily Challenge 2 times", "singular / plural text")
	runner.check(Contracts.text("score_run", 25000) == "Bank 25,000 points in one run", "big numbers get commas")
	runner.check(Contracts.amount("escape_heat", _run({"max_escape_heat": 4})) == 4, "escape heat")


func test_settle_pays_and_replaces_finished_contracts() -> void:
	var p := _profile()
	p.career.contracts = [Contracts.make("bus", 0), Contracts.make("split", 4), Contracts.make("cop", 4)]  # 3 buses: done
	var s := Career.settle(p, _run())
	runner.check(s.contracts.size() == 3 and s.contracts[0].done and not s.contracts[1].done, "bus contract done")
	runner.check(int(s.xp) >= Contracts.reward_xp(0) and int(s.credits) >= Contracts.reward_credits(0), "paid")
	runner.check((p.career.contracts as Array).size() == 3, "slot refilled")
	runner.check(s.new_contracts.size() == 1, "one new contract")
	var kinds := {}
	for c in p.career.contracts:
		kinds[c.kind] = true
	runner.check(kinds.size() == 3, "still three different kinds")
	runner.check(int(p.career.contracts[0].progress) == 2, "unfinished contracts keep their progress")


func test_settle_totals_modes_and_achievements() -> void:
	var p := _profile()
	var s := Career.settle(p, _run())
	runner.check("first_run" in s.achievements and "mult_4" in s.achievements, "first run + x4 unlocked (%s)" % [s.achievements])
	runner.check(int(s.xp) >= Achievements.xp_for("first_run"), "achievement XP paid")
	var s2 := Career.settle(p, _run())
	runner.check(not ("first_run" in s2.achievements), "an achievement pays once")
	runner.check(int(p.career.totals.runs) == 2 and int(p.career.totals.bus) == 6, "totals add up")
	runner.check(int(p.career.mode_best.endless) == 12000 and not s2.new_mode_best and s.new_mode_best, "mode best")
	for m in GameModes.IDS:
		Career.settle(p, _run({"mode": m}))
	runner.check("all_modes" in p.career.achievements, "played every mode -> FULL CARD")


func test_merge_reward_levels_through_apply_run() -> void:
	var p := _profile()
	var reward := RunReward.compute(_run())
	var s := Career.settle(p, _run())
	var merged := Career.merge_reward(reward, s)
	runner.check(int(merged.xp) == int(reward.xp) + int(s.xp), "career xp added")
	runner.check(merged.breakdown.back()[0] == "CONTRACTS + CAREER", "breakdown row")
	var before := p.level()
	var out := p.apply_run(merged, _run())
	runner.check(int(out.xp_gained) >= int(merged.xp), "apply_run banks it")
	runner.check(int(out.levels_gained) == p.level() - before and (out.crates as Array).size() == int(out.levels_gained), "levels from career XP earn crates too")


func test_daily_through_settle() -> void:
	var p := _profile()
	DailyChallenge.begin(p.career.daily, "2026-12-10")
	var s := Career.settle(p, _run({"mode": "daily", "daily_ranked": true, "daily_key": "2026-12-10", "score": 33000}))
	runner.check(s.daily.ranked and int(s.daily.best) == 33000 and s.daily.new_best, "ranked daily recorded")
	var s2 := Career.settle(p, _run({"mode": "daily", "daily_ranked": false, "daily_key": "2026-12-10", "score": 99000}))
	runner.check(not s2.daily.ranked and int(p.career.daily.best) == 33000, "practice run never ranks")
	runner.check("daily_1" in s.achievements, "DAILY DRIVER")


func test_achievement_ladder() -> void:
	runner.check(Achievements.count() >= 30, "about 30 achievements (%d)" % Achievements.count())
	var ids := {}
	for a in Achievements.LIST:
		runner.check(not ids.has(a[0]), "unique id %s" % a[0])
		ids[a[0]] = true
		runner.check(String(a[3]) in ModeBadges.ICONS, "%s has a drawn icon (%s)" % [a[0], a[3]])
		runner.check(String(a[4]) in Career.TOTAL_KEYS, "%s reads a real total (%s)" % [a[0], a[4]])
		runner.check(int(a[5]) > 0 and int(a[6]) >= 0 and int(a[6]) <= 2, "%s target + tier" % a[0])
	for k in Contracts.KINDS:
		runner.check(String(ModeBadges.CONTRACT_ICONS.get(k, "")) in ModeBadges.ICONS, "contract %s has an icon" % k)
	for m in GameModes.IDS:
		runner.check(String(ModeBadges.MODE_ICONS.get(m, "")) in ModeBadges.ICONS, "mode %s has an icon" % m)
	var nx := Achievements.next_up({"runs": 0, "gaps": 99}, {})
	runner.check(nx[0] == "gaps_100", "next up is the closest one")


func test_career_round_trip() -> void:
	var path := _path("rt")
	var p := _profile()
	Career.settle(p, _run({"mode": "time", "gates": 3}))
	DailyChallenge.begin(p.career.daily, "2026-12-10")
	runner.check(ProfileStore.save_to(p, path) == OK, "saved")
	var q := ProfileStore.load_from(path)
	runner.check(JSON.stringify(q.career.contracts) == JSON.stringify(p.career.contracts), "contracts back")
	runner.check(JSON.stringify(q.career.achievements.keys()) == JSON.stringify(p.career.achievements.keys()), "achievements back")
	runner.check(int(q.career.totals.runs) == 1 and int(q.career.totals.gates) == 3, "totals back")
	runner.check(int(q.career.mode_best.time) == 12000, "mode best back")
	runner.check(DailyChallenge.attempted(q.career.daily, "2026-12-10"), "daily attempt back (no second ranked run after a reload)")
	runner.check(int(q.career.contract_counter) == int(p.career.contract_counter), "roll counter back")


func test_old_saves_load_and_start_a_career() -> void:
	for v in [1, 2]:
		var path := _path("v%d" % v)
		var cf := ConfigFile.new()
		cf.set_value("meta", "version", v)
		cf.set_value("profile", "xp", 5000)
		cf.set_value("profile", "credits", 777)
		cf.set_value("profile", "runs", 12)
		cf.set_value("profile", "owned", ["paint_magma"])
		cf.set_value("profile", "goal_seed", 31)
		if v == 2:
			cf.set_value("profile", "crates", [])
			cf.set_value("profile", "crate_seed", 99)
		cf.save(path)
		var p := ProfileStore.load_from(path)
		runner.check(not FileAccess.file_exists(path + ".corrupt"), "v%d is not treated as corrupt" % v)
		runner.check(p.xp == 5000 and p.credits == 777 and p.runs == 12, "v%d numbers kept" % v)
		runner.check((p.career.contracts as Array).size() == 3 and int(p.career.totals.runs) == 0, "v%d: fresh career, 3 contracts" % v)
		runner.check((p.career.achievements as Dictionary).is_empty(), "v%d: no achievements yet" % v)
		var again := ProfileStore.load_from(path)
		runner.check(JSON.stringify(again.career.contracts) == JSON.stringify(p.career.contracts), "v%d: same contracts on every load (seeded)" % v)
		runner.check(ProfileStore.save_to(p, path) == OK, "v%d saved back" % v)
		var cf2 := ConfigFile.new()
		cf2.load(path)
		runner.check(int(cf2.get_value("meta", "version", 0)) == ProfileStore.VERSION and cf2.has_section("career"), "v%d -> v%d with a career section" % [v, ProfileStore.VERSION])


func test_hostile_career_values() -> void:
	var path := _path("hostile")
	var cf := ConfigFile.new()
	cf.set_value("meta", "version", ProfileStore.VERSION)
	cf.set_value("profile", "xp", 100)
	cf.set_value("career", "contracts", [{"kind": "bus", "target": 1, "progress": 999, "xp": 99999, "credits": 99999, "tier": 2},
		{"kind": "nope"}, "garbage", {"kind": "bus", "tier": 0}, {"kind": "split", "progress": NAN}])
	cf.set_value("career", "achievements", ["first_run", "made_up", 7])
	cf.set_value("career", "totals", {"runs": -5, "km": INF, "gaps": "lots", "max_mult": 6.5})
	cf.set_value("career", "mode_best", {"endless": 5000, "warp": 1, 3: 4})
	cf.set_value("career", "daily", {"scores": {"2026-12-10": 500, "x": 9}, "attempted": "yesterday", "streak": -2})
	cf.set_value("career", "contract_seed", "seed")
	cf.save(path)
	var p := ProfileStore.load_from(path)
	var list: Array = p.career.contracts
	runner.check(list.size() == 3, "three contracts after cleanup")
	runner.check(list[0].kind == "bus" and int(list[0].target) == Contracts.KINDS.bus[1][2] and int(list[0].xp) == Contracts.reward_xp(2), "target + rewards rebuilt from the table")
	runner.check(int(list[0].progress) < int(list[0].target), "a saved contract is never pre-finished")
	runner.check(list[1].kind != "bus", "duplicate kind dropped")
	runner.check(p.career.achievements.keys() == ["first_run"], "unknown achievements dropped")
	runner.check(int(p.career.totals.runs) == 0 and float(p.career.totals.km) == 0.0 and int(p.career.totals.gaps) == 0, "bad totals -> 0")
	runner.check(p.career.mode_best.keys() == ["endless"], "unknown modes dropped")
	runner.check(p.career.daily.scores.keys() == ["2026-12-10"] and String(p.career.daily.attempted) == "" and int(p.career.daily.streak) == 0, "daily cleaned")


func test_results_and_select_text() -> void:
	var lines := ModeResults.mode_lines("police", {"mode_best": 5000}, {"waves": 2, "survived": true})
	runner.check(String(lines.back()[0]).begins_with("SURVIVED") and "2 WAVES" in String(lines.back()[0]), "police lines")
	var dl := ModeResults.mode_lines("daily", {"mode_best": 1, "daily": {"ranked": false, "today": 4200}}, {})
	runner.check("PRACTICE" in String(dl[1][0]) and "4,200" in String(dl[2][0]), "daily practice lines")
	var al := ModeResults.mode_lines("daily", {"mode_best": 1, "daily": {"ranked": false}}, {"assisted": true})
	runner.check("NOT RANKED" in String(al[1][0]), "autopilot daily says not ranked")
	var rl := ModeResults.mode_lines("daily", {"mode_best": 1, "daily": {"ranked": true, "best": 5000, "new_best": true, "key": "2026-12-10", "streak": 2}}, {})
	runner.check("RANKED RUN" in String(rl[1][0]) and "NEW!" in String(rl[2][0]) and "2 DAYS" in String(rl[3][0]), "ranked daily lines")
	var p := _profile()
	runner.check(ModeSelect.footer_text("time", p) == "NO RUNS YET", "no best yet")
	p.career.mode_best["time"] = 15000
	runner.check(ModeSelect.footer_text("time", p) == "BEST  15,000", "mode best on the card")
	runner.check(ModeSelect.footer_text("endless", p, 22000) == "BEST  22,000", "endless uses the old best file too")
	runner.check("RANKED RUN READY" in ModeSelect.footer_text("daily", p), "daily ready")

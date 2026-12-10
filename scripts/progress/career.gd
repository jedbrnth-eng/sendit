# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name Career
## Everything modes, contracts and achievements keep in the profile, in one dictionary
## (Profile.career, saved by CareerStore):
##   contracts         the three active contracts (Contracts)
##   contract_seed / contract_counter   deterministic rolls
##   achievements      id -> true (Achievements)
##   totals            lifetime counters the achievements read
##   mode_best         mode id -> best banked score in that mode
##   modes_played      mode id -> true
##   daily             DailyChallenge state
## settle() banks one finished run into it and returns what the results screen shows. Its XP and
## credits are folded into the run reward by main.gd BEFORE Profile.apply_run, so contract and
## achievement XP levels you up (and earns crates) like any other XP.
## Pure, unit-tested by tests/test_contracts.gd.

const TOTAL_KEYS := ["runs", "gaps", "bus", "truck", "cop", "oncoming", "close", "split", "km", "escapes",
	"max_heat", "max_mult", "best_score", "max_kmh", "police_survived", "gates", "best_gates", "zen_km",
	"daily_plays", "daily_streak", "contracts_done", "clean_runs", "modes_played"]


static func fresh(seed_value: int) -> Dictionary:
	var c := {"contracts": [], "contract_seed": seed_value & 0x3FFFFFFF, "contract_counter": 0,
		"achievements": {}, "totals": {}, "mode_best": {}, "modes_played": {},
		"daily": DailyChallenge.empty_state()}
	for k in TOTAL_KEYS:
		c.totals[k] = 0
	return c


## Fill missing parts (old saves, fresh profiles) and top the contracts up to three.
static func ensure(p: Profile) -> void:
	if p.career.is_empty():
		p.career = fresh((p.goal_seed * 104729 + 31) & 0x3FFFFFFF)
	var d := fresh(int(p.career.get("contract_seed", 1)))
	for k in d:
		if not p.career.has(k):
			p.career[k] = d[k]
	for k in TOTAL_KEYS:
		if not (p.career.totals as Dictionary).has(k):
			p.career.totals[k] = 0
	var list: Array = p.career.contracts
	while list.size() < Contracts.COUNT:
		var taken := []
		for c in list:
			taken.append(c.kind)
		list.append(Contracts.roll(int(p.career.contract_seed), int(p.career.contract_counter), p.level(), taken))
		p.career.contract_counter = int(p.career.contract_counter) + 1


## Stats of one finished run, as contracts and achievements read them.
## base: main.gd's progression stats (score, gaps, distance_m, best_combo, escapes, max_escape_heat,
## wrecks, reason, max_kmh); events: the run's RunEvents; extra: mode, gates, survived, daily_ranked.
static func run_stats(base: Dictionary, events: RunEvents, extra: Dictionary) -> Dictionary:
	var r := base.duplicate()
	r.counts = events.counts.duplicate() if events else {}
	r.max_bank_mult = events.max_bank_mult if events else 1.0
	for k in extra:
		r[k] = extra[k]
	return r


## Bank a run. Returns {xp, credits, contracts: [{c (before), after, done}], new_contracts,
## achievements: [ids], mode, mode_best, prev_mode_best, new_mode_best, daily: {...}}.
static func settle(p: Profile, run: Dictionary) -> Dictionary:
	ensure(p)
	var mode := String(run.get("mode", GameModes.DEFAULT))
	var t: Dictionary = p.career.totals
	var c: Dictionary = run.get("counts", {})
	var score := int(run.get("score", 0))
	var gaps := int(run.get("gaps", 0))
	t.runs = int(t.runs) + 1
	t.gaps = int(t.gaps) + gaps
	for k in ["bus", "truck", "cop", "oncoming", "close", "split"]:
		t[k] = int(t[k]) + int(c.get(k, 0))
	t.km = float(t.km) + float(run.get("distance_m", 0.0)) / 1000.0
	t.escapes = int(t.escapes) + int(run.get("escapes", 0))
	t.max_heat = maxi(int(t.max_heat), int(run.get("max_escape_heat", 0)))
	t.max_mult = maxf(float(t.max_mult), floorf(float(run.get("max_bank_mult", 1.0)) + 0.001))
	t.best_score = maxi(int(t.best_score), score)
	t.max_kmh = maxf(float(t.max_kmh), float(run.get("max_kmh", 0.0)))
	if mode == "police" and bool(run.get("survived", false)):
		t.police_survived = int(t.police_survived) + 1
	if mode == "time":
		t.gates = int(t.gates) + int(run.get("gates", 0))
		t.best_gates = maxi(int(t.best_gates), int(run.get("gates", 0)))
	if mode == "zen":
		t.zen_km = float(t.zen_km) + float(run.get("distance_m", 0.0)) / 1000.0
	if int(run.get("wrecks", 1)) == 0 and String(run.get("reason", "")) == "time" and gaps > 0:
		t.clean_runs = int(t.clean_runs) + 1
	(p.career.modes_played as Dictionary)[mode] = true
	t.modes_played = (p.career.modes_played as Dictionary).size()

	# Per-mode best.
	var mb: Dictionary = p.career.mode_best
	var prev := int(mb.get(mode, 0))
	var new_mb := score > prev
	if new_mb:
		mb[mode] = score

	# Daily challenge.
	var daily := {}
	if mode == "daily":
		var key := String(run.get("daily_key", DailyChallenge.today_key()))
		daily = DailyChallenge.submit(p.career.daily, key, score, bool(run.get("daily_ranked", false)))
		daily.key = key
		daily.streak = int(p.career.daily.get("streak", 0))
		t.daily_plays = int(p.career.daily.get("plays", 0))
	t.daily_streak = maxi(int(t.daily_streak), int(p.career.daily.get("streak", 0)))

	# Contracts.
	var xp := 0
	var cr := 0
	var rows := []
	var keep := []
	for ct in p.career.contracts:
		var after := Contracts.advance(ct, run)
		var done := Contracts.is_done(after)
		rows.append({"c": ct, "after": after, "done": done})
		if done:
			xp += int(after.xp)
			cr += int(after.credits)
			t.contracts_done = int(t.contracts_done) + 1
		else:
			keep.append(after)
	p.career.contracts = keep
	var kept := keep.size()  # ensure() appends to this same array
	ensure(p)
	var fresh_rows: Array = (p.career.contracts as Array).slice(kept)

	# Achievements (after contracts: "finish 10 contracts" can unlock on the run that does it).
	var got := Achievements.newly_met(t, p.career.achievements)
	for id in got:
		p.career.achievements[id] = true
		xp += Achievements.xp_for(id)
		cr += Achievements.credits_for(id)
	return {"xp": xp, "credits": cr, "contracts": rows, "new_contracts": fresh_rows, "achievements": got,
		"mode": mode, "mode_best": maxi(prev, score), "prev_mode_best": prev, "new_mode_best": new_mb,
		"daily": daily, "unlocked_total": (p.career.achievements as Dictionary).size()}


## Fold a settle() result into RunReward.compute's dictionary (XP/credits plus breakdown rows).
static func merge_reward(reward: Dictionary, settled: Dictionary) -> Dictionary:
	var r := reward.duplicate(true)
	var xp := int(settled.get("xp", 0))
	if xp > 0:
		r.xp = int(r.get("xp", 0)) + xp
		r.credits = int(r.get("credits", 0)) + int(settled.get("credits", 0))
		var bd: Array = r.get("breakdown", [])
		bd.append(["CONTRACTS + CAREER", xp])
		r.breakdown = bd
	return r

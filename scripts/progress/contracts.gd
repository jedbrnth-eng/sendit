# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name Contracts
## Contracts: three at a time, each a longer job than a run goal ("near-miss 5 buses", "bank a x8
## combo", "escape a heat 4 pursuit"). Progress carries over between runs ("sum" kinds add up,
## "max" kinds keep the best single run); a finished contract pays its XP and credits on the
## results screen and a new one (a different kind) takes the slot. Rolls are deterministic from the
## profile's contract seed + a counter; targets scale with the player's tier like Goals.
## Pure, unit-tested by tests/test_contracts.gd. State lives in Profile.career (Career).
##
## Run stats read (Career.run_stats builds them): counts {car, truck, bus, cop, oncoming, close,
## split}, max_bank_mult, max_escape_heat, score, gaps, gates, mode, distance_m, survived.

const COUNT := 3
const TIERS := 5
## kind: [how progress adds up ("sum" | "max"), targets per tier, text with %s for the target,
##        optional text for a target of 1]
const KINDS := {
	"combo_mult": ["max", [4, 6, 8, 10, 10], "Bank a x%s combo"],
	"bus": ["sum", [3, 5, 8, 12, 16], "Near-miss %s buses"],
	"truck": ["sum", [5, 8, 12, 16, 22], "Near-miss %s trucks"],
	"oncoming": ["sum", [5, 10, 16, 25, 35], "Near-miss %s oncoming cars"],
	"close": ["sum", [5, 10, 16, 25, 40], "Pass %s cars under half a metre"],
	"split": ["sum", [3, 5, 8, 12, 16], "Thread %s split gaps"],
	"cop": ["sum", [2, 3, 5, 8, 10], "Near-miss %s police cars"],
	"escape_heat": ["max", [2, 3, 4, 4, 5], "Escape a heat %s pursuit"],
	"gaps_total": ["sum", [60, 100, 150, 220, 300], "Thread %s gaps (any mode)"],
	"score_run": ["max", [10000, 25000, 50000, 90000, 150000], "Bank %s points in one run"],
	"gates": ["sum", [3, 5, 8, 10, 14], "Pass %s time attack gates"],
	"zen_km": ["sum", [5, 8, 12, 16, 20], "Cruise %s km in Zen"],
	"police_survive": ["sum", [1, 1, 2, 2, 3], "Survive Police Escape %s times", "Survive a Police Escape run"],
	"daily": ["sum", [1, 1, 2, 2, 3], "Play the Daily Challenge %s times", "Play the Daily Challenge"],
}


static func tier_for(level: int) -> int:
	return clampi((level - 1) / 6, 0, TIERS - 1)


static func reward_xp(tier: int) -> int:
	return 150 + 60 * tier


static func reward_credits(tier: int) -> int:
	return 200 + 100 * tier


static func text(kind: String, target: int) -> String:
	if not KINDS.has(kind):
		return "?"
	var row: Array = KINDS[kind]
	if target == 1 and row.size() > 3:
		return String(row[3])
	var t := UnlockCatalog._fmt(target) if target >= 10000 else str(target)
	return String(row[2]) % t


## Roll contract number n (deterministic), avoiding the kinds in `taken`.
static func roll(contract_seed: int, n: int, level: int, taken: Array) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["contract", contract_seed, n])
	var free: Array = []
	for k in KINDS:
		if not taken.has(k):
			free.append(k)
	if free.is_empty():
		free = KINDS.keys()
	var kind: String = free[rng.randi_range(0, free.size() - 1)]
	return make(kind, tier_for(level))


static func make(kind: String, tier: int) -> Dictionary:
	tier = clampi(tier, 0, TIERS - 1)
	var target: int = KINDS[kind][1][tier]
	return {"kind": kind, "target": target, "progress": 0, "tier": tier, "text": text(kind, target),
		"xp": reward_xp(tier), "credits": reward_credits(tier)}


## What this run adds (sum kinds) or reaches (max kinds).
static func amount(kind: String, run: Dictionary) -> int:
	var c: Dictionary = run.get("counts", {})
	var mode := String(run.get("mode", ""))
	match kind:
		"combo_mult":
			return int(floor(float(run.get("max_bank_mult", 1.0)) + 0.001))
		"bus", "truck", "oncoming", "close", "split", "cop":
			return int(c.get(kind, 0))
		"escape_heat":
			return int(run.get("max_escape_heat", 0))
		"gaps_total":
			return int(run.get("gaps", 0))
		"score_run":
			return int(run.get("score", 0))
		"gates":
			return int(run.get("gates", 0)) if mode == "time" else 0
		"zen_km":
			return int(floor(float(run.get("distance_m", 0.0)) / 1000.0)) if mode == "zen" else 0
		"police_survive":
			return 1 if mode == "police" and bool(run.get("survived", false)) else 0
		"daily":
			return 1 if mode == "daily" and int(run.get("gaps", 0)) > 0 else 0
	return 0


## Apply a run to one contract (returns a new dictionary with progress updated).
static func advance(c: Dictionary, run: Dictionary) -> Dictionary:
	var out := c.duplicate()
	var kind := String(c.get("kind", ""))
	if not KINDS.has(kind):
		return out
	var a := amount(kind, run)
	var p := int(c.get("progress", 0))
	p = p + a if String(KINDS[kind][0]) == "sum" else maxi(p, a)
	out.progress = mini(p, int(c.get("target", 1)))
	return out


static func is_done(c: Dictionary) -> bool:
	return int(c.get("progress", 0)) >= int(c.get("target", 1))


## A saved contract made safe: known kind, a target from its own table, text and rewards rebuilt
## (an edited file cannot inflate them). Empty when it can't be used.
static func sanitize(raw) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var kind = raw.get("kind", "")
	if not kind is String or not KINDS.has(kind):
		return {}
	var tier := clampi(int(raw.get("tier", 0)) if (raw.get("tier", 0) is int) else 0, 0, TIERS - 1)
	var c := make(kind, tier)
	var p = raw.get("progress", 0)
	if p is int or (p is float and not is_nan(p) and not is_inf(p)):
		c.progress = clampi(int(p), 0, int(c.target) - 1)  # a saved contract is never already done
	return c

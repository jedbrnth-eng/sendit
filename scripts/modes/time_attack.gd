# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name TimeAttack extends RefCounted
## Time attack rules, pure (tests/test_modes.gd). The run clock (RunSession.time_left) starts at
## START_S; every checkpoint gate you drive through adds its bonus, and every scored gap adds
## GAP_BONUS_S. Gates get further apart and pay less as you go, so the run always ends; a fast,
## clean line reaches more of them. Score is the normal banked score plus GATE_POINTS per gate.

const START_S := 60.0
const FIRST_GATE_M := 1200.0
const SPACING_M := 1500.0       # first gap between gates ...
const SPACING_GROW_M := 150.0   # ... growing by this each gate
const BONUS_S := 22.0           # first gate's bonus ...
const BONUS_DROP_S := 1.5       # ... dropping by this each gate
const MIN_BONUS_S := 8.0
const GAP_BONUS_S := 0.25
const GATE_POINTS := 1000

var gates := 0                  # gates passed
var time_added := 0.0


## Distance (run metres) of gate i (0-based).
static func gate_at_m(i: int) -> float:
	var d := FIRST_GATE_M
	for k in i:
		d += SPACING_M + SPACING_GROW_M * k
	return d


static func bonus_for(i: int) -> float:
	return maxf(MIN_BONUS_S, BONUS_S - BONUS_DROP_S * i)


func next_gate_m() -> float:
	return gate_at_m(gates)


## Call every tick with the run distance; returns the gates crossed this tick: [{index, bonus_s}].
func update(distance_m: float) -> Array:
	var out := []
	while distance_m >= gate_at_m(gates):
		var b := bonus_for(gates)
		out.append({"index": gates, "bonus_s": b})
		gates += 1
		time_added += b
	return out


func on_gap() -> float:
	time_added += GAP_BONUS_S
	return GAP_BONUS_S

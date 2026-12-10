# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name PoliceEscape extends RefCounted
## Police escape rules, pure (tests/test_modes.gd). The run starts in a pursuit at START_HEAT. Each
## escape is a wave cleared: after WAVE_GAP_S the next pursuit starts one heat hotter (capped), and
## rolling roadblocks come round more often and with more units. Surviving the clock pays a bonus
## per wave cleared. Busted or three wrecks ends it like a normal run.
## ModeRunner feeds tick() and applies the actions it returns through PoliceManager.

const START_HEAT := 2
const WAVE_GAP_S := 6.0
const ROADBLOCK_FIRST_S := 14.0     # first roadblock this long into wave 0 ...
const ROADBLOCK_EVERY_S := 26.0     # ... then every this long, shrinking per wave
const ROADBLOCK_SHRINK_S := 4.0
const ROADBLOCK_MIN_S := 10.0
const RETRY_S := 2.0
const SURVIVE_BONUS := 2500
const WAVE_BONUS := 1500

var wave := 0               # escapes so far
var _wait := -1.0           # seconds until the next pursuit (-1 = none pending)
var _rb_t := 0.0
var roadblocks := 0
var started := false


## Heat the pursuit of wave w starts at.
static func heat_for_wave(w: int) -> int:
	return mini(Pursuit.MAX_HEAT, START_HEAT + w)


static func roadblock_every(w: int) -> float:
	return maxf(ROADBLOCK_MIN_S, ROADBLOCK_EVERY_S - ROADBLOCK_SHRINK_S * w)


## Units in a roadblock at wave w (never all lanes: one stays open).
static func roadblock_units(w: int) -> int:
	return mini(RoadSpec.LANES - 1, 2 + w / 2)


static func survive_bonus(waves: int) -> int:
	return SURVIVE_BONUS + WAVE_BONUS * waves


## GO: ask for the first pursuit straight away.
func begin() -> void:
	started = true
	_wait = 0.0
	_rb_t = ROADBLOCK_EVERY_S - ROADBLOCK_FIRST_S


## The roadblock asked for could not form (traffic in every slot): try again in RETRY_S.
func roadblock_failed() -> void:
	roadblocks = maxi(0, roadblocks - 1)
	_rb_t = maxf(0.0, roadblock_every(wave) - RETRY_S)


func on_escaped() -> void:
	wave += 1
	_wait = WAVE_GAP_S
	_rb_t = 0.0


## One tick. chasing: a pursuit is on; can_start: the police can start one (idle, not cooling down);
## roadblock_up: a roadblock is already on the road. Returns
## {"start_heat": h (>0 = start a pursuit at that heat now), "roadblock": n (>0 = roll one with n units)}.
func tick(delta: float, chasing: bool, can_start: bool, roadblock_up: bool) -> Dictionary:
	var out := {"start_heat": 0, "roadblock": 0}
	if not started or not (delta > 0.0):
		return out
	if _wait >= 0.0 and not chasing:
		_wait -= delta
		if _wait <= 0.0 and can_start:
			_wait = -1.0
			out.start_heat = heat_for_wave(wave)
	if chasing:
		_wait = -1.0
		if not roadblock_up:
			_rb_t += delta
			if _rb_t >= roadblock_every(wave):
				_rb_t = 0.0
				out.roadblock = roadblock_units(wave)
				roadblocks += 1
	elif _wait < 0.0 and can_start:
		# Idle with nothing pending (a forced start that found no slot): try again soon.
		_wait = 1.0
	return out

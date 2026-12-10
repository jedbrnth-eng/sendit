# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name Haptics extends Node
## Phone haptics (Input.vibrate_handheld) for the big moments: a near miss (gap), a banked combo,
## a crash, a police bust and a crate burst. Each event is a short pattern of pulses
## [duration_ms, amplitude 0..1, pause_ms after]. Settings > CONTROLS > HAPTICS turns it off.
## Only phones vibrate (OS.has_feature("mobile")); desktop runs record what they would play, so
## probes and tests can check the wiring (`played`). Pure parts: PATTERNS, should_play().

const PATTERNS := {
	"gap": [[14, 0.35, 0]],                                  # a near miss: a light tick
	"bank": [[22, 0.6, 50], [30, 0.8, 0]],                   # combo banked: double tap
	"crash": [[240, 1.0, 0]],                                # a hit: one long thud
	"bust": [[120, 1.0, 90], [120, 1.0, 90], [300, 1.0, 0]], # BUSTED: three heavy beats
	"crate": [[40, 0.5, 70], [200, 1.0, 0]],                 # crate burst: snap then boom
}
## Minimum seconds between two of the same kind (a scrape reporting for several frames buzzes once).
const COOLDOWN := {"gap": 0.06, "bank": 0.15, "crash": 0.35, "bust": 1.0, "crate": 0.5}

var enabled := true
var played: Array[String] = []          # kinds played this scene (proof / tests)
var _last := {}                         # kind -> ticks msec of the last play
var _queue: Array = []                  # pending pulses [due_msec, ms, amp]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	refresh_settings()


func refresh_settings() -> void:
	enabled = bool(Settings.get_current().get_value("haptics"))


## Would `kind` play now (pure)? Unknown kinds, haptics off and a kind still cooling down don't.
static func should_play(kind: String, on: bool, now_ms: int, last_ms: int) -> bool:
	if not on or not PATTERNS.has(kind):
		return false
	return last_ms < 0 or now_ms - last_ms >= int(float(COOLDOWN.get(kind, 0.0)) * 1000.0)


func play(kind: String) -> bool:
	var now := Time.get_ticks_msec()
	if not should_play(kind, enabled, now, int(_last.get(kind, -1))):
		return false
	_last[kind] = now
	played.append(kind)
	var t := now
	for p in PATTERNS[kind]:
		_queue.append([t, int(p[0]), float(p[1])])
		t += int(p[0]) + int(p[2])
	_pump()
	return true


func _process(_delta: float) -> void:
	if not _queue.is_empty():
		_pump()


func _pump() -> void:
	var now := Time.get_ticks_msec()
	while not _queue.is_empty() and int(_queue[0][0]) <= now:
		var p: Array = _queue.pop_front()
		if OS.has_feature("mobile"):
			Input.vibrate_handheld(int(p[1]), float(p[2]))

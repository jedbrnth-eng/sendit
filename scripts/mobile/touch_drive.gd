# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name TouchDrive extends RefCounted
## Multi-touch state for the driving pads (pure, unit-tested by tests/test_touch.gd). Each finger
## (touch index) sits on at most one pad; sliding a finger moves it to the pad under it, so a thumb
## can roll from STEER LEFT to STEER RIGHT without lifting. held_actions() is what TouchControls
## presses through Input.action_press (the same actions the keyboard and pads drive).

var zones := {}            # pad -> Rect2 (TouchLayout.drive_zones)
var _fingers := {}         # touch index -> pad name ("" while on no pad)


func _init(z := {}) -> void:
	zones = z


## A finger lands. Returns the pad it hit ("" for none), so the caller can mark the event handled
## and fire PAUSE (a tap pad) once.
func press(index: int, p: Vector2) -> String:
	var z := TouchLayout.hit(zones, p)
	_fingers[index] = z
	return z


## A finger slides: held pads follow it; it never slides onto PAUSE (that needs a fresh tap).
func move(index: int, p: Vector2) -> String:
	if not _fingers.has(index):
		return ""
	var z := TouchLayout.hit(zones, p)
	if z == "pause":
		z = ""
	_fingers[index] = z
	return z


func release(index: int) -> void:
	_fingers.erase(index)


func release_all() -> void:
	_fingers.clear()


func finger_count() -> int:
	return _fingers.size()


## Pads held right now (pause is never "held").
func held_pads() -> Array:
	var out := []
	for i in _fingers:
		var z: String = _fingers[i]
		if z in TouchLayout.HELD and not z in out:
			out.append(z)
	return out


## Input action -> pressed, for every held-type action (false ones too, so callers can release).
func held_actions() -> Dictionary:
	var out := {}
	var pads := held_pads()
	for z in TouchLayout.HELD:
		out[TouchLayout.ACTIONS[z]] = z in pads
	return out

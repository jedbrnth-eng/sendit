# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name SteerInput extends RefCounted
## Touch steering modes (pure, unit-tested by tests/test_mobile.gd):
##   PADS  - STEER LEFT / RIGHT pads (TouchDrive), the original layout.
##   TILT  - turn the phone like a wheel. The gravity vector's angle in the screen plane, relative
##           to the angle captured when the run starts (calibration), past a deadzone, scaled so
##           FULL_LOCK_DEG / sensitivity is full lock. Orientation-agnostic: only the in-plane
##           rotation since calibration matters, so landscape left/right and how far the phone is
##           tipped back don't change the feel.
##   WHEEL - drag a thumb left/right anywhere on the left side of the screen; the offset from where
##           it landed steers (WHEEL_RANGE px is full lock). Overshoot drags the anchor along, so
##           reversing direction answers at once.
## The result is a steer value -1..1 that TouchControls feeds into steer_left / steer_right with
## Input.action_press(action, strength), the same actions the keyboard and pads drive.

enum Mode { PADS, TILT, WHEEL }
const MODE_NAMES := ["PADS", "TILT", "WHEEL"]
const FULL_LOCK_DEG := 26.0     # phone rotation for full lock at sensitivity 1.0
const MIN_PLANE_G := 0.25       # below this share of g in the screen plane (phone flat) tilt holds
const TILT_SMOOTH_S := 0.06     # low-pass on the raw angle (sensor jitter), seconds
const WHEEL_RANGE := 170.0      # viewport px of drag for full lock
const WHEEL_DEAD := 10.0        # px of slop before the wheel steers

var mode := Mode.PADS
var sensitivity := 1.0          # 0.5 .. 2.0
var deadzone_deg := 2.5         # 0 .. 8
var invert := false
var calibrated := false
var _zero := 0.0                # calibrated in-plane angle (radians)
var _angle := 0.0               # smoothed relative angle (radians)
var _wheel_anchor := Vector2.ZERO
var _wheel_pos := Vector2.ZERO
var _wheel_finger := -1


## In-plane angle of a gravity/accelerometer vector (radians), or NAN when the phone lies too flat
## for the screen-plane component to mean anything.
static func plane_angle(g: Vector3) -> float:
	var len3 := g.length()
	if len3 <= 0.0001:
		return NAN
	var p := Vector2(g.x, g.y)
	if p.length() < MIN_PLANE_G * len3:
		return NAN
	return atan2(g.x, -g.y)


## Wrap to -PI..PI.
static func wrap_angle(a: float) -> float:
	return wrapf(a, -PI, PI)


## Relative angle (radians) -> steer -1..1, with deadzone, sensitivity and a gentle centre curve.
static func tilt_to_steer(rel: float, sens: float, dead_deg: float, inv := false) -> float:
	var deg := rad_to_deg(rel)
	var a := absf(deg)
	var dead := clampf(dead_deg, 0.0, 20.0)
	if a <= dead:
		return 0.0
	var full := FULL_LOCK_DEG / clampf(sens, 0.25, 4.0)
	var k := clampf((a - dead) / maxf(full - dead, 1.0), 0.0, 1.0)
	var s := signf(deg) * pow(k, 1.25)
	return -s if inv else s


## Drag offset (px) -> steer -1..1 (pure).
static func wheel_to_steer(dx: float) -> float:
	var a := absf(dx)
	if a <= WHEEL_DEAD:
		return 0.0
	return signf(dx) * clampf((a - WHEEL_DEAD) / (WHEEL_RANGE - WHEEL_DEAD), 0.0, 1.0)


## Remember the phone's current hold as straight ahead.
func calibrate(g: Vector3) -> bool:
	var a := plane_angle(g)
	if is_nan(a):
		return false
	_zero = a
	_angle = 0.0
	calibrated = true
	return true


## Feed one sensor reading; returns the steer value for TILT.
func tilt(g: Vector3, delta: float) -> float:
	if not calibrated and not calibrate(g):
		return 0.0
	var a := plane_angle(g)
	if not is_nan(a):
		var rel := wrap_angle(a - _zero)
		var k := clampf(delta / maxf(TILT_SMOOTH_S, 0.001), 0.0, 1.0)
		_angle = lerpf(_angle, rel, k)
	return tilt_to_steer(_angle, sensitivity, deadzone_deg, invert)


func relative_deg() -> float:
	return rad_to_deg(_angle)


# --- wheel -------------------------------------------------------------------------------------

func wheel_press(index: int, p: Vector2) -> void:
	_wheel_finger = index
	_wheel_anchor = p
	_wheel_pos = p


func wheel_move(index: int, p: Vector2) -> void:
	if index != _wheel_finger:
		return
	_wheel_pos = p
	var dx := p.x - _wheel_anchor.x
	if absf(dx) > WHEEL_RANGE:  # overshoot: drag the anchor so reversing answers at once
		_wheel_anchor.x = p.x - signf(dx) * WHEEL_RANGE


func wheel_release(index: int) -> void:
	if index == _wheel_finger:
		_wheel_finger = -1


func wheel_active() -> bool:
	return _wheel_finger >= 0


func wheel_finger() -> int:
	return _wheel_finger


func wheel_steer() -> float:
	return wheel_to_steer(_wheel_pos.x - _wheel_anchor.x) if _wheel_finger >= 0 else 0.0


func wheel_anchor() -> Vector2:
	return _wheel_anchor


func wheel_pos() -> Vector2:
	return _wheel_pos

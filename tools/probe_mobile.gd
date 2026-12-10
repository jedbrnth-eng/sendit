# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends SceneTree
## Phone polish end to end (headless, frame-locked), through the engine's real input path:
##   python3 tools/run_probe.py --expect "MOBILE_PROBE passed=\d+ failed=0" -- godot --headless --fixed-fps 60 --path . -s tools/probe_mobile.gd -- --touch --steer=wheel --auto-throttle
## WHEEL steering + auto-throttle: no steer/gas pads, the car is on the gas by itself, a thumb dragged
## right in the wheel zone presses steer_right (analog), lifting centres, BRAKE lifts the gas.
## Haptics: a crash in a run plays the crash pattern. Background: NOTIFICATION_APPLICATION_PAUSED
## saves settings and opens the pause menu. HUD root is inset by --safe-inset, its effects are not.

var _frame := 0
var _main: Node
var _tc: TouchControls
var _mf: MobileFeel
var _ok := 0
var _bad := 0
var _wheel_at := Vector2.ZERO


func _initialize() -> void:
	var d := OS.get_user_data_dir()
	ProfileStore.file = d + "/probe_mobile_profile.cfg"
	DirAccess.remove_absolute(ProfileStore.file)
	ProfileStore.current = Profile.new()
	GarageStore.file = d + "/probe_mobile_garage.cfg"
	Settings.file = d + "/probe_mobile_settings.cfg"
	DirAccess.remove_absolute(Settings.file)
	Settings.get_current().set_value("replay", false)
	Settings.get_current().set_value("haptics", true)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.get_script().set("_next_screen", "drive")
	root.add_child(_main)
	current_scene = _main


func _check(cond: bool, what: String) -> void:
	if cond:
		_ok += 1
	else:
		_bad += 1
	print("MOBILE_CHECK %s %s" % ["ok" if cond else "FAIL", what])


func _win(p: Vector2) -> Vector2:
	return root.get_final_transform() * p


func _touch(index: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = _win(p)
	e.pressed = down
	Input.parse_input_event(e)


func _drag(index: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = _win(p)
	Input.parse_input_event(e)


func _end() -> void:
	print("MOBILE_PROBE passed=%d failed=%d" % [_ok, _bad])
	paused = false
	_main._finish(1 if _bad > 0 else 0)


func _process(_d: float) -> bool:
	_frame += 1
	match _frame:
		30:
			for c in _main.get_children():
				if c is TouchControls:
					_tc = c
				if c is MobileFeel:
					_mf = c
			_check(_tc != null and _mf != null, "touch overlay + MobileFeel hub present")
			if _tc == null or _mf == null:
				_end()
				return false
			_check(_tc.steer.mode == SteerInput.Mode.WHEEL and _tc.auto_throttle, "--steer=wheel --auto-throttle")
			_check(not _tc.drive.zones.has("steer_left") and not _tc.drive.zones.has("gas") and _tc.drive.zones.has("brake"),
				"wheel + auto-throttle: no steer/gas pads, BRAKE stays (%s)" % [_tc.drive.zones.keys()])
			_check(Input.get_action_strength("throttle") == 1.0, "auto-throttle holds the gas")
			_wheel_at = _tc.wheel_zone.get_center()
			_touch(0, _wheel_at, true)
		32:
			_drag(0, _wheel_at + Vector2(SteerInput.WHEEL_RANGE * 0.5, 0))
		34:
			var s := Input.get_action_strength("steer_right")
			_check(s > 0.3 and s < 0.7 and not Input.is_action_pressed("steer_left"), "half drag right = half steer_right (%.2f)" % s)
			_drag(0, _wheel_at + Vector2(SteerInput.WHEEL_RANGE + 40.0, 0))
		36:
			_check(Input.get_action_strength("steer_right") >= 0.99, "full drag = full lock")
			_touch(0, _wheel_at, false)
		38:
			_check(not Input.is_action_pressed("steer_right") and not Input.is_action_pressed("steer_left"), "lifting the thumb centres")
			_touch(1, (_tc.drive.zones["brake"] as Rect2).get_center(), true)
		40:
			_check(Input.is_action_pressed("brake") and not Input.is_action_pressed("throttle"), "BRAKE lifts the auto gas")
			_touch(1, (_tc.drive.zones["brake"] as Rect2).get_center(), false)
			var hud_root: Control = _main.get("hud").get("_root")
			_check(is_equal_approx(hud_root.offset_left, 145.0), "--safe-inset moves the HUD root (%.0f)" % hud_root.offset_left)
			var strobe_parent: Node = null
			for c in _main.get("pursuit_hud").get_children():
				if c is ColorRect:
					strobe_parent = c.get_parent()
			_check(strobe_parent == _main.get("pursuit_hud"), "police strobe is not under the inset root")
			_main.get("player").on_traffic_hit(140.0, 0.0)  # a real crash through the normal path
		44:
			_check("crash" in _mf.haptics.played, "a crash in a run buzzes (%s)" % [_mf.haptics.played])
			_check(Input.is_action_pressed("throttle"), "auto gas back after BRAKE")
			DirAccess.remove_absolute(Settings.file)
			root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		48:
			_check(_mf.backgrounded == 1, "app-paused notification reached the hub")
			_check(FileAccess.file_exists(Settings.file), "settings saved on background")
			var pm = _main.get("_menu")
			_check(paused and pm is PauseMenu and pm.is_inside_tree(), "run paused under the pause menu (in the tree)")
			_check(not Input.is_action_pressed("throttle"), "no auto gas while paused")
			_end()
	return false

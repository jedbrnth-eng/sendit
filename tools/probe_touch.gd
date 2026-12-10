# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends SceneTree
## Touch controls end to end (headless, frame-locked), through the engine's real input path:
##   python3 tools/run_probe.py --expect "TOUCH_PROBE passed=\d+ failed=0" -- godot --headless --fixed-fps 60 --path . -s tools/probe_touch.gd -- --touch
## Screen touches (Input.parse_input_event, window coordinates) on the overlay's pads must press the
## Boot actions: GAS = throttle, two fingers at once, a thumb rolling from STEER LEFT to RIGHT,
## lifting releases; the PAUSE pad opens the pause menu; the pause menu's RESUME button takes a tap
## (emulated mouse, like iOS); the pads let go of everything while paused. Exit 0 only when all pass.

var _frame := 0
var _main: Node
var _tc: TouchControls
var _ok := 0
var _bad := 0


func _initialize() -> void:
	var d := OS.get_user_data_dir()
	ProfileStore.file = d + "/probe_touch_profile.cfg"
	DirAccess.remove_absolute(ProfileStore.file)
	ProfileStore.current = Profile.new()
	GarageStore.file = d + "/probe_touch_garage.cfg"
	Settings.file = d + "/probe_touch_settings.cfg"
	Settings.get_current().set_value("replay", false)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.get_script().set("_next_screen", "drive")
	root.add_child(_main)
	current_scene = _main


func _check(cond: bool, what: String) -> void:
	if cond:
		_ok += 1
	else:
		_bad += 1
	print("TOUCH_CHECK %s %s" % ["ok" if cond else "FAIL", what])


## Viewport point -> window point (the inverse of what the engine does to a real touch).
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


func _pad(name: String) -> Vector2:
	return (_tc.drive.zones[name] as Rect2).get_center()


func _pressed(a: String) -> bool:
	return Input.is_action_pressed(a)


func _end() -> void:
	print("TOUCH_PROBE passed=%d failed=%d" % [_ok, _bad])
	paused = false
	_main._finish(1 if _bad > 0 else 0)


func _process(_d: float) -> bool:
	_frame += 1
	match _frame:
		30:
			for c in _main.get_children():
				if c is TouchControls:
					_tc = c
			_check(_tc != null, "--touch adds the overlay")
			if _tc == null:
				_end()
				return false
			_check(_tc.ctx == "drive", "drive screen shows the pads (%s)" % _tc.ctx)
			_touch(0, _pad("gas"), true)
		32:
			_check(_pressed("throttle") and Input.get_action_strength("throttle") == 1.0, "GAS holds throttle")
			_touch(1, _pad("steer_left"), true)
		34:
			_check(_pressed("throttle") and _pressed("steer_left"), "two fingers: throttle + steer left")
			_check(Input.get_axis("steer_left", "steer_right") < 0.0, "steering axis points left")
			_drag(1, _pad("steer_right"))
		36:
			_check(_pressed("steer_right") and not _pressed("steer_left"), "thumb rolled to STEER RIGHT")
			_touch(1, _pad("steer_right"), false)
			_touch(0, _pad("gas"), false)
		38:
			_check(not _pressed("throttle") and not _pressed("steer_right"), "lifting both fingers releases both")
			_touch(2, _pad("brake"), true)
			_touch(3, _pad("pause"), true)
			_touch(3, _pad("pause"), false)
		44:
			_check(paused and _main.get("_menu") is PauseMenu, "PAUSE pad opens the pause menu")
			_check(not _pressed("brake"), "pads let go while paused (no stuck brake)")
			_check(_tc.ctx == "menu", "overlay steps aside for the menu (%s)" % _tc.ctx)
			_touch(2, _pad("brake"), false)
			# Tap RESUME: a touch the engine turns into an emulated mouse click, as on iOS.
			var pm: PauseMenu = _main.get("_menu")
			var resume: Button = pm.get("_buttons")[0]
			var at := resume.get_global_rect().get_center()
			_touch(4, at, true)
			_touch(4, at, false)
		50:
			_check(not paused, "tapping RESUME resumes the run")
			_check(_tc.ctx == "drive", "pads are back (%s)" % _tc.ctx)
			_end()
	return false

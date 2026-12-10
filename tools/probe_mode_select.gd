# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends SceneTree
## Mode select input probe (headless): keyboard, pad and a tap/click all drive the real screen.
##   python3 tools/run_probe.py --timeout 120 --expect "PROBE_RESULT PASS" -- --headless --path . \
##     --resolution 1920x1080 -s tools/probe_mode_select.gd -- --no-touch
## Boots main on the title, Enter -> mode select; D, D (time); pad d-pad right (zen); pad d-pad left
## (time); a click on the POLICE card selects it, a second click goes; then checks the garage
## opened with GameModes.current == "police". Then Esc on a fresh mode select goes back to the title.
## Scratch profile only.

var _frame := 0
var _ok := true
var _phase := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://probe_modes"))
	ProfileStore.file = "user://probe_modes/select_profile.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ProfileStore.file))
	ProfileStore.current = null
	GameModes.set_current("endless")
	var m: Node = load("res://scenes/main.tscn").instantiate()
	m.get_script().set("_next_screen", "title")
	root.add_child(m)
	current_scene = m


func _check(c: bool, what: String) -> void:
	print("PROBE %s %s" % ["ok  " if c else "FAIL", what])
	_ok = _ok and c


func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)


func _pad(b: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)


func _click(p: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = p
		e.global_position = p
		e.pressed = down
		Input.parse_input_event(e)


func _sel() -> ModeSelect:
	for c in current_scene.get_children():
		if c is ModeSelect:
			return c
	return null


func _card_center(i: int) -> Vector2:
	var x0 := (1920.0 - (ModeSelect.CARD_W * 5 + ModeSelect.CARD_GAP * 4)) * 0.5
	var p := Vector2(x0 + i * (ModeSelect.CARD_W + ModeSelect.CARD_GAP) + ModeSelect.CARD_W * 0.5, ModeSelect.CARD_Y + ModeSelect.CARD_H * 0.5)
	return root.get_final_transform() * p  # canvas (design) pixels -> window pixels the event carries


func _process(_d: float) -> bool:
	_frame += 1
	var m := current_scene
	match _frame:
		20:
			_check(String(m.screen) == "title", "boots on the title")
			_key(KEY_ENTER)
		40:
			_check(String(m.screen) == "modes" and _sel() != null, "Enter on the title opens mode select")
			_check(_sel().index == 0, "starts on ENDLESS")
			_key(KEY_D)
		46:
			_key(KEY_RIGHT)
		52:
			_check(_sel().index == 2, "D, Right -> TIME ATTACK (%d)" % _sel().index)
			_pad(JOY_BUTTON_DPAD_RIGHT)
		58:
			_check(_sel().index == 3, "pad right -> ZEN (%d)" % _sel().index)
			_pad(JOY_BUTTON_DPAD_LEFT)
		64:
			_check(_sel().index == 2, "pad left -> TIME (%d)" % _sel().index)
			_click(_card_center(1))
		72:
			_check(_sel() != null and _sel().index == 1, "click POLICE card selects it (%d)" % (_sel().index if _sel() else -1))
			_click(_card_center(1))
		100:
			_check(String(m.screen) == "select" and GameModes.current == "police", "second click drives: garage, mode police (%s, %s)" % [m.screen, GameModes.current])
			m._go("modes")
		120:
			_check(String(m.screen) == "modes" and _sel() != null and _sel().index == 1, "mode select remembers POLICE")
			_pad(JOY_BUTTON_A)
		140:
			_check(String(m.screen) == "select" and GameModes.current == "police", "pad A drives")
			m._go("modes")
		160:
			_key(KEY_ESCAPE)
		180:
			_check(String(m.screen) == "title", "Esc goes back to the title")
			print("PROBE_RESULT %s" % ("PASS" if _ok else "FAIL"))
			m._finish(0 if _ok else 1)
	return false

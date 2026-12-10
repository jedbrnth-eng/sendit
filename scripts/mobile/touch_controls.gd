# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name TouchControls extends CanvasLayer
## Touch overlay for phones and tablets (and `--touch` on desktop, for proof captures).
## Driving: STEER LEFT / RIGHT, BRAKE, GAS pads (multi-touch, held) and a PAUSE pad, which press the
## same input actions Boot builds (Input.action_press / InputEventAction), so the car, the pause
## menu and every probe see exactly what a keyboard would give them. Menus: a small button bar per
## screen (title, garage, results, replay) that sends the keys/actions those screens already read.
## The pause and settings menus are real Buttons, so they take taps as they are.
## Shown when OS.has_feature("mobile"), a touchscreen is present, or `--touch`; `--no-touch` hides it.
## Pure maths: TouchLayout + TouchDrive (tests/test_touch.gd).

const BODY := "res://assets/fonts/ChakraPetch-Bold.ttf"
const DISPLAY := "res://assets/fonts/RussoOne-Regular.ttf"
const PINK := Color(1.0, 0.24, 0.52)
const LIME := Color(0.55, 1.0, 0.2)
const MOUSE_INDEX := 99     # desktop --touch: the real mouse acts as one finger

var main: Node              # scripts/core/main.gd (screen, _menu, _results, session)
var drive := TouchDrive.new()
var ctx := ""
var safe := Rect2()
var _pads: Control
var _bar: Control
var _tap_all: Button
var _ours := {}             # actions this overlay pressed (only these get released)
var _font: Font
var _display: Font


## Should this run show touch controls? (`--no-touch` wins, then `--touch`, then the platform.)
static func wanted() -> bool:
	if LaunchArgs.has("no-touch"):
		return false
	if LaunchArgs.has("touch") or OS.has_feature("mobile"):
		return true
	return DisplayServer.get_name() != "headless" and DisplayServer.is_touchscreen_available()


func _ready() -> void:
	layer = 12  # over the HUD, results (6) and replay (7); under pause (15) and settings (20)
	process_mode = Node.PROCESS_MODE_ALWAYS
	if main == null:
		main = get_parent()
	_font = load(BODY)
	_display = load(DISPLAY)
	_pads = Control.new()
	_pads.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pads.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pads.draw.connect(_draw_pads)
	add_child(_pads)
	_bar = Control.new()
	_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar)
	_update_safe()
	print("TOUCH_CONTROLS on (mobile=%s touchscreen=%s safe=%s)" % [OS.has_feature("mobile"),
		DisplayServer.is_touchscreen_available(), safe])


func _update_safe() -> void:
	var vp := get_viewport().get_visible_rect().size
	if OS.has_feature("mobile"):
		safe = TouchLayout.safe_rect_in_viewport(Vector2(DisplayServer.window_get_size()),
			Rect2(DisplayServer.get_display_safe_area()), vp)
	else:
		safe = Rect2(Vector2.ZERO, vp)  # desktop: the screen's safe area is not the window's
	drive.zones = TouchLayout.drive_zones(safe)


func _process(_delta: float) -> void:
	_update_safe()
	var c := _context()
	if c != ctx:
		ctx = c
		drive.release_all()
		_build_bar()
	if ctx != "drive" or get_tree().paused:
		drive.release_all()
	_sync_actions()
	_pads.visible = ctx == "drive"
	_pads.queue_redraw()


func _context() -> String:
	if main == null or not is_instance_valid(main):
		return "none"
	var menu = main.get("_menu")
	var results = main.get("_results")
	var replay := false
	for n in main.get_children():
		if n is ReplayDirector:
			replay = true
	# Results exist from time-up on (hidden during the wreck tail and the replay): no more driving.
	var has_results: bool = results != null and is_instance_valid(results)
	return TouchLayout.context(String(main.get("screen")), menu != null and is_instance_valid(menu),
		has_results, replay)


## Press/release the held actions to match the fingers. Only releases what this overlay pressed,
## so a keyboard or pad held at the same time keeps working.
func _sync_actions() -> void:
	var want := drive.held_actions()
	for a in want:
		if want[a] and not _ours.get(a, false):
			Input.action_press(a)
			_ours[a] = true
		elif not want[a] and _ours.get(a, false):
			Input.action_release(a)
			_ours[a] = false


func _input(e: InputEvent) -> void:
	if ctx != "drive" or get_tree().paused:
		return
	var idx := -1
	var pos := Vector2.ZERO
	var down := false
	var up := false
	var moved := false
	if e is InputEventScreenTouch:
		idx = (e as InputEventScreenTouch).index
		pos = (e as InputEventScreenTouch).position
		down = e.pressed
		up = not e.pressed
	elif e is InputEventScreenDrag:
		idx = (e as InputEventScreenDrag).index
		pos = (e as InputEventScreenDrag).position
		moved = true
	elif e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION \
			and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		idx = MOUSE_INDEX
		pos = (e as InputEventMouseButton).position
		down = e.pressed
		up = not e.pressed
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION \
			and ((e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		idx = MOUSE_INDEX
		pos = (e as InputEventMouseMotion).position
		moved = true
	if idx < 0:
		return
	var z := ""
	if down:
		z = drive.press(idx, pos)
		if z == "pause":
			drive.release(idx)
			tap_action.call_deferred("pause")
	elif up:
		drive.release(idx)
	elif moved:
		z = drive.move(idx, pos)
	_sync_actions()
	if z != "":
		get_viewport().set_input_as_handled()


## One tap of an input action, as an event (menus react to events) that also sets the action state
## for a frame (the garage polls is_action_just_pressed).
func tap_action(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)


## One tap of a physical key (screens that read raw keys: garage tabs, replay skip, results replay).
func tap_key(code: int) -> void:
	for pressed in [true, false]:
		var k := InputEventKey.new()
		k.physical_keycode = code
		k.keycode = code
		k.pressed = pressed
		Input.parse_input_event(k)
		if pressed:
			await get_tree().process_frame


func _send(kind: String, value) -> void:
	UiSfx.play("ui_tick")
	if kind == "key":
		tap_key.call_deferred(int(value))
	else:
		tap_action.call_deferred(String(value))


func _build_bar() -> void:
	for c in _bar.get_children():
		c.queue_free()
	_tap_all = null
	var can_replay := false
	var results = main.get("_results") if main else null
	if results != null and is_instance_valid(results):
		can_replay = bool(results.get("can_replay"))
	if ctx == "title":
		# Tap anywhere starts (the title's "press any key"); SETTINGS sits on top of it.
		_tap_all = Button.new()
		_tap_all.flat = true
		_tap_all.focus_mode = Control.FOCUS_NONE
		_tap_all.set_anchors_preset(Control.PRESET_FULL_RECT)
		_tap_all.pressed.connect(func(): _send("action", "ui_accept"))
		_bar.add_child(_tap_all)
	var crates := 0  # level-up crates waiting (title / garage / results get an OPEN button)
	if ctx in ["title", "garage", "results"] and not (results != null and is_instance_valid(results) and bool(results.get("assisted"))):
		crates = ProfileStore.get_current().crates.size()
	var items := TouchLayout.menu_buttons(ctx, can_replay, crates)
	if items.is_empty():
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_END if ctx == "title" else BoxContainer.ALIGNMENT_CENTER
	_bar.add_child(row)
	for it in items:
		var b := SettingsMenu.make_button(row, _font)
		b.text = String(it[0])
		b.focus_mode = Control.FOCUS_NONE  # taps never steal pad/keyboard focus from a menu
		b.custom_minimum_size = Vector2(maxf(TouchLayout.MIN_PAD * 1.3, 26.0 * b.text.length() + 48.0), TouchLayout.MIN_PAD)
		b.add_theme_font_size_override("font_size", 30)
		var kind: String = it[1]
		var value = it[2]
		b.pressed.connect(func(): _send(kind, value))
	# Anchored to the safe area: top-right on the title (over the progress column's empty top),
	# bottom-centre elsewhere.
	if ctx == "title":
		row.set_anchors_preset(Control.PRESET_TOP_LEFT)
		row.offset_left = safe.position.x + TouchLayout.MARGIN
		row.offset_right = safe.end.x - TouchLayout.MARGIN
		row.offset_top = safe.position.y + TouchLayout.MARGIN
		row.offset_bottom = row.offset_top + TouchLayout.MIN_PAD
	else:
		row.set_anchors_preset(Control.PRESET_TOP_LEFT)
		row.offset_left = safe.position.x + TouchLayout.MARGIN
		row.offset_right = safe.end.x - TouchLayout.MARGIN
		row.offset_bottom = safe.end.y - TouchLayout.MARGIN * 0.5
		if ctx == "results":  # above the card's saved / preview note (y 1004)
			row.offset_bottom = minf(row.offset_bottom, TouchLayout.RESULTS_BAR_Y + TouchLayout.MIN_PAD)
		row.offset_top = row.offset_bottom - TouchLayout.MIN_PAD


func _draw_pads() -> void:
	if ctx != "drive":
		return
	var held := drive.held_pads()
	for z in drive.zones:
		var r: Rect2 = drive.zones[z]
		var on: bool = z in held
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(PINK, 0.42) if on else Color(0.03, 0.02, 0.07, 0.38)
		sb.border_color = Color(PINK, 0.95) if on else Color(1, 1, 1, 0.35)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(int(minf(r.size.x, r.size.y) * 0.22))
		sb.draw(_pads.get_canvas_item(), r)
		var c := r.get_center()
		var ink := Color(1, 1, 1, 0.9 if on else 0.7)
		match z:
			"steer_left", "steer_right":
				var d := -1.0 if z == "steer_left" else 1.0
				var s := r.size.x * 0.2
				_pads.draw_colored_polygon(PackedVector2Array([c + Vector2(d * s, 0), c + Vector2(-d * s * 0.8, -s),
					c + Vector2(-d * s * 0.8, s)]), ink)
			"pause":
				var w := r.size.x * 0.1
				var h := r.size.y * 0.36
				_pads.draw_rect(Rect2(c + Vector2(-w * 1.6, -h * 0.5), Vector2(w, h)), ink)
				_pads.draw_rect(Rect2(c + Vector2(w * 0.6, -h * 0.5), Vector2(w, h)), ink)
			_:
				var text := "GAS" if z == "gas" else "BRAKE"
				var fs := 38
				var tw := _display.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				_pads.draw_string(_display, c + Vector2(-tw * 0.5, fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
					Color(LIME, ink.a) if z == "gas" else ink)


func _exit_tree() -> void:
	drive.release_all()
	for a in _ours:
		if _ours[a]:
			Input.action_release(a)
	_ours.clear()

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
var steer := SteerInput.new()   # TILT / WHEEL steering (PADS uses the drive pads)
var auto_throttle := false      # one-thumb play: the car always accelerates; hold BRAKE to slow
var wheel_zone := Rect2()       # WHEEL: where a thumb landing starts the drag wheel
var steer_value := 0.0          # TILT / WHEEL steer this frame (-1..1), for the indicator + probes
var _run_state := -1            # RunSession state seen last frame (tilt recalibrates at GO)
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
	add_to_group(&"touch_controls")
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
	refresh_settings()
	_update_safe()
	print("TOUCH_CONTROLS on (mobile=%s touchscreen=%s safe=%s steer=%s auto_throttle=%s)" % [OS.has_feature("mobile"),
		DisplayServer.is_touchscreen_available(), safe, SteerInput.MODE_NAMES[steer.mode], auto_throttle])


## Steering mode, tilt tuning and auto-throttle from Settings (launch args win, for proof runs:
## --steer=pads|tilt|wheel, --auto-throttle / --no-auto-throttle). Called again on every apply.
func refresh_settings() -> void:
	var st := Settings.get_current()
	var m: int = st.get_value("steer_mode")
	var arg := String(LaunchArgs.get_value("steer", "")).to_upper()
	if arg in SteerInput.MODE_NAMES:
		m = SteerInput.MODE_NAMES.find(arg)
	if m != steer.mode:
		steer.calibrated = false
		drive.release_all()
	steer.mode = m
	steer.sensitivity = st.get_value("tilt_sens")
	steer.deadzone_deg = st.get_value("tilt_dead")
	steer.invert = st.get_value("tilt_invert")
	auto_throttle = bool(st.get_value("auto_throttle"))
	if LaunchArgs.has("auto-throttle"):
		auto_throttle = true
	elif LaunchArgs.has("no-auto-throttle"):
		auto_throttle = false
	if is_inside_tree():
		_update_safe()


func _update_safe() -> void:
	var vp := get_viewport().get_visible_rect().size
	if OS.has_feature("mobile"):
		safe = TouchLayout.safe_rect_in_viewport(Vector2(DisplayServer.window_get_size()),
			Rect2(DisplayServer.get_display_safe_area()), vp)
	else:
		safe = MobileSafeArea.rect(get_viewport())  # desktop: whole window (or --safe-inset)
	drive.zones = TouchLayout.zones_for(safe, steer.mode, auto_throttle)
	wheel_zone = TouchLayout.wheel_zone(safe, drive.zones)


func _process(_delta: float) -> void:
	_update_safe()
	var c := _context()
	if c != ctx:
		ctx = c
		drive.release_all()
		_build_bar()
	if ctx != "drive" or get_tree().paused:
		drive.release_all()
		steer.wheel_release(steer.wheel_finger())
	_update_steer(_delta)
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
	var mp = main.get("mp")  # multiplayer hook: the online podium owns the screen (its own buttons)
	if mp != null and is_instance_valid(mp) and mp.get("podium") != null and is_instance_valid(mp.get("podium")):
		return "none"
	return TouchLayout.context(String(main.get("screen")), menu != null and is_instance_valid(menu),
		has_results, replay)


## TILT / WHEEL: this frame's steer value. Tilt calibrates when the drive starts and again at GO.
func _update_steer(delta: float) -> void:
	steer_value = 0.0
	if ctx != "drive" or get_tree().paused:
		return
	var session = main.get("session") if main else null
	var st: int = int(session.state) if session != null else -1
	if st != _run_state:
		if session != null and st == RunSession.State.RUNNING:
			steer.calibrated = false  # GO: whatever the hold is now is straight ahead
		_run_state = st
	match steer.mode:
		SteerInput.Mode.TILT:
			steer_value = steer.tilt(read_gravity(), delta)
		SteerInput.Mode.WHEEL:
			steer_value = steer.wheel_steer()


## Gravity in screen space (low-passed by the OS when it can; raw accelerometer otherwise).
## Desktop proof: --fake-tilt=<deg> rotates a fake upright phone by that many degrees.
static func read_gravity() -> Vector3:
	if LaunchArgs.has("fake-tilt"):
		var a := deg_to_rad(float(LaunchArgs.get_value("fake-tilt", "0")))
		return Vector3(sin(a), -cos(a), -0.4) * 9.8
	var g := Input.get_gravity()
	if g.length_squared() < 0.01:
		g = Input.get_accelerometer()
	return g


## Action -> strength (0 = released) the overlay wants this frame (pure given the inputs).
static func wanted_actions(held: Dictionary, mode: int, steer_v: float, auto_gas: bool, driving: bool) -> Dictionary:
	var out := {}
	for a in held:
		out[a] = 1.0 if held[a] else 0.0
	if mode != SteerInput.Mode.PADS:
		out["steer_left"] = maxf(0.0, -steer_v)
		out["steer_right"] = maxf(0.0, steer_v)
	if auto_gas:
		out["throttle"] = 1.0 if driving and float(out.get("brake", 0.0)) <= 0.0 else 0.0
	return out


## Press/release the held actions to match the fingers (and tilt / wheel / auto-throttle). Only
## releases what this overlay pressed, so a keyboard or pad held at the same time keeps working.
func _sync_actions() -> void:
	var driving := ctx == "drive" and not get_tree().paused
	var want := wanted_actions(drive.held_actions(), steer.mode, steer_value, auto_throttle, driving)
	for a in want:
		var s: float = want[a]
		if s > 0.0:
			Input.action_press(a, s)
			_ours[a] = true
		elif _ours.get(a, false):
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
		elif z == "" and steer.mode == SteerInput.Mode.WHEEL and not steer.wheel_active() \
				and wheel_zone.has_point(pos):
			drive.release(idx)
			steer.wheel_press(idx, pos)
			z = "wheel"
	elif up:
		drive.release(idx)
		if idx == steer.wheel_finger():
			steer.wheel_release(idx)
			z = "wheel"
	elif moved:
		if idx == steer.wheel_finger():
			steer.wheel_move(idx, pos)
			z = "wheel"
		else:
			z = drive.move(idx, pos)
	_update_steer(0.0)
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
	_draw_steer()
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


## TILT: a small arc + needle bottom-left showing the steer; WHEEL: the drag ring under the thumb
## (or a faint hint where to put it).
func _draw_steer() -> void:
	var ci := _pads
	match steer.mode:
		SteerInput.Mode.TILT:
			var c := Vector2(safe.position.x + TouchLayout.MARGIN + 150.0, safe.end.y - TouchLayout.MARGIN - 40.0)
			var r := 120.0
			ci.draw_arc(c, r, PI + 0.5, TAU - 0.5, 32, Color(1, 1, 1, 0.28), 6.0, true)
			var a := -PI * 0.5 + steer_value * (PI * 0.5 - 0.5)
			ci.draw_line(c, c + Vector2(cos(a), sin(a)) * r, Color(PINK, 0.95), 6.0, true)
			ci.draw_circle(c, 9.0, Color(1, 1, 1, 0.8))
			var t := "TILT"
			ci.draw_string(_display, c + Vector2(-_display.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x * 0.5, 34),
				t, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 1, 1, 0.55))
		SteerInput.Mode.WHEEL:
			if steer.wheel_active():
				var c := steer.wheel_anchor()
				var r := SteerInput.WHEEL_RANGE
				ci.draw_arc(c, r, 0.0, TAU, 48, Color(1, 1, 1, 0.3), 5.0, true)
				ci.draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), Color(1, 1, 1, 0.18), 3.0)
				var k := Vector2(c.x + steer_value * r, c.y)
				ci.draw_circle(k, 46.0, Color(PINK, 0.55))
				ci.draw_arc(k, 46.0, 0.0, TAU, 32, Color(PINK, 0.95), 4.0, true)
			else:
				var z := wheel_zone
				var c := Vector2(z.position.x + minf(z.size.x * 0.5, 300.0), z.end.y - 150.0)
				ci.draw_arc(c, 110.0, 0.0, TAU, 40, Color(1, 1, 1, 0.16), 4.0, true)
				var t := "DRAG TO STEER"
				ci.draw_string(_display, c + Vector2(-_display.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x * 0.5, 9),
					t, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 1, 1, 0.4))


func _exit_tree() -> void:
	drive.release_all()
	for a in _ours:
		if _ours[a]:
			Input.action_release(a)
	_ours.clear()

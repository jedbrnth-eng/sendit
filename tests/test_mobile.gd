# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends RefCounted
## Phone polish (pure parts): tilt / drag-wheel steering maths, the action mapping for tilt, wheel
## and auto-throttle, the per-mode pad layout, haptic patterns and cooldowns, the safe-area HUD
## inset, the new settings rows and the perf window stats.

var runner

const PHONE_VP := Vector2(2868.0 * 1080.0 / 1320.0, 1080)


func _g(deg: float) -> Vector3:  # gravity of an upright landscape phone rotated `deg` clockwise
	var a := deg_to_rad(deg)
	return Vector3(sin(a), -cos(a), -0.3) * 9.8


func test_tilt_calibrates_to_the_hold_at_run_start() -> void:
	var s := SteerInput.new()
	s.mode = SteerInput.Mode.TILT
	var held := 12.0  # the player holds the phone a bit turned: that is straight ahead
	runner.check(s.calibrate(_g(held)), "calibrates")
	var v := 0.0
	for i in 30:
		v = s.tilt(_g(held), 1.0 / 60.0)
	runner.check(is_equal_approx(v, 0.0), "the calibrated hold steers nothing (%f)" % v)
	for i in 60:
		v = s.tilt(_g(held + 20.0), 1.0 / 60.0)
	runner.check(v > 0.5, "turning clockwise steers right (%f)" % v)
	for i in 60:
		v = s.tilt(_g(held - 20.0), 1.0 / 60.0)
	runner.check(v < -0.5, "turning anticlockwise steers left (%f)" % v)


func test_tilt_sign_survives_the_other_gravity_convention() -> void:
	# Some platforms report the reaction (up) instead of gravity (down): the relative angle from
	# calibration must still steer the same way.
	var s := SteerInput.new()
	s.calibrate(-_g(0.0))
	var v := 0.0
	for i in 60:
		v = s.tilt(-_g(20.0), 1.0 / 60.0)
	runner.check(v > 0.5, "clockwise still steers right (%f)" % v)


func test_tilt_deadzone_sensitivity_and_invert() -> void:
	var r := deg_to_rad(2.0)
	runner.check(SteerInput.tilt_to_steer(r, 1.0, 2.5) == 0.0, "inside the deadzone: straight")
	runner.check(SteerInput.tilt_to_steer(deg_to_rad(3.0), 1.0, 0.0) > 0.0, "no deadzone: steers")
	var full := deg_to_rad(SteerInput.FULL_LOCK_DEG)
	runner.check(is_equal_approx(SteerInput.tilt_to_steer(full, 1.0, 2.5), 1.0), "full lock at FULL_LOCK_DEG")
	runner.check(is_equal_approx(SteerInput.tilt_to_steer(full * 0.5, 2.0, 2.5), 1.0), "2x sensitivity: full lock at half the angle")
	runner.check(SteerInput.tilt_to_steer(full * 0.5, 0.5, 2.5) < 0.5, "0.5x sensitivity: far from lock")
	runner.check(SteerInput.tilt_to_steer(deg_to_rad(90.0), 1.0, 2.5) == 1.0, "clamped to 1")
	runner.check(SteerInput.tilt_to_steer(deg_to_rad(10.0), 1.0, 2.5, true) < 0.0, "invert flips it")


func test_tilt_holds_when_the_phone_lies_flat() -> void:
	runner.check(is_nan(SteerInput.plane_angle(Vector3(0.05, 0.05, -9.8))), "flat phone: no angle")
	var s := SteerInput.new()
	s.calibrate(_g(0.0))
	for i in 60:
		s.tilt(_g(15.0), 1.0 / 60.0)
	var before := s.relative_deg()
	s.tilt(Vector3(0.05, 0.05, -9.8), 1.0 / 60.0)
	runner.check(is_equal_approx(s.relative_deg(), before), "a flat reading keeps the last angle")


func test_wheel_drag_steers_and_releases() -> void:
	var s := SteerInput.new()
	s.mode = SteerInput.Mode.WHEEL
	runner.check(s.wheel_steer() == 0.0, "no thumb: straight")
	s.wheel_press(3, Vector2(400, 800))
	s.wheel_move(3, Vector2(400 + SteerInput.WHEEL_DEAD - 1.0, 800))
	runner.check(s.wheel_steer() == 0.0, "slop inside the dead band")
	s.wheel_move(3, Vector2(400 + SteerInput.WHEEL_RANGE, 800))
	runner.check(is_equal_approx(s.wheel_steer(), 1.0), "full right at WHEEL_RANGE")
	s.wheel_move(7, Vector2(0, 800))
	runner.check(is_equal_approx(s.wheel_steer(), 1.0), "another finger does not move the wheel")
	s.wheel_move(3, Vector2(400 + SteerInput.WHEEL_RANGE + 300.0, 800))  # overshoot drags the anchor
	s.wheel_move(3, Vector2(400 + 200.0, 800))  # 270 px back from the far point (anchor now 700)
	runner.check(s.wheel_steer() < 0.0, "after an overshoot, coming back steers left at once (%f)" % s.wheel_steer())
	s.wheel_release(3)
	runner.check(not s.wheel_active() and s.wheel_steer() == 0.0, "lifting the thumb centres")


func test_wanted_actions_for_tilt_wheel_and_auto_throttle() -> void:
	var none := {"steer_left": false, "steer_right": false, "throttle": false, "brake": false}
	var w := TouchControls.wanted_actions(none, SteerInput.Mode.TILT, 0.4, false, true)
	runner.check(is_equal_approx(w.steer_right, 0.4) and w.steer_left == 0.0, "tilt right = analog steer_right")
	w = TouchControls.wanted_actions(none, SteerInput.Mode.WHEEL, -0.7, false, true)
	runner.check(is_equal_approx(w.steer_left, 0.7) and w.steer_right == 0.0, "wheel left = analog steer_left")
	w = TouchControls.wanted_actions(none, SteerInput.Mode.TILT, 0.0, true, true)
	runner.check(w.throttle == 1.0, "auto-throttle holds the gas")
	var braking := none.duplicate()
	braking.brake = true
	w = TouchControls.wanted_actions(braking, SteerInput.Mode.TILT, 0.0, true, true)
	runner.check(w.throttle == 0.0 and w.brake == 1.0, "BRAKE lifts the auto gas")
	w = TouchControls.wanted_actions(none, SteerInput.Mode.TILT, 0.0, true, false)
	runner.check(w.throttle == 0.0, "no auto gas outside driving (menus, pause)")
	var pads := none.duplicate()
	pads.steer_left = true
	w = TouchControls.wanted_actions(pads, SteerInput.Mode.PADS, 0.9, false, true)
	runner.check(w.steer_left == 1.0 and w.steer_right == 0.0, "PADS ignores the tilt value")


func test_layout_per_mode_and_wheel_zone() -> void:
	var safe := Rect2(150, 0, PHONE_VP.x - 300, 1050)
	var pads := TouchLayout.zones_for(safe, SteerInput.Mode.PADS, false)
	runner.check(pads.has("steer_left") and pads.has("gas"), "pads mode keeps every pad")
	var tilt := TouchLayout.zones_for(safe, SteerInput.Mode.TILT, true)
	runner.check(not tilt.has("steer_left") and not tilt.has("steer_right") and not tilt.has("gas"),
		"tilt + auto-throttle: one thumb, BRAKE only")
	runner.check(tilt.has("brake") and tilt.has("pause"), "brake + pause stay")
	var wz := TouchLayout.wheel_zone(safe, TouchLayout.zones_for(safe, SteerInput.Mode.WHEEL, false))
	runner.check(safe.encloses(wz), "wheel zone inside the safe area")
	for k in ["brake", "gas", "pause"]:
		var z: Rect2 = TouchLayout.zones_for(safe, SteerInput.Mode.WHEEL, false)[k]
		runner.check(not wz.intersects(z), "wheel zone clear of %s" % k)


func test_haptic_patterns_and_cooldown() -> void:
	for k in ["gap", "bank", "crash", "bust", "crate"]:
		runner.check(Haptics.PATTERNS.has(k), "pattern for %s" % k)
		for p in Haptics.PATTERNS[k]:
			runner.check(int(p[0]) > 0 and int(p[0]) <= 400 and float(p[1]) > 0.0 and float(p[1]) <= 1.0,
				"%s pulse in range" % k)
	var crash_ms := 0
	for p in Haptics.PATTERNS.crash:
		crash_ms += int(p[0])
	runner.check(crash_ms > int(Haptics.PATTERNS.gap[0][0]) * 5, "a crash is a long buzz, a gap a tick")
	runner.check(Haptics.should_play("gap", true, 1000, -1), "first gap plays")
	runner.check(not Haptics.should_play("crash", true, 1100, 1000), "crash cooling down")
	runner.check(Haptics.should_play("crash", true, 1400, 1000), "crash after cooldown")
	runner.check(not Haptics.should_play("gap", false, 1000, -1), "HAPTICS OFF: nothing")
	runner.check(not Haptics.should_play("nope", true, 1000, -1), "unknown kind: nothing")


func test_haptics_node_respects_the_setting() -> void:
	var st := Settings.get_current()
	var was: bool = st.get_value("haptics")
	var h := Haptics.new()
	st.set_value("haptics", false)
	h.refresh_settings()
	runner.check(not h.play("crash") and h.played.is_empty(), "off: no buzz")
	st.set_value("haptics", true)
	h.refresh_settings()
	runner.check(h.play("crash") and h.played.size() == 1 and h.played[0] == "crash", "on: crash buzzes")
	st.set_value("haptics", was)
	h.free()


func test_safe_area_insets_move_the_hud_root() -> void:
	var size := PHONE_VP
	var safe := MobileSafeArea.from_insets(size, "145,0,145,26")
	runner.check(safe == Rect2(145, 0, size.x - 290, 1080 - 26), "insets -> rect (%s)" % safe)
	var o := MobileSafeArea.full_rect_offsets(size, safe)
	runner.check(o[0] == 145.0 and o[1] == 0.0 and is_equal_approx(o[2], -145.0) and o[3] == -26.0,
		"full-rect offsets (%s)" % [o])
	runner.check(MobileSafeArea.from_insets(size, "bad") == Rect2(Vector2.ZERO, size), "bad spec: full")
	runner.check(MobileSafeArea.from_insets(size, "2000,0,2000,0") == Rect2(Vector2.ZERO, size), "impossible: full")


## Jed (iPhone 17 Pro Max): "during a police chase the lights don't fill the entire screen".
## The HUD roots are inset to the safe area on phones; every full-screen effect (police strobe,
## wreck edge flash, top shade) must stay on the real viewport rect, edge to edge.
func test_full_screen_overlays_cover_the_viewport_when_the_hud_is_inset() -> void:
	# The runner's tree isn't processing (we run inside SceneTree._init), so check the layout maths:
	# where each Control lands for a 19.5:9 phone viewport with the HUD root inset.
	var vp := Rect2(Vector2.ZERO, PHONE_VP)
	var safe := MobileSafeArea.from_insets(PHONE_VP, "145,0,145,26")
	for layer in [Hud.new()]:
		var who: String = layer.get_script().get_global_name()
		runner.root.add_child(layer)
		if not layer.is_node_ready():
			layer._ready()
		var hud_root: Control = layer.get("_root")
		var o := MobileSafeArea.full_rect_offsets(PHONE_VP, safe)
		hud_root.offset_left = o[0]
		hud_root.offset_top = o[1]
		hud_root.offset_right = o[2]
		hud_root.offset_bottom = o[3]
		runner.check(_rect_in(hud_root, vp).is_equal_approx(safe), "%s: HUD root on the safe area (%s)" % [who, _rect_in(hud_root, vp)])
		var overlays := 0
		for c in layer.get_children():
			if c is Control and c != hud_root and (c as Control).anchor_right == 1.0:
				overlays += 1
				var r := _rect_in(c, vp)
				runner.check(r.position.is_equal_approx(vp.position) and is_equal_approx(r.size.x, vp.size.x),
					"%s: full-screen %s starts at the screen corner and spans the full width (%s)" % [who, c.get_class(), r])
		runner.check(overlays >= 1, "%s: full-screen effects sit outside the inset HUD root" % who)
		for c in hud_root.get_children():  # a shader overlay under the inset root would be clipped
			if c is Control and (c as Control).material != null and (c as Control).anchor_left == 0.0 \
					and (c as Control).anchor_right == 1.0 and (c as Control).anchor_bottom == 1.0:
				runner.check(false, "%s: full-screen effect %s is clipped to the safe area" % [who, c.name])
		layer.free()


## A Control's rect inside a parent rect, from its anchors and offsets (no tree needed).
func _rect_in(c: Control, parent: Rect2) -> Rect2:
	var p := c.get_parent()
	if p is Control:
		parent = _rect_in(p, parent)
	var a := parent.position + Vector2(c.anchor_left, c.anchor_top) * parent.size + Vector2(c.offset_left, c.offset_top)
	var b := parent.position + Vector2(c.anchor_right, c.anchor_bottom) * parent.size + Vector2(c.offset_right, c.offset_bottom)
	return Rect2(a, b - a)


func test_new_settings_defaults_and_clamps() -> void:
	var d := Settings.platform_defaults(true)
	runner.check(d.steer_mode == 0 and d.auto_throttle == false and d.haptics == true, "phone defaults: pads, gas pad, haptics on")
	runner.check(d.perf_overlay == false and d.perf_log == false, "debug off by default")
	runner.check(Settings.clamp_value("steer_mode", 9) == 2 and Settings.clamp_value("steer_mode", -1) == 0, "mode clamped")
	runner.check(Settings.clamp_value("tilt_sens", 5.0) == 2.0 and Settings.clamp_value("tilt_sens", 0.1) == 0.5, "sens clamped")
	runner.check(Settings.clamp_value("tilt_dead", 20.0) == 8.0, "deadzone clamped")
	var path := OS.get_user_data_dir() + "/test_mobile_settings.cfg"
	var s := Settings.new()
	s.set_value("steer_mode", 1)
	s.set_value("tilt_sens", 1.4)
	s.set_value("auto_throttle", true)
	s.set_value("haptics", false)
	s.save(path)
	var t := Settings.new()
	t.load_from(path)
	runner.check(t.get_value("steer_mode") == 1 and is_equal_approx(t.get_value("tilt_sens"), 1.4)
		and t.get_value("auto_throttle") == true and t.get_value("haptics") == false, "round-trips through the file")
	DirAccess.remove_absolute(path)


func test_perf_window_stats() -> void:
	var ms := PackedFloat32Array()
	for i in 59:
		ms.append(16.0)
	ms.append(40.0)
	var w := PerfOverlay.window_stats(ms, 60.0)
	runner.check(absf(w.fps - 1000.0 / ((59.0 * 16.0 + 40.0) / 60.0)) < 0.01, "fps from the mean (%f)" % w.fps)
	runner.check(w.max == 40.0 and w.p99 == 40.0, "spike shows in p99 / max")
	runner.check(PerfOverlay.window_stats(PackedFloat32Array()).fps == 0.0, "empty window")
	runner.check(is_equal_approx(w.uneven, 1.0 / 60.0), "one frame of 60 off the 60 Hz beat (%f)" % w.uneven)


func test_pacing_target() -> void:
	var sixty := PackedFloat32Array([16.6, 16.7, 16.8])
	runner.check(PerfOverlay.pacing_target(sixty, 0, 120.0) == 60.0, "120 Hz panel at 60: beat is 60")
	runner.check(PerfOverlay.pacing_target(PackedFloat32Array([8.3, 8.4]), 0, 120.0) == 120.0, "ProMotion: 120")
	runner.check(PerfOverlay.pacing_target(sixty, 30, 120.0) == 30.0, "a cap wins")


func test_frame_cap_arg() -> void:
	runner.check(Settings.frame_cap("60") == 60 and Settings.frame_cap("0") == 0, "--frame-rate=n")
	runner.check(Settings.frame_cap("junk") == 0 and Settings.frame_cap("-5") == 0, "junk: uncapped")


## The iOS build runs on a vsynced 60 Hz display link (measured: 120 Hz throttles and a game-side
## cap judders). export_ios.sh must turn Godot's ProMotion key off unless IOS_PROMOTION=1.
func test_ios_export_pins_60hz_display_link() -> void:
	var sh := FileAccess.get_file_as_string("res://scripts/export_ios.sh")
	runner.check(sh.contains("Set :CADisableMinimumFrameDurationOnPhone false"), "plist key turned off")
	runner.check(sh.contains("IOS_PROMOTION"), "opt-out for 120 Hz experiments")


## Integration fix: the police lights are one effect, ScreenFx's full-screen pass, a direct child of
## its layer (never inset); PursuitHud no longer draws a second strobe under the safe-area root.
func test_police_lights_are_one_full_screen_effect() -> void:
	var fx := ScreenFx.new()
	runner.root.add_child(fx)
	if not fx.is_node_ready():
		fx._ready()
	var lights: Control = fx.get_node_or_null("EdgeLights")
	runner.check(lights != null and lights.get_parent() == fx, "ScreenFx lights sit on the layer itself")
	runner.check(lights != null and lights.anchor_left == 0.0 and lights.anchor_right == 1.0
		and lights.anchor_top == 0.0 and lights.anchor_bottom == 1.0, "lights span the whole viewport")
	runner.check(not fx.lights_on(), "nothing to draw: the full-screen pass is hidden (no fill on phones)")
	FxConfig.flash = false
	fx.set_wash(1.0)
	fx._process(0.5)
	runner.check(fx.wash() == 0.0, "FLASH off: no police lights")
	FxConfig.flash = true
	fx.set_wash(1.0)
	fx._process(0.5)
	runner.check(fx.wash() > 0.5 and fx.lights_on(), "FLASH on: lights fade in (%.2f)" % fx.wash())
	fx.free()
	var ph := PursuitHud.new()
	runner.root.add_child(ph)
	if not ph.is_node_ready():
		ph._ready()
	var shaders := 0
	for c in ph.find_children("*", "CanvasItem", true, false):
		if (c as CanvasItem).material is ShaderMaterial:
			shaders += 1
	runner.check(shaders == 0, "PursuitHud draws no second police strobe (%d shader overlays)" % shaders)
	ph.free()


## Jed's phone sheet: the PURSUIT panel sat under the BRAKE pad. On touch it must clear every pad
## (19.5:9 with and without insets, 16:9, 4:3) and stay on screen; desktop stays bottom centre.
func test_pursuit_panel_never_under_a_touch_pad() -> void:
	var cases := {
		"19.5:9 phone": [PHONE_VP, "145,0,145,26"],
		"19.5:9 no insets": [PHONE_VP, "0,0,0,0"],
		"16:9": [Vector2(1920, 1080), "0,0,0,0"],
		"4:3 iPad": [Vector2(1440, 1080), "0,0,0,20"],
	}
	for name in cases:
		var vp: Vector2 = cases[name][0]
		var safe := MobileSafeArea.from_insets(vp, String(cases[name][1]))
		var r := PursuitHud.panel_rect(vp, safe, true)
		runner.check(safe.encloses(r), "%s: panel inside the safe area (%s)" % [name, r])
		runner.check(r.size.x >= PursuitHud.PANEL.x * PursuitHud.MIN_SCALE - 0.5, "%s: panel stays readable" % name)
		for steer in [0, 1, 2]:
			var z := TouchLayout.zones_for(safe, steer, false)
			for k in z:
				runner.check(not r.intersects((z[k] as Rect2).grow(8.0)),
					"%s steer %d: panel clear of %s (%s vs %s)" % [name, steer, k, r, z[k]])
	var d := PursuitHud.panel_rect(Vector2(1920, 1080), Rect2(0, 0, 1920, 1080), false)
	runner.check(d == Rect2(630, 902, 660, 150), "desktop: unchanged bottom-centre panel (%s)" % d)

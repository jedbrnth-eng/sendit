# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends RefCounted
## Touch controls (pure parts): safe-area mapping, pad layout, hit tests, multi-touch action
## mapping, per-screen menu buttons, the mobile quality defaults and the iOS export preset.

var runner

const PHONE_SCREEN := Vector2(2868, 1320)                       # iPhone 17 Pro Max, landscape px
const PHONE_SAFE := Rect2(186, 0, 2868 - 372, 1320 - 63)         # notch/island both sides, home bar
const PHONE_VP := Vector2(2868.0 * 1080.0 / 1320.0, 1080)        # canvas_items + expand: 2346.5 x 1080


func _phone_safe() -> Rect2:
	return TouchLayout.safe_rect_in_viewport(PHONE_SCREEN, PHONE_SAFE, PHONE_VP)


func test_safe_rect_maps_screen_pixels_to_viewport() -> void:
	var r := _phone_safe()
	var k := 1080.0 / 1320.0
	runner.check(is_equal_approx(r.position.x, 186.0 * k), "left inset scaled (%s)" % r)
	runner.check(is_equal_approx(r.end.x, (2868.0 - 186.0) * k), "right inset scaled (%s)" % r)
	runner.check(is_equal_approx(r.end.y, (1320.0 - 63.0) * k), "home bar inset scaled (%s)" % r)
	runner.check(Rect2(Vector2.ZERO, PHONE_VP).encloses(r), "inside the viewport")


func test_safe_rect_falls_back_to_full_viewport() -> void:
	var vp := Vector2(1920, 1080)
	runner.check(TouchLayout.safe_rect_in_viewport(Vector2.ZERO, PHONE_SAFE, vp) == Rect2(Vector2.ZERO, vp), "no screen size")
	runner.check(TouchLayout.safe_rect_in_viewport(PHONE_SCREEN, Rect2(), vp) == Rect2(Vector2.ZERO, vp), "empty safe area")
	runner.check(TouchLayout.safe_rect_in_viewport(Vector2(100, 100), Rect2(500, 500, 10, 10), vp) == Rect2(Vector2.ZERO, vp),
		"safe area off screen")


func test_pads_sit_inside_the_safe_area_without_overlap() -> void:
	for safe in [_phone_safe(), Rect2(0, 0, 1920, 1080), Rect2(0, 0, 1440, 1080)]:  # phone, desktop 16:9, iPad 4:3
		var z := TouchLayout.drive_zones(safe)
		var names := z.keys()
		runner.check(names.size() == 5, "five pads")
		for i in names.size():
			var a: Rect2 = z[names[i]]
			runner.check(safe.encloses(a), "%s inside safe %s (%s)" % [names[i], safe, a])
			runner.check(a.size.x >= TouchLayout.MIN_PAD and a.size.y >= TouchLayout.MIN_PAD, "%s finger-sized" % names[i])
			for j in range(i + 1, names.size()):
				runner.check(not a.intersects(z[names[j]]), "%s and %s do not overlap" % [names[i], names[j]])


func test_pads_leave_the_speedo_and_clock_clear() -> void:
	var safe := Rect2(0, 0, 1920, 1080)
	var z := TouchLayout.drive_zones(safe)
	var speedo := Rect2(1920 - 384, 1080 - 364, 330, 330)   # Hud: PRESET_BOTTOM_RIGHT, -384, -364
	var clock := Rect2(1920 - 372, 34, 308, 136)            # Hud: clock + wreck pips
	for n in z:
		runner.check(not (z[n] as Rect2).intersects(speedo), "%s clear of the speedo" % n)
		runner.check(not (z[n] as Rect2).intersects(clock), "%s clear of the clock" % n)
	runner.check((z.steer_left as Rect2).end.x <= (z.steer_right as Rect2).position.x, "left pad left of right pad")
	runner.check((z.brake as Rect2).end.x <= (z.gas as Rect2).position.x, "brake left of gas")
	runner.check((z.gas as Rect2).size.y > (z.brake as Rect2).size.y, "gas is the big pedal")


func test_hit_test_finds_the_pad_and_forgives_a_slip() -> void:
	var z := TouchLayout.drive_zones(Rect2(0, 0, 1920, 1080))
	for n in z:
		runner.check(TouchLayout.hit(z, (z[n] as Rect2).get_center()) == n, "centre of %s hits it" % n)
	var gas: Rect2 = z.gas
	runner.check(TouchLayout.hit(z, gas.position - Vector2(8, 8)) == "gas", "8 px off the corner still counts")
	runner.check(TouchLayout.hit(z, Vector2(960, 400)) == "", "middle of the road hits nothing")


func test_pads_map_to_boot_actions() -> void:
	var boot := load("res://scripts/core/boot.gd")
	for pad in TouchLayout.ACTIONS:
		var a: String = TouchLayout.ACTIONS[pad]
		runner.check(boot.ACTIONS.has(a), "%s drives Boot action %s" % [pad, a])
	runner.check(TouchLayout.ACTIONS.gas == "throttle" and TouchLayout.ACTIONS.brake == "brake", "pedals")
	runner.check(not "pause" in TouchLayout.HELD, "pause is a tap, not held")


func test_multi_touch_holds_gas_and_steer_together() -> void:
	var d := TouchDrive.new(TouchLayout.drive_zones(Rect2(0, 0, 1920, 1080)))
	runner.check(d.press(0, (d.zones.gas as Rect2).get_center()) == "gas", "finger 0 on gas")
	runner.check(d.press(1, (d.zones.steer_left as Rect2).get_center()) == "steer_left", "finger 1 on left")
	var a := d.held_actions()
	runner.check(a.throttle and a.steer_left and not a.steer_right and not a.brake, "gas + left held (%s)" % a)
	# Roll the steering thumb across to the right pad without lifting it.
	d.move(1, (d.zones.steer_right as Rect2).get_center())
	a = d.held_actions()
	runner.check(a.throttle and a.steer_right and not a.steer_left, "thumb rolled to right (%s)" % a)
	d.release(0)
	a = d.held_actions()
	runner.check(not a.throttle and a.steer_right, "lifting gas releases only throttle (%s)" % a)
	d.move(1, Vector2(960, 300))
	runner.check(not d.held_actions().steer_right, "sliding off every pad releases it")
	d.release_all()
	runner.check(d.finger_count() == 0 and d.held_pads().is_empty(), "release_all clears every finger")


func test_sliding_never_triggers_pause() -> void:
	var d := TouchDrive.new(TouchLayout.drive_zones(Rect2(0, 0, 1920, 1080)))
	d.press(3, (d.zones.gas as Rect2).get_center())
	runner.check(d.move(3, (d.zones.pause as Rect2).get_center()) == "", "a drag onto PAUSE does nothing")
	runner.check(d.move(7, Vector2(5, 5)) == "", "a drag from an unknown finger is ignored")
	runner.check(not d.held_actions().throttle, "the finger left GAS")


func test_screen_context() -> void:
	runner.check(TouchLayout.context("title", false, false, false) == "title", "title")
	runner.check(TouchLayout.context("select", false, false, false) == "garage", "garage")
	runner.check(TouchLayout.context("run", false, false, false) == "drive", "run drives")
	runner.check(TouchLayout.context("drive", false, false, false) == "drive", "autopilot proof drives")
	runner.check(TouchLayout.context("run", true, false, false) == "menu", "pause menu hides the pads")
	runner.check(TouchLayout.context("run", false, true, false) == "results", "results")
	runner.check(TouchLayout.context("run", false, true, true) == "replay", "replay beats results")


func test_menu_buttons_cover_every_screen() -> void:
	var garage := TouchLayout.menu_buttons("garage")
	var labels := []
	for b in garage:
		labels.append(b[0])
		runner.check(b[1] in ["key", "action"], "kind of %s" % b[0])
		if b[1] == "action":
			runner.check(InputMap.has_action(String(b[2])) or String(b[2]).begins_with("ui_") or String(b[2]) in ["steer_left", "steer_right"],
				"%s is a real action" % b[0])
	for need in ["BACK", "DRIVE", "SELECT", "◀", "▶", "‹ TAB", "TAB ›", "▲", "▼"]:
		runner.check(need in labels, "garage has %s" % need)
	runner.check(TouchLayout.menu_buttons("results", false).size() == 2, "results without replay: TITLE, RUN AGAIN")
	runner.check(TouchLayout.menu_buttons("results", true).size() == 3, "results with replay adds REPLAY")
	runner.check(TouchLayout.menu_buttons("replay")[0][2] == KEY_ENTER, "replay SKIP is a skip key (ReplayDirector.is_skip)")
	runner.check(TouchLayout.menu_buttons("title")[0][2] == "pause", "title SETTINGS = pause action (main opens settings)")
	runner.check(TouchLayout.menu_buttons("drive").is_empty() and TouchLayout.menu_buttons("menu").is_empty(), "no bar while driving / in menus")


func test_touch_flag_comes_from_launch_args() -> void:
	# The gate runs headless with no --touch: the overlay must stay off there.
	runner.check(not TouchControls.wanted(), "headless desktop run: no touch overlay")


func test_mobile_defaults_are_low_and_desktop_unchanged() -> void:
	runner.check(Settings.platform_defaults(false) == Settings.DEFAULTS, "desktop defaults untouched")
	var m := Settings.platform_defaults(true)
	runner.check(m.shadows == 0 and m.glow == 0 and m.draw == 0, "mobile starts on LOW")
	runner.check(m.mirrors == MirrorConfig.OFF, "mobile: mirrors off (each is an extra 3D pass)")
	runner.check(bool(m.auto_quality), "AUTO quality stays on")
	var s := Settings.new()
	s.values = m
	runner.check(s.quality() == 0, "reads as the LOW preset in the menu")


func test_ios_preset_is_ready_and_desktop_presets_kept() -> void:
	var cf := ConfigFile.new()
	runner.check(cf.load("res://export_presets.cfg") == OK, "presets load")
	var by_name := {}
	for sec in cf.get_sections():
		if cf.has_section_key(sec, "name"):
			by_name[cf.get_value(sec, "name")] = sec
	for n in ["macOS", "Windows", "Linux", "iOS"]:
		runner.check(by_name.has(n), "preset %s present" % n)
	var o := String(by_name.get("iOS", "")) + ".options"
	var v := FileAccess.get_file_as_string("res://VERSION").strip_edges()
	runner.check(cf.get_value(o, "application/bundle_identifier", "") == "com.jedbrown.sendit", "bundle id")
	runner.check(cf.get_value(o, "application/short_version", "") == v and cf.get_value(o, "application/version", "") == v, "iOS version = VERSION")
	runner.check(String(cf.get_value(o, "application/app_store_team_id", "x")) == "", "no team id committed (scripts/export_ios.sh injects it)")
	runner.check(String(cf.get_value(o, "application/additional_plist_content", "")).contains("<key>ITSAppUsesNonExemptEncryption</key><false/>"),
		"export compliance: no non-exempt encryption")
	runner.check(bool(cf.get_value(o, "texture_format/etc2_astc", false)), "ASTC textures for phones")
	runner.check(int(ProjectSettings.get_setting("display/window/handheld/orientation")) == DisplayServer.SCREEN_SENSOR_LANDSCAPE,
		"landscape only (both ways)")
	runner.check(bool(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc")), "ETC2/ASTC imported")

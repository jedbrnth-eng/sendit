# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends RefCounted
## Weather variants (scripts/world/weather.gd): picking is pure and seeded, the settings row
## clamps, every variant defines its whole look, and the rain effects stay cheap on LOW (phones).

var runner


func test_forced_and_fixed_settings_win() -> void:
	for id in Weather.IDS:
		runner.check(Weather.pick(0, 7, id) == id, "--weather=%s is used" % id)
	runner.check(Weather.pick(0, 7, "blizzard") in Weather.IDS, "an unknown --weather falls back to a real variant")
	for i in Weather.IDS.size():
		runner.check(Weather.pick(i + 1, 123) == Weather.IDS[i], "settings row %d picks %s" % [i + 1, Weather.IDS[i]])
		runner.check(Weather.pick(i + 1, 123, "") == Weather.pick(i + 1, 999, ""), "a fixed row ignores the seed")


func test_auto_is_seeded_and_reaches_every_variant() -> void:
	var seen := {}
	for s in 400:
		var a := Weather.pick(0, s)
		runner.check(a == Weather.pick(0, s), "AUTO is deterministic per seed")
		seen[a] = int(seen.get(a, 0)) + 1
	for id in Weather.IDS:
		runner.check(int(seen.get(id, 0)) > 20, "AUTO reaches %s (%d / 400)" % [id, int(seen.get(id, 0))])
	runner.check(Weather.LABELS.size() == Weather.IDS.size() + 1 and Weather.LABELS[0] == "AUTO", "one row label per variant plus AUTO")


func test_every_variant_defines_the_whole_look() -> void:
	var keys: Array = Weather.LOOK["clear"].keys()
	for id in Weather.IDS:
		var look: Dictionary = Weather.LOOK[id]
		for k in keys:
			runner.check(look.has(k), "%s defines %s" % [id, k])
		runner.check(float(look.wet) >= 0.0 and float(look.wet) <= 1.0, "%s wetness in 0..1" % id)
		runner.check(float(look.draw) > 0.4 and float(look.draw) <= 1.0, "%s keeps most of the draw distance" % id)
	runner.check(float(Weather.LOOK["rain"].rain) > 0.0, "rain rains")
	for id in ["clear", "fog", "dusk", "neon"]:
		runner.check(float(Weather.LOOK[id].rain) == 0.0, "%s stays dry overhead" % id)
	runner.check(float(Weather.LOOK["fog"].fog_density) > 3.0 * float(Weather.LOOK["clear"].fog_density), "fog is foggy")


func test_clear_night_keeps_the_original_look() -> void:
	# The pre-weather night: proof runs default to it, so old captures still compare.
	var c: Dictionary = Weather.LOOK["clear"]
	runner.check(is_equal_approx(float(c.sky_pano), 1.0) and c.sky_top == Color(0, 0, 0), "clear sky is the plain HDRI")
	runner.check(is_equal_approx(float(c.vfog), 0.012) and is_equal_approx(float(c.fog_density), 1.0), "clear fog unchanged")
	runner.check(c.sun_color == Color(0.55, 0.65, 0.95) and is_equal_approx(float(c.sun_energy), 0.12), "clear moon unchanged")
	runner.check(c.lamp == Highway.SODIUM, "clear lamps stay sodium")


func test_settings_row_clamps_and_defaults_to_auto() -> void:
	var s := Settings.new()
	runner.check(int(s.get_value("weather")) == 0, "weather defaults to AUTO")
	s.set_value("weather", 99)
	runner.check(int(s.get_value("weather")) == Weather.LABELS.size() - 1, "weather clamps high")
	s.set_value("weather", -3)
	runner.check(int(s.get_value("weather")) == 0, "weather clamps low")
	runner.check(not "weather" in Settings.GFX_KEYS, "AUTO quality never touches the weather")


func test_rain_effects_scale_down_on_low() -> void:
	runner.check(WeatherFx.rain_amount(0) * 3 <= WeatherFx.rain_amount(2), "LOW rain is a third of HIGH or less")
	runner.check(WeatherFx.spray_count(0) < WeatherFx.spray_count(2), "fewer spray emitters on LOW")
	runner.check(WeatherFx.rain_amount(0) <= 1500, "LOW rain stays phone-sized (%d)" % WeatherFx.rain_amount(0))
	var low := Settings.new()
	low.values = Settings.platform_defaults(true)
	runner.check(WeatherFx.level_for(low) == 0, "phone defaults run the LOW rain")


func test_no_rain_under_a_tunnel_roof() -> void:
	var t := -1
	for i in range(3, 3 + WorldScenery.CYCLE):
		if WorldScenery.zone_for(i) == "tunnel":
			t = i
			break
	runner.check(t > 0, "a tunnel in the first cycle")
	var mid := -(t + 0.5) * RoadSpec.CHUNK_LEN
	var cov := WeatherFx.tunnel_cover(mid)
	runner.check(mid < cov.x and mid > cov.y, "inside the tunnel is covered (%s)" % cov)
	var before := WeatherFx.tunnel_cover(-(t - 1.5) * RoadSpec.CHUNK_LEN)
	runner.check(is_equal_approx(before.x, cov.x), "the roof ahead is known before the portal")
	var open := WeatherFx.tunnel_cover(-1.5 * RoadSpec.CHUNK_LEN)
	runner.check(open.x < open.y, "open road: empty cover")

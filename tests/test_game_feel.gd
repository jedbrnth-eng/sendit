# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends RefCounted
## Game feel (scripts/fx): the pure maths and switches behind the juice, plus the music bed.

var runner


func _restore() -> void:
	FxConfig.apply_values(FxConfig.defaults(false))


func test_fov_widens_with_speed_and_kicks_on_top() -> void:
	runner.check(is_equal_approx(FxConfig.fov_for(0.0, 0.0, 0.0), 62.0), "62 deg standing")
	runner.check(FxConfig.fov_for(280.0, 0.0, 0.0) > FxConfig.fov_for(200.0, 0.0, 0.0), "wider at top speed")
	runner.check(FxConfig.fov_for(280.0, 0.0, 0.0) <= 86.0 + 0.001, "capped at 86 deg")
	runner.check(is_equal_approx(FxConfig.fov_for(200.0, 5.0, 3.0), FxConfig.fov_for(200.0, 0.0, 0.0) + 8.0),
		"settings offset and kick add on top")
	var prev := 0.0
	for k in range(0, 320, 20):
		var f := FxConfig.fov_for(k, 0.0, 0.0)
		runner.check(f >= prev, "fov non-decreasing at %d" % k)
		prev = f


func test_near_miss_kick_and_shake_scale_with_closeness_and_stay_small() -> void:
	runner.check(FxConfig.gap_fov_kick(0.1, 250.0) > FxConfig.gap_fov_kick(2.0, 250.0), "closer miss kicks harder")
	runner.check(FxConfig.gap_fov_kick(0.0, 400.0) <= 6.0, "kick capped at 6 deg")
	runner.check(FxConfig.gap_shake(0.1, false) > FxConfig.gap_shake(2.0, false), "closer miss shakes more")
	runner.check(FxConfig.gap_shake(0.0, true) < 0.3, "a near miss never shakes like a crash (0.3+)")
	runner.check(FxConfig.speed_rumble(300.0) > FxConfig.speed_rumble(200.0), "rumble grows at top speed")
	runner.check(FxConfig.speed_rumble(300.0) < 0.02, "top-speed rumble stays a rumble")


func test_slowmo_only_on_big_fast_misses_with_cooldown() -> void:
	runner.check(FxConfig.slowmo_wanted(0.2, 230.0, 99.0, true), "insane miss at speed triggers")
	runner.check(not FxConfig.slowmo_wanted(0.2, 230.0, 99.0, false), "setting off: never")
	runner.check(not FxConfig.slowmo_wanted(0.8, 230.0, 99.0, true), "an ordinary close miss does not")
	runner.check(not FxConfig.slowmo_wanted(0.2, 150.0, 99.0, true), "too slow does not")
	runner.check(not FxConfig.slowmo_wanted(0.2, 230.0, 2.0, true), "cooldown blocks a chain")


func test_slowmo_curve_is_short_and_returns_to_full_speed() -> void:
	runner.check(is_equal_approx(FxConfig.slowmo_scale(0.0), FxConfig.SLOWMO_SCALE), "snaps down at once")
	runner.check(is_equal_approx(FxConfig.slowmo_scale(FxConfig.SLOWMO_HOLD_S + FxConfig.SLOWMO_EASE_S), 1.0),
		"back to 1.0 after hold + ease")
	runner.check(is_equal_approx(FxConfig.slowmo_scale(5.0), 1.0), "stays at 1.0 afterwards")
	runner.check(FxConfig.SLOWMO_HOLD_S + FxConfig.SLOWMO_EASE_S <= 0.6, "under 0.6 s real time")
	var prev := 0.0
	var t := 0.0
	while t < 1.0:
		var s := FxConfig.slowmo_scale(t)
		runner.check(s >= prev - 0.0001 and s > 0.0 and s <= 1.0, "monotonic ease back at %.2f" % t)
		prev = s
		t += 0.02


func test_callouts_match_the_hud_tiers() -> void:
	runner.check(FxConfig.gap_callout(1.5, true)[0] == "THREAD THE NEEDLE!", "split = thread the needle")
	runner.check(FxConfig.gap_callout(0.2, false)[0] == "INSANE!", "<0.35 m = insane")
	runner.check(FxConfig.gap_callout(0.6, false)[0] == "CLOSE!", "<1 m = close")
	runner.check(FxConfig.gap_callout(2.0, false)[0] == "NEAR MISS", "else near miss")
	runner.check(GameFeel.callout_color("cyan") == Hud.CYAN and GameFeel.callout_color("pink") == Hud.ACCENT,
		"call-out colours are the HUD's brand colours")


func test_edge_flash_is_never_white() -> void:
	for key in ["white", "gold", "pink", "cyan"]:
		runner.check(GameFeel.flash_color(1.0, key) != Color.WHITE, "%s call-out flash is coloured" % key)
	runner.check(GameFeel.flash_color(4.0, "white") == Hud.heat_color(4.0), "a hot combo flashes its heat colour")


func test_mobile_defaults_take_the_cheap_path() -> void:
	var m := FxConfig.defaults(true)
	var d := FxConfig.defaults(false)
	runner.check(int(m.fx_speed) == FxConfig.LITE and int(m.fx_particles) == FxConfig.LITE, "phones: lite fx")
	runner.check(int(d.fx_speed) == FxConfig.FULL and int(d.fx_particles) == FxConfig.FULL, "desktop: full fx")
	runner.check(SpeedFx.taps_for(FxConfig.LITE) == 1, "lite speed pass runs no blur loop")
	runner.check(SpeedFx.taps_for(FxConfig.FULL) > 1, "full speed pass blurs")
	runner.check(SpeedFx.streaks_for(150.0) > SpeedFx.amount_for(150.0), "streaks lead the blur")
	runner.check(SpeedFx.streaks_for(90.0) == 0.0 and SpeedFx.streaks_for(260.0) == 1.0, "streaks off at cruise, full at top")
	var ps := Settings.platform_defaults(true)
	runner.check(int(ps.fx_speed) == FxConfig.LITE, "Settings phone defaults carry the lite fx")


func test_every_effect_has_a_setting_that_applies_and_saves() -> void:
	var s := Settings.new()
	for k in ["fx_speed", "fx_particles", "fx_shake", "fx_slowmo", "fx_flash"]:
		runner.check(Settings.DEFAULTS.has(k), "%s is a setting" % k)
	s.set_value("fx_speed", 7)
	runner.check(int(s.get_value("fx_speed")) == 2, "fx_speed clamps to 0..2")
	s.set_value("fx_shake", false)
	s.set_value("fx_particles", 0)
	var path := "user://test_fx_settings.cfg"
	s.save(path)
	var t := Settings.new()
	t.load_from(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	runner.check(t.get_value("fx_shake") == false and int(t.get_value("fx_particles")) == 0, "fx settings round-trip")
	FxConfig.apply_values(t.values)
	runner.check(not FxConfig.shake and FxConfig.particles == FxConfig.OFF, "apply_values pushes them into FxConfig")
	runner.check(FxConfig.count(40) == 0, "particles off: nothing emitted")
	FxConfig.particles = FxConfig.LITE
	runner.check(FxConfig.count(40) == 20, "lite halves particle counts")
	FxConfig.apply_override("off")
	runner.check(FxConfig.speed_fx == 0 and not FxConfig.slowmo and not FxConfig.flash, "--fx=off turns all off")
	_restore()


func test_police_wash_fades_with_distance() -> void:
	runner.check(is_equal_approx(FxConfig.wash_strength(5.0), 1.0), "cop on the bumper: full wash")
	runner.check(FxConfig.wash_strength(40.0) > 0.0 and FxConfig.wash_strength(40.0) < 1.0, "fades mid-range")
	runner.check(FxConfig.wash_strength(INF) == 0.0 and FxConfig.wash_strength(80.0) == 0.0, "none when far")


func test_tyre_smoke_only_on_hard_steering_at_speed() -> void:
	runner.check(FxParticles.smoke_wanted(150.0, 0.9, 0.0), "hard steer at speed smokes")
	runner.check(FxParticles.smoke_wanted(150.0, 0.0, 0.8), "a yaw slide smokes")
	runner.check(not FxParticles.smoke_wanted(150.0, 0.3, 0.1), "a lane change does not")
	runner.check(not FxParticles.smoke_wanted(60.0, 1.0, 1.0), "not at low speed")


func test_hud_heat_tiers() -> void:
	runner.check(Hud.tier_of(1.0) == 0 and Hud.tier_of(2.0) == 1 and Hud.tier_of(3.5) == 2 and Hud.tier_of(9.0) == 3,
		"x2 / x3 / x5 tiers")


func test_doppler_glide_is_subtle_and_falls_through_a_pass() -> void:
	runner.check(CarAudio.doppler(0.0, 300.0) > 1.0 and CarAudio.doppler(1.0, 300.0) < 1.0, "sharp ahead, flat behind")
	runner.check(absf(CarAudio.doppler(0.0, 300.0) - 1.0) <= 0.0601, "at most 6%")
	runner.check(CarAudio.doppler(0.0, 100.0) < CarAudio.doppler(0.0, 300.0), "deeper at speed")


func test_screen_wipe_clears_the_screen() -> void:
	runner.check(is_equal_approx(ScreenWipe.bar_x(0.0, 0.0), 0.0), "starts covering")
	runner.check(ScreenWipe.bar_x(ScreenWipe.TIME_S, 0.0) >= 1.39, "ends off screen")


func test_music_tracks_exist_loop_and_follow_the_screen() -> void:
	runner.check(MusicPlayer.track_for("title") == "menu" and MusicPlayer.track_for("select") == "menu", "menus: menu track")
	runner.check(MusicPlayer.track_for("run") == "run" and MusicPlayer.track_for("drive") == "run", "runs: run track")
	runner.check(MusicPlayer.track_for("nope") == "", "unknown screen keeps the current track")
	for k in MusicPlayer.TRACKS:
		var path: String = MusicPlayer.DIR + String(MusicPlayer.TRACKS[k])
		var st := load(path) as AudioStreamOggVorbis
		runner.check(st != null, "%s loads as Ogg Vorbis" % path)
		if st:
			runner.check(st.loop, "%s loops (importer loop flag, never set in code)" % path)
			runner.check(st.get_length() >= 30.0, "%s is a long loop (%.1f s)" % [path, st.get_length()])
			runner.check(st.get_bpm() == 0.0 or st.get_bpm() > 0.0, "%s bpm read" % path)
	var src := FileAccess.get_file_as_string("res://scripts/audio/music_player.gd")
	runner.check(not src.contains("loop ="), "music code never sets loop flags")
	var total := 0
	for k in MusicPlayer.TRACKS:
		var fa := FileAccess.open(MusicPlayer.DIR + String(MusicPlayer.TRACKS[k]), FileAccess.READ)
		if fa:
			total += fa.get_length()
	runner.check(total < 3 * 1000 * 1000, "music stays small (%.2f MB)" % (total / 1e6))


## The police lights run in a chase and while BUSTED, and fade with distance (one effect: ScreenFx).
func test_police_lights_follow_pursuit_state() -> void:
	runner.check(GameFeel.wash_for(Pursuit.State.CHASE, 5.0) == 1.0, "chase, cop on the bumper: full")
	runner.check(GameFeel.wash_for(Pursuit.State.BUSTED, 5.0) == 1.0, "busted: lights stay on")
	runner.check(GameFeel.wash_for(Pursuit.State.IDLE, 5.0) == 0.0, "no pursuit: off")
	runner.check(GameFeel.wash_for(-1, 5.0) == 0.0, "no police (title, Zen): off")
	runner.check(GameFeel.wash_for(Pursuit.State.CHASE, 200.0) == 0.0, "far chaser: off")


## Near-miss pop-ups / slow-mo are fed by main.events (RunEvents) when it exists, so every mode's
## scored pass drives them; GapScorer's maths is untouched (only its split flag is read).
func test_near_miss_juice_listens_to_run_events() -> void:
	var g := GameFeel.new()
	var ev := RunEvents.new()
	var sc := GapScorer.new()
	ev.bind_scorer(sc)
	g.bind_events(ev)
	runner.check(ev.near_miss.is_connected(g._on_near_miss), "near_miss wired")
	runner.check(ev.checkpoint.is_connected(g._on_checkpoint), "checkpoint wired")
	g._on_scored(300, 1.0, 0.3, true)           # GapScorer reports first (split flag)
	runner.check(g._pending.is_empty(), "with events bound, the scorer alone queues nothing")
	ev.on_gap(12.0, false, true, 0.3, true, 300)  # then main.events: a split past a cop
	runner.check(int(g._pending.get("points", 0)) == 300 and String(g._pending.get("kind", "")) == "cop"
		and bool(g._pending.get("split", false)), "pending pop-up from near_miss (%s)" % [g._pending])
	g.free()

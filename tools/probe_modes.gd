# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends SceneTree
## Game modes probe: boots the real game in one mode, lets the run play to its end and checks the
## mode did what it promises. Scratch profile/best files only (never your own save).
##   python3 tools/run_probe.py --timeout 300 --expect "PROBE_RESULT PASS" -- --headless --path . \
##     --fixed-fps 60 -s tools/probe_modes.gd -- --autodrive --mode=<id> [--run-seconds=<s>] [--ta-start=<s>]
## Per mode:
##   endless  the run ends (time / wrecks / busted), police are on, CAREER + RESULTS lines printed
##   police   a pursuit is on within 2 s of GO at heat >= 2; the run ends; surviving pays a bonus
##   time     the clock starts at --ta-start, gates add seconds (run lasts longer than the start
##            clock), every gate pays GATE_POINTS, the run ends on the clock
##   zen      no cop ever exists, no pursuit, and the run ends on the clock, not on wrecks
##            (add --wreck-at=600,900,1200,1500 to force four wrecks)
##   daily    (no --autodrive: drives itself by holding the throttle, so the run is a real one)
##            round seed = the date's seed whatever --seed says; first run ranked, the restart is
##            practice; identical traffic both rounds; prints DAILY_TRAFFIC <hash> to compare runs

const SCRATCH := "user://probe_modes"
const MAX_FRAMES := 60 * 60 * 6

var _mode := ""
var _frame := 0
var _round := 1
var _res_frames := 0
var _first_chase := -1
var _go_frame := -1
var _start_heat := 0
var _max_cops := 0
var _ok := true
var _done := false
var _traffic_hash := []
var _ranked := []
var _seeds := []
var _run_t := 0.0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SCRATCH))
	ProfileStore.file = SCRATCH + "/profile.cfg"
	for f in [ProfileStore.file, SCRATCH + "/best.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	ProfileStore.current = null
	_mode = String(LaunchArgs.get_value("mode", "endless"))
	GameModes.set_current(_mode)
	var m: Node = load("res://scenes/main.tscn").instantiate()
	m.get_script().set("_next_screen", "run" if _mode == "daily" else "drive")
	root.add_child(m)
	current_scene = m


func _check(cond: bool, what: String) -> void:
	print("PROBE %s %s" % ["ok  " if cond else "FAIL", what])
	if not cond:
		_ok = false


func _snapshot(m: Node) -> void:
	var cars := []
	for c in m.traffic.cars.slice(0, 24):
		# What spawned (lane, direction, model size), not where it has driven to by now.
		cars.append("%d%s:%.2fx%.2f" % [c.lane, "o" if c.oncoming else "", c.half_extents.x, c.half_extents.y])
	_traffic_hash.append(hash(" ".join(cars)))
	_seeds.append(int(m.round_seed))


func _process(_d: float) -> bool:
	if _done:
		return false
	_frame += 1
	var m := current_scene
	if m == null or m.get("session") == null:
		return false
	if _traffic_hash.size() < _round and m.get("traffic") != null:
		_snapshot(m)
	var s: RunSession = m.session
	if s.state == RunSession.State.RUNNING:
		if _go_frame < 0:
			_go_frame = _frame
		_run_t += _d
		if _mode == "daily":
			Input.action_press("throttle")
		if m.police.pursuit.is_chasing() and _first_chase < 0:
			_first_chase = _frame
		if _first_chase >= 0 and _frame == _first_chase + 2:
			_start_heat = int(m.police.pursuit.heat)
		_max_cops = maxi(_max_cops, (m.police.cops as Array).size())
	if m.get("_results") != null:
		Input.action_release("throttle")
		_res_frames += 1
		if _res_frames == 20:
			_judge(m)
	if _frame > MAX_FRAMES:
		_check(false, "the run ended within %d frames" % MAX_FRAMES)
		_end(m)
	return false


func _judge(m: Node) -> void:
	var s: RunSession = m.session
	var r: ModeRunner = m.mode_runner
	var st: Dictionary = m._settled
	print("PROBE mode=%s round=%d reason=%s run_s=%.1f score=%d %s" % [_mode, _round, s.end_reason, _run_t,
		int(m.scorer.banked_total), r.stats_line()])
	_check(r.mode == _mode, "runner mode is %s" % _mode)
	_check(s.end_reason in ["time", "wrecks", "busted"], "run ended properly (%s)" % s.end_reason)
	_check(not st.is_empty() and String(st.mode) == _mode, "career settled for this mode")
	_check(m.get_node_or_null("ModeRunner") != null and r.hud != null, "mode HUD up")
	var mr := false
	for c in m._results.get_children():
		mr = mr or c is ModeResults
	_check(mr, "contracts + mode panel on the results card")
	match _mode:
		"endless":
			_check(m.police.enabled, "police on")
			_check(is_equal_approx(s.duration_s, float(LaunchArgs.get_value("run-seconds", "180"))), "classic clock")
		"police":
			_check(_first_chase >= 0 and _first_chase - _go_frame <= 120, "pursuit at GO (%d frames after)" % (_first_chase - _go_frame))
			_check(_start_heat >= PoliceEscape.START_HEAT, "starts hot (heat %d)" % _start_heat)
			if s.end_reason == "time":
				_check(r.survived and r.survive_bonus > 0, "survived pays a bonus")
		"time":
			var start := float(LaunchArgs.get_value("ta-start", str(TimeAttack.START_S)))
			_check(r.ta != null and r.ta.gates >= 1, "passed a gate (%d)" % (r.ta.gates if r.ta else 0))
			_check(_run_t > start + 1.0, "gates/gaps added time (ran %.1f s on a %.0f s clock)" % [_run_t, start])
			_check(int(m.scorer.banked_total) >= TimeAttack.GATE_POINTS * r.ta.gates, "gates pay points")
			_check(s.end_reason in ["time", "wrecks"], "ends on the clock or wrecks")
		"zen":
			_check(not m.police.enabled and _max_cops == 0 and m.police.pursuit.pursuits == 0, "no cops, no pursuit")
			_check(s.end_reason == "time", "ends on the clock, never on wrecks (wrecks=%d)" % s.wrecks)
			if LaunchArgs.has("wreck-at"):
				_check(s.wrecks > 3, "more than 3 wrecks and still running (%d)" % s.wrecks)
		"daily":
			var key := DailyChallenge.today_key()
			_check(_seeds.back() == DailyChallenge.seed_for(key), "round seed is the date's seed (%s)" % key)
			_ranked.append(r.daily_ranked)
	if _mode == "daily" and _round == 1:
		_check(_ranked[0] == true, "first daily run of the day is ranked")
		var prof := ProfileStore.load_from(ProfileStore.file)
		_check(DailyChallenge.attempted(prof.career.daily, DailyChallenge.today_key()), "ranked attempt saved")
		_round = 2
		_res_frames = 0
		_go_frame = -1
		_run_t = 0.0
		m._go("run")  # restart, like R
		return
	if _mode == "daily":
		_check(_ranked[1] == false, "the restart is a practice run")
		_check(_traffic_hash[0] == _traffic_hash[1], "same traffic both rounds")
		_check(_seeds[0] == _seeds[1], "same seed both rounds")
		print("DAILY_TRAFFIC key=%s seed=%d hash=%d" % [DailyChallenge.today_key(), _seeds[0], _traffic_hash[0]])
	_end(m)


func _end(m: Node) -> void:
	_done = true
	print("PROBE_RESULT %s" % ("PASS" if _ok else "FAIL"))
	m._finish(0 if _ok else 1)

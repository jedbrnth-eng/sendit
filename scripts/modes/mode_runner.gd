# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name ModeRunner extends Node
## The live side of GameModes: one per round, added by main.gd (ModeRunner.attach). It sets the run
## clock and wreck limit for the mode, runs Police Escape waves and roadblocks (PoliceEscape),
## Time Attack gates and bonus seconds (TimeAttack), uses up the Daily's ranked attempt at GO
## (DailyChallenge), shows the mode HUD (ModeHud) and hands main.gd the mode's extra run stats.
## Prints MODE_START / MODE_EVENT / MODE_END lines for probes (tools/probe_modes.gd).
## Launch args: --mode=<id> (GameModes), --ta-start=<s> (time attack starting clock, probes),
## --daily-date=YYYY-MM-DD (DailyChallenge).

var main: Node
var mode := GameModes.DEFAULT
var session: RunSession
var scorer: GapScorer
var police: PoliceManager
var player: PlayerCar
var events: RunEvents
var assisted := false
var active := false          # a real run (run / drive / results screens), not title or menus
var ta: TimeAttack
var pe: PoliceEscape
var daily_key := ""
var daily_ranked := false
var survived := false
var survive_bonus := 0
var hud: ModeHud
var _start_z := 0.0
var _gates: Array[CheckpointGate] = []
var _ended := false
var max_heat := 0


static func attach(m: Node) -> ModeRunner:
	var r := ModeRunner.new()
	r.main = m
	r.name = "ModeRunner"
	r.mode = GameModes.current
	r.session = m.session
	r.scorer = m.scorer
	r.police = m.police
	r.player = m.player
	r.events = m.events
	m.add_child(r)
	r.session.state_changed.connect(r._on_state)
	r.police.escaped.connect(r._on_escaped)
	r.events.near_miss.connect(r._on_near_miss)
	return r


## Called by main._open() right after it set the default clock, before session.start().
func configure(screen: String, is_assisted: bool) -> void:
	assisted = is_assisted
	active = screen in ["run", "drive", "results"]
	if not active:
		return
	var d := GameModes.def(mode)
	if not LaunchArgs.has("run-seconds"):
		session.duration_s = float(d.duration_s)
	session.max_wrecks = GameModes.session_wrecks(mode)
	if mode == "time":
		ta = TimeAttack.new()
		if not LaunchArgs.has("run-seconds"):
			session.duration_s = float(LaunchArgs.get_value("ta-start", str(TimeAttack.START_S)))
	elif mode == "police":
		pe = PoliceEscape.new()
	elif mode == "daily":
		daily_key = DailyChallenge.today_key()
	if mode != "endless":  # the HUD's BEST line shows this mode's record
		var prof := ProfileStore.get_current()
		Career.ensure(prof)
		main.hud.best_score = int((prof.career.mode_best as Dictionary).get(mode, 0))
	hud = ModeHud.new()
	hud.runner = self
	main.add_child(hud)
	print("MODE_START mode=%s duration_s=%d max_wrecks=%d police=%s seed=%d daily=%s" % [mode,
		int(session.duration_s), mini(session.max_wrecks, 999), GameModes.police_enabled(mode),
		int(main.get("round_seed")), daily_key])


func _on_state(st: RunSession.State) -> void:
	if not active:
		return
	match st:
		RunSession.State.RUNNING:
			_start_z = player.position.z
			if pe:
				pe.begin()
			if ta:
				_spawn_gates()
			if mode == "daily" and not assisted:
				var prof := ProfileStore.get_current()
				Career.ensure(prof)
				daily_ranked = DailyChallenge.begin(prof.career.daily, daily_key)
				ProfileStore.save_current()
				print("MODE_EVENT daily_begin key=%s ranked=%s" % [daily_key, daily_ranked])
		RunSession.State.RESULTS:
			_end()


## Before main's results handler (attach() connects first): bonuses land in the banked score.
func _end() -> void:
	if _ended:
		return
	_ended = true
	if mode == "police" and session.end_reason == "time":
		survived = true
		survive_bonus = PoliceEscape.survive_bonus(pe.wave if pe else 0)
		scorer.banked_total += survive_bonus
		print("MODE_EVENT survived waves=%d bonus=%d" % [pe.wave if pe else 0, survive_bonus])


func _physics_process(delta: float) -> void:
	if not active or not session.is_running():
		return
	if ta:
		var dist := _start_z - player.position.z
		for g in ta.update(dist):
			session.time_left += float(g.bonus_s)
			scorer.banked_total += TimeAttack.GATE_POINTS
			events.checkpoint.emit(int(g.index), float(g.bonus_s))
			if hud:
				hud.flash("+%d S" % int(round(g.bonus_s)), "CHECKPOINT %d" % (int(g.index) + 1))
			for gate in _gates:
				if is_instance_valid(gate) and gate.index == int(g.index):
					gate.mark_passed()
			print("MODE_EVENT gate index=%d bonus_s=%.1f time_left=%.1f dist=%d" % [g.index, g.bonus_s,
				session.time_left, int(dist)])
			_spawn_gates()
		_free_old_gates()
	if police.pursuit.is_chasing():
		max_heat = maxi(max_heat, police.pursuit.heat)
	if pe:
		var chasing := police.pursuit.is_chasing()
		var act := pe.tick(delta, chasing, police.pursuit.can_start(), police.roadblock_up())
		if int(act.start_heat) > 0:
			if police.force_pursuit_now():
				police.pursuit.raise_heat_to(int(act.start_heat))
				print("MODE_EVENT pursuit wave=%d heat=%d" % [pe.wave, police.pursuit.heat])
				if hud:
					hud.flash("HEAT %d" % police.pursuit.heat, "WAVE %d" % (pe.wave + 1))
			else:
				pe._wait = 0.5  # no free slot behind you yet: try again shortly
		if int(act.roadblock) > 0:
			var n := police.spawn_roadblock(int(act.roadblock))
			if n == 0:
				pe.roadblock_failed()
			print("MODE_EVENT roadblock units=%d wave=%d" % [n, pe.wave])


func _on_escaped(_bonus: int) -> void:
	if active and pe and session.is_running():
		pe.on_escaped()
		print("MODE_EVENT escaped wave=%d" % pe.wave)
		if hud:
			hud.flash("ESCAPED", "NEXT WAVE IN %d S" % int(PoliceEscape.WAVE_GAP_S))


func _on_near_miss(_kind: String, _clear: float, _pts: int) -> void:
	if ta and session.is_running():
		session.time_left += ta.on_gap()


# --- time attack gates -------------------------------------------------------------------------

## Keep the next two gates built ahead (they stream with the road).
func _spawn_gates() -> void:
	for i in [ta.gates, ta.gates + 1]:
		var have := false
		for g in _gates:
			if is_instance_valid(g) and g.index == i:
				have = true
		if have:
			continue
		var g := CheckpointGate.new()
		g.index = i
		g.bonus_s = TimeAttack.bonus_for(i)
		g.position = Vector3(0, 0, _start_z - TimeAttack.gate_at_m(i))
		main.add_child(g)
		_gates.append(g)


func _free_old_gates() -> void:
	for g in _gates.duplicate():
		if not is_instance_valid(g):
			_gates.erase(g)
		elif g.position.z - player.position.z > 60.0:
			_gates.erase(g)
			g.queue_free()


# --- results -----------------------------------------------------------------------------------

## The mode's part of the run stats (Career.run_stats extra).
func extra_stats() -> Dictionary:
	return {"mode": mode, "gates": ta.gates if ta else 0, "survived": survived,
		"daily_ranked": daily_ranked, "daily_key": daily_key, "waves": pe.wave if pe else 0,
		"assisted": assisted}


## Wrecks left as the HUD should say it (0 = say nothing: Zen has no limit).
func wrecks_left_for_hud() -> int:
	if int(GameModes.def(mode).max_wrecks) <= 0:
		return 0
	return session.wrecks_left() - 1


## One line a probe can parse.
func stats_line() -> String:
	return "MODE_END mode=%s reason=%s gates=%d waves=%d survived=%s survive_bonus=%d pursuits=%d max_heat=%d roadblocks=%d daily=%s ranked=%s score=%d" % [
		mode, session.end_reason, ta.gates if ta else 0, pe.wave if pe else 0, survived, survive_bonus,
		police.pursuit.pursuits, max_heat, int(police.stats.roadblocks), daily_key, daily_ranked,
		scorer.banked_total]

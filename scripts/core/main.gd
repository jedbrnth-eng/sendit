# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends Node3D
## Game root: wires world, player, traffic, scoring, HUD, audio and the run flow
## (title/attract -> countdown -> 3-minute run -> results). Also the proof harness
## (--capture / --capture-frames / --autodrive / --quit-after, see scripts/core/boot.gd).
##
## Screens (--screen=<name>, after `--`):
##   title    attract mode: autopilot weaves traffic behind the SEND IT title
##   select   car select (garage) between title and run; --car=<id> picks the vehicle directly
##   run      countdown, then a run (driven by you, or the autopilot with --autodrive)
##   results  a short autopilot run (--run-seconds, default 10) that ends on the results card
##   drive    no countdown, straight into the run (the default with --autodrive; capture/gate)
## --run-seconds=<s> overrides the 180 s run length. Autopilot runs never write the best score.
## --wreck-at=a,b,c forces a 140 km/h hit at those physics frames (proof shots of the wreck path).
## Promo captures: --no-hud hides the HUD and pursuit panel.
## --no-focus-pause: a run you drive keeps going when the app loses focus (it pauses otherwise).
## --menu=settings|pause opens that menu at boot (proof shots of the menus).
## Police: --pursuit[=frame], --dist=<m>, --cam=pursuit (see scripts/police/police_manager.gd).
## --replay-at-end plays the end-of-round replay in proof runs too
## (--autodrive/--capture skip it otherwise); --replay-test also quits when it ends.
## Crates (scripts/ui/crate_screen.gd): --screen=crate opens the player's level-up crates;
## --crate-demo=<item id>|credits|next opens a demo crate on a copy of the profile (never saved),
## auto-opening after --crate-autoopen=<s> (default 1.0). C / pad Y opens crates from the title,
## the garage and the results card.
## Modes (scripts/modes/): title -> mode select (--screen=modes) -> garage -> run. --mode=<id> picks
## endless|police|time|zen|daily directly; ModeRunner applies the mode, RunEvents carries the juice
## signals (near_miss, combo_tier_changed, ...) for HUD/camera/audio.
## Multiplayer (scripts/net/, docs/MULTIPLAYER.md): title -> F / pad X / PLAY WITH FRIENDS -> "lobby"
## (MpLobby) -> "mp_run" (a normal run plus MpRace: ghosts, live places, synced GO) -> MpPodium.
## --mp-host / --mp-join=host:port open the lobby directly; --mp-demo=N races N offline bot ghosts.

## Screen to open after the next scene reload (survives reload_current_scene as a static).
static var _next_screen := ""
## Where the crate screen goes back to (title, garage).
static var _crate_return := "title"

var highway: Highway
var player: PlayerCar
var traffic: TrafficManager
var hazards: ShoulderHazards
var roadside: RoadsideProps
var camera: ChaseCamera
var scorer: GapScorer
var hud: Hud
var audio: CarAudio
var police: PoliceManager     # police hook
var pursuit_hud: PursuitHud
var mirrors: Mirrors
var session := RunSession.new()
var best := BestStore.new(String(LaunchArgs.get_value("best-file", BestStore.PATH)))  # --best-file: probes
var screen := ""
var round_seed := 0
var _title: TitleScreen
var _results: ResultsScreen
var _menu: CanvasLayer       # open SettingsMenu / PauseMenu (owns input while open)
var _assisted := false      # autopilot drives the run: never save a best score
var _frame := 0
var _capture_dir := ""
var _capture_frames: Array[int] = []
var _quit_after := -1
var _wreck_at: Array[int] = []
var _stats := {"gaps": 0, "crashes": 0, "max_kmh": 0.0}
var _escapes := 0             # progression: police escapes this run, and their heat
var _escape_heat_sum := 0
var _max_escape_heat := 0
var recorder := ReplayRecorder.new()  # replay hook: passive recording for the end-of-round replay
var events := RunEvents.new()   # modes hook: juice signals (scripts/modes/run_events.gd)
var mode_runner: ModeRunner     # modes hook: the picked mode's rules (scripts/modes/mode_runner.gd)
var mp: MpRace                  # multiplayer hook: the online round on the "mp_run" screen (scripts/net/)
var _settled := {}              # modes hook: Career.settle() of this run (results card)
var _quitting := false
var _finished := false


func _ready() -> void:
	# Closing the window runs the same shutdown as QUIT GAME (statics released, audio stopped).
	get_tree().set_auto_accept_quit(false)
	add_child(Prewarm.new())  # perf: load + build every streamed model before it is first needed
	add_child(AutoQuality.new())  # perf: AUTO quality governor (Settings "auto_quality")
	add_child(NightEnvironment.new())
	highway = Highway.new()
	add_child(highway)

	player = PlayerCar.new()
	player.position = Vector3(RoadSpec.lane_x(1), 0, 0)
	player.speed = 120.0 / 3.6
	add_child(player)

	traffic = TrafficManager.new()
	add_child(traffic)
	round_seed = LaunchArgs.round_seed()  # fresh per round (scene reload) unless --seed=N
	if GameModes.from_args(LaunchArgs.all()) != "":  # modes hook: --mode=<id>
		GameModes.set_current(GameModes.from_args(LaunchArgs.all()))
	round_seed = GameModes.round_seed(GameModes.current, round_seed, DailyChallenge.today_key())
	var mp_next := _peek_screen() == "mp_run"  # multiplayer hook: the host's seed and police rule
	if mp_next and not MpRace.pending.is_empty():
		round_seed = int(MpRace.pending.seed)
	print("ROUND_SEED ", round_seed)
	traffic.setup(player, round_seed)
	# Police hook: cops live in traffic; added after it so chasers move after the traffic step.
	police = PoliceManager.new()
	police.enabled = GameModes.police_enabled(GameModes.current)  # modes hook: Zen has no police
	if mp_next:
		police.enabled = MpRules.police(String(MpRace.pending.get("type", LaunchArgs.get_value("mp-type", MpRules.DEFAULT))))
	add_child(police)
	police.setup(traffic, player, session, round_seed)
	# Emergency-lane hazards (crash like traffic); after traffic/police so contacts see this step's moves.
	hazards = ShoulderHazards.new()
	hazards.setup(player, round_seed)
	add_child(hazards)
	roadside = RoadsideProps.new()  # Meshy roadside dressing beyond the rails (visual only)
	roadside.setup(round_seed)
	add_child(roadside)

	camera = ChaseCamera.new()
	camera.target = player
	add_child(camera)
	camera.global_position = player.position + Vector3(0, 2, 7)
	camera.make_current()
	if Boot.arg("cam", "") == "pursuit":
		var pc := PursuitCam.new()
		pc.police = police
		pc.player = player
		add_child(pc)

	scorer = GapScorer.new()
	hud = Hud.new()
	# Rear-view + side mirrors (under the HUD layer order; they follow hud.visible).
	mirrors = Mirrors.new()
	mirrors.player = player
	mirrors.camera = camera
	mirrors.hud = hud
	mirrors.police = police
	add_child(mirrors)
	add_child(hud)
	hud.bind(scorer, player, session)
	hud.best_score = best.best_score
	pursuit_hud = PursuitHud.new()
	add_child(pursuit_hud)
	pursuit_hud.bind(police, session)
	events.bind_scorer(scorer)
	mode_runner = ModeRunner.attach(self)  # before session.state_changed -> _on_state (bonuses first)
	add_child(MobileFeel.new())  # haptics, perf overlay/log, HUD safe area, background pause
	if TouchControls.wanted():  # phones/tablets, or --touch: on-screen pads + menu buttons
		var tc := TouchControls.new()
		tc.main = self
		add_child(tc)
	audio = CarAudio.new()
	audio.player = player
	audio.traffic = traffic
	add_child(audio)

	# Replay hook (before _on_crash, which can end the run on this very crash).
	recorder.bind_scorer(scorer)
	player.crashed.connect(func(k):
		if session.is_running():
			recorder.log_crash(k))
	traffic.gap.connect(_on_gap)
	player.crashed.connect(_on_crash)
	scorer.banked.connect(func(p, n): audio.on_bank(p, n))
	scorer.wiped.connect(func(_l): audio.on_wipe())
	session.state_changed.connect(_on_state)
	police.busted.connect(_on_busted)
	police.escaped.connect(_on_escaped)

	_capture_dir = String(Boot.arg("capture", ""))
	for s in String(Boot.arg("capture-frames", "")).split(",", false):
		_capture_frames.append(int(s))
	_quit_after = int(Boot.arg("quit-after", "-1"))
	for s in String(Boot.arg("wreck-at", "")).split(",", false):
		_wreck_at.append(int(s))
	if _capture_dir != "":
		DirAccess.make_dir_recursive_absolute(_capture_dir)
	highway.update_stream(player.position.z)
	hazards.update_stream(player.position.z)
	roadside.update_stream(player.position.z)
	_open(_pick_screen())
	match String(Boot.arg("menu", "")):  # proof shots: --menu=settings (title) / --menu=pause
		"settings":
			open_settings()
		"pause":
			open_pause.call_deferred()
	GameFeel.attach(self)  # game feel: scripts/fx (reads the run, never changes scoring)


## The screen _pick_screen will open, without consuming it.
func _peek_screen() -> String:
	if _next_screen != "":
		return _next_screen
	if LaunchArgs.has("mp-host") or LaunchArgs.has("mp-join"):
		return "lobby"
	if LaunchArgs.has("mp-demo"):
		return "mp_run"
	return String(LaunchArgs.get_value("screen", ""))


func _pick_screen() -> String:
	if _next_screen != "":
		var s := _next_screen
		_next_screen = ""
		return s
	if Boot.has_arg("mp-host") or Boot.has_arg("mp-join"):
		return "lobby"
	if Boot.has_arg("mp-demo"):
		return "mp_run"
	if Boot.has_arg("screen"):
		return String(Boot.arg("screen"))
	if Boot.has_arg("crate-demo"):
		return "crate"
	return "drive" if Boot.has_arg("autodrive") else "title"


func _open(s: String) -> void:
	screen = s
	session.duration_s = float(Boot.arg("run-seconds", "10" if s == "results" else "180"))
	_assisted = Boot.has_arg("autodrive") or s == "results"
	mode_runner.configure(s, _assisted)
	if s != "mp_run" and s != "lobby" and s != "select" and NetSession.live(get_tree()):
		NetSession.current(get_tree()).leave()  # left the online screens: leave the room
	match s:
		"title":
			player.autopilot = Autopilot.new(traffic)
			audio.attract = true
			hud.visible = false
			_title = TitleScreen.new()
			_title.best = best
			add_child(_title)
		"select":  # garage hook: car select over the attract world (scripts/ui/car_select.gd)
			player.autopilot = Autopilot.new(traffic)
			audio.attract = true
			hud.visible = false
			var cs := CarSelect.new()
			var online := NetSession.live(get_tree())  # multiplayer hook: CHANGE CAR returns to the lobby
			cs.chosen.connect(func(_id): _go("lobby" if online else "run"))
			cs.cancelled.connect(func(): _go("lobby" if online else "modes"))
			if online:  # the host started anyway: into the round
				NetSession.current(get_tree()).race_start.connect(func(c: Dictionary):
					MpRace.pending = c
					_go("mp_run"))
			cs.crates_requested.connect(func(): open_crates("select"))
			add_child(cs)
		"modes":  # modes hook: mode select over the attract world (scripts/ui/mode_select.gd)
			player.autopilot = Autopilot.new(traffic)
			audio.attract = true
			hud.visible = false
			var ms := ModeSelect.new()
			ms.endless_best = best.best_score
			ms.chosen.connect(func(_id): _go("select"))
			ms.cancelled.connect(func(): _go("title"))
			add_child(ms)
		"lobby":  # multiplayer hook: PLAY WITH FRIENDS over the attract world (scripts/ui/mp_lobby.gd)
			player.autopilot = Autopilot.new(traffic)
			audio.attract = true
			hud.visible = false
			var lb := MpLobby.new()
			lb.main = self
			add_child(lb)
		"mp_run":  # multiplayer hook: rolling start; MpRace holds GO to the host's clock
			var mp_ap := Autopilot.new(traffic)
			mp_ap.cruise_kmh = 130.0
			player.autopilot = mp_ap
			mp = MpRace.attach(self, MpRace.pending)
		"crate":  # level-up crates over their own stage (scripts/ui/crate_screen.gd)
			player.autopilot = Autopilot.new(traffic)
			audio.attract = true
			hud.visible = false
			var cr := CrateScreen.new()
			if Boot.has_arg("crate-demo"):
				cr.demo = String(Boot.arg("crate-demo"))
				cr.profile = ProfileStore.load_from(ProfileStore.file)  # a copy: the demo never saves
				cr.autoopen = float(Boot.arg("crate-autoopen", "1.0"))
			elif Boot.has_arg("crate-autoopen"):  # proof of the real (saving) flow
				cr.autoopen = float(Boot.arg("crate-autoopen"))
			cr.finished.connect(func(): _go(_crate_return))
			add_child(cr)
		"run":
			# Rolling start: the autopilot holds the car in traffic until GO.
			var ap := Autopilot.new(traffic)
			ap.cruise_kmh = 130.0
			player.autopilot = ap
			session.start(true)
		_:  # "drive", "results"
			player.autopilot = Autopilot.new(traffic)
			session.start(false)
	if Boot.has_arg("no-hud"):  # clean frames for promo shots
		hud.visible = false
		pursuit_hud.visible = false


func _go(s: String) -> void:
	_next_screen = s
	get_tree().reload_current_scene()


func _on_state(st: RunSession.State) -> void:
	match st:
		RunSession.State.RUNNING:
			if screen == "run" or screen == "mp_run":
				audio.on_count(0)
				player.autopilot = Autopilot.new(traffic) if Boot.has_arg("autodrive") else null
		RunSession.State.RESULTS:
			_show_results()


func _show_results() -> void:
	if mp:  # multiplayer hook: report to the host, spectate, then the podium
		mp.on_run_over()
		return
	if _results:
		return
	# Time up: whatever is still live banks. (A wreck-out already wiped it.)
	if scorer.combo_count > 0:
		scorer.tick(scorer.combo_time_left + 0.01)
	var prev := best.best_score
	var endless := mode_runner.mode == "endless"  # modes hook: other modes keep their own bests
	var is_best := best.submit(scorer.banked_total, scorer.best_combo, int(session.max_kmh)) if endless else false
	if not _assisted and endless:
		best.save()
	player.autopilot = Autopilot.new(traffic)
	_results = ResultsScreen.new()
	_results.score = scorer.banked_total
	_results.best_combo = scorer.best_combo
	_results.gaps = session.gaps
	_results.max_kmh = int(session.max_kmh)
	_results.distance_m = session.distance_m
	_results.wrecks = session.wrecks
	_results.reason = session.end_reason
	_results.mode = mode_runner.mode
	_results.max_wrecks = session.max_wrecks
	_results.new_best = is_best
	_results.prev_best = prev
	_results.rolled_up.connect(func(): audio.on_results(_results.new_best))
	_award(_results)
	if not endless:  # modes hook: the badge shows this mode's best
		_results.new_best = bool(_settled.get("new_mode_best", false)) and int(_settled.get("prev_mode_best", 0)) > 0
		_results.prev_best = int(_settled.get("prev_mode_best", 0))
	_results.can_replay = recorder.frame_count() > 0  # replay hook
	_results.replay_requested.connect(_play_replay)
	add_child(_results)
	var mr := ModeResults.new()  # modes hook: contracts + mode block beside the card
	mr.settled = _settled
	mr.extra = mode_runner.extra_stats()
	mr.profile = _results.profile
	mr.assisted = _assisted
	_results.add_child(mr)
	hud.visible = false
	if ReplayDirector.auto_play():
		if session.end_reason == "wrecks":
			# Let the final wreck play out (and keep recording it) before the replay starts.
			_results.visible = false
			_results.process_mode = Node.PROCESS_MODE_DISABLED
			recorder.tail = ReplayRecorder.WRECK_TAIL_S
			_after(ReplayRecorder.WRECK_TAIL_S, _play_replay)
		else:
			_play_replay()
	print("RESULTS score=%d best_combo=%d gaps=%d max_kmh=%d dist_m=%d wrecks=%d reason=%s new_best=%s" % [
		scorer.banked_total, scorer.best_combo, session.gaps, int(session.max_kmh), int(session.distance_m),
		session.wrecks, session.end_reason, is_best])


## Replay hook: highlights of this run, results card hidden and paused until it ends.
func _play_replay() -> void:
	recorder.tail = 0.0
	print(recorder.stats_line())
	var d := ReplayDirector.make(self, recorder, session.end_reason)
	if d == null:
		_results.visible = true
		_results.process_mode = Node.PROCESS_MODE_INHERIT
		return
	_results.visible = false
	_results.process_mode = Node.PROCESS_MODE_DISABLED
	d.finished.connect(func():
		_results.visible = true
		_results.process_mode = Node.PROCESS_MODE_INHERIT
		if Boot.has_arg("replay-test"):
			traffic.process_mode = Node.PROCESS_MODE_DISABLED  # no gaps into freed audio while quitting
			_finish())
	add_child(d)


func _on_gap(clearance: float, side: int, _oncoming: bool, car: TrafficCar) -> void:
	var split := traffic.is_split(side)
	if not session.is_running():
		# Attract / countdown / results: whoosh, but nothing scores. Stats count what would have.
		if player.kmh() >= scorer.min_speed_kmh and clearance <= scorer.max_clearance_m:
			_stats.gaps += 1
		audio.on_gap(clearance, side, 1.0)
		return
	# Validity first (shoulder riding, re-passing the same car): see PassRules.
	var pts := 0
	if PassRules.counts(player.position.x, car.paid):
		pts = scorer.on_pass(player.kmh(), clearance, split)
	if pts > 0:
		car.paid += 1
		events.on_gap(car.half_extents.y * 2.0, _oncoming, car is CopCar, clearance, split, pts)  # modes hook
	if pts > 0 and police.pursuit.is_chasing():
		# Police hook: gaps during a pursuit pay +50% on top (GapScorer maths untouched).
		scorer.combo_points += int(round(pts * 0.5))
	if pts > 0:
		_stats.gaps += 1
		session.on_gap()
		audio.on_gap(clearance, side, scorer.multiplier, split)
		camera.add_shake(0.03)  # a gap is a reward, not an impact: barely felt


func _on_crash(kmh: float) -> void:
	_stats.crashes += 1
	camera.add_shake(clampf(kmh / 90.0, 0.3, 1.0))
	audio.on_crash(kmh)
	if session.is_running():
		hud.on_wreck(0 if mp else mode_runner.wrecks_left_for_hud())  # online: no wreck limit
		scorer.on_crash()
		hud.crash_flash()
		session.on_wreck()


## Police hook: BUSTED holds the car on the brakes for the banner, then ends the run.
func _on_busted() -> void:
	if not session.is_running():
		return
	player.autopilot = BustedHold.new(traffic)
	audio.on_crash(40.0)
	# A child Timer: it waits out a pause (no results under the pause menu) and dies with the
	# scene on a restart (a SceneTreeTimer kept running through both).
	_after(1.8, func(): session.finish("busted"))


## One-shot timer owned by this scene: paused with the tree, freed by a scene reload.
func _after(seconds: float, cb: Callable) -> Timer:
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = seconds
	t.timeout.connect(cb)
	t.timeout.connect(t.queue_free)
	add_child(t)
	t.start()
	return t


## Progression: XP + credits from this run's validated numbers. Your own runs are saved; autopilot
## runs (attract, --autodrive, the results proof screen) show what they would earn and save nothing.
func _award(r: ResultsScreen) -> void:
	var stats := {
		"score": scorer.banked_total, "gaps": session.gaps, "distance_m": session.distance_m,
		"best_combo": scorer.best_combo, "escapes": _escapes, "escape_heat_sum": _escape_heat_sum,
		"max_escape_heat": _max_escape_heat, "wrecks": session.wrecks, "reason": session.end_reason,
		"max_kmh": session.max_kmh,
	}
	var reward := RunReward.compute(stats)
	var prof := ProfileStore.get_current() if not _assisted else ProfileStore.load_from(ProfileStore.file)
	# Modes hook: contracts, achievements, mode bests, daily (their XP levels you up like run XP).
	_settled = Career.settle(prof, Career.run_stats(stats, events, mode_runner.extra_stats()))
	reward = Career.merge_reward(reward, _settled)
	var outcome := prof.apply_run(reward, stats)
	var saved := false
	if not _assisted:
		saved = ProfileStore.save_current() == OK
	r.reward = reward
	r.progress = outcome
	r.profile = prof
	r.saved = saved
	r.assisted = _assisted
	print("PROGRESS xp=+%d (run %d, goals %d) level %d->%d credits=+%d total_cr=%d unlocked=%s goals_done=%d saved=%s capped=%s" % [
		outcome.xp_gained, reward.xp, outcome.goal_xp, outcome.level_before, outcome.level_after,
		outcome.credits_gained, prof.credits, outcome.unlocked, outcome.goals_done.size(), saved, reward.capped])
	var done := 0
	for row in _settled.contracts:
		done += 1 if row.done else 0
	print("CAREER mode=%s contracts_done=%d achievements=%s career_xp=%d mode_best=%d new_mode_best=%s daily=%s" % [
		_settled.mode, done, _settled.achievements, _settled.xp, _settled.mode_best, _settled.new_mode_best,
		_settled.daily])


## Police hook: an escape banks its bonus straight away.
func _on_escaped(bonus: int) -> void:
	if session.is_running():
		_escapes += 1
		_escape_heat_sum += police.pursuit.heat
		_max_escape_heat = maxi(_max_escape_heat, police.pursuit.heat)
		scorer.banked_total += bonus
		audio.on_bank(bonus, 1)


func _unhandled_input(e: InputEvent) -> void:
	if is_instance_valid(_menu):
		return  # the open menu owns input
	# InputEventAction: taps from the touch overlay (scripts/mobile/touch_controls.gd).
	var pressed: bool = (e is InputEventKey and e.pressed and not e.echo) or (e is InputEventJoypadButton and e.pressed) \
		or (e is InputEventAction and e.pressed)
	if not pressed:
		return
	if mp and mp.handle_input(e):
		get_viewport().set_input_as_handled()
		return
	match screen:
		"modes", "lobby", "mp_run":
			return  # ModeSelect / MpLobby / MpRace + MpPodium own their input
		"title":
			# Mark handled first: _go() reloads the scene, after which this node has no viewport.
			get_viewport().set_input_as_handled()
			if e.is_action_pressed("pause"):
				open_settings()
			elif e.is_action_pressed("camera") and has_crates():
				open_crates("title")
			elif _friends_key(e):
				_go("lobby")  # multiplayer hook: PLAY WITH FRIENDS
			else:
				_go("modes")  # modes hook: pick a mode, then a car
		_:
			if e.is_action_pressed("pause"):
				get_viewport().set_input_as_handled()
				if _results:
					_go("title")
				else:
					open_pause()
			elif e.is_action_pressed("restart"):
				_go("run")
			elif _results and e.is_action_pressed("camera") and not _assisted and has_crates():
				get_viewport().set_input_as_handled()
				open_crates("select")  # new car or part: land in the garage afterwards
			elif _results and _results.ready_for_input:
				_go("run")


## Title: F, pad X or the touch PLAY WITH FRIENDS button opens the multiplayer lobby.
static func _friends_key(e: InputEvent) -> bool:
	if e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_F:
		return true
	if e is InputEventJoypadButton and (e as InputEventJoypadButton).button_index == JOY_BUTTON_X:
		return true
	return e is InputEventAction and (e as InputEventAction).action == "mp_friends"


## Unopened level-up crates in the player's profile?
static func has_crates() -> bool:
	return not ProfileStore.get_current().crates.is_empty()


## Open the crate screen, coming back to `back` (a screen name) when done.
func open_crates(back: String) -> void:
	_crate_return = back
	_go("crate")


## Settings overlay from the title screen (the attract run keeps going behind it).
func open_settings() -> SettingsMenu:
	var m := SettingsMenu.new()
	m.show_quit = true
	m.quit_requested.connect(quit_game)
	_menu = m
	add_child(m)
	return m


## Pause (Esc / pad Back during a run, or the window losing focus): the tree stops until RESUME.
func open_pause() -> PauseMenu:
	var p := PauseMenu.new()
	_menu = p
	get_tree().paused = true
	p.resumed.connect(func():
		get_tree().paused = false
		p.queue_free())
	p.restart.connect(func():
		get_tree().paused = false
		_go("run"))
	p.quit_to_title.connect(func():
		get_tree().paused = false
		_go("title"))
	p.quit_game.connect(quit_game)
	add_child(p)
	return p


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		# Switching to another app: pause the player's run instead of letting it wreck out. Coming
		# back does not resume: the player picks RESUME when ready. The app-level notification, not
		# the window one, so a fullscreen toggle cannot trip it. --no-focus-pause: filming tools.
		if is_inside_tree() and not _quitting and not _finished and not Boot.has_arg("no-focus-pause") and mp == null \
				and session.pauses_on_focus_loss(_assisted, is_instance_valid(_menu) or get_tree().paused):
			open_pause()


## QUIT GAME (title settings / pause menu) and the window's close button: unsaved settings are
## saved, then the normal shutdown (_finish) releases statics and audio before quitting.
func quit_game() -> void:
	if _quitting:
		return
	_quitting = true
	print("QUIT_GAME screen=%s" % screen)
	if is_instance_valid(_menu) and _menu is SettingsMenu:
		Settings.get_current().save()
	get_tree().paused = false
	_finish()


func _physics_process(delta: float) -> void:
	_frame += 1
	var prev_count := session.countdown_number()
	var t0 := Time.get_ticks_usec()
	if session.is_running() or recorder.tail > 0.0:
		recorder.tick(delta, player, traffic.cars)  # replay hook: read-only
	PerfProbe.span("replay_record", t0)
	session.tick(delta, player.kmh())
	if session.state == RunSession.State.COUNTDOWN and session.countdown_number() != prev_count:
		audio.on_count(session.countdown_number())
	elif _frame == 1 and session.state == RunSession.State.COUNTDOWN:
		audio.on_count(session.countdown_number())
	if session.is_running():
		scorer.tick(delta)
	t0 = Time.get_ticks_usec()
	highway.update_stream(player.position.z)
	PerfProbe.span("stream_highway", t0)
	t0 = Time.get_ticks_usec()
	hazards.update_stream(player.position.z)
	roadside.update_stream(player.position.z)
	PerfProbe.span("stream_hazards_roadside", t0)
	_stats.max_kmh = maxf(_stats.max_kmh, player.kmh())
	if _frame in _wreck_at:
		player.on_traffic_hit(140.0, 0.0)  # proof aid: a real hit through the normal crash path
	if _frame in _capture_frames:
		_snap.call_deferred(_frame)
	if _quit_after > 0 and _frame >= _quit_after:
		_finish()


func _snap(f: int) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "%s/frame_%05d.png" % [_capture_dir, f]
	img.save_png(path)
	print("CAPTURE ", path, " kmh=", int(player.kmh()), " banked=", scorer.banked_total, " combo=", scorer.combo_points)
	if f == _capture_frames.max() and _quit_after < 0:
		_finish()


## Print the run stats, release statics and quit (exit_code: probes report their verdict).
func _finish(exit_code := 0) -> void:
	if _finished:
		return
	_finished = true
	print("RUN_STATS frames=%d gaps=%d crashes=%d max_kmh=%d banked=%d best_combo=%d live=%d dist_m=%d screen=%s state=%s" % [
		_frame, _stats.gaps, _stats.crashes, int(_stats.max_kmh), scorer.banked_total, scorer.best_combo,
		scorer.combo_points, int(-player.position.z), screen, RunSession.State.keys()[session.state]])
	police.print_stats()
	if mode_runner:
		print(mode_runner.stats_line())
	police.release()  # police hook: sirens off before quit
	if NetSession.live(get_tree()):  # multiplayer hook: say goodbye so the others hear it at once
		NetSession.current(get_tree()).leave()
	GhostCar.release()
	set_physics_process(false)
	# Freeze the world too: traffic kept stepping for the frames below and a gap it reported then
	# reached the freed audio node (SCRIPT ERROR on quit).
	for n in [player, traffic, hazards, police]:
		if n:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	audio.shutdown()
	UiSfx.release()
	MusicPlayer.release()
	CarModel.release()
	PropKit.release()
	audio.queue_free()
	for i in 3:
		await get_tree().process_frame
	get_tree().quit(exit_code)

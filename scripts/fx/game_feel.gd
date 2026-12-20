# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name GameFeel extends Node
## The game-feel director: listens to the run (gaps, crashes, police) and drives the juice that
## lives in scripts/fx and the camera. Reads game state only; it never changes scoring (GapScorer
## maths untouched) or the car's physics. main.gd calls GameFeel.attach(self) once, at the end of
## _ready. Every effect has a switch in FxConfig (Settings > GAME FEEL) and a phone-cheap path.
##   near miss  world "+pts" pop-up, combo-colour edge flash, FOV kick + small shake; driven by the
##              run's juice signals (main.events near_miss), so every mode's scored pass gets it
##   checkpoint (Time Attack, main.events checkpoint) a cyan edge flash
##   big miss   (INSANE at 190+ km/h, at most every 8 s) a 0.3x slow-mo flash for ~0.5 s real time;
##              any key / pad press skips it
##   crash      debris, glass and spark burst (camera shake + punch-in live in ChaseCamera)
##   pursuit    red/blue police lights from every screen edge while a cop is within ~70 m (also
##              while BUSTED); the game's only police screen effect
##   screens    a skewed bar wipe on every screen change; title = cinematic attract camera; music
## Proof args (visual only, never score): --fx-gap-at=a,b fires the near-miss juice on the nearest
## car ahead at those physics frames, as an INSANE miss; --fx-slowmo-at=n forces the slow-mo there;
## --fx-smoke-at=n runs the tyre smoke for 1 s from there.

var main: Node
var camera: ChaseCamera
var scorer: GapScorer
var player: PlayerCar
var police: PoliceManager
var screen_fx: ScreenFx
var particles: FxParticles
var slowmos := 0                   # proof logs / tests
var slowmo_enabled := true         # multiplayer hook: off online (Engine.time_scale would bend the shared clock)
var _pending := {}                 # the pass main.events just reported (filled before TrafficManager.gap reaches us)
var _last_split := false           # GapScorer's split flag for the pass being scored right now
var events: RunEvents
var _slow_t := -1.0                # real seconds into a slow-mo (-1 = none)
var _since_slow := 999.0
var _frame := 0
var _gap_at: Array[int] = []
var _slowmo_at := -1
var _smoke_at := -1


static func attach(m: Node) -> GameFeel:
	var g := GameFeel.new()
	g.main = m
	m.add_child(g)
	return g


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # sees the pause menu, so a slow-mo never outlives it
	camera = main.get("camera")
	scorer = main.get("scorer")
	player = main.get("player")
	police = main.get("police")
	var screen := String(main.get("screen"))
	screen_fx = ScreenFx.new()
	add_child(screen_fx)
	particles = FxParticles.new()
	particles.player = player
	add_child(particles)
	add_child(ScreenWipe.new())
	if camera and screen == "title" and not LaunchArgs.has("cam"):
		camera.cinematic = true
	MusicPlayer.play_for(screen)
	if scorer:
		scorer.gap_scored.connect(_on_scored)
	bind_events(main.get("events"))
	var traffic: TrafficManager = main.get("traffic")
	if traffic:
		traffic.gap.connect(_on_gap)  # after main.gd's own handler: the score is known by now
	if player:
		player.crashed.connect(_on_crash)
	var session: RunSession = main.get("session")
	if session:
		session.state_changed.connect(func(st):
			if st == RunSession.State.RESULTS:
				end_slowmo())
	for f in String(LaunchArgs.get_value("fx-gap-at", "")).split(",", false):
		_gap_at.append(int(f))
	_slowmo_at = int(LaunchArgs.get_value("fx-slowmo-at", "-1"))
	_smoke_at = int(LaunchArgs.get_value("fx-smoke-at", "-1"))
	print("FX speed=%d particles=%d shake=%s slowmo=%s flash=%s screen=%s" % [FxConfig.speed_fx,
		FxConfig.particles, FxConfig.shake, FxConfig.slowmo, FxConfig.flash, screen])


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame in _gap_at:
		_demo_gap()
	if _frame == _slowmo_at:
		start_slowmo()
	if _frame == _smoke_at:
		particles.force_smoke_until = 1.0


## Proof aid: the near-miss juice on the nearest car ahead (no points: the scorer is not touched).
func _demo_gap() -> void:
	var traffic: TrafficManager = main.get("traffic")
	var best: TrafficCar = null
	var bd := INF
	for c in (traffic.cars if traffic else []):
		if not is_instance_valid(c):
			continue
		var d: float = absf(player.global_position.z - c.global_position.z)
		if d < bd:
			bd = d
			best = c
	if best == null:
		return
	_pending = {"points": 750, "clearance": 0.2, "split": false, "kind": "car"}
	print("FX demo gap at frame %d" % _frame)
	_on_gap(0.2, 1, false, best)


func _exit_tree() -> void:
	_reset_time()
	print("FX_STATS slowmos=%d pops=%d crash_bursts=%d smoke_frames=%d" % [slowmos, screen_fx.pops_shown,
		particles.bursts, particles.smoke_frames])


## Listen to the run's juice signals (RunEvents, owned by main.gd). Without them (an old main) the
## scorer's own signal still fills the pending pop-up.
func bind_events(ev: RunEvents) -> void:
	events = ev
	if ev == null:
		return
	ev.near_miss.connect(_on_near_miss)
	ev.checkpoint.connect(_on_checkpoint)


## GapScorer scores first (inside main._on_gap), then main.events reports the same pass.
func _on_scored(points: int, _mult: float, clearance: float, split: bool) -> void:
	_last_split = split
	if events == null:
		_pending = {"points": points, "clearance": clearance, "split": split, "kind": "car"}


func _on_near_miss(kind: String, clearance: float, points: int) -> void:
	_pending = {"points": points, "clearance": clearance, "split": _last_split, "kind": kind}
	_last_split = false


func _on_checkpoint(_index: int, _bonus_s: float) -> void:
	screen_fx.combo_flash(Hud.CYAN, 0.8)


func _on_gap(clearance: float, _side: int, _oncoming: bool, car: TrafficCar) -> void:
	if _pending.is_empty():
		return
	var p := _pending
	_pending = {}
	var kmh := player.kmh() if player else 0.0
	var co := FxConfig.gap_callout(clearance, bool(p.split))
	var col := callout_color(String(co[1]))
	if is_instance_valid(car):
		var big := clearance < 0.35 or bool(p.split) or String(p.get("kind", "car")) in ["cop", "oncoming"]
		screen_fx.world_pop(car.global_position, "+" + Hud._fmt(int(p.points)), col, big)
	screen_fx.combo_flash(flash_color(scorer.multiplier if scorer else 1.0, String(co[1])),
		lerpf(0.3, 0.7, 1.0 - clampf(clearance / 2.5, 0.0, 1.0)))
	if camera:
		camera.add_gap_feel(FxConfig.gap_shake(clearance, bool(p.split)), FxConfig.gap_fov_kick(clearance, kmh))
	if FxConfig.slowmo_wanted(clearance, kmh, _since_slow, FxConfig.slowmo):
		start_slowmo()


## Edge flash colour: the combo's heat colour once it is hot (x2+), else the call-out's colour, and
## never white (a white edge reads as fog, not as a hit).
static func flash_color(mult: float, callout_key: String) -> Color:
	if mult >= 2.0:
		return Hud.heat_color(mult)
	return Hud.CYAN if callout_key == "white" else callout_color(callout_key)


static func callout_color(key: String) -> Color:
	match key:
		"cyan":
			return Hud.CYAN
		"pink":
			return Hud.ACCENT
		"gold":
			return Hud.GOLD
	return Color.WHITE


func _on_crash(kmh: float) -> void:
	end_slowmo()
	var k := clampf(kmh / 140.0, 0.1, 1.0)
	particles.burst(k)
	screen_fx.combo_flash(Color(1.0, 0.95, 0.9), 0.5 * k)


func start_slowmo() -> void:
	if not slowmo_enabled or (main != null and main.get("mp") != null):
		return
	slowmos += 1
	_slow_t = 0.0
	_since_slow = 0.0
	screen_fx.slowmo(true)
	print("FX slowmo #%d at kmh=%d" % [slowmos, int(player.kmh()) if player else 0])


func end_slowmo() -> void:
	if _slow_t < 0.0:
		return
	_slow_t = -1.0
	screen_fx.slowmo(false)
	_reset_time()


func _reset_time() -> void:
	Engine.time_scale = 1.0
	AudioServer.playback_speed_scale = 1.0
	SpeedFx.punch = 0.0


func _input(e: InputEvent) -> void:
	# Skippable: any key or pad press ends the slow-mo at once (input is never eaten).
	if _slow_t >= 0.0 and ((e is InputEventKey and e.pressed) or (e is InputEventJoypadButton and e.pressed)):
		end_slowmo()


func _process(delta: float) -> void:
	# Real seconds: delta is scaled by Engine.time_scale (and is a fixed 1/60 s in --fixed-fps
	# movie runs, so proof clips match play).
	var real := clampf(delta / maxf(Engine.time_scale, 0.01), 0.0, 0.1)
	_since_slow += real
	if get_tree().paused:
		end_slowmo()
	elif _slow_t >= 0.0:
		_slow_t += real
		var sc := FxConfig.slowmo_scale(_slow_t)
		Engine.time_scale = sc
		AudioServer.playback_speed_scale = lerpf(0.78, 1.0, (sc - FxConfig.SLOWMO_SCALE) / (1.0 - FxConfig.SLOWMO_SCALE))
		SpeedFx.punch = 1.0 - (sc - FxConfig.SLOWMO_SCALE) / (1.0 - FxConfig.SLOWMO_SCALE)
		if _slow_t >= FxConfig.SLOWMO_HOLD_S * 0.6:
			screen_fx.slowmo(false)  # bars start leaving while time eases back
		if _slow_t >= FxConfig.SLOWMO_HOLD_S + FxConfig.SLOWMO_EASE_S:
			end_slowmo()
	_update_wash()


func _update_wash() -> void:
	screen_fx.set_wash(wash_for(police.pursuit.state if police and player else -1,
		police.nearest_m if police else INF))


## Police light strength for a pursuit state and the nearest chaser (pure): on in a chase and
## while BUSTED (the cop is on your bumper), off otherwise.
static func wash_for(state: int, nearest_m: float) -> float:
	if state != Pursuit.State.CHASE and state != Pursuit.State.BUSTED:
		return 0.0
	return FxConfig.wash_strength(nearest_m)

# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name MpRace extends Node
## One online round, live side ("same road, live ghosts"). main.gd attaches it on the "mp_run"
## screen. Every player drives the same seeded road in their own simulation (traffic and police
## stay local); rivals are GhostCars drawn from their 20 Hz states through a SnapshotBuffer.
## - Start: holds the run until the host's GO time (NetSession.host_now), then runs RunSession's
##   own 3-2-1 pinned to that clock, so GO lands together everywhere.
## - Rules: MpRules (clock per type, drag line, knockout cuts reported to the host).
## - End: reports final numbers to the host, spectates the leader until the host's results come,
##   then shows MpPodium and books rating, head-to-head and the (capped) XP on this machine.
## - Host gone mid-round: a toast, the round finishes alone, results from the last known numbers.
## Proof args: --mp-demo=N races N local bot ghosts with no network (captures, tools/perf.sh);
## --mp-exit-after=N quits after the Nth round's results (--mp-exit-delay=<s> later, default 3);
## --mp-host-quit-at=<s> (host) leaves
## mid-round. Prints MP_* lines (tools/net_smoke.sh compares them across peers).

## The START this scene was loaded for (set before the reload; survives it as a static).
static var pending := {}

const SEND_DT := 1.0 / NetProtocol.SNAP_HZ
const EMOTE_COOLDOWN := 1.2
const PASS_MSG_COOLDOWN := 1.5

var main: Node
var ns: NetSession
var cfg := {}
var type := MpRules.DEFAULT
var me := 1
var hud: MpHud
var ghosts := {}  # id -> GhostCar
var bufs := {}  # id -> SnapshotBuffer
var latest := {}  # id -> newest state
var info := {}  # id -> {name, slot, car}
var out_ids := []  # knockout cuts, in order
var finish_seen := {}  # id -> our elapsed when we saw them cross the drag line
var go_z := 0.0
var elapsed := 0.0
var started := false
var my_done := false
var final_sent := false
var my_final := {}
var finish_t := -1.0
var solo := false  # the host left: finish alone
var demo := 0
var podium: MpPodium
var spectating := 0
var _cam: Camera3D
var _send_t := 0.0
var _cuts_sent := {}
var _leader := 0
var _order: Array = []
var _emote_t := 0.0
var _pass_t := {}
var _last_tick_s := -1
var _results_done := false
var _rounds_seen := 0
var _go_local := 0.0  # demo / solo: GO on our own clock
var _demo_t := 0.0
var _host_quit_at := -1.0
var _wreck_seen := {}
var _assisted := false


static func attach(m: Node, c: Dictionary) -> MpRace:
	var r := MpRace.new()
	r.name = "MpRace"
	r.main = m
	r.cfg = c
	m.add_child(r)
	return r


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	demo = int(LaunchArgs.get_value("mp-demo", "0")) if not NetSession.live(get_tree()) else 0
	_assisted = LaunchArgs.has("autodrive")
	ns = NetSession.current(get_tree()) if NetSession.live(get_tree()) else null
	if ns:
		me = ns.my_id()
		for id in ns.room.ids():
			info[id] = {"name": ns.room.name_of(id), "slot": ns.room.slot_of(id), "car": String(ns.room.peers[id].car),
				"loadout": ns.room.peers[id].loadout}
		ns.state_rx.connect(_on_state)
		ns.eliminated.connect(_on_eliminated)
		ns.ko_won.connect(_on_ko_won)
		ns.results.connect(_on_results)
		ns.emote.connect(_on_emote)
		ns.ended.connect(_on_ended)
		ns.note.connect(func(t: String): hud.ticker(t, Color(1, 1, 1, 0.7)))
		ns.race_start.connect(_on_next_start)
		ns.send_msg.call_deferred("loaded", {})  # the host sets GO once every racer is here
		ns.phase_changed.connect(func(ph: String):
			if ph == "lobby" and not solo:
				main.call("_go", "lobby"))
		if ns.is_host():
			_host_quit_at = float(LaunchArgs.get_value("mp-host-quit-at", "-1"))
	else:
		_setup_demo()
	type = String(cfg.get("type", MpRules.DEFAULT))
	var racers: Array = cfg.get("racers", [me])
	main.session.duration_s = MpRules.duration_s(type, racers.size(), float(cfg.get("round_s", 0.0)), _ko_s())
	main.session.max_wrecks = 1 << 20  # online: a wreck wipes your combo and costs time, never ends the run
	hud = MpHud.new()
	hud.touch = TouchControls.wanted()
	main.add_child(hud)
	hud.emote_pressed.connect(send_emote)
	hud.spectate_step.connect(_step_spectate)
	hud.resume_pressed.connect(func(): hud.show_pause(false))
	hud.leave_pressed.connect(leave)
	for id in racers:
		if int(id) == me or not info.has(id):
			continue
		var g := GhostCar.make(int(id), info[id])
		main.add_child(g)
		ghosts[int(id)] = g
		bufs[int(id)] = SnapshotBuffer.new()
	main.session.state_changed.connect(_on_session_state)
	print("MP_RACE round=%d type=%s seed=%d racers=%d me=%s demo=%d" % [int(cfg.get("round", 1)), type,
		int(cfg.get("seed", 0)), racers.size(), _name(me).replace(" ", "_"), demo])
	_refresh_board()


func _ko_s() -> float:
	return float(cfg.get("ko_s", MpRules.KO_INTERVAL_S))


func _drag_m() -> float:
	return float(cfg.get("drag_m", MpRules.DRAG_M))


func _name(id: int) -> String:
	return String(info.get(id, {}).get("name", "RACER"))


func _slot(id: int) -> int:
	return int(info.get(id, {}).get("slot", 0))


## Seconds until GO on the shared clock (negative once it has passed).
func until_go() -> float:
	if ns and not solo:
		var at := float(ns.race.get("go_at", -1.0))
		return at - ns.host_now() if at >= 0.0 else INF  # not set yet: the host waits for everyone to load
	return _go_local - Time.get_ticks_usec() / 1_000_000.0


# --- the run -------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var session: RunSession = main.session
	if not started:
		var u := until_go()
		if session.state == RunSession.State.ATTRACT and u <= session.countdown_s:
			session.start(true)
		if session.state == RunSession.State.COUNTDOWN:
			session.countdown_left = maxf(u, 0.0001)
		var head := "ROUND %d / %d  ·  %s" % [int(cfg.get("round", 1)), int(cfg.get("rounds", 1)), String(MpRules.def(type).name)]
		hud.set_banner(head + ("  ·  WAITING FOR EVERYONE TO LOAD" if is_inf(u) else "  ·  GRID"), Color.WHITE)
	elif session.is_running():
		elapsed += delta
		_rules_tick()
	if demo > 0:
		_demo_tick(delta)
	if _host_quit_at > 0.0 and started and elapsed >= _host_quit_at:
		_host_quit_at = -1.0
		print("MP_HOST_QUIT at=%.1f" % elapsed)
		main.call("_finish")
		return
	_send_t -= delta
	if _send_t <= 0.0:
		_send_t += SEND_DT
		if _send_t < 0.0:
			_send_t = SEND_DT
		_send_state()


func _on_session_state(st: RunSession.State) -> void:
	if st == RunSession.State.RUNNING and not started:
		started = true
		go_z = main.player.position.z
		elapsed = 0.0
		hud.set_banner("")
		print("MP_GO host_err_ms=%.1f" % (-until_go() * 1000.0))


func _rules_tick() -> void:
	var session: RunSession = main.session
	var scorer: GapScorer = main.scorer
	match type:
		"drag":
			hud.set_drag(session.distance_m, _drag_m())
			if session.distance_m >= _drag_m() and finish_t < 0.0:
				finish_t = elapsed
				print("MP_FINISH t=%.2f" % finish_t)
				hud.stinger("FINISHED", "%.2f S" % finish_t, NetRoom.slot_color(_slot(me)))
				session.finish("finish")
		"knockout":
			var i := MpRules.cut_index(elapsed, _ko_s())
			if i >= 1 and not _cuts_sent.has(i) and not out_ids.has(me):
				_cuts_sent[i] = true
				if ns and not solo:
					ns.send_msg("check", {"i": i, "score": scorer.banked_total})
				elif demo > 0:
					_demo_cut(i)
	# Final 10 s tension (score races): edge pulse and a tick each second.
	var left := session.time_left
	var hot := type == "duel" and left <= 10.0
	if type == "knockout":
		var to_cut := MpRules.next_cut_in(elapsed, _ko_s())
		hot = to_cut <= 5.0 and _order.size() > 1 and _order.back() == me
	hud.final_pulse(hot)
	if hot:
		var s := int(ceil(left if type == "duel" else MpRules.next_cut_in(elapsed, _ko_s())))
		if s != _last_tick_s:
			_last_tick_s = s
			UiSfx.play("ui_tick", -8.0)
			if type == "duel" and s == 10:
				hud.stinger("FINAL 10", _lead_line(), Color(1.0, 0.22, 0.28), 0.9)


func _lead_line() -> String:
	if _order.is_empty():
		return ""
	return "YOU'RE IN FRONT · HOLD IT" if _order[0] == me else "%s LEADS · GO GET IT" % _name(_order[0])


func _send_state() -> void:
	var p: PlayerCar = main.player
	var session: RunSession = main.session
	var flags := 0
	if session.is_running():
		flags |= NetProtocol.F_RUNNING
	if my_done:
		flags |= NetProtocol.F_DONE
	if out_ids.has(me):
		flags |= NetProtocol.F_OUT
	if finish_t >= 0.0:
		flags |= NetProtocol.F_FINISHED
	if main.police and main.police.pursuit.is_chasing():
		flags |= NetProtocol.F_CHASED
	var arr := NetProtocol.pack_state(Time.get_ticks_usec() / 1_000_000.0, progress(), p.position.x, p.yaw, p.speed,
		main.scorer.banked_total, main.scorer.combo_points, session.wrecks, flags, session.max_kmh)
	if ns and not solo:
		ns.send_state(arr)


## Metres driven since GO (what ghosts and the drag compare); 0 before GO.
func progress() -> float:
	if not started:
		return 0.0
	return go_z - main.player.position.z


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec() / 1_000_000.0
	var pz: float = main.player.position.z
	for id in ghosts:
		var g: GhostCar = ghosts[id]
		var s: Dictionary = (bufs[id] as SnapshotBuffer).sample(now, delta)
		if s.is_empty():
			g.visible = false
			continue
		g.visible = not out_ids.has(id)
		var st: Dictionary = latest.get(id, {})
		var z := pz
		if started and int(st.get("flags", 0)) & (NetProtocol.F_RUNNING | NetProtocol.F_DONE):
			z = go_z - float(s.progress)
		else:  # on the grid: beside us, in their colour's lane and row
			z = pz + 9.0 * float(_slot(id) / RoadSpec.LANES)
		var x := float(s.x) if started else RoadSpec.lane_x(_slot(id) % RoadSpec.LANES)
		g.drive(x, z, float(s.yaw), float(s.speed), delta)
	_update_order()
	_update_spectate(delta)


# --- standings -------------------------------------------------------------------------------------

func _entries() -> Array:
	var rows := []
	var racers: Array = cfg.get("racers", [me])
	for id in racers:
		var e := {"id": int(id), "score": 0, "progress": 0.0, "out": out_ids.has(int(id)), "finish_t": -1.0,
			"done": false}
		if int(id) == me:
			e.score = main.scorer.banked_total
			e.progress = progress()
			e.finish_t = finish_t
			e.done = my_done
		else:
			var st: Dictionary = latest.get(int(id), {})
			e.score = int(st.get("score", 0))
			e.progress = float(st.get("progress", 0.0))
			e.finish_t = float(finish_seen.get(int(id), -1.0))
			e.done = int(st.get("flags", 0)) & NetProtocol.F_DONE != 0
		rows.append(e)
	return rows


func _update_order() -> void:
	var entries := _entries()
	var order := MpRules.live_order(type, entries, out_ids)
	if order.is_empty():
		return
	var prev := _order
	_order = order
	var by_id := {}
	for e in entries:
		by_id[e.id] = e
	# ticker: lead changes and passes involving me (rate-limited per pair)
	if started and not prev.is_empty():
		if order[0] != _leader and _leader != 0 and not by_id[order[0]].out:
			if order[0] == me:
				hud.stinger("YOU TOOK THE LEAD", "", GOLD_LEAD, 0.8)
				UiSfx.play("unlock", -8.0)
			else:
				hud.ticker("%s TOOK THE LEAD" % _name(order[0]), NetRoom.slot_color(_slot(order[0])))
		var was := prev.find(me)
		var now_i := order.find(me)
		if was >= 0 and now_i >= 0 and now_i != was and not my_done:
			var other: int = order[now_i + 1] if now_i < was and now_i + 1 < order.size() else (order[now_i - 1] if now_i > was and now_i > 0 else 0)
			var t := Time.get_ticks_msec() / 1000.0
			if other != 0 and t - float(_pass_t.get(other, -99.0)) > PASS_MSG_COOLDOWN:
				_pass_t[other] = t
				if now_i < was:
					hud.ticker("YOU PASSED %s" % _name(other), Color(0.55, 1.0, 0.2))
				else:
					hud.ticker("%s PASSED YOU" % _name(other), Color(1.0, 0.24, 0.52))
	_leader = order[0]
	# HUD place + gaps
	var i := order.find(me)
	var metric_dist := String(MpRules.def(type).metric) == "distance"
	var mine: Dictionary = by_id.get(me, {})
	var ahead := ""
	var behind := ""
	if i > 0:
		var a: Dictionary = by_id[order[i - 1]]
		var d := (float(a.progress) - float(mine.progress)) if metric_dist else float(int(a.score) - int(mine.score))
		ahead = "▲ %s  %s" % [MpRules.gap_text(type, d).substr(1), _name(order[i - 1])]
	if i >= 0 and i + 1 < order.size() and not by_id[order[i + 1]].out:
		var b: Dictionary = by_id[order[i + 1]]
		var d2 := (float(mine.progress) - float(b.progress)) if metric_dist else float(int(mine.score) - int(b.score))
		behind = "▼ %s  %s" % [MpRules.gap_text(type, d2).substr(1), _name(order[i + 1])]
	hud.set_position(i + 1, order.size(), ahead, behind)
	if type == "knockout" and started and not my_done:
		hud.set_cut(MpRules.next_cut_in(elapsed, _ko_s()), order.size() > 1 and order.back() == me)
	else:
		hud.set_cut(-1.0, false)
	for k in order.size():
		var g: GhostCar = ghosts.get(order[k])
		if g:
			g.set_place(k + 1)
	_refresh_board(order, by_id)


const GOLD_LEAD := Color(1.0, 0.82, 0.35)


func _refresh_board(order: Array = [], by_id: Dictionary = {}) -> void:
	if order.is_empty():
		return
	var rows := []
	var metric_dist := String(MpRules.def(type).metric) == "distance"
	for id in order:
		var e: Dictionary = by_id[id]
		var v := "%.2f KM" % (maxf(0.0, float(e.progress)) / 1000.0) if metric_dist else Hud._fmt(int(e.score))
		if metric_dist and float(e.finish_t) >= 0.0:
			v = "FIN"
		rows.append({"id": id, "name": _name(id), "slot": _slot(id), "value": v, "me": id == me, "out": bool(e.out),
			"done": bool(e.done)})
	hud.set_board(rows)


# --- network events --------------------------------------------------------------------------------

func _on_state(id: int, st: Dictionary) -> void:
	if not bufs.has(id):
		return
	var prev: Dictionary = latest.get(id, {})
	(bufs[id] as SnapshotBuffer).push(st, Time.get_ticks_usec() / 1_000_000.0)
	latest[id] = st
	if started:
		if int(st.wrecks) > int(_wreck_seen.get(id, 0)):
			hud.ticker("%s WRECKED" % _name(id), Color(1, 1, 1, 0.8))
		if int(st.flags) & NetProtocol.F_FINISHED and not finish_seen.has(id):
			finish_seen[id] = elapsed
			hud.ticker("%s CROSSED THE LINE" % _name(id), NetRoom.slot_color(_slot(id)))
		if int(st.flags) & NetProtocol.F_CHASED and not (int(prev.get("flags", 0)) & NetProtocol.F_CHASED):
			hud.ticker("COPS ON %s" % _name(id), Color(0.3, 0.6, 1.0))
	_wreck_seen[id] = int(st.wrecks)


func _on_eliminated(id: int, cut: int) -> void:
	if out_ids.has(id):
		return
	out_ids.append(id)
	if ghosts.has(id):
		(ghosts[id] as GhostCar).set_out(true)
	if id == me:
		hud.stinger("ELIMINATED", "CUT %d  ·  LOWEST BANKED SCORE" % cut, Color(1.0, 0.22, 0.28), 2.0)
		UiSfx.play("ui_deny", -2.0)
		if main.session.is_running():
			main.session.finish("eliminated")
	else:
		hud.stinger("%s IS OUT" % _name(id), "CUT %d" % cut, NetRoom.slot_color(_slot(id)), 1.0)
		hud.ticker("%s ELIMINATED" % _name(id), Color(1.0, 0.22, 0.28))


func _on_ko_won(id: int) -> void:
	if id == me and main.session.is_running():
		hud.stinger("LAST ONE DRIVING", "YOU WIN THE KNOCKOUT", GOLD_LEAD, 2.0)
		main.session.finish("won")


func _on_emote(id: int, index: int) -> void:
	var text: String = NetProtocol.EMOTES[index]
	if ghosts.has(id):
		(ghosts[id] as GhostCar).show_emote(text)
	hud.ticker("%s: %s" % ["YOU" if id == me else _name(id), text], NetRoom.slot_color(_slot(id)))


func send_emote(index: int) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	if t - _emote_t < EMOTE_COOLDOWN or index < 0 or index >= NetProtocol.EMOTES.size():
		return
	_emote_t = t
	if ns and not solo:
		ns.send_emote(index)
	else:
		_on_emote(me, index)


func _on_ended(reason: String) -> void:
	if _results_done and podium:
		podium.host_gone(reason)
		return
	var u := until_go()
	solo = true
	_go_local = Time.get_ticks_usec() / 1_000_000.0 + (u if not is_inf(u) else 3.5)
	print("MP_HOST_LEFT %s" % reason)
	hud.stinger("HOST LEFT", "FINISHING THE ROUND SOLO", Color(1.0, 0.55, 0.15), 1.8)
	hud.ticker(reason, Color(1.0, 0.55, 0.15))
	if my_done:
		_solo_results()


## main.gd: our run ended (time, finished, busted, cut, won). Report, then watch.
func on_run_over() -> void:
	if my_done:
		return
	my_done = true
	var scorer: GapScorer = main.scorer
	var session: RunSession = main.session
	if scorer.combo_count > 0:
		scorer.tick(scorer.combo_time_left + 0.01)  # time up: whatever is still live banks
	my_final = {"score": scorer.banked_total, "best_combo": scorer.best_combo, "top_kmh": session.max_kmh,
		"wrecks": session.wrecks, "dist": session.distance_m, "finish_t": finish_t, "reason": session.end_reason}
	print("MP_FINAL score=%d best_combo=%d top_kmh=%d wrecks=%d dist=%d finish_t=%.2f reason=%s" % [
		my_final.score, my_final.best_combo, int(my_final.top_kmh), my_final.wrecks, int(my_final.dist),
		finish_t, my_final.reason])
	main.player.autopilot = Autopilot.new(main.traffic)
	main.hud.visible = false
	hud.final_pulse(false)
	if ns and not solo:
		final_sent = true
		ns.send_msg("final", my_final)
		hud.set_banner("WAITING FOR RIVALS", Color(1, 1, 1, 0.85))
	elif demo > 0:
		_after(2.5, _demo_results)  # let the stinger (ELIMINATED, FINISHED) land first
	else:
		_solo_results()


func _on_results(data: Dictionary) -> void:
	if _results_done:
		return
	if not my_done and main.session.is_running():
		main.session.finish("time")  # the host ranked without us (deadline): stop here
	_results_done = true
	_show_podium(data)


func _solo_results() -> void:
	if _results_done:
		return
	var finals := {me: my_final}
	for id in latest:
		var st: Dictionary = latest[id]
		finals[id] = {"score": int(st.score), "best_combo": 0, "top_kmh": float(st.top_kmh), "wrecks": int(st.wrecks),
			"dist": maxf(0.0, float(st.progress)), "finish_t": float(finish_seen.get(id, -1.0)), "reason": "left"}
	var racers: Array = cfg.get("racers", [me])
	var rows := MpRules.rank(type, finals, racers, out_ids)
	var names := {}
	for id in racers:
		names[int(id)] = _name(int(id))
	var series := {}
	MpRules.add_round(series, rows)
	_results_done = true
	_show_podium({"round": int(cfg.get("round", 1)), "rounds": int(cfg.get("round", 1)), "type": type, "rows": rows,
		"names": names, "series": series, "ratings": {}, "last": true, "auto_s": -1.0, "solo": true})


func _show_podium(data: Dictionary) -> void:
	_rounds_seen += 1
	print(MpRules.result_line(int(data.round), String(data.type), data.rows, data.names))
	var sp := []
	for id in MpRules.series_order(data.series):
		sp.append("%s:%d" % [String(data.names.get(id, "?")).replace(" ", "_"), int(data.series[id].points)])
	print("MP_SERIES round=%d/%d standings=%s" % [int(data.round), int(data.rounds), ",".join(sp)])
	var booked := _book(data)
	hud.set_banner("")
	hud.final_pulse(false)
	hud.visible = false
	podium = MpPodium.new()
	podium.data = data
	podium.me = me
	podium.info = info
	podium.booked = booked
	podium.ns = ns if not solo else null
	podium.leave_requested.connect(leave)
	podium.lobby_requested.connect(func():
		if ns and ns.is_host():
			ns.to_lobby())
	main.add_child(podium)
	if LaunchArgs.has("capture") and LaunchArgs.has("mp-podium-snap"):  # proof shot of the podium
		_after(float(LaunchArgs.get_value("mp-podium-snap", "2.5")), func(): main.call("_snap", 90000 + _rounds_seen))
	var exit_after := int(LaunchArgs.get_value("mp-exit-after", "0"))
	if exit_after > 0 and (int(data.round) >= exit_after or bool(data.get("solo", false))):
		_after(float(LaunchArgs.get_value("mp-exit-delay", "3")), func(): main.call("_finish"))
	elif LaunchArgs.has("mp-autoready") and ns and not solo:
		_after(1.0, func(): podium.set_ready(true))


## Rating, head-to-head, round/win counts and the run's XP + placing bonus, on this machine.
func _book(data: Dictionary) -> Dictionary:
	var rows: Array = data.rows
	var places := {}
	var mine := {}
	for r in rows:
		places[int(r.id)] = int(r.place)
		if int(r.id) == me:
			mine = r
	var store := MpStore.get_current()
	var old_rating := store.rating
	var ratings: Dictionary = (data.ratings as Dictionary).duplicate()
	ratings[me] = store.rating
	var out := {"rating_before": old_rating, "rating_after": old_rating, "h2h": {}, "xp": 0, "bonus": 0, "place": 0}
	if mine.is_empty():
		return out
	out.place = int(mine.place)
	if rows.size() >= 2:
		store.rating = MpRating.update(me, ratings, places)
	MpRating.record_h2h(store.h2h, me, places, data.names)
	store.rounds += 1
	store.wins += 1 if int(mine.place) == 1 else 0
	for r in rows:
		if int(r.id) != me:
			var n := String(data.names.get(int(r.id), ""))
			out.h2h[n] = store.h2h.get(n, [0, 0])
	var today := DailyChallenge.today_key()
	var bonus := MpRating.capped_bonus(MpRating.place_bonus(int(mine.place), rows.size()), store.bonus_used,
		store.bonus_day, today)
	if store.bonus_day != today:
		store.bonus_day = today
		store.bonus_used = 0
	store.bonus_used += bonus
	var session: RunSession = main.session
	var stats := {"score": main.scorer.banked_total, "gaps": session.gaps, "distance_m": session.distance_m,
		"best_combo": main.scorer.best_combo, "wrecks": session.wrecks, "reason": session.end_reason,
		"max_kmh": session.max_kmh}
	var reward := RunReward.compute(stats)
	reward.xp = int(reward.xp) + bonus
	reward.credits = int(reward.credits) + int(round(bonus * RunReward.CREDIT_RATE / 5.0)) * 5
	if bonus > 0:
		(reward.breakdown as Array).append(["PLACING P%d" % int(mine.place), bonus])
	var prof := ProfileStore.get_current() if not _assisted else ProfileStore.load_from(ProfileStore.file)
	var outcome := prof.apply_run(reward, stats)
	var saved := false
	if not _assisted:
		saved = ProfileStore.save_current() == OK and MpStore.save_current() == OK
	out.rating_after = store.rating
	if ns and not solo and ns.active():  # the room shows (and the next round's Elo uses) the new rating
		var inf := ns.my_info.duplicate()
		inf.rating = store.rating
		ns.update_info(inf)
	out.xp = int(outcome.xp_gained)
	out.credits = int(outcome.credits_gained)
	out.bonus = bonus
	out.level_before = int(outcome.level_before)
	out.level_after = int(outcome.level_after)
	print("MP_BOOK place=%d rating=%d->%d xp=+%d bonus=%d saved=%s" % [out.place, old_rating, store.rating, out.xp,
		bonus, saved])
	return out


func _on_next_start(c: Dictionary) -> void:
	if not c.get("racers", []).has(me):
		return
	MpRace.pending = c
	main.call("_go", "mp_run")


func leave() -> void:
	if ns:
		ns.leave()
	main.call("_go", "title")


## Esc / pad Back / the touch pause button during an online round.
func toggle_pause() -> void:
	hud.show_pause(not hud.pause_open())


func handle_input(e: InputEvent) -> bool:
	if podium and is_instance_valid(podium):
		return false  # the podium owns its input
	if e.is_action_pressed("pause"):
		toggle_pause()
		return true
	if hud.pause_open():
		return false
	var key := e as InputEventKey
	var pad := e as InputEventJoypadButton
	if key and key.pressed and not key.echo and key.physical_keycode >= KEY_1 and key.physical_keycode <= KEY_4:
		send_emote(key.physical_keycode - KEY_1)
		return true
	if pad and pad.pressed:
		var map := {JOY_BUTTON_DPAD_UP: 0, JOY_BUTTON_DPAD_RIGHT: 1, JOY_BUTTON_DPAD_DOWN: 2, JOY_BUTTON_DPAD_LEFT: 3}
		if map.has(pad.button_index) and not _cam:
			send_emote(int(map[pad.button_index]))
			return true
	if _cam and ((key and key.pressed and key.physical_keycode in [KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT]) or
			(pad and pad.pressed and pad.button_index in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT])):
		var left: bool = (key and key.physical_keycode in [KEY_A, KEY_LEFT]) or (pad and pad.button_index == JOY_BUTTON_DPAD_LEFT)
		_step_spectate(-1 if left else 1)
		return true
	return false


# --- spectating ------------------------------------------------------------------------------------

func _watchable() -> Array:
	var out := []
	for id in _order:
		if id != me and ghosts.has(id) and not out_ids.has(id):
			out.append(id)
	return out


func _update_spectate(delta: float) -> void:
	var want := my_done and not _results_done and not _watchable().is_empty()
	if want and _cam == null:
		_cam = Camera3D.new()
		_cam.fov = 70.0
		main.add_child(_cam)
		_cam.global_position = main.player.global_position + Vector3(0, 3, 8)
		_cam.make_current()
		spectating = int(_watchable()[0])
		hud.set_spectating(true)
	elif not want and _cam != null:
		if _cam.is_current():
			main.camera.make_current()
		_cam.queue_free()
		_cam = null
		hud.set_spectating(false)
		return
	if _cam == null:
		return
	var w := _watchable()
	if not w.has(spectating):
		spectating = int(w[0])
	var g: GhostCar = ghosts[spectating]
	var target := g.global_position + Vector3(0, 3.0, 8.5)
	_cam.global_position = _cam.global_position.lerp(target, clampf(delta * 6.0, 0.0, 1.0)) if _cam.global_position.distance_to(target) < 60.0 else target
	_cam.look_at(g.global_position + Vector3(0, 1.0, -10.0), Vector3.UP)
	hud.set_banner("SPECTATING  P%d  %s   ·   LEFT / RIGHT TO SWITCH" % [_order.find(spectating) + 1, _name(spectating)],
		NetRoom.slot_color(_slot(spectating)))


func _step_spectate(dir: int) -> void:
	var w := _watchable()
	if w.is_empty():
		return
	spectating = int(w[posmod(w.find(spectating) + dir, w.size())])
	UiSfx.play("ui_move")


func _after(seconds: float, cb: Callable) -> void:
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = seconds
	t.process_mode = Node.PROCESS_MODE_ALWAYS
	t.timeout.connect(cb)
	add_child(t)
	t.start()


# --- offline demo (--mp-demo=N): bot rivals, no network --------------------------------------------

const DEMO_NAMES := ["SNIPZ", "RATSKN", "NOVA", "KOJI", "TEEJ", "BLITZ", "MIRA"]


func _setup_demo() -> void:
	var n := clampi(demo if demo > 0 else 0, 0, 7)
	me = 1
	info[1] = {"name": MpStore.get_current().race_name(), "slot": 0, "car": CarCatalog.current_id(),
		"loadout": ProfileStore.get_current().loadout(CarCatalog.current_id())}
	var racers := [1]
	var cars := CarCatalog.ids()
	for i in n:
		var id := i + 2
		racers.append(id)
		info[id] = {"name": DEMO_NAMES[i], "slot": i + 1, "car": cars[(i + 1) % cars.size()], "loadout": {}}
	_go_local = Time.get_ticks_usec() / 1_000_000.0 + float(LaunchArgs.get_value("mp-demo-lead", "4.0"))
	var t := String(LaunchArgs.get_value("mp-type", MpRules.DEFAULT))
	cfg = {"type": t if MpRules.has(t) else MpRules.DEFAULT, "round": 1, "rounds": 3, "racers": racers,
		"seed": int(main.round_seed), "round_s": float(LaunchArgs.get_value("mp-round-s", "0")),
		"ko_s": float(LaunchArgs.get_value("mp-ko-s", str(MpRules.KO_INTERVAL_S))),
		"drag_m": float(LaunchArgs.get_value("mp-drag-m", str(MpRules.DRAG_M)))}


## Bots: they shadow the player's road position with their own pace and lane weave, and score
## at their own rate, so the HUD, ghosts and cuts have something real to show.
func _demo_tick(delta: float) -> void:
	_demo_t += delta
	if fposmod(_demo_t, SEND_DT) > delta:
		return
	var now := Time.get_ticks_usec() / 1_000_000.0
	var mine := progress()
	for id in ghosts:
		var k := float(id)
		var pace := 1.0 + 0.04 * sin(k * 1.7) - 0.02 * k / 4.0
		var p := mine * pace + 18.0 * sin(_demo_t * 0.23 + k) + (k - 4.0) * 6.0 if started else 0.0
		var lane := RoadSpec.lane_x(int(k) % RoadSpec.LANES) + 1.4 * sin(_demo_t * 0.9 + k * 2.0)
		var score := int(maxf(0.0, elapsed * (95.0 + 30.0 * sin(k)) + 400.0 * sin(_demo_t * 0.3 + k))) if started else 0
		var flags := NetProtocol.F_RUNNING if started else 0
		if out_ids.has(id):
			flags |= NetProtocol.F_OUT
		var st := NetProtocol.unpack_state(NetProtocol.pack_state(now, p, clampf(lane, -30.0, 30.0), 0.02 * sin(_demo_t + k),
			main.player.speed * pace, score, 0, 0, flags, 250.0))
		_on_state(int(id), st)


func _demo_cut(i: int) -> void:
	var scores := {me: main.scorer.banked_total}
	var alive := []
	for id in cfg.racers:
		if not out_ids.has(int(id)):
			alive.append(int(id))
			if int(id) != me:
				scores[int(id)] = int(latest.get(int(id), {}).get("score", 0))
	var pick := MpRules.knockout_pick(scores, alive)
	if LaunchArgs.has("mp-demo-cut-me"):
		pick = me
	if pick > 0:
		_on_eliminated(pick, i)
		if alive.size() - 1 == 1:
			for id in alive:
				if id != pick:
					_on_ko_won(id)


func _demo_results() -> void:
	var finals := {me: my_final}
	for id in ghosts:
		var st: Dictionary = latest.get(id, {})
		finals[id] = {"score": int(st.get("score", 0)), "best_combo": int(st.get("score", 0)) / 6,
			"top_kmh": 240.0 + id * 4.0, "wrecks": id % 3, "dist": float(st.get("progress", 0.0)),
			"finish_t": -1.0, "reason": "time"}
	var rows := MpRules.rank(type, finals, cfg.racers, out_ids)
	var names := {}
	for id in cfg.racers:
		names[int(id)] = _name(int(id))
	var series := {}
	MpRules.add_round(series, rows)
	for r in rows:  # a series a round in: make the standings look lived-in
		series[r.id].points = int(series[r.id].points) + MpRules.points_for(posmod(int(r.place) + int(r.id), rows.size()) + 1)
	var ratings := {}
	for id in cfg.racers:
		ratings[int(id)] = 1000 + int(id) * 37
	_results_done = true
	_show_podium({"round": 1, "rounds": 3, "type": type, "rows": rows, "names": names, "series": series,
		"ratings": ratings, "last": false, "auto_s": 25.0})

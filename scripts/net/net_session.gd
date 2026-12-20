# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name NetSession extends Node
## The multiplayer session: one node at /root/NetSession. It outlives scene reloads (every screen
## change in SendIt reloads the scene), so the lobby can open it and the race and podium use it;
## every peer has it at the same path, which RPCs need. Adapted from the Smoke Room Casino.
##
## Godot high-level multiplayer over ENetMultiplayerPeer (UDP), host-authoritative:
## - a client says hello (name, car, paint, rating, version); the host checks the version, cleans
##   it, adds it to the NetRoom and sends the room to everyone;
## - the host picks the race type and rounds, and starts a round when everyone is ready: START
##   carries the seed and the GO time on the host's clock (clients learn the host's clock from
##   ping/pong, so 3-2-1-GO lands within a frame or two everywhere);
## - while racing, each player's state goes to everyone 20x/s (unreliable ordered, channel 1);
##   knockout scores at each cut, final numbers and emotes go to the host (reliable), which cuts,
##   ranks (MpRules.rank) and sends the same rows to everyone.
## Host leaves -> clients get `ended` and finish the round alone. A client that drops is DNF.
## Nothing is trusted: everything that arrives goes through NetProtocol first.

signal room_changed
signal started  # hosting, or the host took our hello
signal ended(reason: String)
signal race_start(cfg: Dictionary)
signal state_rx(peer_id: int, st: Dictionary)
signal eliminated(peer_id: int, cut: int)
signal ko_won(peer_id: int)
signal results(data: Dictionary)
signal emote(peer_id: int, index: int)
signal phase_changed(phase: String)
signal note(text: String)  # joins and leaves, for the toast line
signal go_set(at: float)  # the host's clock time of GO, once every racer has loaded

const PATH := "/root/NetSession"
const DIAL_SECS := 10.0
const GO_LEAD_S := 3.6  # everyone loaded -> GO: the 3-2-1 plus a little for the message to land
const LOAD_WAIT_S := 15.0  # GO goes ahead without a racer whose game hasn't loaded the round by then
const KO_WAIT_S := 3.0  # host waits this long for every knockout score at a cut
const PODIUM_AUTO_S := 25.0  # between rounds of a series the next one starts by itself

var room := NetRoom.new()
var settings := {"type": MpRules.DEFAULT, "rounds": 1}
var phase := "lobby"  # lobby | racing | podium
var round_no := 0  # rounds played in this series
var series := {}  # id -> {points, wins, rounds}
var race := {}  # the START of the round being raced (clean)
var last_results := {}
var my_info := {}
var states_rx := 0
var peers_max := 0
var rtt_ms := 0.0
var debug := {}  # proof overrides the host sends with START: round_s, ko_s, drag_m
var podium_left := -1.0  # host: seconds until the next series round starts by itself
var host_left := false  # we were a client and the host went away (MpRace finishes alone)
var _active := false
var _hosting := false
var _dial := {}
var _clock_offset := 0.0  # host clock - our clock
var _best_rtt := INF
var _ping_t := 0.0
var _pings := 0
var _ping_stats_t := 0.0
var _emote_times := {}
# host round bookkeeping
var _finals := {}
var _checks := {}  # cut index -> {id: score}
var _check_t0 := {}  # cut index -> host time the first score came in
var _out := []  # knockout cut order (and drops)
var _cuts_done := {}
var _deadline := 0.0
var _race_names := {}
var _loaded := {}  # host: racers whose race scene is up (GO waits for them, LOAD_WAIT_S at most)
var _start_t := 0.0
var _welcomed := false  # client: the host's room has us in it
var _hello_t := -1.0  # client: when we last said hello (said again until welcomed)


static var _instance: NetSession


## The session node, made on first use. It joins /root at the end of this frame (screens ask for
## it from _ready, while the root is still busy adding the scene), so use it from deferred calls.
static func ensure(tree: SceneTree) -> NetSession:
	var n := current(tree)
	if n != null:
		return n
	var s := NetSession.new()
	s.name = "NetSession"
	_instance = s
	tree.root.add_child.call_deferred(s)
	return s


static func current(tree: SceneTree) -> NetSession:
	if tree == null:
		return null
	var n := tree.root.get_node_or_null(PATH) as NetSession
	if n == null and is_instance_valid(_instance):
		return _instance
	return n


## True when a room is open or joined (the race screens check this before using the session).
static func live(tree: SceneTree) -> bool:
	var s := current(tree)
	return s != null and s.active()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The host relays states itself (to peers whose link is still up): the engine's relay logs an
	# error when it forwards to a peer that is disconnecting at that moment.
	(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connect_failed)
	multiplayer.server_disconnected.connect(_on_server_gone)


func active() -> bool:
	return _active


func is_host() -> bool:
	return _active and _hosting


func joined() -> bool:
	return _active and room.has(my_id())


func my_id() -> int:
	return multiplayer.get_unique_id() if _active and multiplayer.multiplayer_peer != null else 1


func now() -> float:
	return Time.get_ticks_usec() / 1_000_000.0


## The host's clock as best we know it (ping/pong; the host's own is exact).
func host_now() -> float:
	return now() + (_clock_offset if not _hosting else 0.0)


static func game_version() -> String:
	return String(LaunchArgs.get_value("mp-fake-version", AppInfo.version()))


## Opens the room on `port`. "" on success, else what went wrong (for a toast).
func host(port: int, info: Dictionary) -> String:
	leave()
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip("0.0.0.0")  # every IPv4 interface: LAN, Tailscale, a playit.gg agent on this machine
	var err := peer.create_server(port, NetProtocol.MAX_PLAYERS - 1)
	if err != OK:
		return "Couldn't open port %d (%s). Is another game already hosting on it?" % [port, error_string(err)]
	peer.get_host().compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = peer
	_active = true
	_hosting = true
	host_left = false
	my_info = NetProtocol.clean_peer_info(info, 1)
	my_info.version = game_version()
	room.peers.clear()
	room.add(1, my_info)
	phase = "lobby"
	round_no = 0
	series.clear()
	peers_max = 1
	print("NET: hosting on 0.0.0.0:%d (UDP) as %s, version %s" % [port, room.name_of(1), my_info.version])
	started.emit()
	_broadcast_room()
	return ""


## Dials `address` (host:port; the host may be a name like something.gl.at.ply.gg). "" if the
## attempt started; the result comes as `started`, or `ended` with a reason.
func join(address: String, info: Dictionary) -> String:
	leave()
	var a := NetProtocol.parse_address(address)
	if not a.ok:
		return a.error
	_active = true
	_hosting = false
	host_left = false
	my_info = NetProtocol.clean_peer_info(info, 0)
	my_info.proto = NetProtocol.PROTOCOL
	my_info.version = game_version()
	room.peers.clear()
	_dial = {"host": a.host, "port": a.port, "address": address.strip_edges(), "t0": now(),
		"resolve_id": -1, "family": IP.TYPE_IPV4}
	if (a.host as String).is_valid_ip_address():
		return _dial_ip(a.host)
	_dial.resolve_id = IP.resolve_hostname_queue_item(a.host, IP.TYPE_IPV4)
	print("NET: resolving %s" % a.host)
	return ""


func _dial_ip(ip: String) -> String:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, int(_dial.port))
	if err != OK:
		var msg := "Couldn't dial %s (%s)." % [_dial.address, error_string(err)]
		_dial = {}
		_active = false
		return msg
	peer.get_host().compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = peer
	print("NET: joining %s -> %s:%d" % [_dial.address, ip, _dial.port])
	return ""


func leave() -> void:
	if not _dial.is_empty() and int(_dial.resolve_id) >= 0:
		IP.erase_resolve_item(int(_dial.resolve_id))
	_dial = {}
	if not _active:
		return
	_active = false
	_hosting = false
	var p := multiplayer.multiplayer_peer
	if p != null and not p is OfflineMultiplayerPeer:
		p.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	room.peers.clear()
	phase = "lobby"
	_welcomed = false
	_hello_t = -1.0
	_best_rtt = INF
	_clock_offset = 0.0
	room_changed.emit()


func _end(reason: String) -> void:
	var was := _active
	leave()
	if was:
		print("NET: session ended: ", reason)
		print("MP_ENDED ", reason)
		ended.emit(reason)


func _process(delta: float) -> void:
	if not _dial.is_empty():
		_process_dial()
	if not _active:
		return
	var t := now()
	if not _hosting and not _welcomed and _hello_t > 0.0 and t - _hello_t > 2.0:
		_hello_t = t  # no room from the host yet: say hello again (the host takes it as an update)
		print("NET: hello again")
		_rpc_hello.rpc_id(1, my_info)
	if not _hosting and room.has(my_id()) and t - _ping_t > (0.25 if _pings < 12 else 1.0):
		_ping_t = t
		_pings += 1
		_rpc_ping.rpc_id(1, t)
	if _hosting:
		if t - _ping_stats_t > 2.0:
			_ping_stats_t = t
			_measure_pings()
		_host_tick(delta)


func _process_dial() -> void:
	if room.has(multiplayer.get_unique_id()) and not _hosting and _active:
		_dial = {}  # the host welcomed us
		return
	var rid := int(_dial.resolve_id)
	if rid >= 0:
		var st := IP.get_resolve_item_status(rid)
		if st == IP.RESOLVER_STATUS_DONE or st == IP.RESOLVER_STATUS_ERROR:
			var ip := IP.get_resolve_item_address(rid) if st == IP.RESOLVER_STATUS_DONE else ""
			IP.erase_resolve_item(rid)
			_dial.resolve_id = -1
			if ip == "" and int(_dial.family) == IP.TYPE_IPV4:  # no IPv4 record: try any family once
				_dial.family = IP.TYPE_ANY
				_dial.resolve_id = IP.resolve_hostname_queue_item(String(_dial.host), IP.TYPE_ANY)
				return
			if ip == "":
				_end("Couldn't find \"%s\". Check the address your friend sent." % _dial.host)
				return
			var err := _dial_ip(ip)
			if err != "":
				_end(err)
				return
	if now() - float(_dial.t0) > DIAL_SECS:
		_end("No answer from %s after %d s. Is the room open, and is the address right?" % [_dial.address, int(DIAL_SECS)])


func _measure_pings() -> void:
	var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if p == null:
		return
	var changed := false
	for id in room.ids():
		if id == 1:
			continue
		var pp := p.get_peer(id)
		if pp == null:
			continue
		var ms := int(pp.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
		if absi(ms - int(room.peers[id].ping)) >= 5:
			room.peers[id].ping = ms
			changed = true
	if changed and phase != "racing":
		_broadcast_room()


# --- connection events ------------------------------------------------------------------------

func _on_peer_connected(id: int) -> void:
	if _hosting:
		print("NET: peer %d connected" % id)


func _on_peer_disconnected(id: int) -> void:
	if not _hosting or not room.has(id):
		return
	var who := room.name_of(id)
	room.remove(id)
	_emote_times.erase(id)
	print("NET: %s left" % who)
	if phase == "racing" and _racers().has(id):
		if String(race.type) == "knockout" and not _out.has(id):
			_out.append(id)  # a drop in a knockout counts as the next cut
			_host_after_cut()
		_maybe_finish()
	_broadcast_room()
	_send_msg_all("note", {"text": "%s LEFT" % who})


func _on_connected() -> void:
	_hello_t = now()
	_rpc_hello.rpc_id(1, my_info)


func _on_connect_failed() -> void:
	_end("Couldn't reach the host. Check the address and that they're hosting.")


func _on_server_gone() -> void:
	host_left = phase == "racing"
	_end("The host left. %s" % ("Finish the round; your result still counts here." if host_left else "Back to the menu."))


func _broadcast_room() -> void:
	peers_max = maxi(peers_max, room.size())
	var w := room.to_wire()
	for id in _live_peers():
		_rpc_room.rpc_id(id, w, settings, phase, round_no)
	_rpc_room(w, settings, phase, round_no)


# --- RPCs ---------------------------------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _rpc_hello(info) -> void:
	if not _hosting:
		return
	var id := multiplayer.get_remote_sender_id()
	var c := NetProtocol.clean_peer_info(info, id)
	var why := NetProtocol.version_problem(game_version(), String(c.version), int(c.proto))
	if why != "":
		print("NET: turned away peer %d: %s" % [id, why])
		_rpc_refused.rpc_id(id, why)
		_kick_later(id)
		return
	var is_new := not room.has(id)
	var e := room.add(id, c)
	if e.is_empty():
		_rpc_refused.rpc_id(id, "The room is full (%d players)." % NetProtocol.MAX_PLAYERS)
		_kick_later(id)
		return
	print("NET: %s joined (%d in the room)" % [e.name, room.size()])
	_broadcast_room()
	if is_new:
		_send_msg_all("note", {"text": "%s JOINED" % e.name + (" · NEXT ROUND" if phase == "racing" else "")})


func _kick_later(id: int) -> void:
	await get_tree().create_timer(0.5).timeout
	var p := multiplayer.multiplayer_peer
	if _hosting and p is ENetMultiplayerPeer and _live_peers().has(id):
		(p as ENetMultiplayerPeer).disconnect_peer(id)


## Host: peers whose ENet link is still up (sending to one that is going away logs an engine error,
## e.g. when two players quit in the same moment).
func _live_peers() -> Array:
	var out := []
	var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if p == null:
		return out
	for id in multiplayer.get_peers():
		var pp := p.get_peer(id)
		if pp != null and pp.get_state() == ENetPacketPeer.STATE_CONNECTED:
			out.append(id)
	return out


@rpc("authority", "call_remote", "reliable")
func _rpc_refused(reason) -> void:
	_end(String(reason).substr(0, 200) if reason is String else "The host turned us away.")


@rpc("authority", "call_remote", "reliable")
func _rpc_room(wire, sets, ph, rn) -> void:
	room.from_wire(wire)
	settings = NetProtocol.clean_settings(sets)
	var new_phase: String = ph if ph is String and ph in ["lobby", "racing", "podium"] else phase
	if rn is int:
		round_no = clampi(rn, 0, 99)
	peers_max = maxi(peers_max, room.size())
	if not _welcomed and not _hosting and room.has(my_id()):
		_welcomed = true
		print("NET: joined as %s, %d in the room" % [room.name_of(my_id()), room.size()])
		started.emit()
	room_changed.emit()
	if new_phase != phase:
		phase = new_phase
		phase_changed.emit(phase)


## Client -> host: clock sync.
@rpc("any_peer", "call_remote", "unreliable")
func _rpc_ping(t) -> void:
	if _hosting and (t is float or t is int):
		_rpc_pong.rpc_id(multiplayer.get_remote_sender_id(), float(t), host_now())


@rpc("authority", "call_remote", "unreliable")
func _rpc_pong(t, host_t) -> void:
	if not (t is float) or not (host_t is float):
		return
	var t_now := now()
	var rtt := t_now - float(t)
	if rtt < 0.0 or rtt > 5.0:
		return
	rtt_ms = lerpf(rtt_ms, rtt * 1000.0, 0.3) if rtt_ms > 0.0 else rtt * 1000.0
	# The fastest round trip gives the tightest clock estimate; let old bests age out slowly.
	_best_rtt = minf(_best_rtt * 1.02, 10.0)
	if rtt <= _best_rtt:
		_best_rtt = rtt
		_clock_offset = float(host_t) + rtt * 0.5 - t_now


## Our state, 20x/s while racing (MpRace). Unreliable: the next one is 50 ms away anyway.
func send_state(arr: Array) -> void:
	if not _active or room.size() < 2:
		return
	if _hosting:
		for id in _live_peers():
			_rpc_state_of.rpc_id(id, 1, arr)
	else:
		_rpc_state.rpc_id(1, arr)


## Client -> host: our state. The host takes it and passes it on to everyone else.
@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _rpc_state(arr) -> void:
	if not _hosting:
		return
	var id := multiplayer.get_remote_sender_id()
	if not room.has(id):
		return
	var s := NetProtocol.unpack_state(arr)
	if s.is_empty():
		return
	for to in _live_peers():
		if to != id:
			_rpc_state_of.rpc_id(to, id, arr)
	states_rx += 1
	state_rx.emit(id, s)


## Host -> client: `id`'s state (checked again here: a client trusts the host's relay, not values).
@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _rpc_state_of(id, arr) -> void:
	if not (id is int) or not room.has(id) or id == my_id():
		return
	var s := NetProtocol.unpack_state(arr)
	if s.is_empty():
		return
	states_rx += 1
	state_rx.emit(id, s)


## Game messages: to the host from a client (the host's own go straight to the handler), or from
## the host to everyone.
func send_msg(kind: String, data: Dictionary) -> void:
	if not _active:
		return
	if _hosting:
		_host_msg(1, kind, data)
	else:
		_rpc_msg.rpc_id(1, kind, data)


func _send_msg_all(kind: String, data: Dictionary) -> void:
	if _hosting:
		for id in _live_peers():
			_rpc_msg.rpc_id(id, kind, data)
		_client_msg(kind, data)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_msg(kind, data) -> void:
	if not (kind is String) or not (data is Dictionary) or (kind as String).length() > NetProtocol.MSG_KIND_MAX:
		return
	if (data as Dictionary).size() > 32:
		return
	var from := multiplayer.get_remote_sender_id()
	if _hosting:
		if room.has(from):
			_host_msg(from, kind, data)
	elif from == 1:
		_client_msg(kind, data)


func _host_msg(from: int, kind: String, data: Dictionary) -> void:
	match kind:
		"info":
			var c := NetProtocol.clean_peer_info(data, from)
			var keep: Dictionary = room.peers.get(from, {})
			if keep.is_empty():
				return
			c.rating = int(c.rating)
			room.add(from, c)
			_broadcast_room()
		"ready":
			room.set_ready(from, NetProtocol.is_true(data.get("on", false)))
			_broadcast_room()
		"final":
			var f := NetProtocol.clean_final(data)
			if phase == "racing" and not f.is_empty() and _racers().has(from) and not _finals.has(from):
				_finals[from] = f
				print("NET: final from %s score=%d dist=%d t=%.2f reason=%s" % [room.name_of(from), f.score, int(f.dist),
					f.finish_t, f.reason])
				_maybe_finish()
		"check":
			var i = data.get("i", -1)
			var sc = data.get("score", -1)
			if phase == "racing" and String(race.type) == "knockout" and (i is int) and (sc is int) \
					and i >= 1 and i <= NetProtocol.MAX_PLAYERS and sc >= 0 and _racers().has(from) and not _out.has(from):
				var row: Dictionary = _checks.get(i, {})
				row[from] = mini(sc, NetProtocol.SCORE_LIMIT)
				_checks[i] = row
				if not _check_t0.has(i):
					_check_t0[i] = host_now()
				_try_cut(i)
		"loaded":
			if phase == "racing" and _racers().has(from) and float(race.go_at) < 0.0:
				_loaded[from] = true
				_try_go()
		"emote":
			var e := NetProtocol.clean_emote(data.get("e", -1))
			var times: Array = _emote_times.get(from, [])
			_emote_times[from] = times
			if e >= 0 and NetProtocol.allow_burst(times, now()):
				_send_msg_all("emote", {"id": from, "e": e})


func _client_msg(kind: String, data: Dictionary) -> void:
	match kind:
		"elim":
			var id = data.get("id", 0)
			var i = data.get("i", 0)
			if id is int and i is int:
				print("MP_ELIM cut=%d out=%s" % [i, room.name_of(id).replace(" ", "_")])
				eliminated.emit(id, i)
		"go":
			var at = data.get("at", -1.0)
			if at is float and not is_nan(at) and not is_inf(at) and not race.is_empty():
				race.go_at = float(at)
				go_set.emit(float(at))
		"ko_win":
			var id = data.get("id", 0)
			if id is int:
				ko_won.emit(id)
		"results":
			var r := clean_results(data)
			if not r.is_empty():
				last_results = r
				results.emit(r)
		"emote":
			var id = data.get("id", 0)
			var e := NetProtocol.clean_emote(data.get("e", -1))
			if id is int and e >= 0:
				emote.emit(id, e)
		"note":
			var t = data.get("text", "")
			if t is String:
				note.emit((t as String).substr(0, 48))


# --- lobby (both sides) -----------------------------------------------------------------------

func set_ready(on: bool) -> void:
	send_msg("ready", {"on": on})


func update_info(info: Dictionary) -> void:
	my_info = NetProtocol.clean_peer_info(info, my_id())
	my_info.version = game_version()
	my_info.proto = NetProtocol.PROTOCOL
	send_msg("info", my_info)


func send_emote(index: int) -> void:
	send_msg("emote", {"e": index})


## Host: race type and rounds for the next series.
func set_settings(s: Dictionary) -> void:
	if not is_host():
		return
	settings = NetProtocol.clean_settings(s)
	if phase == "lobby":
		round_no = 0
		series.clear()
	_broadcast_room()


## Host: back to the lobby (after a series, or to change the race type).
func to_lobby() -> void:
	if not is_host():
		return
	phase = "lobby"
	round_no = 0
	series.clear()
	room.clear_ready()
	podium_left = -1.0
	_broadcast_room()
	phase_changed.emit(phase)


# --- the round (host) --------------------------------------------------------------------------

## Host: start the next round (or a new series after the last one). "" or why not.
func start_round() -> String:
	if not is_host():
		return "Only the host can start."
	if phase == "racing":
		return "A round is already running."
	if not room.all_ready():
		return "%d not ready yet." % room.not_ready()
	if round_no >= int(settings.rounds):
		round_no = 0
		series.clear()
	round_no += 1
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var seed_v := rng.randi() & 0x7FFFFFFF
	if LaunchArgs.has("seed"):
		seed_v = int(LaunchArgs.get_value("seed")) + round_no - 1
	race = {"seed": seed_v, "type": settings.type, "round": round_no, "rounds": settings.rounds,
		"go_at": -1.0, "racers": room.ids(),
		"round_s": float(debug.get("round_s", 0.0)), "ko_s": float(debug.get("ko_s", MpRules.KO_INTERVAL_S)),
		"drag_m": float(debug.get("drag_m", MpRules.DRAG_M))}
	race = clean_start(race)
	_race_names = room.names()
	_finals.clear()
	_checks.clear()
	_check_t0.clear()
	_out.clear()
	_cuts_done.clear()
	_loaded.clear()
	_start_t = host_now()
	_deadline = INF  # set at GO
	phase = "racing"
	podium_left = -1.0
	room.clear_ready()
	print("MP_START round=%d/%d type=%s seed=%d racers=%d" % [round_no, race.rounds, race.type, race.seed, race.racers.size()])
	_broadcast_room()
	for id in _live_peers():
		_rpc_start.rpc_id(id, race)
	_rpc_start(race)
	return ""


@rpc("authority", "call_remote", "reliable")
func _rpc_start(cfg) -> void:
	var c := clean_start(cfg)
	if c.is_empty():
		return
	race = c
	phase = "racing"
	if not _hosting:
		round_no = int(c.round)
	if not c.racers.has(my_id()):
		print("NET: a round started without us (joined late): next one")
		return
	race_start.emit(c)


## Host: everyone still here has loaded the round (or LOAD_WAIT_S passed): set GO and tell them.
func _try_go() -> void:
	if phase != "racing" or float(race.go_at) >= 0.0:
		return
	var waiting := 0
	for id in _racers():
		if room.has(id) and not _loaded.has(id):
			waiting += 1
	if waiting > 0 and host_now() - _start_t < LOAD_WAIT_S:
		return
	var at := host_now() + GO_LEAD_S
	# Results are measured in each player's own sim time, so a slow machine finishes later in real
	# time: give it room before ranking without it.
	var dur := MpRules.duration_s(race.type, _racers().size(), race.round_s, race.ko_s)
	_deadline = at + dur * 1.4 + MpRules.FINAL_GRACE_S
	print("MP_GO_SET in=%.1f s loaded=%d/%d" % [GO_LEAD_S, _loaded.size(), _racers().size()])
	_send_msg_all("go", {"at": at})


func _racers() -> Array:
	return race.get("racers", [])


## Host: all knockout scores for cut `i` in (or KO_WAIT_S since the first): cut the lowest.
func _try_cut(i: int) -> void:
	if _cuts_done.has(i) or phase != "racing":
		return
	var alive := _alive()
	var row: Dictionary = _checks.get(i, {})
	var have := 0
	for id in alive:
		if row.has(id):
			have += 1
	var waited := host_now() - float(_check_t0.get(i, host_now()))
	if have < alive.size() and waited < KO_WAIT_S:
		return
	_cuts_done[i] = true
	var pick := MpRules.knockout_pick(row, alive)
	if pick < 0:
		return
	_out.append(pick)
	print("NET: knockout cut %d -> %s (%d left)" % [i, room.name_of(pick), alive.size() - 1])
	_send_msg_all("elim", {"id": pick, "i": i})
	_host_after_cut()


func _alive() -> Array:
	var out := []
	for id in _racers():
		if not _out.has(id):
			out.append(id)
	return out


func _host_after_cut() -> void:
	var alive := _alive()
	if alive.size() == 1:
		_send_msg_all("ko_win", {"id": alive[0]})


func _maybe_finish() -> void:
	if phase != "racing":
		return
	for id in _racers():
		if not _finals.has(id) and room.has(id):
			return
	_finish_round()


func _host_tick(delta: float) -> void:
	if phase == "racing":
		if float(race.go_at) < 0.0:
			_try_go()
		for i in _check_t0.keys():
			_try_cut(int(i))
		if host_now() > _deadline:
			print("NET: round deadline: ranking without %d report(s)" % (_racers().size() - _finals.size()))
			_finish_round()
	elif phase == "podium" and podium_left >= 0.0:
		podium_left -= delta
		if podium_left <= 0.0 or (room.all_ready() and podium_left > 0.0):
			podium_left = -1.0
			if start_round() != "":
				podium_left = 3.0  # not everyone could start (should not happen): try again shortly
	elif phase == "podium" and round_no >= int(settings.rounds) and room.all_ready() and room.size() > 0:
		start_round()  # rematch: everyone readied up after the final round


func _finish_round() -> void:
	var rows := MpRules.rank(race.type, _finals, _racers(), _out)
	MpRules.add_round(series, rows)
	var names := {}
	for id in _racers():
		names[id] = room.name_of(id) if room.has(id) else String(_race_names.get(id, "LEFT"))
	var ratings := {}
	for id in room.ids():
		ratings[id] = int(room.peers[id].rating)
	phase = "podium"
	room.clear_ready()
	var last := round_no >= int(settings.rounds)
	podium_left = -1.0 if last else PODIUM_AUTO_S
	var data := {"round": round_no, "rounds": int(settings.rounds), "type": race.type, "rows": rows,
		"series": series.duplicate(true), "names": names, "ratings": ratings, "last": last, "out": _out.duplicate(),
		"auto_s": podium_left}
	_broadcast_room()
	_send_msg_all("results", data)


## Clean a START from the wire: {seed, type, round, rounds, go_at, racers, round_s, ko_s, drag_m}.
static func clean_start(d) -> Dictionary:
	if not d is Dictionary:
		return {}
	var src: Dictionary = d
	var sets := NetProtocol.clean_settings(src)
	var s = src.get("seed", 0)
	var g = src.get("go_at", -1.0)
	var r = src.get("round", 1)
	var rc = src.get("racers", [])
	if not (s is int) or not (g is float) or is_nan(g) or is_inf(g) or not (r is int) or not (rc is Array):
		return {}
	var racers := []
	for id in (rc as Array):
		if id is int and id > 0 and not racers.has(id) and racers.size() < NetProtocol.MAX_PLAYERS:
			racers.append(id)
	if racers.is_empty():
		return {}
	return {"seed": int(s) & 0x7FFFFFFF, "type": sets.type, "rounds": sets.rounds, "round": clampi(r, 1, 5),
		"go_at": float(g), "racers": racers, "round_s": _num(src.get("round_s", 0.0), 0.0, 600.0),
		"ko_s": _num(src.get("ko_s", MpRules.KO_INTERVAL_S), 5.0, 120.0),
		"drag_m": _num(src.get("drag_m", MpRules.DRAG_M), 100.0, 20000.0)}


## Clean the host's results: rows (<= MAX_PLAYERS) with numbers in range, names, series table.
static func clean_results(d) -> Dictionary:
	if not d is Dictionary:
		return {}
	var src: Dictionary = d
	var rows_in = src.get("rows", [])
	var names_in = src.get("names", {})
	if not rows_in is Array or not names_in is Dictionary or (rows_in as Array).size() > NetProtocol.MAX_PLAYERS:
		return {}
	var rows := []
	var names := {}
	for r in (rows_in as Array):
		if not r is Dictionary or not ((r as Dictionary).get("id", 0) is int):
			return {}
		var rd: Dictionary = r
		var st = rd.get("status", "")
		rows.append({"id": int(rd.id), "place": clampi(int(_num(rd.get("place", 0), 0, 8)), 1, 8),
			"score": int(_num(rd.get("score", 0), 0, NetProtocol.SCORE_LIMIT)),
			"best_combo": int(_num(rd.get("best_combo", 0), 0, NetProtocol.SCORE_LIMIT)),
			"top_kmh": int(_num(rd.get("top_kmh", 0), 0, 600)), "wrecks": int(_num(rd.get("wrecks", 0), 0, 9999)),
			"dist": int(_num(rd.get("dist", 0), 0, NetProtocol.PROGRESS_LIMIT)),
			"finish_t": _num(rd.get("finish_t", -1.0), -1.0, 3600.0),
			"status": st if st is String and st in ["", "WIN", "FIN", "OUT", "DNF"] else "",
			"points": int(_num(rd.get("points", 0), 0, 10))})
		var n = (names_in as Dictionary).get(int(rd.id), "")
		names[int(rd.id)] = NetProtocol.sanitize_name(n) if NetProtocol.sanitize_name(n) != "" else "RACER"
	var series_in = src.get("series", {})
	var ser := {}
	if series_in is Dictionary:
		for k in (series_in as Dictionary):
			var e = (series_in as Dictionary)[k]
			if k is int and e is Dictionary and ser.size() < 16:
				ser[k] = {"points": int(_num((e as Dictionary).get("points", 0), 0, 1000)),
					"wins": int(_num((e as Dictionary).get("wins", 0), 0, 99)),
					"rounds": int(_num((e as Dictionary).get("rounds", 0), 0, 99))}
	var ratings := {}
	var rt = src.get("ratings", {})
	if rt is Dictionary:
		for k in (rt as Dictionary):
			if k is int and ratings.size() < 16:
				ratings[k] = int(_num((rt as Dictionary)[k], MpRating.MIN, MpRating.MAX))
	var t = src.get("type", "")
	return {"round": int(_num(src.get("round", 1), 1, 5)), "rounds": int(_num(src.get("rounds", 1), 1, 5)),
		"type": t if MpRules.has(t) else MpRules.DEFAULT, "rows": rows, "names": names, "series": ser,
		"ratings": ratings, "last": NetProtocol.is_true(src.get("last", false)), "auto_s": _num(src.get("auto_s", -1.0), -1.0, 60.0)}


static func _num(v, lo: float, hi: float) -> float:
	if not (v is int or v is float) or is_nan(float(v)) or is_inf(float(v)):
		return lo
	return clampf(float(v), lo, hi)


## Proof aid (--mp-fuzz): send the host junk through every RPC, with the right argument count
## (Godot itself refuses wrong counts before our code runs). The host must shrug it all off.
func fuzz() -> void:
	if _hosting or not _active:
		return
	var junk := [null, "x".repeat(5000), -1, 1e308, NAN, INF, [], {}, [1, 2, 3], {"a": {"b": [NAN]}},
		Vector3(1, 2, 3), PackedByteArray([1, 2, 3])]
	for j in junk:
		_rpc_state.rpc_id(1, j)
		_rpc_state.rpc_id(1, [j, j, j, j, j, j, j, j, j, j])
		_rpc_msg.rpc_id(1, j, {})
		_rpc_msg.rpc_id(1, "final", {"score": j, "dist": j})
		_rpc_msg.rpc_id(1, "check", {"i": j, "score": j})
		_rpc_msg.rpc_id(1, "emote", {"e": j})
		_rpc_msg.rpc_id(1, "info", {"name": j, "car": j, "loadout": j, "rating": j})
		_rpc_msg.rpc_id(1, "ready", {"on": j})
		_rpc_ping.rpc_id(1, j)
	var big := {}
	for i in 200:
		big[i] = i
	_rpc_msg.rpc_id(1, "final", big)
	_rpc_state.rpc_id(1, [0.0, 1e9, 999.0, 0.0, 1000.0, -5, 0, 0, 0, 0])
	_rpc_msg.rpc_id(1, "info", my_info)  # back to our real name and car
	print("MP_FUZZ sent=%d" % (junk.size() * 9 + 2))

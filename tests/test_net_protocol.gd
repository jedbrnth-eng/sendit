# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends RefCounted
## Multiplayer wire rules (scripts/net/net_protocol.gd, NetRoom, NetSession.clean_*): every value off
## the network is checked; junk is dropped or replaced, never trusted.

var runner


func test_parse_address() -> void:
	var a := NetProtocol.parse_address(" 192.168.1.20:25000 ")
	runner.check(a.ok and a.host == "192.168.1.20" and a.port == 25000, "ip:port")
	runner.check(NetProtocol.parse_address("jeds-mac").port == NetProtocol.DEFAULT_PORT, "default port")
	runner.check(NetProtocol.parse_address("something.gl.at.ply.gg:41234").ok, "playit.gg name")
	runner.check(NetProtocol.parse_address("[::1]:24778").host == "::1", "ipv6")
	for bad in ["", "host:port", "host:0", "host:70000", "a b:1", "[::1"]:
		runner.check(not NetProtocol.parse_address(bad).ok, "refused: '%s'" % bad)
	runner.check(NetProtocol.DEFAULT_PORT == 24778, "SendIt's own port (the casino uses 24777)")
	runner.check(NetProtocol.pick_lan_ip(PackedStringArray(["127.0.0.1", "100.101.1.2", "192.168.1.9"])) == "192.168.1.9", "LAN ip")


func test_names() -> void:
	runner.check(NetProtocol.sanitize_name("  snipz  ") == "SNIPZ", "trimmed, upper case")
	runner.check(NetProtocol.sanitize_name("<b>RAT</b>skn") == "RATSKN", "markup dropped whole")
	runner.check(NetProtocol.sanitize_name("a very long racing name") .length() <= NetProtocol.NAME_MAX, "capped")
	runner.check(NetProtocol.sanitize_name("sh1t") == "", "plate filter applies")
	runner.check(NetProtocol.sanitize_name(42) == "", "not a string")
	runner.check(NetProtocol.unique_name("LOU", ["LOU", "LOU 2"]) == "LOU 3", "unique in the room")


func test_peer_info_is_cleaned() -> void:
	var c := NetProtocol.clean_peer_info({"name": "", "car": "nope", "loadout": {"paint": "car_raijin", "x": 5},
		"rating": NAN, "proto": "1"}, 7)
	runner.check(c.name == "RACER 7", "blank name -> RACER id")
	runner.check(CarCatalog.has(c.car), "unknown car -> a real one")
	runner.check(c.loadout.is_empty(), "items in the wrong slot / junk dropped")
	runner.check(c.rating == MpRating.START and c.proto == 0, "junk rating / proto")
	var ok := NetProtocol.clean_peer_info({"name": "Jed", "car": "naga", "rating": 1300}, 1)
	runner.check(ok.name == "JED" and ok.car == "naga_xr" and ok.rating == 1300, "retired car id mapped, rating kept")
	runner.check(NetProtocol.clean_peer_info("junk", 3).name == "RACER 3", "not a dictionary")


func test_version_check() -> void:
	runner.check(NetProtocol.version_problem("0.4.0", "0.4.0", NetProtocol.PROTOCOL) == "", "same build")
	runner.check(NetProtocol.version_problem("0.4.0", "0.3.9", NetProtocol.PROTOCOL).contains("Update both"), "older client")
	runner.check(NetProtocol.version_problem("0.4.0", "0.4.0", NetProtocol.PROTOCOL + 1) != "", "other protocol")


func test_state_round_trip_and_junk() -> void:
	var a := NetProtocol.pack_state(12.5, 830.0, 6.1, 0.1, 70.0, 12345, 800, 2, NetProtocol.F_RUNNING, 251.0)
	var s := NetProtocol.unpack_state(a)
	runner.check(s.progress == 830.0 and s.x == 6.1 and s.score == 12345 and s.wrecks == 2 and s.flags == 1, "round trip")
	var bad := [null, [], [1, 2], "x", a.slice(0, 9), [NAN, 0, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 99.0, 0, 0, 0, 0, 0, 0, 0],
		[0, 1e9, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 999.0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, -5, 0, 0, 0, 0],
		["0", 0, 0, 0, 0, 0, 0, 0, 0, 0], [-1.0, 0, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, INF, 0, 0, 0, 0, 0, 0]]
	for b in bad:
		runner.check(NetProtocol.unpack_state(b).is_empty(), "junk state dropped: %s" % str(b))
	runner.check(NetProtocol.unpack_state([0, 0, 0, 0, 0, 0, 0, 0, 255, 0]).flags == 31, "unknown flag bits masked")


func test_final_and_emote_and_flags() -> void:
	var f := NetProtocol.clean_final({"score": 5000, "best_combo": 900, "wrecks": 1, "top_kmh": 260.0, "dist": 4800.0,
		"finish_t": 72.3, "reason": "finish"})
	runner.check(f.score == 5000 and f.reason == "finish" and is_equal_approx(f.finish_t, 72.3), "clean final")
	runner.check(NetProtocol.clean_final({"score": NAN}).is_empty() and NetProtocol.clean_final("x").is_empty(), "junk final")
	runner.check(NetProtocol.clean_final({"score": -5, "reason": "hax"}).score == 0, "clamped")
	runner.check(NetProtocol.clean_final({"reason": "hax"}).reason == "time", "unknown reason")
	runner.check(NetProtocol.clean_emote(2) == 2 and NetProtocol.clean_emote(9) == -1 and NetProtocol.clean_emote("1") == -1, "emotes")
	runner.check(NetProtocol.is_true(true) and not NetProtocol.is_true(1) and not NetProtocol.is_true("true"), "only a real true")
	var times := []
	var sent := 0
	for i in 10:
		sent += 1 if NetProtocol.allow_burst(times, 100.0 + i * 0.1) else 0
	runner.check(sent == NetProtocol.EMOTE_BURST, "emote spam limited")
	runner.check(NetProtocol.allow_burst(times, 200.0), "allowed again later")


func test_settings_start_and_results_are_cleaned() -> void:
	runner.check(NetProtocol.clean_settings({"type": "knockout", "rounds": 3}) == {"type": "knockout", "rounds": 3}, "valid")
	runner.check(NetProtocol.clean_settings({"type": "hax", "rounds": 7}) == {"type": "duel", "rounds": 1}, "junk")
	var st := NetSession.clean_start({"seed": 99, "type": "drag", "rounds": 3, "round": 2, "go_at": 12.5, "racers": [1, 5, 5, -3, "x"],
		"round_s": 99999.0, "drag_m": 1.0})
	runner.check(st.racers == [1, 5] and st.type == "drag" and st.round_s == 600.0 and st.drag_m == 100.0, "start cleaned")
	runner.check(NetSession.clean_start({"seed": 1, "go_at": 1.0, "round": 1, "racers": []}).is_empty(), "nobody racing")
	runner.check(NetSession.clean_start({"seed": "1"}).is_empty(), "junk start")
	var rows := MpRules.rank("duel", {1: {"score": 10}, 2: {"score": 20}}, [1, 2])
	var r := NetSession.clean_results({"round": 1, "rounds": 3, "type": "duel", "rows": rows, "names": {1: "jed", 2: "<i>x</i>"},
		"series": {1: {"points": 6}}, "ratings": {1: 99999}, "last": "yes"})
	runner.check(r.rows.size() == 2 and r.names[1] == "JED" and r.names[2] == "X" and r.ratings[1] == MpRating.MAX
		and r.last == false, "results cleaned")
	runner.check(NetSession.clean_results({"rows": "x"}).is_empty(), "junk rows")
	var many := []
	for i in 20:
		many.append({"id": i})
	runner.check(NetSession.clean_results({"rows": many, "names": {}}).is_empty(), "too many rows")


func test_room() -> void:
	var room := NetRoom.new()
	var a := room.add(1, {"name": "JED", "car": "voltage"})
	var b := room.add(5, {"name": "JED", "car": "kaze"})
	runner.check(a.slot == 0 and b.slot == 1 and b.name == "JED 2", "slots and unique names")
	room.add(5, {"name": "SNIPZ", "car": "kaze"})
	runner.check(room.slot_of(5) == 1 and room.name_of(5) == "SNIPZ", "an update keeps the slot")
	runner.check(not room.all_ready() and room.not_ready() == 2, "nobody ready")
	room.set_ready(1, true)
	room.set_ready(5, true)
	runner.check(room.all_ready(), "all ready")
	room.clear_ready()
	runner.check(room.not_ready() == 2, "cleared")
	room.remove(1)
	runner.check(room.add(9, {"name": "NEW"}).slot == 0, "a freed slot is reused")
	for i in 20:
		room.add(100 + i, {"name": "R%d" % i})
	runner.check(room.size() == NetProtocol.MAX_PLAYERS, "room caps at 8")
	var c := NetRoom.new()
	c.from_wire({1: {"name": "jed", "car": "voltage", "ready": "yes", "slot": 99, "ping": NAN}, "x": {}, -4: {}, 7: "junk"})
	runner.check(c.size() == 1 and c.peers[1].name == "JED" and c.peers[1].ready == false and c.peers[1].slot == 7, "wire cleaned")
	c.from_wire("junk")
	runner.check(c.size() == 0, "junk wire: empty room")


func test_ios_build_asks_for_local_network() -> void:
	# iOS blocks LAN traffic without the Local Network prompt, which needs this Info.plist key.
	var cf := ConfigFile.new()
	runner.check(cf.load("res://export_presets.cfg") == OK, "presets load")
	var found := false
	for sec in cf.get_sections():
		if String(cf.get_value(sec, "platform", "")) == "iOS":
			var opt := sec + ".options"
			found = String(cf.get_value(opt, "application/additional_plist_content", "")).contains("<key>NSLocalNetworkUsageDescription</key>")
	runner.check(found, "iOS plist has NSLocalNetworkUsageDescription")

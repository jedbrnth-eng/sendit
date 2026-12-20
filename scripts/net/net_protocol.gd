# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name NetProtocol extends RefCounted
## Multiplayer wire rules (pure; tests/test_net_protocol.gd). Every value that comes off the network
## goes through one of these before the game touches it: nothing a peer sends is trusted.
##
## Transport: Godot high-level multiplayer over ENetMultiplayerPeer (UDP), host-authoritative,
## DEFAULT_PORT, up to MAX_PLAYERS (host included). See docs/MULTIPLAYER.md.
## Adapted from the Smoke Room Casino's net layer (same author).

const PROTOCOL := 1  # bump when a message changes shape: the host turns older/newer clients away
const DEFAULT_PORT := 24778
const MAX_PLAYERS := 8
const SNAP_HZ := 20.0
const INTERP_DELAY := 0.1  # s rivals are drawn behind their newest snapshot
const NAME_MAX := 12
const X_LIMIT := 40.0  # |x| m: wider than the road and both shoulders
const PROGRESS_LIMIT := 200000.0  # m: no run gets anywhere near 200 km
const SPEED_LIMIT := 150.0  # m/s (540 km/h): faster than any car's top speed
const SCORE_LIMIT := 1_000_000_000
const WRECK_LIMIT := 9999
const MSG_KIND_MAX := 16
const EMOTES := ["GG", "SEND IT", "TOO SLOW", "NICE LINE"]
const EMOTE_BURST := 3  # emotes a peer may send per EMOTE_WINDOW s (the host drops the rest)
const EMOTE_WINDOW := 6.0

## State flags (bit field in every snapshot).
const F_RUNNING := 1
const F_DONE := 2  # my run is over (time, finished the drag, busted, won)
const F_OUT := 4  # eliminated (knockout)
const F_CHASED := 8  # police on me
const F_FINISHED := 16  # crossed the drag line


## "host:port", "host" (default port), "[::1]:24778". {ok, host, port, error}.
static func parse_address(raw: String) -> Dictionary:
	var s := raw.strip_edges()
	if s == "":
		return {"ok": false, "host": "", "port": 0, "error": "Type the host's address."}
	var host := s
	var port := DEFAULT_PORT
	if s.begins_with("["):  # [ipv6]:port
		var close := s.find("]")
		if close < 0:
			return {"ok": false, "host": "", "port": 0, "error": "That address is missing a ]."}
		host = s.substr(1, close - 1)
		var rest := s.substr(close + 1)
		if rest.begins_with(":"):
			if not rest.substr(1).is_valid_int():
				return {"ok": false, "host": "", "port": 0, "error": "The port must be a number."}
			port = int(rest.substr(1))
	elif s.count(":") == 1:
		host = s.get_slice(":", 0)
		var p := s.get_slice(":", 1)
		if not p.is_valid_int():
			return {"ok": false, "host": "", "port": 0, "error": "The port must be a number."}
		port = int(p)
	if host == "" or host.contains(" ") or host.contains("/"):
		return {"ok": false, "host": "", "port": 0, "error": "That doesn't look like an address."}
	if port < 1 or port > 65535:
		return {"ok": false, "host": "", "port": 0, "error": "Ports run from 1 to 65535."}
	return {"ok": true, "host": host, "port": port, "error": ""}


static func valid_port(p: int) -> bool:
	return p >= 1024 and p <= 65535


## The address friends on the same network would type: the first private IPv4 (192.168/16,
## 10/8, 172.16/12), else any other non-loopback IPv4, else "".
static func pick_lan_ip(addrs: PackedStringArray) -> String:
	var other := ""
	for a in addrs:
		var parts := a.split(".")
		if parts.size() != 4 or a.begins_with("127.") or a.begins_with("169.254."):
			continue
		var b := int(parts[1])
		if a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and b >= 16 and b <= 31):
			return a
		if other == "":
			other = a
	return other


## Typed or received text -> a name the HUD can show: letters, digits, space, - _ . ' only, runs of
## spaces collapsed, NAME_MAX characters, upper case (the HUD's type is all caps anyway). Names
## the plate filter would refuse become "". Markup ("<b>", "[b]") is dropped whole.
static func sanitize_name(raw) -> String:
	if not raw is String:
		return ""
	var tags := RegEx.create_from_string("<[^>]*>|\\[[^\\]]*\\]")
	var out := ""
	var last_space := true
	for ch in tags.sub(raw as String, "", true).strip_edges():
		var ok := ch == "'" or ch == "-" or ch == "." or ch == "_" or (ch >= "0" and ch <= "9") \
			or ch.to_upper() != ch.to_lower()
		if ch == " " or ch == "\t":
			if not last_space:
				out += " "
			last_space = true
		elif ok:
			out += ch.to_upper()
			last_space = false
		if out.length() >= NAME_MAX:
			break
	out = out.strip_edges()
	if out != "" and not PlateText.is_clean(out.replace(" ", "")):
		return ""
	return out


## A name nobody else in `taken` has: "LOU", "LOU 2", ...
static func unique_name(name: String, taken: Array) -> String:
	if not name in taken:
		return name
	var n := 2
	var base := name.substr(0, NAME_MAX - 2).strip_edges()
	while "%s %d" % [base, n] in taken:
		n += 1
	return "%s %d" % [base, n]


## What a peer says about itself (hello / info update) -> what everyone shows:
## {name, car, loadout, rating, proto, version}. Junk becomes defaults; a blank name "RACER <id>".
static func clean_peer_info(d, peer_id: int) -> Dictionary:
	var src: Dictionary = d if d is Dictionary else {}
	var name := sanitize_name(src.get("name", ""))
	if name == "":
		name = "RACER %d" % (absi(peer_id) % 1000)
	var c = src.get("car", "")
	var car: String = CarCatalog.canonical(c) if c is String and CarCatalog.has(CarCatalog.canonical(c)) else CarCatalog.ids()[0]
	var loadout := {}
	var lo = src.get("loadout", {})
	if lo is Dictionary:
		for slot in (lo as Dictionary):
			if loadout.size() >= 16 or not (slot is String):
				break
			var id = (lo as Dictionary)[slot]
			if not (id is String) or (id as String).length() > 48:
				continue
			var it := UnlockCatalog.get_item(id)
			if not it.is_empty() and String(it.slot) == slot and slot != "car":
				loadout[slot] = id
	var r = src.get("rating", MpRating.START)
	var rating: int = clampi(int(r), MpRating.MIN, MpRating.MAX) if (r is int or r is float) and not is_nan(float(r)) else MpRating.START
	var proto = src.get("proto", 0)
	var v = src.get("version", "")
	var version: String = (v as String).substr(0, 24) if v is String else ""
	return {"name": name, "car": car, "loadout": loadout, "rating": rating,
		"proto": int(proto) if (proto is int or proto is float) else 0, "version": version}


## Can this client race with this host? "" = yes, else the reason shown on the client.
static func version_problem(host_version: String, client_version: String, client_proto: int) -> String:
	if client_proto != PROTOCOL or client_version != host_version:
		return "The host runs SendIt %s, you run %s. Update both to the same version." % [
			host_version, client_version if client_version != "" else "an unknown build"]
	return ""


## Race settings the host picked -> clean ones: {type, rounds}.
static func clean_settings(d) -> Dictionary:
	var src: Dictionary = d if d is Dictionary else {}
	var t = src.get("type", MpRules.DEFAULT)
	var type: String = t if t is String and MpRules.has(t) else MpRules.DEFAULT
	var r = src.get("rounds", 1)
	var rounds: int = int(r) if (r is int or r is float) and int(r) in MpRules.ROUND_CHOICES else 1
	return {"type": type, "rounds": rounds}


## One snapshot on the wire: [t, progress, x, yaw, speed, score, combo, wrecks, flags, kmh_top].
## t is the sender's clock (s); progress the metres driven since GO (negative before it).
static func pack_state(t: float, progress: float, x: float, yaw: float, speed: float, score: int, combo: int,
		wrecks: int, flags: int, top_kmh: float) -> Array:
	return [t, progress, x, wrapf(yaw, -PI, PI), speed, score, combo, wrecks, flags, top_kmh]


## The wire array back to {t, progress, x, yaw, speed, score, combo, wrecks, flags, top_kmh}, or {}
## if anything is off (wrong size or type, NaN/inf, out of range).
static func unpack_state(a) -> Dictionary:
	if not a is Array or (a as Array).size() != 10:
		return {}
	var arr: Array = a
	for i in 10:
		if not (arr[i] is float or arr[i] is int):
			return {}
		if is_nan(float(arr[i])) or is_inf(float(arr[i])):
			return {}
	var t := float(arr[0])
	var progress := float(arr[1])
	var x := float(arr[2])
	var speed := float(arr[4])
	if t < 0.0 or absf(progress) > PROGRESS_LIMIT or absf(x) > X_LIMIT or speed < -5.0 or speed > SPEED_LIMIT:
		return {}
	var score := float(arr[5])
	var combo := float(arr[6])
	if score < 0.0 or score > SCORE_LIMIT or combo < 0.0 or combo > SCORE_LIMIT:
		return {}
	return {"t": t, "progress": progress, "x": x, "yaw": wrapf(float(arr[3]), -PI, PI), "speed": speed,
		"score": int(score), "combo": int(combo), "wrecks": clampi(int(arr[7]), 0, WRECK_LIMIT),
		"flags": int(arr[8]) & 31, "top_kmh": clampf(float(arr[9]), 0.0, SPEED_LIMIT * 3.6)}


## A peer's final numbers for the round (sent once, reliable) -> clean ones, or {} if junk.
## {score, best_combo, top_kmh, wrecks, dist, finish_t (-1 = didn't finish), reason}.
static func clean_final(d) -> Dictionary:
	if not d is Dictionary:
		return {}
	var src: Dictionary = d
	var out := {}
	for k in ["score", "best_combo", "wrecks"]:
		var v = src.get(k, 0)
		if not (v is int or v is float) or is_nan(float(v)) or is_inf(float(v)):
			return {}
		out[k] = clampi(int(v), 0, SCORE_LIMIT if k != "wrecks" else WRECK_LIMIT)
	for k in ["top_kmh", "dist", "finish_t"]:
		var v = src.get(k, 0.0)
		if not (v is int or v is float) or is_nan(float(v)) or is_inf(float(v)):
			return {}
		out[k] = float(v)
	out.top_kmh = clampf(out.top_kmh, 0.0, SPEED_LIMIT * 3.6)
	out.dist = clampf(out.dist, 0.0, PROGRESS_LIMIT)
	out.finish_t = clampf(out.finish_t, -1.0, 3600.0)
	var r = src.get("reason", "")
	out.reason = r if r is String and r in ["time", "finish", "busted", "eliminated", "won", "wrecks", "left"] else "time"
	return out


## A wire flag: true only for a real `true` (== on mixed Variant types is a script error in 4.x).
static func is_true(v) -> bool:
	return v is bool and v


## Emote index from the wire (0..3) or -1.
static func clean_emote(v) -> int:
	if not (v is int or v is float):
		return -1
	var i := int(v)
	return i if i >= 0 and i < EMOTES.size() else -1


## Rate limit (emotes): `times` holds the send times of this peer's recent ones (mutated). True = allow.
static func allow_burst(times: Array, now: float, burst := EMOTE_BURST, window := EMOTE_WINDOW) -> bool:
	while not times.is_empty() and now - float(times[0]) > window:
		times.pop_front()
	if times.size() >= burst:
		return false
	times.append(now)
	return true

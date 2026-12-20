# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name NetRoom extends RefCounted
## Who is in the room (pure; tests/test_net_room.gd): peer id -> {name, car, loadout, rating, ready,
## ping, slot}. The host owns the real one and sends it whole after any change; clients replace
## theirs with what arrives (from_wire cleans it again: a client trusts the host's shape, not its
## values). `slot` (0..7) is a player's colour on the grid, ghosts and boards, kept while they stay.

const SLOT_COLORS := [Color(0.3, 0.88, 1.0), Color(1.0, 0.24, 0.52), Color(1.0, 0.82, 0.35),
	Color(0.55, 1.0, 0.2), Color(1.0, 0.55, 0.15), Color(0.62, 0.5, 1.0), Color(0.95, 0.95, 0.95),
	Color(0.2, 1.0, 0.75)]

var peers := {}  # int id -> entry


static func slot_color(slot: int) -> Color:
	return SLOT_COLORS[posmod(slot, SLOT_COLORS.size())]


## Adds (or updates) a peer from its cleaned info; the name is made unique in the room.
## Returns the entry, or {} when the room is full.
func add(id: int, info: Dictionary) -> Dictionary:
	if not peers.has(id) and peers.size() >= NetProtocol.MAX_PLAYERS:
		return {}
	var taken := []
	var used := []
	for k in peers:
		if k != id:
			taken.append(peers[k].name)
			used.append(int(peers[k].slot))
	var old: Dictionary = peers.get(id, {})
	var slot := int(old.get("slot", -1))
	if slot < 0:
		slot = 0
		while slot in used:
			slot += 1
	var e := {"name": NetProtocol.unique_name(String(info.get("name", "RACER")), taken),
		"car": String(info.get("car", "")), "loadout": (info.get("loadout", {}) as Dictionary).duplicate(),
		"rating": int(info.get("rating", MpRating.START)), "ready": bool(old.get("ready", false)),
		"ping": int(old.get("ping", 0)), "slot": slot}
	peers[id] = e
	return e


func remove(id: int) -> Dictionary:
	var e: Dictionary = peers.get(id, {})
	peers.erase(id)
	return e


func has(id: int) -> bool:
	return peers.has(id)


func size() -> int:
	return peers.size()


func name_of(id: int) -> String:
	return String(peers.get(id, {}).get("name", "SOMEONE"))


func slot_of(id: int) -> int:
	return int(peers.get(id, {}).get("slot", 0))


func set_ready(id: int, on: bool) -> void:
	if peers.has(id):
		peers[id].ready = on


func all_ready() -> bool:
	for k in peers:
		if not bool(peers[k].ready):
			return false
	return not peers.is_empty()


func not_ready() -> int:
	var n := 0
	for k in peers:
		n += 0 if bool(peers[k].ready) else 1
	return n


func clear_ready() -> void:
	for k in peers:
		peers[k].ready = false


func ids() -> Array:
	var out := peers.keys()
	out.sort()
	return out


func names() -> Dictionary:
	var out := {}
	for k in peers:
		out[k] = peers[k].name
	return out


func to_wire() -> Dictionary:
	return peers.duplicate(true)


## Replaces the room with a host's wire copy; anything malformed is dropped.
func from_wire(d) -> void:
	peers.clear()
	if not d is Dictionary:
		return
	for k in (d as Dictionary):
		if not (k is int) or int(k) <= 0 or peers.size() >= NetProtocol.MAX_PLAYERS:
			continue
		var src = (d as Dictionary)[k]
		if not src is Dictionary:
			continue
		var c := NetProtocol.clean_peer_info(src, int(k))
		var sl = (src as Dictionary).get("slot", 0)
		var pg = (src as Dictionary).get("ping", 0)
		peers[int(k)] = {"name": c.name, "car": c.car, "loadout": c.loadout, "rating": c.rating,
			"ready": NetProtocol.is_true((src as Dictionary).get("ready", false)),
			"ping": clampi(int(pg), 0, 9999) if (pg is int or pg is float) else 0,
			"slot": clampi(int(sl), 0, NetProtocol.MAX_PLAYERS - 1) if (sl is int or sl is float) else 0}

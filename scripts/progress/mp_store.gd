# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name MpStore extends RefCounted
## Your multiplayer identity and record, on this machine only: racing name, rating, rounds and wins,
## head-to-head per rival name, the last address you joined and port you hosted on, and the daily
## placing-bonus tally (MpRating.DAILY_CAP). user://multiplayer.cfg; `--mp-file=<path>` for probes.
## Values are cleaned on load, so a hand-edited file can't break the game.

const PATH := "user://multiplayer.cfg"

static var file := PATH
static var _current: MpStore

var name := ""
var rating := MpRating.START
var rounds := 0
var wins := 0
var series_wins := 0
var h2h := {}  # rival name -> [wins, losses]
var last_address := ""
var port := NetProtocol.DEFAULT_PORT
var bonus_day := ""
var bonus_used := 0


static func get_current() -> MpStore:
	if _current == null:
		_current = load_from(String(LaunchArgs.get_value("mp-file", file)))
	return _current


static func save_current() -> int:
	return get_current().save_to(String(LaunchArgs.get_value("mp-file", file)))


static func load_from(path: String) -> MpStore:
	var s := MpStore.new()
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		return s
	s.name = NetProtocol.sanitize_name(cf.get_value("mp", "name", ""))
	var r = cf.get_value("mp", "rating", MpRating.START)
	s.rating = clampi(int(r), MpRating.MIN, MpRating.MAX) if (r is int or r is float) else MpRating.START
	s.rounds = _int(cf.get_value("mp", "rounds", 0))
	s.wins = _int(cf.get_value("mp", "wins", 0))
	s.series_wins = _int(cf.get_value("mp", "series_wins", 0))
	var a = cf.get_value("mp", "last_address", "")
	s.last_address = (a as String).substr(0, 120) if a is String else ""
	var p = cf.get_value("mp", "port", NetProtocol.DEFAULT_PORT)
	s.port = int(p) if (p is int or p is float) and NetProtocol.valid_port(int(p)) else NetProtocol.DEFAULT_PORT
	var d = cf.get_value("mp", "bonus_day", "")
	s.bonus_day = d if d is String and d.length() <= 10 else ""
	s.bonus_used = _int(cf.get_value("mp", "bonus_used", 0))
	var h = cf.get_value("mp", "h2h", {})
	if h is Dictionary:
		for k in (h as Dictionary):
			var n := NetProtocol.sanitize_name(k)
			var wl = (h as Dictionary)[k]
			if n != "" and wl is Array and (wl as Array).size() == 2:
				s.h2h[n] = [_int(wl[0]), _int(wl[1])]
	return s


static func _int(v) -> int:
	return clampi(int(v), 0, 1_000_000_000) if (v is int or v is float) and not is_nan(float(v)) else 0


func save_to(path: String) -> int:
	var cf := ConfigFile.new()
	cf.set_value("mp", "name", name)
	cf.set_value("mp", "rating", rating)
	cf.set_value("mp", "rounds", rounds)
	cf.set_value("mp", "wins", wins)
	cf.set_value("mp", "series_wins", series_wins)
	cf.set_value("mp", "last_address", last_address)
	cf.set_value("mp", "port", port)
	cf.set_value("mp", "bonus_day", bonus_day)
	cf.set_value("mp", "bonus_used", bonus_used)
	cf.set_value("mp", "h2h", h2h)
	return cf.save(path)


## The name to race under: the saved one, else "RACER" plus a stable-ish number.
func race_name() -> String:
	if name != "":
		return name
	return "RACER %d" % (100 + (int(Time.get_unix_time_from_system()) % 900))

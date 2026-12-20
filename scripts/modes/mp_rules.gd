# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name MpRules extends RefCounted
## Multiplayer race rules (pure; tests/test_mp_rules.gd). Every player drives the same seeded road in
## their own simulation ("same road, live ghosts"), so these rules only ever look at numbers each
## player reports: scores, metres, finish times, and the host's elimination order. The host runs
## rank() once and sends the rows to everyone, so every machine shows the same result.
##
##   duel      SCORE DUEL: 2:00 on the clock, highest banked score wins (normal gap/combo scoring)
##   drag      DRAG RUN: first to 5 km (sim time from GO); police are on; wrecks cost you time
##   knockout  KNOCKOUT: every 30 s the lowest banked score is out; last one driving wins
##
## Series: 1, 3 or 5 rounds; each round pays POINTS by place; most points takes the series.

const IDS := ["duel", "drag", "knockout"]
const DEFAULT := "duel"
const ROUND_CHOICES := [1, 3, 5]
const POINTS := [10, 6, 4, 3, 2, 1, 0, 0]
const DRAG_M := 5000.0
const KO_INTERVAL_S := 30.0
const DUEL_S := 120.0
const DRAG_CAP_S := 240.0  # a drag run that never reaches the line still ends
const FINAL_GRACE_S := 12.0  # host waits this long past the clock for missing final reports

const DEFS := {
	"duel": {"name": "SCORE DUEL", "tag": "2:00 · HIGH SCORE", "color": Color(1.0, 0.82, 0.35),
		"blurb": "Two minutes, same road. Thread gaps, bank combos. Highest banked score wins.",
		"police": false, "metric": "score"},
	"drag": {"name": "DRAG RUN", "tag": "FIRST TO 5 KM", "color": Color(0.3, 0.88, 1.0),
		"blurb": "First to 5 km wins. Every wreck costs you the time it takes to get going again. Cops are out.",
		"police": true, "metric": "distance"},
	"knockout": {"name": "KNOCKOUT", "tag": "LAST ONE DRIVING", "color": Color(1.0, 0.24, 0.32),
		"blurb": "Every 30 seconds the lowest banked score is cut. Bank before the cut. Last one driving wins.",
		"police": false, "metric": "score"},
}


static func has(id) -> bool:
	return id is String and DEFS.has(id)


static func def(id: String) -> Dictionary:
	return DEFS.get(id, DEFS[DEFAULT])


static func police(id: String) -> bool:
	return bool(def(id).police)


## Run clock for a race type: the duel's 2:00, the drag's safety cap, and enough knockout cuts for
## `racers` players plus a little slack (the host ends it at the last cut anyway).
static func duration_s(id: String, racers: int, round_s := 0.0, ko_interval := KO_INTERVAL_S) -> float:
	match id:
		"drag":
			return DRAG_CAP_S if round_s <= 0.0 else round_s
		"knockout":
			return ko_interval * maxi(1, racers - 1) + 5.0
		_:
			return DUEL_S if round_s <= 0.0 else round_s


static func points_for(place: int) -> int:
	return POINTS[place - 1] if place >= 1 and place <= POINTS.size() else 0


static func step(id: String, dir: int) -> String:
	return IDS[posmod(IDS.find(id) + dir, IDS.size())] if IDS.has(id) else DEFAULT


static func step_rounds(n: int, dir: int) -> int:
	var i := ROUND_CHOICES.find(n)
	return ROUND_CHOICES[posmod((i if i >= 0 else 0) + dir, ROUND_CHOICES.size())]


## Knockout cut: the alive player with the lowest banked score. Ties go out by peer id (highest id
## first: the host is 1, so ties never favour a late joiner by accident; any fixed rule is fair as
## long as every machine uses the same one). -1 when fewer than two are alive.
static func knockout_pick(scores: Dictionary, alive: Array) -> int:
	if alive.size() < 2:
		return -1
	var pick := -1
	var low := 0
	for id in alive:
		var s := int(scores.get(id, 0))
		if pick < 0 or s < low or (s == low and int(id) > pick):
			pick = int(id)
			low = s
	return pick


## Live order for the HUD: entries are {id, score, progress, out (bool), finish_t (-1 = no)}.
## Score races: by score; drag: finishers by time, then by metres. Eliminated players last, in
## reverse order of their cut (`out_order`: first cut first).
static func live_order(type: String, entries: Array, out_order: Array = []) -> Array:
	var rows := entries.duplicate()
	var drag := String(def(type).metric) == "distance"
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ao := bool(a.get("out", false))
		var bo := bool(b.get("out", false))
		if ao != bo:
			return not ao
		if ao and bo:
			return out_order.find(a.id) > out_order.find(b.id)
		if drag:
			var af := float(a.get("finish_t", -1.0))
			var bf := float(b.get("finish_t", -1.0))
			if (af >= 0.0) != (bf >= 0.0):
				return af >= 0.0
			if af >= 0.0 and af != bf:
				return af < bf
			if float(a.progress) != float(b.progress):
				return float(a.progress) > float(b.progress)
		elif int(a.score) != int(b.score):
			return int(a.score) > int(b.score)
		return int(a.id) < int(b.id))
	var out := []
	for r in rows:
		out.append(int(r.id))
	return out


## The host's final ranking. `finals`: id -> NetProtocol.clean_final dictionary (missing = never
## reported: DNF). `racers`: every id that started. `out_order`: knockout cuts in order (a racer
## who dropped mid-race is added there by the host too). Returns rows, best first:
## {id, place, score, best_combo, top_kmh, wrecks, dist, finish_t, status, points}
## status: "WIN" (knockout survivor), "FIN" (drag line), "OUT" (cut), "DNF" (no report), "" (normal).
static func rank(type: String, finals: Dictionary, racers: Array, out_order: Array = []) -> Array:
	var rows := []
	for id in racers:
		var f: Dictionary = finals.get(id, {})
		var r := {"id": int(id), "score": int(f.get("score", 0)), "best_combo": int(f.get("best_combo", 0)),
			"top_kmh": int(round(float(f.get("top_kmh", 0.0)))), "wrecks": int(f.get("wrecks", 0)),
			"dist": int(round(float(f.get("dist", 0.0)))), "finish_t": float(f.get("finish_t", -1.0)),
			"status": "" if not f.is_empty() else "DNF"}
		if type == "drag" and r.finish_t >= 0.0:
			r.status = "FIN"
		if type == "knockout":
			if out_order.has(int(id)):
				r.status = "OUT"
			elif not f.is_empty():
				r.status = "WIN"
		rows.append(r)
	if type == "knockout":  # only a lone survivor wins; an unfinished knockout (host gone) has none
		var standing := 0
		for r in rows:
			standing += 1 if String(r.status) == "WIN" else 0
		if standing > 1:
			for r in rows:
				if String(r.status) == "WIN":
					r.status = ""
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ad := String(a.status) == "DNF"
		var bd := String(b.status) == "DNF"
		if type == "knockout":
			# never cut (and reported) > cut later > cut earlier > never reported
			var ka := _ko_key(a, out_order)
			var kb := _ko_key(b, out_order)
			if ka != kb:
				return ka > kb
		if ad != bd:
			return bd
		if type == "drag":
			var af := float(a.finish_t)
			var bf := float(b.finish_t)
			if (af >= 0.0) != (bf >= 0.0):
				return af >= 0.0
			if af >= 0.0 and af != bf:
				return af < bf
			if int(a.dist) != int(b.dist):
				return int(a.dist) > int(b.dist)
		if int(a.score) != int(b.score):
			return int(a.score) > int(b.score)
		if int(a.best_combo) != int(b.best_combo):
			return int(a.best_combo) > int(b.best_combo)
		return int(a.id) < int(b.id))
	for i in rows.size():
		rows[i].place = i + 1
		rows[i].points = points_for(i + 1) if String(rows[i].status) != "DNF" else 0
	return rows


static func _ko_key(r: Dictionary, out_order: Array) -> int:
	var i := out_order.find(r.id)
	if i >= 0:
		return i
	return -1 if String(r.status) == "DNF" else 100000


## Series standings after adding one round's rows: `table` id -> {points, wins, rounds} (mutated).
static func add_round(table: Dictionary, rows: Array) -> void:
	for r in rows:
		var e: Dictionary = table.get(r.id, {"points": 0, "wins": 0, "rounds": 0})
		e.points = int(e.points) + int(r.points)
		e.wins = int(e.wins) + (1 if int(r.place) == 1 else 0)
		e.rounds = int(e.rounds) + 1
		table[r.id] = e


## Series order: points, then round wins, then id. Returns ids.
static func series_order(table: Dictionary) -> Array:
	var ids := table.keys()
	ids.sort_custom(func(a, b) -> bool:
		var ea: Dictionary = table[a]
		var eb: Dictionary = table[b]
		if int(ea.points) != int(eb.points):
			return int(ea.points) > int(eb.points)
		if int(ea.wins) != int(eb.wins):
			return int(ea.wins) > int(eb.wins)
		return int(a) < int(b))
	return ids


## One line every peer prints for a round's result (the net smoke compares them across peers).
static func result_line(round_no: int, type: String, rows: Array, names: Dictionary) -> String:
	var parts := []
	for r in rows:
		parts.append("%d.%s:%d:%s:%d" % [int(r.place), String(names.get(r.id, "?")).replace(" ", "_"), int(r.score),
			String(r.status) if String(r.status) != "" else "-", int(r.points)])
	return "MP_RESULTS round=%d type=%s rows=%s" % [round_no, type, ",".join(parts)]


## "+1,240" points or "+85 M" gap text for the HUD (the rival ahead/behind).
static func gap_text(type: String, diff: float) -> String:
	if String(def(type).metric) == "distance":
		return "%s%d M" % ["+" if diff >= 0.0 else "-", int(absf(diff))]
	return "%s%s" % ["+" if diff >= 0.0 else "-", Hud._fmt(int(absf(diff)))]


## Seconds to the next knockout cut, given seconds since GO.
static func next_cut_in(elapsed: float, interval := KO_INTERVAL_S) -> float:
	return interval - fposmod(elapsed, interval)


## Cut index reached at `elapsed` s (1 = the first cut at `interval`).
static func cut_index(elapsed: float, interval := KO_INTERVAL_S) -> int:
	return int(floor(elapsed / interval + 0.0001))

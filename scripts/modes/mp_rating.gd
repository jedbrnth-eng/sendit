# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name MpRating extends RefCounted
## Multiplayer rating, head-to-head records and the XP bonus for a placing (pure;
## tests/test_mp_rating.gd). Saved on this machine only (MpStore): everyone keeps their own numbers.
##
## Rating: Elo over every pair in the round (you vs each rival, win/draw/loss by place), K split
## across the rivals so an 8-player round moves you about as much as a 1-v-1.
## Bonus: up to BONUS_MAX XP for the placing, only with 2+ racers, and at most DAILY_CAP a day, on
## top of the normal (already capped) run reward. Farming a friend's empty client gets you little.

const START := 1000
const MIN := 100
const MAX := 4000
const K := 32.0
const BONUS_MAX := 200
const DAILY_CAP := 1000


static func expected(r_me: float, r_them: float) -> float:
	return 1.0 / (1.0 + pow(10.0, (r_them - r_me) / 400.0))


## My new rating after a round. `places`: id -> place (1 = first); `ratings`: id -> rating as each
## player reported it in the lobby (clamped). Returns my new rating (MIN..MAX).
static func update(me: int, ratings: Dictionary, places: Dictionary) -> int:
	var mine := clampf(float(ratings.get(me, START)), MIN, MAX)
	var rivals := []
	for id in places:
		if int(id) != me:
			rivals.append(id)
	if rivals.is_empty() or not places.has(me):
		return int(round(mine))
	var k := K / float(rivals.size())
	var delta := 0.0
	for id in rivals:
		var theirs := clampf(float(ratings.get(id, START)), MIN, MAX)
		var s := 0.5
		if int(places[me]) < int(places[id]):
			s = 1.0
		elif int(places[me]) > int(places[id]):
			s = 0.0
		delta += k * (s - expected(mine, theirs))
	return clampi(int(round(mine + delta)), MIN, MAX)


## Head-to-head: `h2h` rival name -> [wins, losses] (mutated) after one round's places.
static func record_h2h(h2h: Dictionary, me: int, places: Dictionary, names: Dictionary) -> void:
	if not places.has(me):
		return
	for id in places:
		if int(id) == me:
			continue
		var n := String(names.get(id, ""))
		if n == "":
			continue
		var wl: Array = h2h.get(n, [0, 0])
		if int(places[me]) < int(places[id]):
			wl = [int(wl[0]) + 1, int(wl[1])]
		elif int(places[me]) > int(places[id]):
			wl = [int(wl[0]), int(wl[1]) + 1]
		h2h[n] = wl
	# keep the file small: the 40 most-played rivals
	if h2h.size() > 40:
		var keys := h2h.keys()
		keys.sort_custom(func(a, b) -> bool:
			return int(h2h[a][0]) + int(h2h[a][1]) > int(h2h[b][0]) + int(h2h[b][1]))
		for i in range(40, keys.size()):
			h2h.erase(keys[i])


## Placing bonus before the daily cap: first gets BONUS_MAX, last 0, linear between. 0 solo.
static func place_bonus(place: int, racers: int) -> int:
	if racers < 2 or place < 1 or place > racers:
		return 0
	return int(round(BONUS_MAX * float(racers - place) / float(racers - 1)))


## How much of `bonus` can still be paid today. `used`: bonus XP already paid on `day`.
static func capped_bonus(bonus: int, used: int, day: String, today: String) -> int:
	var already := used if day == today else 0
	return clampi(bonus, 0, maxi(0, DAILY_CAP - already))


## "3-1" for the HUD and podium.
static func h2h_text(wl) -> String:
	if not wl is Array or (wl as Array).size() != 2:
		return "0-0"
	return "%d-%d" % [int(wl[0]), int(wl[1])]

# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name DailyChallenge
## Daily challenge rules, pure (tests/test_modes.gd):
##   - the date (UTC, "YYYY-MM-DD") hashes to the round seed with a fixed FNV-1a, so every copy of
##     the game builds the same traffic, cops and hazards that day;
##   - the first run you start that day is the ranked attempt (it is used up at GO, so restarting
##     a bad start does not reroll it); later runs are practice and never touch the daily score;
##   - the profile keeps the ranked score per day (last DAYS_KEPT days), the best daily ever and a
##     streak of consecutive days played.
## Launch arg: --daily-date=YYYY-MM-DD pretends it is that day (proof runs, tests).

const DAYS_KEPT := 30


## Today's key, UTC so the day flips at the same moment for everyone.
static func today_key() -> String:
	var forced := String(LaunchArgs.get_value("daily-date", ""))
	if is_key(forced):
		return forced
	return key_for(Time.get_date_dict_from_system(true))


static func key_for(d: Dictionary) -> String:
	return "%04d-%02d-%02d" % [int(d.get("year", 2000)), int(d.get("month", 1)), int(d.get("day", 1))]


static func is_key(k: String) -> bool:
	if k.length() != 10 or k[4] != "-" or k[7] != "-":
		return false
	for i in [0, 1, 2, 3, 5, 6, 8, 9]:
		if not k[i].is_valid_int():
			return false
	var m := int(k.substr(5, 2))
	var d := int(k.substr(8, 2))
	return m >= 1 and m <= 12 and d >= 1 and d <= 31


## 32-bit FNV-1a of the key, masked to a positive 31-bit seed. Fixed maths (not String.hash()), so
## the seed cannot change with the engine version or platform.
static func seed_for(key: String) -> int:
	var h := 2166136261
	for b in ("sendit-daily:" + key).to_utf8_buffer():
		h = h ^ b
		h = (h * 16777619) & 0xFFFFFFFF
	return h & 0x7FFFFFFF


## Days between two keys (b - a); 0 for bad keys.
static func days_between(a: String, b: String) -> int:
	if not is_key(a) or not is_key(b):
		return 0
	return int(round((_unix(b) - _unix(a)) / 86400.0))


static func _unix(k: String) -> int:
	return Time.get_unix_time_from_datetime_dict({"year": int(k.substr(0, 4)), "month": int(k.substr(5, 2)),
		"day": int(k.substr(8, 2)), "hour": 12, "minute": 0, "second": 0})


## Fresh daily state (lives in Profile.career["daily"]).
static func empty_state() -> Dictionary:
	return {"scores": {}, "attempted": "", "best": 0, "best_day": "", "streak": 0, "last_day": "", "plays": 0}


## Has today's ranked attempt been used?
static func attempted(state: Dictionary, key: String) -> bool:
	return String(state.get("attempted", "")) == key


## Start a daily run. Returns true when this is the ranked attempt (and marks it used + streak).
static func begin(state: Dictionary, key: String) -> bool:
	if attempted(state, key):
		return false
	var last := String(state.get("last_day", ""))
	var gap := days_between(last, key) if last != "" else 0
	state["streak"] = int(state.get("streak", 0)) + 1 if gap == 1 else 1
	state["last_day"] = key
	state["attempted"] = key
	state["plays"] = int(state.get("plays", 0)) + 1
	var scores: Dictionary = state.get("scores", {})
	scores[key] = 0  # an abandoned ranked run scores 0, it is still used up
	state["scores"] = scores
	_trim(state)
	return true


## Record the ranked run's score. Returns {ranked, score, best, new_best}.
static func submit(state: Dictionary, key: String, score: int, ranked: bool) -> Dictionary:
	var best := int(state.get("best", 0))
	if not ranked:
		return {"ranked": false, "score": score, "best": best, "new_best": false, "today": today_score(state, key)}
	var scores: Dictionary = state.get("scores", {})
	scores[key] = maxi(0, score)
	state["scores"] = scores
	var nb := score > best
	if nb:
		state["best"] = score
		state["best_day"] = key
	return {"ranked": true, "score": score, "best": maxi(best, score), "new_best": nb, "today": score}


static func today_score(state: Dictionary, key: String) -> int:
	return int((state.get("scores", {}) as Dictionary).get(key, -1))


static func _trim(state: Dictionary) -> void:
	var scores: Dictionary = state.get("scores", {})
	var keys := scores.keys()
	keys.sort()
	while keys.size() > DAYS_KEPT:
		scores.erase(keys.pop_front())

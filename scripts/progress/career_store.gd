# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name CareerStore
## Saves/loads Profile.career (Career) in the profile file's [career] section (profile version 3).
## Every value read back is type-checked and clamped; contracts and achievements are rebuilt from
## their tables (an edited file cannot inflate rewards). A version 1/2 save has no [career] section
## and simply starts a fresh career: contracts rolled, totals zero, nothing lost.
## Unit-tested by tests/test_contracts.gd (round trip, hostile values, old saves).

const SECTION := "career"
const CAP := 1 << 30


static func write(cf: ConfigFile, p: Profile) -> void:
	Career.ensure(p)
	var c := p.career
	cf.set_value(SECTION, "contracts", c.contracts)
	cf.set_value(SECTION, "contract_seed", int(c.contract_seed))
	cf.set_value(SECTION, "contract_counter", int(c.contract_counter))
	cf.set_value(SECTION, "achievements", (c.achievements as Dictionary).keys())
	cf.set_value(SECTION, "totals", c.totals)
	cf.set_value(SECTION, "mode_best", c.mode_best)
	cf.set_value(SECTION, "modes_played", (c.modes_played as Dictionary).keys())
	cf.set_value(SECTION, "daily", c.daily)


static func read(cf: ConfigFile, p: Profile) -> void:
	p.career = {}
	if not cf.has_section(SECTION):
		Career.ensure(p)  # old save: fresh career
		return
	var c := Career.fresh(_int(cf.get_value(SECTION, "contract_seed", 1)))
	c.contract_counter = _int(cf.get_value(SECTION, "contract_counter", 0))
	var raw = cf.get_value(SECTION, "contracts", [])
	if raw is Array:
		var kinds := []
		for r in raw:
			var ct := Contracts.sanitize(r)
			if not ct.is_empty() and not kinds.has(ct.kind) and c.contracts.size() < Contracts.COUNT:
				kinds.append(ct.kind)
				c.contracts.append(ct)
	var ach = cf.get_value(SECTION, "achievements", [])
	if ach is Array:
		for id in ach:
			if id is String and Achievements.has(id):
				c.achievements[id] = true
	var tot = cf.get_value(SECTION, "totals", {})
	if tot is Dictionary:
		for k in Career.TOTAL_KEYS:
			var v = tot.get(k, 0)
			c.totals[k] = _num(v) if k in ["km", "zen_km", "max_kmh", "max_mult"] else _int(v)
	var mb = cf.get_value(SECTION, "mode_best", {})
	if mb is Dictionary:
		for m in mb:
			if m is String and GameModes.has(m):
				c.mode_best[m] = _int(mb[m])
	var mp = cf.get_value(SECTION, "modes_played", [])
	if mp is Array:
		for m in mp:
			if m is String and GameModes.has(m):
				c.modes_played[m] = true
	c.totals.modes_played = (c.modes_played as Dictionary).size()
	c.daily = _daily(cf.get_value(SECTION, "daily", {}))
	p.career = c
	Career.ensure(p)


static func _daily(raw) -> Dictionary:
	var d := DailyChallenge.empty_state()
	if not raw is Dictionary:
		return d
	var sc = raw.get("scores", {})
	if sc is Dictionary:
		for k in sc:
			if k is String and DailyChallenge.is_key(k):
				d.scores[k] = _int(sc[k])
	for k in ["attempted", "best_day", "last_day"]:
		var v = raw.get(k, "")
		d[k] = v if v is String and DailyChallenge.is_key(v) else ""
	for k in ["best", "streak", "plays"]:
		d[k] = _int(raw.get(k, 0))
	DailyChallenge._trim(d)
	return d


static func _int(v) -> int:
	return ProfileStore._int(v, CAP)


static func _num(v) -> float:
	if (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v)):
		return clampf(float(v), 0.0, 1e9)
	return 0.0

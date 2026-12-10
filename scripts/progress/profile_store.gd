# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name ProfileStore
## Saves/loads the Profile as a versioned ConfigFile (user://profile.cfg). Writes go to a temp file
## that is renamed over the real one (atomic: a crash mid-write never leaves a half file). A corrupt
## or unknown-version file is moved aside to <path>.corrupt and the game starts from defaults; every
## value read back is type-checked and clamped. Never crashes. Unit-tested by test_profile_store.gd.

const PATH := "user://profile.cfg"
## 2: level-up crates (crates, crate_seed). A version-1 save gets one welcome crate on load.
## 3: [career] section (modes, contracts, achievements: CareerStore). Older saves start a fresh career.
const VERSION := 3

## Where it lives (launch arg --profile-file=<path> overrides it, for probes and tests).
static var file := PATH
## The live profile (loaded on first use).
static var current: Profile
## Set when a load moved an unreadable file aside: that backup's path (the title screen tells the
## player once, see take_recovery_note()).
static var recovery_note := ""


static func get_current() -> Profile:
	if current == null:
		current = load_from(file)
	return current


static func save_current() -> int:
	if current == null:
		return OK
	return save_to(current, file)


static func save_to(p: Profile, path := "") -> int:
	if path == "":
		path = file
	var cf := ConfigFile.new()
	cf.set_value("meta", "version", VERSION)
	cf.set_value("profile", "xp", p.xp)
	cf.set_value("profile", "credits", p.credits)
	cf.set_value("profile", "runs", p.runs)
	cf.set_value("profile", "owned", p.owned.keys())
	cf.set_value("profile", "goal_seed", p.goal_seed)
	cf.set_value("profile", "goal_counter", p.goal_counter)
	cf.set_value("profile", "goals", p.goals)
	cf.set_value("profile", "crates", p.crates)
	cf.set_value("profile", "crate_seed", p.crate_seed)
	CareerStore.write(cf, p)
	for car in p.loadouts:
		cf.set_value("loadout", car, p.loadouts[car])
	for car in p.plates:
		cf.set_value("plates", car, p.plates[car])
	var tmp := path + ".tmp"
	var err := cf.save(tmp)
	if err != OK:
		return err
	return DirAccess.rename_absolute(_abs(tmp), _abs(path))


static func load_from(path := "") -> Profile:
	if path == "":
		path = file
	var p := Profile.new()
	if not FileAccess.file_exists(path):
		p.goal_seed = _fresh_seed()
		p.crate_seed = _fresh_seed()
		p.ensure_goals()
		Career.ensure(p)
		return p
	var cf := ConfigFile.new()
	var ok := cf.load(path) == OK and cf.get_value("meta", "version", -1) is int \
		and int(cf.get_value("meta", "version", -1)) >= 1 and int(cf.get_value("meta", "version", -1)) <= VERSION
	if not ok:
		push_warning("profile: %s unreadable or unknown version; kept as .corrupt, starting fresh" % path)
		var backup := backup_path(path)
		DirAccess.rename_absolute(_abs(path), _abs(backup))
		recovery_note = backup
		p.goal_seed = _fresh_seed()
		p.crate_seed = _fresh_seed()
		p.ensure_goals()
		Career.ensure(p)
		return p
	p.xp = _int(cf.get_value("profile", "xp", 0), Profile.MAX_XP)
	p.credits = _int(cf.get_value("profile", "credits", 0), Profile.MAX_CREDITS)
	p.runs = _int(cf.get_value("profile", "runs", 0), 1 << 30)
	var owned = cf.get_value("profile", "owned", [])
	if owned is Array:
		for raw in owned:
			if not raw is String:
				continue
			var id: String = raw
			if id.begins_with("car_"):
				id = "car_" + CarCatalog.canonical(id.substr(4))  # retired car unlocks -> replacement
			if UnlockCatalog.has_item(id):
				p.owned[id] = true
	p.goal_seed = _int(cf.get_value("profile", "goal_seed", 1), 1 << 30)
	p.goal_counter = _int(cf.get_value("profile", "goal_counter", 0), 1 << 30)
	var goals = cf.get_value("profile", "goals", [])
	if goals is Array:
		for g in goals:
			if g is Dictionary and Goals.KINDS.has(g.get("kind", "")) and p.goals.size() < Profile.GOAL_COUNT:
				# Text and rewards are rebuilt from kind + target, so an edited file can't inflate them.
				var tier := Goals.tier_for(p.level())
				var target := Goals.valid_target(g.kind, _int(g.get("target", 0), 1 << 30), p.level())
				p.goals.append({"kind": g.kind, "target": target, "text": Goals.text(g.kind, target),
					"xp": 120 + 40 * tier, "credits": 150 + 75 * tier})
	p.ensure_goals()
	for key in _car_keys(cf, "loadout"):
		var car := CarCatalog.canonical(key)
		var lo = cf.get_value("loadout", key, {})
		if not CarCatalog.has(car) or not lo is Dictionary:
			continue
		for slot in lo:
			var id = lo[slot]
			if id is String:
				p.equip(car, id)  # refuses unknown / unowned / wrong-slot ids
	for key in _car_keys(cf, "plates"):
		var car := CarCatalog.canonical(key)
		var t = cf.get_value("plates", key, "")
		if CarCatalog.has(car) and t is String:
			p.set_plate(car, t)
	_load_crates(cf, p)
	CareerStore.read(cf, p)
	return p


## Crates (version 2+). A save from before crates (no crates key) gets ONE welcome crate, not one
## per level already reached, so nobody gets a flood. Its seed comes from goal_seed: stable, so
## loading the same old file twice rolls the same welcome crate.
static func _load_crates(cf: ConfigFile, p: Profile) -> void:
	var had := cf.has_section_key("profile", "crates")
	p.crate_seed = _int(cf.get_value("profile", "crate_seed", 0), 1 << 30)
	if p.crate_seed == 0:
		p.crate_seed = (p.goal_seed * 7919 + 17) & 0x3FFFFFFF
	if not had:
		Crates.award_welcome(p)
		return
	var raw = cf.get_value("profile", "crates", [])
	if not raw is Array:
		return
	for c in raw:
		var ok := Crates.sanitize(c)
		if not ok.is_empty() and p.crates.size() < Crates.MAX_PENDING:
			p.crates.append(ok)


## Where an unreadable file is moved: <path>.corrupt, or a numbered name when that backup already
## exists (an older backup is never overwritten).
static func backup_path(path: String) -> String:
	var b := path + ".corrupt"
	var n := 2
	while FileAccess.file_exists(b):
		b = "%s.corrupt%d" % [path, n]
		n += 1
	return b


## The pending recovery backup path ("" when none), cleared so it is reported once.
static func take_recovery_note() -> String:
	var n := recovery_note
	recovery_note = ""
	return n


## Car keys of a per-car section, with retired ids (CarCatalog.ALIASES) moved to their replacement.
## A retired key is dropped when the file also holds its replacement: the newer car's data wins.
static func _car_keys(cf: ConfigFile, section: String) -> Array:
	var out := []
	if not cf.has_section(section):
		return out
	var keys := cf.get_section_keys(section)
	for key in keys:
		var car := CarCatalog.canonical(key)
		if car != key and keys.has(car):
			continue
		out.append(key)
	return out


static func _int(v, cap: int) -> int:
	if v is int:
		return clampi(v, 0, cap)
	if v is float and not is_nan(v) and not is_inf(v):
		return clampi(int(clampf(v, 0.0, float(cap))), 0, cap)
	return 0


static func _abs(p: String) -> String:
	return ProjectSettings.globalize_path(p) if p.begins_with("user://") or p.begins_with("res://") else p


static func _fresh_seed() -> int:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return rng.randi() & 0x3FFFFFFF

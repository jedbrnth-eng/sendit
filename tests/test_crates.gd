# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends RefCounted
## Level-up crates (scripts/progress/crates.gd): deterministic rolls, guaranteed milestone cars,
## no duplicates, credits fallback, grant rules, save round trip and the old-save welcome crate.

var runner
const DIR := "user://test_crates"


func _path(n: String) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var p := "%s/%s.cfg" % [DIR, n]
	for f in [p, p + ".tmp", p + ".corrupt"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	return p


func _profile(seed := 1234, xp := 0) -> Profile:
	var p := Profile.new()
	p.crate_seed = seed
	p.goal_seed = 5
	p.xp = xp
	return p


func test_roll_is_deterministic() -> void:
	for l in range(2, XpCurve.MAX_LEVEL + 1):
		var a := Crates.roll(_profile(77, XpCurve.total_for(l)), l)
		var b := Crates.roll(_profile(77, XpCurve.total_for(l)), l)
		runner.check(JSON.stringify(a) == JSON.stringify(b), "same seed + level -> same crate (L%d)" % l)
	# Different seeds give different crates somewhere (not one fixed table for everyone).
	var differ := 0
	for l in range(2, 30):
		if milestone(l):
			continue
		var x := Crates.roll(_profile(1, XpCurve.total_for(l)), l)
		var y := Crates.roll(_profile(999, XpCurve.total_for(l)), l)
		if x.id != y.id:
			differ += 1
	runner.check(differ >= 5, "seeds change rolls (%d levels differ)" % differ)


func milestone(l: int) -> bool:
	return Crates.milestone_car(l) != ""


## Cars a career delivers through crates (every car unlock above level 1).
func _car_milestones() -> int:
	var n := 0
	for it in UnlockCatalog.ITEMS:
		if it.slot == "car" and int(it.level) > 1:
			n += 1
	return n


func test_every_car_has_its_own_unlock_level() -> void:
	# milestone_car() hands out the first car at a level: two cars on one level would lose one.
	var levels := {}
	for it in UnlockCatalog.ITEMS:
		if it.slot == "car" and int(it.level) > 1:
			runner.check(not levels.has(int(it.level)), "%s has its own level (L%d also %s)" % [it.id, int(it.level), levels.get(int(it.level), "")])
			levels[int(it.level)] = it.id


func test_milestone_cars_are_guaranteed() -> void:
	var cars := 0
	for it in UnlockCatalog.ITEMS:
		if it.slot != "car" or int(it.level) <= 1:
			continue
		cars += 1
		for seed in [1, 2, 3, 4242, 99999]:
			var c := Crates.roll(_profile(seed, XpCurve.total_for(int(it.level))), int(it.level))
			runner.check(c.kind == "car" and c.id == it.id, "L%d crate holds %s (seed %d, got %s)" % [int(it.level), it.id, seed, c.id])
	runner.check(cars >= 8, "every car milestone checked (%d)" % cars)
	# Unlock levels unchanged: the crate only delivers, it never moves a car.
	runner.check(int(UnlockCatalog.get_item("car_kaze").level) == 5 and int(UnlockCatalog.get_item("car_vesper").level) == 30,
		"car unlock levels unchanged")


func test_whole_career_has_no_duplicates() -> void:
	# Level 1 -> 50 one level at a time, opening every crate: no part ever arrives twice.
	for seed in [1, 2, 3, 77, 31337]:
		var p := _profile(seed)
		var seen := {}
		var cars := []
		for l in range(2, XpCurve.MAX_LEVEL + 1):
			var before := p.level()
			p.xp = XpCurve.total_for(l)
			Crates.award_levels(p, before, p.level())
			var r := Crates.open_next(p)
			runner.check(not r.is_empty(), "a crate per level (L%d)" % l)
			if r.kind == "part":
				runner.check(not seen.has(r.id), "no duplicate part %s (seed %d)" % [r.id, seed])
				seen[r.id] = true
				var it := UnlockCatalog.get_item(r.id)
				runner.check(int(it.level) <= l + Crates.LOOKAHEAD, "part within lookahead")
				runner.check(int(it.price) > 0, "never a free level item")
			elif r.kind == "car":
				cars.append(r.id)
			runner.check(not r.dupe, "no duplicate grants along a normal career")
		runner.check(cars.size() == _car_milestones(), "all %d unlockable cars delivered (seed %d: %s)" % [_car_milestones(), seed, cars])
		runner.check(p.crates.is_empty(), "every crate opened")


func test_two_crates_in_one_run_never_hold_the_same_part() -> void:
	var p := _profile(5)
	p.xp = XpCurve.total_for(XpCurve.MAX_LEVEL)
	var got := Crates.award_levels(p, 1, XpCurve.MAX_LEVEL)
	runner.check(got.size() == XpCurve.MAX_LEVEL - 1, "49 crates for 49 levels (got %d)" % got.size())
	var ids := {}
	for c in got:
		if c.kind == "part":
			runner.check(not ids.has(c.id), "pending crates hold distinct parts (%s)" % c.id)
			ids[c.id] = true


func test_credits_when_nothing_left() -> void:
	var p := _profile(9, XpCurve.total_for(20))
	for it in UnlockCatalog.ITEMS:
		p.owned[it.id] = true
	var c := Crates.roll(p, 21)
	runner.check(c.kind == "credits" and c.credits == Crates.fallback_credits(21) and c.credits > 0, "everything owned -> credits")
	var cr := p.credits
	Crates.grant(p, c)
	runner.check(p.credits == cr + c.credits, "credits paid")


func test_bought_before_opening_converts_to_credits() -> void:
	var l := 2
	while milestone(l):   # the first level without a car (car levels move as the garage grows)
		l += 1
	var p := _profile(11, XpCurve.total_for(l))
	var c := Crates.roll(p, l)
	runner.check(c.kind == "part", "L%d rolls a part" % l)
	p.owned[c.id] = true  # bought in the garage before opening
	var cr := p.credits
	var r := Crates.grant(p, c)
	runner.check(r.dupe and r.kind == "credits", "duplicate -> credits")
	runner.check(p.credits == cr + Crates.duplicate_credits(UnlockCatalog.get_item(c.id)), "duplicate credits paid")


func test_grant_part_and_car() -> void:
	var p := _profile(3, XpCurve.total_for(5))
	var car := Crates.roll(p, 5)
	runner.check(car.kind == "car" and car.id == "car_kaze", "L5 = KAZE RT")
	runner.check(not p.can_drive("kaze"), "not drivable before the crate (it costs CR in the garage)")
	Crates.grant(p, car)
	runner.check(p.can_drive("kaze"), "crate delivers the car")
	var pl := 6
	while milestone(pl):   # the next level whose crate holds a part
		pl += 1
	var part := Crates.roll(p, pl)
	Crates.grant(p, part)
	runner.check(p.owns(part.id), "crate part owned")
	runner.check(p.equip("voltage", part.id), "and equippable")


func test_tiers_and_weights() -> void:
	runner.check(Crates.tier_of(UnlockCatalog.get_item("paint_black")) == "common", "cheap = common")
	runner.check(Crates.tier_of(UnlockCatalog.get_item("wheels_neon")) == "epic", "1800 = epic")
	runner.check(Crates.tier_of(UnlockCatalog.get_item("glow_rainbow")) == "legendary", "4000 = legendary")
	runner.check(Crates.tier_of(UnlockCatalog.get_item("car_kaze")) == "legendary", "cars legendary")
	for t in Crates.TIERS:
		runner.check(Crates.TIER_COLORS.has(t) and Crates.WEIGHTS.has(t), "tier %s has colour + weight" % t)
	# Over many seeds at L20, common shows up most and legendary least.
	var n := {}
	for s in 400:
		var c := Crates.roll(_profile(s + 1, XpCurve.total_for(21)), 21)
		n[c.tier] = int(n.get(c.tier, 0)) + 1
	runner.check(int(n.get("common", 0)) > int(n.get("epic", 0)) and int(n.get("epic", 0)) > int(n.get("legendary", 0)),
		"weights hold (%s)" % n)


func test_apply_run_awards_one_crate_per_level() -> void:
	var p := _profile(4)
	p.ensure_goals()
	var out := p.apply_run({"xp": XpCurve.total_for(4), "credits": 0}, {})
	runner.check(int(out.levels_gained) == out.crates.size(), "crates == levels gained (%d)" % out.crates.size())
	runner.check(p.crates.size() == out.crates.size(), "crates pending on the profile")
	var none := p.apply_run({"xp": 0, "credits": 0}, {})
	runner.check(none.crates.is_empty(), "no level, no crate")


func test_save_round_trip_and_sanitize() -> void:
	var path := _path("rt")
	var p := _profile(321, XpCurve.total_for(6))
	Crates.award_levels(p, 1, 6)
	p.crates.append({"level": 3, "kind": "part", "id": "not_real", "tier": "legendary", "credits": 0})
	p.crates.append({"level": 3, "kind": "credits", "id": "", "tier": "common", "credits": 999999})
	runner.check(ProfileStore.save_to(p, path) == OK, "saved")
	var q := ProfileStore.load_from(path)
	runner.check(q.crate_seed == 321, "seed back")
	runner.check(q.crates.size() == 6, "5 real crates + 1 credits crate back, bad id dropped (got %d)" % q.crates.size())
	runner.check(int(q.crates[5].credits) == Crates.fallback_credits(3), "credit amount rebuilt, not trusted")
	for i in 5:
		runner.check(q.crates[i].id == p.crates[i].id, "contents stable across reload (no reroll)")


func test_old_save_gets_one_welcome_crate() -> void:
	var path := _path("v1")
	var cf := ConfigFile.new()
	cf.set_value("meta", "version", 1)
	cf.set_value("profile", "xp", XpCurve.total_for(12) + 50)
	cf.set_value("profile", "credits", 4321)
	cf.set_value("profile", "owned", ["paint_magma", "car_kaze"])
	cf.set_value("profile", "goal_seed", 4242)
	cf.save(path)
	var p := ProfileStore.load_from(path)
	runner.check(p.level() == 12 and p.credits == 4321, "old progress kept")
	runner.check(p.crates.size() == 1, "exactly one welcome crate, not one per level (got %d)" % p.crates.size())
	runner.check(p.crates[0].salt == "welcome" and p.crates[0].kind != "car", "welcome crate rolls a part")
	runner.check(not FileAccess.file_exists(path + ".corrupt"), "old version is not treated as corrupt")
	var again := ProfileStore.load_from(path)
	runner.check(again.crates[0].id == p.crates[0].id, "same old file -> same welcome crate")
	# Saved back as v2: loading it again gives no second welcome crate.
	ProfileStore.save_to(p, path)
	var v2 := ProfileStore.load_from(path)
	runner.check(v2.crates.size() == 1, "no second welcome crate after save")
	Crates.open_next(v2)
	ProfileStore.save_to(v2, path)
	runner.check(ProfileStore.load_from(path).crates.is_empty(), "opened welcome crate stays opened")


func test_fresh_profile_starts_without_crates() -> void:
	var p := ProfileStore.load_from(_path("fresh"))
	runner.check(p.crates.is_empty(), "new players earn crates by levelling, none at start")
	runner.check(p.crate_seed > 0, "fresh crate seed")


func test_touch_bars_offer_crates() -> void:
	runner.check(TouchLayout.menu_buttons("title", false, 2)[0][2] == KEY_C, "title: CRATES button sends C")
	var no_crates := true
	for it in TouchLayout.menu_buttons("title"):
		no_crates = no_crates and not String(it[0]).begins_with("CRATES")
	runner.check(no_crates, "no crates, no button")
	var res := TouchLayout.menu_buttons("results", true, 1)
	runner.check(res.size() == 4 and res[2][2] == KEY_C and res[3][0] == "RUN AGAIN", "results: OPEN CRATE before RUN AGAIN")
	runner.check(TouchLayout.menu_buttons("garage", false, 3)[0][0] == "CRATES (3)", "garage: CRATES (n)")


func test_demo_crates() -> void:
	var p := _profile(8, XpCurve.total_for(9))
	var car := CrateScreen.demo_crate(p, "car_kaze")
	runner.check(car.kind == "car" and car.tier == "legendary" and int(car.level) == 5, "demo car crate")
	var part := CrateScreen.demo_crate(p, "wheels_neon")
	runner.check(part.kind == "part" and part.tier == "epic", "demo part crate")
	var cr := CrateScreen.demo_crate(p, "credits")
	runner.check(cr.kind == "credits" and int(cr.credits) > 0, "demo credits crate")

# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name Crates
## Level-up crates: every level gained awards one crate; old saves get one welcome crate.
## What a crate holds is rolled the moment it is awarded and stored with it, so reopening the game
## (or reloading a save) can never reroll it. The roll is deterministic from the profile's
## crate_seed + the crate's level + a salt, so tests are stable.
##
## Contents:
##   - A level that unlocks a car (UnlockCatalog milestone) ALWAYS holds that car: cars are never
##     luck-gated, the crate just delivers them.
##   - Any other level rolls one part the player does not own yet (paint, finish, wrap, wheels,
##     lights, extras), weighted by rarity tier, from parts unlocked up to LOOKAHEAD levels ahead.
##   - Nothing left to roll -> credits. A part that got bought between award and opening -> credits.
## No real money anywhere: crates only come from levelling up (no buying, no keys).
## Pure logic, unit-tested by tests/test_crates.gd.

const TIERS := ["common", "rare", "epic", "legendary"]
const TIER_NAMES := {"common": "COMMON", "rare": "RARE", "epic": "EPIC", "legendary": "LEGENDARY"}
## Rarity colours (SendIt palette: silver, cyan, violet, gold).
const TIER_COLORS := {
	"common": Color(0.82, 0.86, 0.95),
	"rare": Color(0.3, 0.88, 1.0),
	"epic": Color(0.78, 0.35, 1.0),
	"legendary": Color(1.0, 0.78, 0.25),
}
## Roll weights per tier (renormalised over the tiers that still have something to give).
const WEIGHTS := {"common": 55, "rare": 30, "epic": 12, "legendary": 3}
## A crate may hand out a part this many levels before the garage would sell it (the fun of a crate).
const LOOKAHEAD := 5
const MAX_PENDING := 64
const KINDS := ["car", "part", "credits"]


## Rarity of an unlock, from its garage price (cars are always legendary).
static func tier_of(it: Dictionary) -> String:
	if it.is_empty():
		return "common"
	if String(it.slot) == "car":
		return "legendary"
	var price := int(it.price)
	if price >= 4000:
		return "legendary"
	if price >= 1800:
		return "epic"
	if price >= 1000:
		return "rare"
	return "common"


static func color_of(tier: String) -> Color:
	return TIER_COLORS.get(tier, TIER_COLORS.common)


## The car a level unlocks ("" when none). Cars are guaranteed in that level's crate.
static func milestone_car(level: int) -> String:
	for it in UnlockCatalog.ITEMS:
		if String(it.slot) == "car" and int(it.level) == level and level > 1:
			return String(it.id)
	return ""


## Credits for a crate with nothing left to give (scales with level, round 50s).
static func fallback_credits(level: int) -> int:
	return int(round((250.0 + 25.0 * clampi(level, 1, XpCurve.MAX_LEVEL)) / 50.0)) * 50


## Credits for a part that is already owned when its crate is opened (half its price, min 250).
static func duplicate_credits(it: Dictionary) -> int:
	return maxi(250, int(round(int(it.get("price", 0)) * 0.5 / 50.0)) * 50)


## Parts a crate at `level` may hold for profile `p`: not owned, not already waiting in another
## crate, priced (free items come with the level anyway), unlocked by level + LOOKAHEAD.
static func candidates(p: Profile, level: int, exclude: Array = []) -> Array:
	var out := []
	for it in UnlockCatalog.ITEMS:
		if String(it.slot) == "car" or int(it.price) <= 0:
			continue
		if int(it.level) > level + LOOKAHEAD:
			continue
		if p.owns(it.id) or exclude.has(it.id):
			continue
		out.append(it)
	return out


## Roll one crate (pure: does not change `p`). Returns
## {level, salt, kind: car|part|credits, id, tier, credits}.
static func roll(p: Profile, level: int, salt := "", exclude: Array = []) -> Dictionary:
	var crate := {"level": level, "salt": salt, "kind": "credits", "id": "", "tier": "common", "credits": 0}
	var car := milestone_car(level) if salt == "" else ""
	if car != "" and not p.owned.has(car):
		crate.kind = "car"
		crate.id = car
		crate.tier = "legendary"
		return crate
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_for(p.crate_seed, level, salt)
	var pool := candidates(p, level, exclude)
	var by_tier := {}
	for it in pool:
		var t := tier_of(it)
		if not by_tier.has(t):
			by_tier[t] = []
		by_tier[t].append(it)
	var total := 0
	for t in TIERS:
		if by_tier.has(t):
			total += int(WEIGHTS[t])
	if total == 0:
		crate.credits = fallback_credits(level)
		return crate
	var r := rng.randi_range(0, total - 1)
	var pick := ""
	for t in TIERS:
		if not by_tier.has(t):
			continue
		r -= int(WEIGHTS[t])
		if r < 0:
			pick = t
			break
	var list: Array = by_tier[pick]
	var it: Dictionary = list[rng.randi_range(0, list.size() - 1)]
	crate.kind = "part"
	crate.id = String(it.id)
	crate.tier = pick
	return crate


## Stable 31-bit seed from the profile seed, the crate level and a salt.
static func seed_for(crate_seed: int, level: int, salt: String) -> int:
	return ("sendit-crate:%d:%d:%s" % [crate_seed, level, salt]).hash() & 0x7FFFFFFF


## Ids already promised by unopened crates (so two crates never hold the same part).
static func pending_ids(p: Profile) -> Array:
	var out := []
	for c in p.crates:
		if String(c.get("id", "")) != "":
			out.append(String(c.id))
	return out


## Award one crate per level in (from_level, to_level]. Returns the new crates.
static func award_levels(p: Profile, from_level: int, to_level: int) -> Array:
	var out := []
	for l in range(from_level + 1, mini(to_level, XpCurve.MAX_LEVEL) + 1):
		if p.crates.size() >= MAX_PENDING:
			break
		var c := roll(p, l, "", pending_ids(p))
		p.crates.append(c)
		out.append(c)
	return out


## The one-time crate for a save made before crates existed.
static func award_welcome(p: Profile) -> Dictionary:
	var c := roll(p, p.level(), "welcome", pending_ids(p))
	p.crates.append(c)
	return c


static func pending(p: Profile) -> int:
	return p.crates.size()


## Open the oldest crate: grant what it holds and remove it. Returns
## {crate, kind, id, tier, credits, duplicate}; empty when there is nothing to open.
## Callers save the profile straight after, so a crash or quit mid-animation keeps the reward.
static func open_next(p: Profile) -> Dictionary:
	if p.crates.is_empty():
		return {}
	var c: Dictionary = p.crates.pop_front()
	return grant(p, c)


## Apply one crate's contents to the profile (also used by the --crate-demo proof screen).
static func grant(p: Profile, c: Dictionary) -> Dictionary:
	var out := {"crate": c, "kind": String(c.kind), "id": String(c.id), "tier": String(c.tier),
		"credits": int(c.credits), "duplicate": false}
	match String(c.kind):
		"car":
			p.owned[String(c.id)] = true
		"part":
			var it := UnlockCatalog.get_item(String(c.id))
			if it.is_empty() or p.owned.has(String(c.id)):
				out.kind = "credits"
				out.credits = duplicate_credits(it)
				out.duplicate = true
			else:
				p.owned[String(c.id)] = true
	if String(out.kind) == "credits":
		p.credits = mini(Profile.MAX_CREDITS, p.credits + int(out.credits))
	return out


## A crate read back from a save, or {} when it is not valid (unknown kind/id, wrong slot).
static func sanitize(raw) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var d: Dictionary = raw
	var kind := String(d.get("kind", ""))
	if not KINDS.has(kind):
		return {}
	var level := clampi(int(d.get("level", 1)) if (d.get("level", 1) is int or d.get("level", 1) is float) else 1, 1, XpCurve.MAX_LEVEL)
	var id := String(d.get("id", "")) if d.get("id", "") is String else ""
	var salt := String(d.get("salt", "")) if d.get("salt", "") is String else ""
	var credits := 0
	var tier := "common"
	match kind:
		"car":
			var it := UnlockCatalog.get_item(id)
			if it.is_empty() or String(it.slot) != "car":
				return {}
			tier = "legendary"
		"part":
			var it := UnlockCatalog.get_item(id)
			if it.is_empty() or String(it.slot) == "car":
				return {}
			tier = tier_of(it)
		"credits":
			id = ""
			credits = fallback_credits(level)  # never trust a number from the file
	return {"level": level, "salt": salt, "kind": kind, "id": id, "tier": tier, "credits": credits}

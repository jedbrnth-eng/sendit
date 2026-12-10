# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name FxConfig extends RefCounted
## Game-feel switches (Settings rows, applied by Settings.apply) and the pure maths behind the
## effects, so they are unit-tested (tests/test_game_feel.gd) without a scene.
##   speed_fx   0 off, 1 lite (streaks + vignette, no blur taps: the phone path), 2 full (radial blur)
##   particles  0 off, 1 lite (half counts), 2 full: tyre smoke, crash debris and glass, scrape sparks
##   shake      camera shake on near misses and at top speed (crash shake stays: it is feedback)
##   slowmo     the short slow-motion flash on a big near miss
##   flash      combo-colour screen-edge flash and the police light wash
## Launch arg --fx=off|lite|full forces all of them for before/after proof runs.

const OFF := 0
const LITE := 1
const FULL := 2
const LEVEL_NAMES := ["OFF", "LITE", "FULL"]

static var speed_fx := FULL
static var particles := FULL
static var shake := true
static var slowmo := true
static var flash := true

## Slow-mo: real seconds held, the scale, and the gap between two (a chain of near misses must not
## turn the run into a slideshow).
const SLOWMO_SCALE := 0.3
const SLOWMO_HOLD_S := 0.32
const SLOWMO_EASE_S := 0.22
const SLOWMO_COOLDOWN_S := 8.0
const SLOWMO_MAX_CLEARANCE := 0.35
const SLOWMO_MIN_KMH := 190.0


## Settings defaults per platform: phones get the cheap path for the post pass and particles.
static func defaults(is_mobile: bool) -> Dictionary:
	return {
		"fx_speed": LITE if is_mobile else FULL,
		"fx_particles": LITE if is_mobile else FULL,
		"fx_shake": true,
		"fx_slowmo": true,
		"fx_flash": true,
	}


static func apply_values(v: Dictionary) -> void:
	speed_fx = clampi(int(v.get("fx_speed", FULL)), OFF, FULL)
	particles = clampi(int(v.get("fx_particles", FULL)), OFF, FULL)
	shake = bool(v.get("fx_shake", true))
	slowmo = bool(v.get("fx_slowmo", true))
	flash = bool(v.get("fx_flash", true))


## --fx=off|lite|full: one switch for every effect (proof runs, perf before/after).
static func apply_override(mode: String) -> void:
	match mode:
		"off":
			apply_values({"fx_speed": OFF, "fx_particles": OFF, "fx_shake": false, "fx_slowmo": false, "fx_flash": false})
		"lite":
			apply_values(defaults(true))
		"full":
			apply_values(defaults(false))


## Chase-cam FOV: wider with speed (squared, so cruising stays calm), plus a short kick on near misses.
static func fov_for(kmh: float, offset: float, kick: float) -> float:
	var sp := clampf(kmh / 280.0, 0.0, 1.0)
	return lerpf(62.0, 86.0, sp * sp) + offset + kick


## FOV kick (degrees) for a scored gap: closer and faster = bigger, never more than 6.
static func gap_fov_kick(clearance: float, kmh: float) -> float:
	var close := 1.0 - clampf(clearance / 2.5, 0.0, 1.0)
	var fast := clampf((kmh - 80.0) / 200.0, 0.0, 1.0)
	return minf(6.0, 1.5 + 4.5 * close * close * (0.4 + 0.6 * fast))


## Camera shake added by a near miss (a reward, so small next to a crash's 0.3..1.0).
static func gap_shake(clearance: float, split: bool) -> float:
	var close := 1.0 - clampf(clearance / 2.5, 0.0, 1.0)
	return 0.03 + 0.12 * close * close + (0.05 if split else 0.0)


## Top-speed rumble amplitude (metres of jitter) that the chase cam adds on its own.
static func speed_rumble(kmh: float) -> float:
	var sp := clampf(kmh / 280.0, 0.0, 1.0)
	var top := smoothstep(230.0, 300.0, kmh)
	return sp * sp * 0.003 + top * 0.006


static func slowmo_wanted(clearance: float, kmh: float, since_last_s: float, enabled: bool) -> bool:
	return enabled and clearance <= SLOWMO_MAX_CLEARANCE and kmh >= SLOWMO_MIN_KMH \
		and since_last_s >= SLOWMO_COOLDOWN_S


## Time scale `t` real seconds into a slow-mo: snap down, hold, ease back to 1.
static func slowmo_scale(t: float) -> float:
	if t < 0.0:
		return 1.0
	if t < SLOWMO_HOLD_S:
		return SLOWMO_SCALE
	var k := clampf((t - SLOWMO_HOLD_S) / SLOWMO_EASE_S, 0.0, 1.0)
	return lerpf(SLOWMO_SCALE, 1.0, k * k * (3.0 - 2.0 * k))


## Call-out for a scored gap: [tag, colour key]. Pure, so the HUD and tests agree.
static func gap_callout(clearance: float, split: bool) -> Array:
	if split:
		return ["THREAD THE NEEDLE!", "cyan"]
	if clearance < 0.35:
		return ["INSANE!", "pink"]
	if clearance < 1.0:
		return ["CLOSE!", "gold"]
	return ["NEAR MISS", "white"]


## Particle count for a base count at the current level (0 when off; lite halves, min 1).
static func count(base: int) -> int:
	match particles:
		OFF:
			return 0
		LITE:
			return maxi(1, base / 2)
	return base


## Police light wash strength from the nearest chaser's distance (m): 0 beyond 70 m.
static func wash_strength(dist_m: float) -> float:
	return clampf(1.0 - (dist_m - 12.0) / 58.0, 0.0, 1.0)

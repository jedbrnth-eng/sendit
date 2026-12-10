# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name Weather
## Weather and time of day for one run: clear night, rain, fog, dusk, neon city. Picked per run
## (Settings "weather": AUTO draws one from the round seed) or forced with --weather=<id>.
## Pure data + picking, unit-tested (tests/test_weather.gd). NightEnvironment applies the look,
## WeatherFx adds rain/spray/lens drops, Highway and RoadsideProps read the dressing knobs.
## Art direction (inspo board: NFS Heat rain, Forza fog, Shutoko sunset, No Hesi freeway): every
## variant keeps a dark base and puts its colour in light sources and their reflections.

const IDS := ["clear", "rain", "fog", "dusk", "neon"]
## Settings row labels: index 0 is AUTO (random per run), then one per id.
const LABELS := ["AUTO", "CLEAR NIGHT", "RAIN", "FOG", "DUSK", "NEON CITY"]
## AUTO weights (clear night stays the most common look).
const WEIGHTS := {"clear": 3, "rain": 3, "fog": 2, "dusk": 2, "neon": 2}

## The variant this run uses (set by NightEnvironment before the world is built).
static var current := "clear"

## Per-variant look. Colours are linear-ish sRGB picks matched to the board refs.
##  sky_*: sky shader (pano = HDRI share, top/horizon gradient, band = sunset glow at the horizon)
##  fog_*: depth fog; vfog = volumetric density (desktop MEDIUM+ only)
##  sun_*: the key light (moon at night, low sun at dusk); ambient = sky ambient energy
##  wet: road wetness 0..1; rain: rain particle share 0..1; streaks: analytic lamp reflections
##  neon: extra neon billboards / skyline tint 0..1; draw: share of the draw distance kept
##  haze_max / fade: skyline haze cap and dissolve range (m); cone: lamp light-cone strength; windows: skyline window energy; lamp: street-lamp colour
const LOOK := {
	"clear": {
		"sky_pano": 1.0, "sky_energy": 0.55, "sky_top": Color(0.0, 0.0, 0.0), "sky_horizon": Color(0.0, 0.0, 0.0),
		"sky_band": Color(0.0, 0.0, 0.0), "sky_haze": Color(0.10, 0.07, 0.12), "sky_tint": Color(1, 1, 1),
		"fog_color": Color(0.12, 0.11, 0.16), "fog_density": 1.0, "fog_sky": 0.15, "vfog": 0.012,
		"vfog_albedo": Color(0.95, 0.9, 0.85),
		"sun_color": Color(0.55, 0.65, 0.95), "sun_energy": 0.12, "sun_pitch": -35.0, "sun_yaw": 150.0,
		"ambient": 0.35, "exposure": 1.05, "saturation": 1.12, "contrast": 1.08,
		"wet": 0.55, "rain": 0.0, "streaks": 0.6, "neon": 0.0, "draw": 1.0,
		"lamp": Color(1.0, 0.6, 0.28), "city_haze_low": Color(0.2, 0.19, 0.3), "city_haze_high": Color(0.09, 0.085, 0.21),
		"cone": 1.0, "windows": 0.65,
	},
	"rain": {
		"sky_pano": 0.55, "sky_energy": 0.4, "sky_top": Color(0.01, 0.018, 0.022), "sky_horizon": Color(0.05, 0.08, 0.085),
		"sky_band": Color(0.0, 0.0, 0.0), "sky_haze": Color(0.07, 0.10, 0.11), "sky_tint": Color(0.75, 0.95, 1.0),
		"fog_color": Color(0.06, 0.085, 0.095), "fog_density": 2.6, "fog_sky": 0.45, "vfog": 0.022,
		"vfog_albedo": Color(0.8, 0.9, 0.95),
		"sun_color": Color(0.5, 0.65, 0.8), "sun_energy": 0.06, "sun_pitch": -55.0, "sun_yaw": 150.0,
		"ambient": 0.3, "exposure": 1.1, "saturation": 1.05, "contrast": 1.12,
		"wet": 1.0, "rain": 1.0, "streaks": 1.0, "neon": 0.3, "draw": 0.85,
		"lamp": Color(1.0, 0.62, 0.3), "city_haze_low": Color(0.07, 0.10, 0.11), "city_haze_high": Color(0.03, 0.045, 0.05),
		"cone": 1.5, "windows": 0.55,
	},
	"fog": {
		"sky_pano": 0.12, "sky_energy": 0.3, "sky_top": Color(0.06, 0.065, 0.08), "sky_horizon": Color(0.16, 0.165, 0.18),
		"sky_band": Color(0.0, 0.0, 0.0), "sky_haze": Color(0.2, 0.2, 0.21), "sky_tint": Color(0.8, 0.9, 1.0),
		"fog_color": Color(0.21, 0.21, 0.22), "fog_density": 9.0, "fog_sky": 1.0, "vfog": 0.045,
		"vfog_albedo": Color(0.85, 0.9, 0.95),
		"sun_color": Color(0.6, 0.7, 0.85), "sun_energy": 0.05, "sun_pitch": -60.0, "sun_yaw": 150.0,
		"ambient": 0.5, "exposure": 1.15, "saturation": 0.92, "contrast": 1.05,
		"wet": 0.75, "rain": 0.0, "streaks": 0.7, "neon": 0.0, "draw": 0.6,
		"lamp": Color(1.0, 0.64, 0.34), "city_haze_low": Color(0.21, 0.21, 0.22), "city_haze_high": Color(0.14, 0.15, 0.17),
		"cone": 2.6, "windows": 0.4,
		"haze_max": 0.97,
		"fade": Vector2(140.0, 320.0), "emit_keep": 0.04, "high_thin": 1.0,
	},
	"dusk": {
		"sky_pano": 0.35, "sky_energy": 0.45, "sky_top": Color(0.03, 0.06, 0.18), "sky_horizon": Color(0.42, 0.25, 0.28),
		"sky_band": Color(0.9, 0.36, 0.1), "sky_haze": Color(0.35, 0.18, 0.16), "sky_tint": Color(1.0, 0.9, 0.95),
		"fog_color": Color(0.32, 0.2, 0.22), "fog_density": 1.4, "fog_sky": 0.25, "vfog": 0.008,
		"vfog_albedo": Color(1.0, 0.85, 0.75),
		"sun_color": Color(1.0, 0.55, 0.28), "sun_energy": 0.3, "sun_pitch": -7.0, "sun_yaw": 180.0,
		"ambient": 0.9, "exposure": 1.0, "saturation": 1.15, "contrast": 1.06,
		"wet": 0.18, "rain": 0.0, "streaks": 0.35, "neon": 0.2, "draw": 1.0,
		"lamp": Color(1.0, 0.66, 0.36), "city_haze_low": Color(0.45, 0.26, 0.26), "city_haze_high": Color(0.12, 0.12, 0.3),
		"cone": 0.6, "windows": 0.45,
	},
	"neon": {
		"sky_pano": 0.9, "sky_energy": 0.5, "sky_top": Color(0.0, 0.01, 0.015), "sky_horizon": Color(0.12, 0.01, 0.08),
		"sky_band": Color(0.0, 0.0, 0.0), "sky_haze": Color(0.14, 0.02, 0.1), "sky_tint": Color(0.85, 0.9, 1.05),
		"fog_color": Color(0.08, 0.02, 0.07), "fog_density": 1.6, "fog_sky": 0.2, "vfog": 0.016,
		"vfog_albedo": Color(0.95, 0.75, 1.0),
		"sun_color": Color(0.5, 0.6, 1.0), "sun_energy": 0.1, "sun_pitch": -40.0, "sun_yaw": 150.0,
		"ambient": 0.35, "exposure": 1.05, "saturation": 1.15, "contrast": 1.1,
		"wet": 0.85, "rain": 0.0, "streaks": 0.9, "neon": 1.0, "draw": 1.0,
		"lamp": Color(0.55, 0.9, 1.0), "city_haze_low": Color(0.22, 0.05, 0.18), "city_haze_high": Color(0.04, 0.03, 0.09),
		"cone": 1.2, "windows": 0.9,
	},
}


static func is_valid(id: String) -> bool:
	return id in IDS


## The variant for a run: --weather=<id> wins, then the Settings row (1..5 = a fixed id), and
## AUTO (0) draws one from the round seed with WEIGHTS. Pure: same inputs, same variant.
static func pick(setting: int, seed_v: int, forced := "") -> String:
	if is_valid(forced):
		return forced
	if setting >= 1 and setting <= IDS.size():
		return IDS[setting - 1]
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_v, 7177])
	var total := 0
	for id in IDS:
		total += int(WEIGHTS[id])
	var roll := r.randi_range(0, total - 1)
	for id in IDS:
		roll -= int(WEIGHTS[id])
		if roll < 0:
			return id
	return "clear"


## One look value for the current variant (falls back to clear).
static func get_look(key: String, id := "") -> Variant:
	var w: String = id if id != "" else current
	var look: Dictionary = LOOK.get(w, LOOK["clear"])
	return look.get(key, LOOK["clear"].get(key))

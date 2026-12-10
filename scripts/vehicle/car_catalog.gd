# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name CarCatalog
## The garage: every drivable vehicle, its model, hitbox and (modest) handling differences.
## Models are built by tools/blender/*.py (fictional brands only). Unit-tested by
## tests/test_car_catalog.gd. Selection order: in-session choice (car select screen) >
## `--car=<id>` launch arg > last choice saved in user://garage.cfg > DEFAULT_ID.

const DEFAULT_ID := "voltage"
## Retired ids -> the car that replaced them. Old saves (garage.cfg, profile loadouts/plates) and
## `--car=` args are mapped on load so nobody loses a selection, loadout or plate.
## "naga" was the hand-built Naga X, retired for the Meshy Naga XR (2026-10-28).
const ALIASES := {"naga": "naga_xr"}
## Garage cars built from Meshy community models (CC0; tools/meshy/specs/<id>.py). Tests hold each one to
## the community budgets, credits and lamp rules (tests/test_meshy_community.gd, test_meshy_lamps.gd).
const COMMUNITY := ["zenko", "okari", "halo", "vesper", "korra", "soren", "tama", "aeris", "rucker", "brawn", "vantor",
	"maple", "raijin", "pyra", "argent", "blaze", "nocturn", "solano",
	"calder", "harlan", "orrin", "hakone", "ferro"]

## hitbox = collision half extents (x half width without mirrors, z half length), metres. It must
## cover the body measured from the mesh (CarModel body_half_width; tests/test_contacts_yaw.gd).
## roll = body roll per unit steer at speed (negative leans into the turn, like a bike).
## scrape_crash_kmh = barrier impact speed that becomes a crash; crash_keep scales speed kept.
## Optional mirror anchors (car space, car faces -Z): "mirror_rear" (rear-view camera) and
## "mirror_side" (left mirror; the right is its x-mirror). Omitted = derived from length, hitbox,
## the model's measured half extents and the hood-cam height (MirrorConfig.anchors).
const VEHICLES := [
	{
		"id": "voltage", "name": "VOLTAGE GT", "tagline": "Lime-and-black hypercoupe. The benchmark.",
		"model": "res://assets/cars/voltage/voltage_gt.glb", "length": 4.55, "wheels": 4,
		"hitbox": Vector2(1.18, 2.29),  # body sides 1.17 m (mirrors 1.21, front tyres 1.31 excluded)
		"max_kmh": 310.0, "accel": 9.5, "steer_rate": 1.9, "brake_decel": 16.0,
		"scrape_crash_kmh": 30.0, "crash_keep": 1.0, "roll": 0.045,
		"paints": {"Paint Voltage": Color(0.42, 0.95, 0.05), "Gloss Black": Color(0.02, 0.022, 0.026)},
		"coat": [], "signature": true, "hood_cam": Vector3(0, 1.18, -1.05), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 1.0,
	},
	{
		# Meshy Pro image-to-3D, scrubbed of real badges and rebuilt for the game by tools/meshy/*.
		"id": "naga_xr", "name": "NAGA XR", "tagline": "Widebody Thai street pickup, full wrap. Big, planted, loud.",
		"model": "res://assets/cars/naga_xr/naga_xr.glb", "length": 5.4, "wheels": 4,
		"hitbox": Vector2(1.18, 2.7),
		"max_kmh": 298.0, "accel": 9.0, "steer_rate": 1.72, "brake_decel": 15.0,
		"scrape_crash_kmh": 40.0, "crash_keep": 1.18, "roll": 0.065,
		"paints": {}, "coat": ["Wrap NagaXR"], "signature": false,
		"hood_cam": Vector3(0, 1.5, -1.45), "cam_lift": 0.35, "cam_scale": 1.06, "engine_pitch": 0.82,
	},
	{
		"id": "kaze", "name": "KAZE RT", "tagline": "90s twin-turbo fastback. Fast, balanced, big wing.",
		"model": "res://assets/cars/kaze/kaze_rt.glb", "length": 4.64, "wheels": 4,  # Meshy model, tools/meshy/specs/kaze.py
		"hitbox": Vector2(1.18, 2.29),  # hero-width floor 1.18 (Meshy body 1.18 incl. mirrors)
		"max_kmh": 318.0, "accel": 9.9, "steer_rate": 1.95, "brake_decel": 16.0,
		"scrape_crash_kmh": 30.0, "crash_keep": 1.0, "roll": 0.05,
		"paints": {}, "coat": ["Paint Kaze"], "signature": false,
		"hood_cam": Vector3(0, 1.12, -0.95), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 1.05,
	},
	{
		"id": "kaiju", "name": "KAIJU R", "tagline": "Boxy AWD super-coupe. Heavy, planted, hard to kill.",
		# same id as 0.2 so saved garages/unlocks stay valid; Meshy model, tools/meshy/specs/kaiju.py
		"model": "res://assets/cars/kaiju/kaiju_r.glb", "length": 4.74, "wheels": 4,
		"hitbox": Vector2(1.18, 2.37),  # Meshy body: mirrors 1.16, hero-width floor 1.18
		"max_kmh": 300.0, "accel": 9.7, "steer_rate": 1.7, "brake_decel": 17.0,
		"scrape_crash_kmh": 36.0, "crash_keep": 1.12, "roll": 0.035,
		"paints": {}, "coat": ["Paint Kaiju"], "signature": false,
		"hood_cam": Vector3(0, 1.2, -0.95), "cam_lift": 0.05, "cam_scale": 1.0, "engine_pitch": 0.92,
	},
	{
		"id": "rotor", "name": "ROTOR FX", "tagline": "Light rotary screamer. Twitchy, quick, fragile.",
		"model": "res://assets/cars/rotor/rotor_fx.glb", "length": 4.39, "wheels": 4,
		"hitbox": Vector2(1.18, 2.16),  # body 1.11 measured (rear haunch), mirrors 1.20
		"max_kmh": 295.0, "accel": 9.3, "steer_rate": 2.25, "brake_decel": 15.5,
		"scrape_crash_kmh": 25.0, "crash_keep": 0.9, "roll": 0.06,
		"paints": {}, "coat": ["Paint Rotor"], "signature": false,
		"hood_cam": Vector3(0, 1.05, -0.85), "cam_lift": 0.0, "cam_scale": 0.97, "engine_pitch": 1.3,
	},
	# --- Meshy community models (CC0), rebuilt by tools/meshy (specs/<id>.py): fictional names, every
	# real badge painted out, procedural wheels. Credits: CREDITS.md.
	{
		"id": "zenko", "name": "ZENKO R3", "tagline": "Three-door hot hatch on a roof wing. Short, tough, eager.",
		"model": "res://assets/cars/zenko/zenko.glb", "length": 4.2, "wheels": 4,
		"hitbox": Vector2(1.15, 2.1),
		"max_kmh": 292.0, "accel": 10.2, "steer_rate": 2.15, "brake_decel": 15.5,
		"scrape_crash_kmh": 34.0, "crash_keep": 1.05, "roll": 0.07,
		"paints": {}, "coat": ["Paint Zenko"], "signature": false, "engine": "i6t",
		"hood_cam": Vector3(0, 1.32, -0.75), "cam_lift": 0.12, "cam_scale": 0.98, "engine_pitch": 1.15,
	},
	{
		"id": "okari", "name": "OKARI GT", "tagline": "Long-nose fastback with a ducktail. Smooth and fast.",
		"model": "res://assets/cars/okari/okari.glb", "length": 4.6, "wheels": 4,
		"hitbox": Vector2(1.15, 2.3),
		"max_kmh": 312.0, "accel": 9.6, "steer_rate": 1.95, "brake_decel": 16.0,
		"scrape_crash_kmh": 30.0, "crash_keep": 1.0, "roll": 0.05,
		"paints": {}, "coat": ["Paint Okari"], "signature": false, "engine": "i6t",
		"hood_cam": Vector3(0, 1.12, -0.95), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 0.98,
	},
	{
		"id": "halo", "name": "HALO S", "tagline": "Rear-engine coupe. Sharp turn-in, light on its feet.",
		"model": "res://assets/cars/halo/halo.glb", "length": 4.5, "wheels": 4,
		"hitbox": Vector2(1.18, 2.25),
		"max_kmh": 306.0, "accel": 10.0, "steer_rate": 2.1, "brake_decel": 17.0,
		"scrape_crash_kmh": 28.0, "crash_keep": 0.95, "roll": 0.045,
		"paints": {}, "coat": ["Paint Halo"], "signature": false, "engine": "rotary",
		"hood_cam": Vector3(0, 1.1, -0.9), "cam_lift": 0.0, "cam_scale": 0.99, "engine_pitch": 1.2,
	},
	{
		"id": "vesper", "name": "VESPER R", "tagline": "Mid-engine hypercar with a big wing. The fastest thing here.",
		"model": "res://assets/cars/vesper/vesper.glb", "length": 4.6, "wheels": 4,
		"hitbox": Vector2(1.18, 2.3),
		"max_kmh": 330.0, "accel": 10.4, "steer_rate": 1.85, "brake_decel": 17.5,
		"scrape_crash_kmh": 30.0, "crash_keep": 0.95, "roll": 0.035,
		"paints": {}, "coat": ["Paint Vesper"], "signature": false, "engine": "v8",
		"hood_cam": Vector3(0, 1.02, -0.95), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 1.1,
	},
	# --- Meshy community car pack 2 (CC0), same pipeline (tools/meshy/specs/<id>.py). Credits: CREDITS.md.
	{
		"id": "korra", "name": "KORRA R4", "tagline": "Widebody rally-bred hot hatch on a tall wing. Punchy, grippy, tough.",
		"model": "res://assets/cars/korra/korra.glb", "length": 4.10, "wheels": 4,
		"hitbox": Vector2(1.18, 2.05),
		"max_kmh": 288.0, "accel": 10.3, "steer_rate": 2.20, "brake_decel": 16.5,
		"scrape_crash_kmh": 36.0, "crash_keep": 1.10, "roll": 0.065,
		"paints": {}, "coat": ["Paint Korra"], "signature": false, "engine": "i6t",
		"hood_cam": Vector3(0, 1.30, -0.60), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 1.18,
	},
	{
		"id": "soren", "name": "SOREN GT", "tagline": "Five-door fastback tourer. Long legs, smooth, stable at the top end.",
		"model": "res://assets/cars/soren/soren.glb", "length": 4.85, "wheels": 4,
		"hitbox": Vector2(1.18, 2.42),
		"max_kmh": 309.0, "accel": 9.4, "steer_rate": 1.80, "brake_decel": 16.0,
		"scrape_crash_kmh": 34.0, "crash_keep": 1.08, "roll": 0.045,
		"paints": {}, "coat": ["Paint Soren"], "signature": false, "engine": "v8",
		"hood_cam": Vector3(0, 1.15, -1.00), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 0.95,
	},
	{
		"id": "tama", "name": "TAMA RR", "tagline": "Widebody street hatch with a swan-neck wing. Light, twitchy, loud.",
		"model": "res://assets/cars/tama/tama.glb", "length": 4.20, "wheels": 4,
		"hitbox": Vector2(1.18, 2.10),
		"max_kmh": 290.0, "accel": 10.4, "steer_rate": 2.30, "brake_decel": 15.5,
		"scrape_crash_kmh": 27.0, "crash_keep": 0.92, "roll": 0.070,
		"paints": {}, "coat": ["Paint Tama"], "signature": false, "engine": "rotary",
		"hood_cam": Vector3(0, 1.25, -0.65), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 1.30,
	},
	{
		"id": "aeris", "name": "AERIS GT", "tagline": "Long-nose grand tourer concept. Glides at the top end, slow to turn.",
		"model": "res://assets/cars/aeris/aeris.glb", "length": 4.70, "wheels": 4,
		"hitbox": Vector2(1.18, 2.35),
		"max_kmh": 322.0, "accel": 9.9, "steer_rate": 1.80, "brake_decel": 17.0,
		"scrape_crash_kmh": 30.0, "crash_keep": 0.98, "roll": 0.040,
		"paints": {}, "coat": ["Paint Aeris"], "signature": false, "engine": "v8",
		"hood_cam": Vector3(0, 1.00, -1.00), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 1.02,
	},
	{
		"id": "rucker", "name": "RUCKER 70", "tagline": "Seventies muscle coupe. Huge shove, lazy steering, built like a safe.",
		"model": "res://assets/cars/rucker/rucker.glb", "length": 4.75, "wheels": 4,
		"hitbox": Vector2(1.18, 2.38),
		"max_kmh": 296.0, "accel": 10.6, "steer_rate": 1.70, "brake_decel": 15.0,
		"scrape_crash_kmh": 38.0, "crash_keep": 1.15, "roll": 0.070,
		"paints": {}, "coat": ["Paint Rucker"], "signature": false, "engine": "v8",
		"hood_cam": Vector3(0, 1.15, -1.00), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 0.80,
	},
	{
		"id": "brawn", "name": "BRAWN SR", "tagline": "Modern muscle with a bonnet stripe. Brutal launch, heavy nose.",
		"model": "res://assets/cars/brawn/brawn.glb", "length": 4.95, "wheels": 4,
		"hitbox": Vector2(1.18, 2.48),
		"max_kmh": 315.0, "accel": 10.9, "steer_rate": 1.75, "brake_decel": 16.0,
		"scrape_crash_kmh": 37.0, "crash_keep": 1.12, "roll": 0.060,
		"paints": {}, "coat": ["Paint Brawn"], "signature": false, "engine": "v8",
		"hood_cam": Vector3(0, 1.20, -1.10), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 0.85,
	},
	{
		"id": "vantor", "name": "VANTOR GT", "tagline": "Liquid-silver 2+2 coupe. Balanced and quick everywhere.",
		"model": "res://assets/cars/vantor/vantor.glb", "length": 4.75, "wheels": 4,
		"hitbox": Vector2(1.18, 2.38),
		"max_kmh": 312.0, "accel": 10.1, "steer_rate": 2.00, "brake_decel": 16.5,
		"scrape_crash_kmh": 32.0, "crash_keep": 1.02, "roll": 0.045,
		"paints": {}, "coat": ["Paint Vantor"], "signature": false, "engine": "i6t",
		"hood_cam": Vector3(0, 1.10, -1.00), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 1.05,
	},
	{
		"id": "maple", "name": "MAPLE 76", "tagline": "Seventies fastback coupe. Light and lively, a little loose.",
		"model": "res://assets/cars/maple/maple.glb", "length": 4.35, "wheels": 4,
		"hitbox": Vector2(1.18, 2.17),
		"max_kmh": 290.0, "accel": 10.4, "steer_rate": 2.20, "brake_decel": 15.0,
		"scrape_crash_kmh": 27.0, "crash_keep": 0.95, "roll": 0.075,
		"paints": {}, "coat": ["Paint Maple"], "signature": false, "engine": "i6t",
		"hood_cam": Vector3(0, 1.12, -0.90), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 1.15,
	},
	{
		"id": "raijin", "name": "RAIJIN", "tagline": "Nineties twin-turbo coupe in race colours. Grippy and quick off the line.",
		"model": "res://assets/cars/raijin/raijin.glb", "length": 4.55, "wheels": 4,
		"hitbox": Vector2(1.18, 2.27),
		"max_kmh": 298.0, "accel": 10.3, "steer_rate": 2.05, "brake_decel": 16.5,
		"scrape_crash_kmh": 32.0, "crash_keep": 1.02, "roll": 0.050,
		"paints": {}, "coat": ["Paint Raijin"], "signature": false, "engine": "i6t",
		"hood_cam": Vector3(0, 1.12, -0.95), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 1.08,
	},
	{
		"id": "pyra", "name": "PYRA SS", "tagline": "Late-sixties muscle coupe. Big torque, soft springs.",
		"model": "res://assets/cars/pyra/pyra.glb", "length": 4.90, "wheels": 4,
		"hitbox": Vector2(1.18, 2.45),
		"max_kmh": 294.0, "accel": 10.5, "steer_rate": 1.70, "brake_decel": 15.0,
		"scrape_crash_kmh": 37.0, "crash_keep": 1.14, "roll": 0.080,
		"paints": {}, "coat": ["Paint Pyra"], "signature": false, "engine": "v8",
		"hood_cam": Vector3(0, 1.15, -1.05), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 0.82,
	},
	{
		"id": "argent", "name": "ARGENT 55", "tagline": "Fifties grand tourer. Long-legged and graceful, not a brawler.",
		"model": "res://assets/cars/argent/argent.glb", "length": 4.50, "wheels": 4,
		"hitbox": Vector2(1.18, 2.25),
		"max_kmh": 300.0, "accel": 9.4, "steer_rate": 1.90, "brake_decel": 15.5,
		"scrape_crash_kmh": 28.0, "crash_keep": 0.95, "roll": 0.060,
		"paints": {}, "coat": ["Paint Argent"], "signature": false, "engine": "i6t",
		"hood_cam": Vector3(0, 1.08, -0.95), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 0.95,
	},
	{
		"id": "blaze", "name": "BLAZE SS", "tagline": "Widebody muscle on a tall wing. Mean, heavy, very fast.",
		"model": "res://assets/cars/blaze/blaze.glb", "length": 4.85, "wheels": 4,
		"hitbox": Vector2(1.18, 2.42),
		"max_kmh": 318.0, "accel": 10.8, "steer_rate": 1.80, "brake_decel": 16.5,
		"scrape_crash_kmh": 36.0, "crash_keep": 1.12, "roll": 0.055,
		"paints": {}, "coat": ["Paint Blaze"], "signature": false, "engine": "v8",
		"hood_cam": Vector3(0, 1.12, -1.05), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 0.84,
	},
	{
		"id": "nocturn", "name": "NOCTURN", "tagline": "Long black late-sixties muscle coupe. Endless shove, bank-vault build.",
		"model": "res://assets/cars/nocturn/nocturn.glb", "length": 5.20, "wheels": 4,
		"hitbox": Vector2(1.18, 2.60),
		"max_kmh": 320.0, "accel": 10.6, "steer_rate": 1.65, "brake_decel": 15.5,
		"scrape_crash_kmh": 40.0, "crash_keep": 1.20, "roll": 0.070,
		"paints": {}, "coat": ["Paint Nocturn", "Trim Nocturn", "Glass"], "signature": false, "engine": "v8",
		"hood_cam": Vector3(0, 1.12, -1.20), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 0.78,
	},
	{
		"id": "solano", "name": "SOLANO GT", "tagline": "Front-engine grand tourer. Composed, stable, and very quick.",
		"model": "res://assets/cars/solano/solano.glb", "length": 4.65, "wheels": 4,
		"hitbox": Vector2(1.18, 2.33),
		"max_kmh": 326.0, "accel": 10.3, "steer_rate": 1.90, "brake_decel": 17.5,
		"scrape_crash_kmh": 31.0, "crash_keep": 1.00, "roll": 0.040,
		"paints": {}, "coat": ["Paint Solano"], "signature": false, "engine": "v8",
		"hood_cam": Vector3(0, 1.05, -1.00), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 1.00,
	},
	{
		"id": "calder", "name": "CALDER 73", "tagline": "Seventies fastback coupe. Light, eager and honest.",
		"model": "res://assets/cars/calder/calder.glb", "length": 4.40, "wheels": 4,
		"hitbox": Vector2(1.18, 2.20),
		"max_kmh": 292.0, "accel": 10.4, "steer_rate": 2.15, "brake_decel": 15.5,
		"scrape_crash_kmh": 28.0, "crash_keep": 0.96, "roll": 0.070,
		"paints": {}, "coat": ["Paint Calder"], "signature": false, "engine": "i6t",
		"hood_cam": Vector3(0, 1.10, -0.90), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 1.10,
	},
	{
		"id": "harlan", "name": "HARLAN HC", "tagline": "Widebody modern muscle coupe. Huge shove, heavy nose.",
		"model": "res://assets/cars/harlan/harlan.glb", "length": 5.00, "wheels": 4,
		"hitbox": Vector2(1.18, 2.50),
		"max_kmh": 318.0, "accel": 10.9, "steer_rate": 1.75, "brake_decel": 16.5,
		"scrape_crash_kmh": 38.0, "crash_keep": 1.16, "roll": 0.060,
		"paints": {}, "coat": ["Paint Harlan"], "signature": false, "engine": "v8",
		"hood_cam": Vector3(0, 1.15, -1.10), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 0.80,
	},
	{
		"id": "orrin", "name": "ORRIN GT", "tagline": "Long-nosed grand tourer in gunmetal. Fast and planted.",
		"model": "res://assets/cars/orrin/orrin.glb", "length": 4.70, "wheels": 4,
		"hitbox": Vector2(1.18, 2.35),
		"max_kmh": 330.0, "accel": 10.7, "steer_rate": 1.95, "brake_decel": 17.5,
		"scrape_crash_kmh": 32.0, "crash_keep": 1.00, "roll": 0.040,
		"paints": {}, "coat": ["Paint Orrin"], "signature": false, "engine": "v8",
		"hood_cam": Vector3(0, 1.05, -1.00), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 0.98,
	},
	{
		"id": "hakone", "name": "HAKONE GT", "tagline": "Early-seventies hardtop coupe in black. Raw, light and loud.",
		"model": "res://assets/cars/hakone/hakone.glb", "length": 4.40, "wheels": 4,
		"hitbox": Vector2(1.18, 2.20),
		"max_kmh": 288.0, "accel": 10.2, "steer_rate": 2.20, "brake_decel": 15.0,
		"scrape_crash_kmh": 27.0, "crash_keep": 0.95, "roll": 0.075,
		"paints": {}, "coat": ["Paint Hakone", "Trim Hakone", "Glass"], "signature": false, "engine": "i6t",
		"hood_cam": Vector3(0, 1.10, -0.90), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 1.18,
	},
	{
		"id": "ferro", "name": "FERRO 72", "tagline": "Long-nosed seventies fastback. Smooth, quick and a little wild.",
		"model": "res://assets/cars/ferro/ferro.glb", "length": 4.50, "wheels": 4,
		"hitbox": Vector2(1.18, 2.25),
		"max_kmh": 304.0, "accel": 10.2, "steer_rate": 2.05, "brake_decel": 15.5,
		"scrape_crash_kmh": 31.0, "crash_keep": 1.02, "roll": 0.065,
		"paints": {}, "coat": ["Paint Ferro"], "signature": false, "engine": "v8",
		"hood_cam": Vector3(0, 1.05, -0.95), "cam_lift": 0.0, "cam_scale": 1.0, "engine_pitch": 0.9,
	},
]

## Shelved (too easy: it slips between cars). Model, generator and rider stay in the repo;
## move this entry back into VEHICLES to re-enable once the gap-slipping is balanced. Its top end (about 229 km/h
## after 12 s flat out) is under the 230 km/h goal, so tests/test_progression.gd fails until the goals or its specs change.
const SHELVED_SOI_ROCKET := {
		"id": "soi_rocket", "name": "SOI ROCKET", "tagline": "Underbone moped. Fits gaps nothing else can. Don't touch anything.",
		"model": "res://assets/cars/soi_rocket/soi_rocket.glb", "length": 1.92, "wheels": 2,
		"hitbox": Vector2(0.34, 0.96),
		"max_kmh": 255.0, "accel": 10.8, "steer_rate": 2.3, "brake_decel": 17.5,
		"scrape_crash_kmh": 22.0, "crash_keep": 0.8, "roll": -0.42,
		"paints": {}, "coat": ["Paint White", "Helmet Pink"], "signature": false,
		"hood_cam": Vector3(0, 1.74, -0.32), "cam_lift": 0.0, "cam_scale": 0.72, "engine_pitch": 1.45,
	}

## Set by the car select screen; a static so it survives reload_current_scene.
static var chosen := ""
static var _coats := {}


static func ids() -> Array[String]:
	var out: Array[String] = []
	for v in VEHICLES:
		out.append(v.id)
	return out


## The current id for `id` (retired ids map to their replacement; anything else is unchanged).
static func canonical(id: String) -> String:
	return String(ALIASES.get(id, id))


static func has(id: String) -> bool:
	return ids().has(id)


static func spec(id: String) -> Dictionary:
	for v in VEHICLES:
		if v.id == id:
			return v
	return VEHICLES[0]


static func index_of(id: String) -> int:
	return maxi(ids().find(id), 0)


## Pure selection rule (tested): choice > arg > saved > default, skipping unknown ids.
static func resolve(choice: String, arg: String, saved: String) -> String:
	for raw in [choice, arg, saved]:
		var id := canonical(raw)
		if has(id):
			return id
	return DEFAULT_ID


static func current_id() -> String:
	var arg := String(LaunchArgs.get_value("car", ""))
	var id := resolve(chosen, arg, GarageStore.load_last())
	# A car still locked in the player's profile falls back to the hero (--car is a dev override).
	if id != canonical(arg) and not ProfileStore.get_current().can_drive(id):
		return DEFAULT_ID
	return id


## 0..1 bars for the select screen, derived from the real handling numbers (not marketing).
static func stats(id: String) -> Dictionary:
	var s := spec(id)
	return {
		"SPEED": clampf(s.max_kmh / 320.0, 0.05, 1.0),
		"ACCEL": clampf(s.accel / 11.5, 0.05, 1.0),
		"HANDLING": clampf(s.steer_rate / 2.4, 0.05, 1.0),
		"TOUGHNESS": clampf(s.scrape_crash_kmh / 40.0 * (0.5 + 0.5 * s.crash_keep), 0.05, 1.0),
	}


## Build the vehicle visual with its finish (baked paints recoloured, clearcoat where wanted).
static func build(id: String, lamps := true) -> CarBody:
	var s := spec(id)
	var car := CarModel.build(s.model, s.length, 0.0, 0.0, Color(0, 0, 0, 0), lamps)
	for mat_name in s.paints:
		CarModel.paint_material(car, mat_name, s.paints[mat_name])
	for mat_name in s.coat:
		_coat(car, mat_name)
	return car


## Clearcoat a baked glTF material in place of the importer's copy (keeps its texture/colour).
static func _coat(n: Node, mat_name: String) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if m is BaseMaterial3D and m.resource_name == mat_name:
				var key := m.get_instance_id()
				if not _coats.has(key):
					var d := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
					d.clearcoat_enabled = true
					d.clearcoat = 0.8
					d.clearcoat_roughness = 0.12
					_coats[key] = d
				mi.set_surface_override_material(i, _coats[key])
	for c in n.get_children():
		_coat(c, mat_name)


static func release() -> void:
	_coats.clear()

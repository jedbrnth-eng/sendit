# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name NightEnvironment extends WorldEnvironment
## Night look: HDRI city sky, AgX tonemap, bloom for lamps/tail-lights, SSR on the damp road,
## SSAO, volumetric fog so sodium lamps throw visible cones, and a cool moon key light.
## Weather (scripts/world/weather.gd) picks the run's variant here, before the world is built,
## and tints sky, fog, key light and grade to it; WeatherFx adds rain, spray and lens drops.

const HDRI := "res://assets/hdri/shanghai_bund_4k.hdr"
const GROUP := &"night_env"   # Settings.apply() calls apply_settings() on this group
## Render layer 11: seen by the main/chase/replay cameras, skipped by the mirror cameras. The
## shadow-casting moon lives here, so the mirrors render no shadow cascades (they were ~40% of a
## mirror pass); the moon is a faint 0.12 fill, the mirrors are lit by the sky ambient and lamps.
const MAIN_ONLY_LAYER := 1 << 10
## Depth fog density per draw-distance level (clear night); weather scales it.
const FOG_DENSITY := [0.0028, 0.002, 0.0016]

var _moon: DirectionalLight3D
var weather := "clear"


## The run's weather: --weather=<id>, else the Settings row; AUTO draws from the round seed in
## normal play, and proof runs (--autodrive / --capture) stay on clear night unless asked, so
## everyone's before/after captures keep comparing like with like.
static func pick_weather() -> String:
	var forced := String(LaunchArgs.get_value("weather", ""))
	var setting: int = int(Settings.get_current().get_value("weather"))
	if forced == "" and setting == 0 and (LaunchArgs.has("autodrive") or LaunchArgs.has("capture")):
		forced = "clear"
	return Weather.pick(setting, LaunchArgs.round_seed(), forced)


func _ready() -> void:
	weather = pick_weather()
	Weather.current = weather
	print("WEATHER ", weather)
	var look: Dictionary = Weather.LOOK[weather]
	var env := Environment.new()
	var sky := Sky.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/world/night_sky.gdshader")
	mat.set_shader_parameter("panorama", load(HDRI))
	mat.set_shader_parameter("energy", look.sky_energy)
	mat.set_shader_parameter("pano_mix", look.sky_pano)
	mat.set_shader_parameter("pano_tint", look.sky_tint)
	mat.set_shader_parameter("top_color", look.sky_top)
	mat.set_shader_parameter("horizon_color", look.sky_horizon)
	mat.set_shader_parameter("band_color", look.sky_band)
	mat.set_shader_parameter("haze_color", look.sky_haze)
	sky.sky_material = mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = look.ambient
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = look.exposure

	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_strength = 1.1
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	for i in 7:
		env.set_glow_level(i, 1.0 if i in [2, 3, 4, 5] else 0.0)

	env.ssr_enabled = true
	env.ssr_max_steps = 64
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.25

	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6

	# Thin, dark, forward-scattering haze: the ambient sky barely lights it (no grey veil),
	# the lamp spots light it strongly, so each head throws a visible warm cone.
	RenderingServer.environment_set_volumetric_fog_volume_size(128, 96)  # finer froxels: crisper cones
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = look.vfog
	env.volumetric_fog_albedo = look.vfog_albedo
	env.volumetric_fog_emission = Color(0.004, 0.004, 0.007)
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 200.0
	env.volumetric_fog_detail_spread = 1.5
	env.volumetric_fog_ambient_inject = 0.0 if weather != "fog" else 0.35
	env.volumetric_fog_sky_affect = 0.0

	env.fog_enabled = true
	env.fog_light_color = look.fog_color
	env.fog_density = FOG_DENSITY[2] * float(look.fog_density)
	env.fog_sky_affect = look.fog_sky

	env.adjustment_enabled = true
	env.adjustment_contrast = look.contrast
	env.adjustment_saturation = look.saturation
	environment = env

	var moon := DirectionalLight3D.new()
	_moon = moon
	moon.light_color = look.sun_color
	moon.light_energy = look.sun_energy
	moon.rotation_degrees = Vector3(look.sun_pitch, look.sun_yaw, 0)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 120.0
	moon.layers = MAIN_ONLY_LAYER
	add_child(moon)
	# The sunset band glows toward the key light (light travels along its -Z).
	mat.set_shader_parameter("sun_dir", moon.global_transform.basis.z if moon.is_inside_tree() else Vector3(0, 0.1, -1))
	add_child(PerfProbe.new())
	add_child(SpeedFx.new())
	add_child(WeatherFx.new())
	add_to_group(GROUP)
	apply_settings(Settings.get_current().effective())


## Graphics settings (0 low .. 2 high; HIGH is the look above). Shadows: moon shadow + SSAO from
## LOW up, SSR at HIGH (headlight shadows are the viewport's positional atlas, set by Settings).
## Glow: bloom off / soft / full, volumetric lamp cones from MEDIUM. Draw: fog reach.
func apply_settings(s: Settings) -> void:
	var env := environment
	if env == null:
		return
	var sh: int = s.get_value("shadows")
	var gl: int = s.get_value("glow")
	_moon.shadow_enabled = sh >= 1
	_moon.directional_shadow_max_distance = 120.0 if sh >= 2 else 70.0
	env.ssao_enabled = sh >= 1
	env.ssr_enabled = sh >= 2
	Highway.set_ssr(env.ssr_enabled)
	env.glow_enabled = gl >= 1
	env.glow_intensity = 0.9 if gl >= 2 else 0.55
	env.volumetric_fog_enabled = gl >= 1
	env.fog_density = FOG_DENSITY[int(s.get_value("draw"))] * float(Weather.get_look("fog_density", weather))
	get_tree().call_group(WeatherFx.GROUP, "apply_settings", s)

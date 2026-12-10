# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name WeatherFx extends Node3D
## Rain for the RAIN variant (scripts/world/weather.gd): falling streaks around the camera (one
## GPUParticles3D, world space), road spray kicked up behind the nearest cars (a small pool of
## emitters moved between cars) and drops on the lens (a screen pass under the HUD). Visual only;
## reads the camera, traffic and player, never changes them. Particle counts follow the graphics
## level so the LOW preset (phones) stays cheap.

const GROUP := &"weather_fx"
## Rain particles per graphics level (LOW / MEDIUM / HIGH).
const RAIN_AMOUNT := [1400, 2600, 4000]
## Spray emitters per graphics level (the player's own car always gets one of them).
const SPRAY_EMITTERS := [3, 5, 6]
const SPRAY_RANGE := 90.0          # m ahead of the camera a car can carry spray
const RAIN_BOX := Vector3(26.0, 11.0, 34.0)   # emission half extents around the point ahead
const RAIN_AHEAD := 24.0

var rain := 0.0
var _rain: GPUParticles3D
var _rain_mat: ShaderMaterial
var _spray: Array[GPUParticles3D] = []
var _spray_mesh: QuadMesh
var _spray_mat: StandardMaterial3D
var _spray_proc: ParticleProcessMaterial
var _lens: CanvasLayer
var _lens_mat: ShaderMaterial
var _last_cam := Vector3.INF
var _cam_vel := Vector3.ZERO
var _level := 2
var _lens_amount := 1.0


## Number of spray emitters for a graphics level (pure, tested).
static func spray_count(level: int) -> int:
	return SPRAY_EMITTERS[clampi(level, 0, 2)]


static func rain_amount(level: int) -> int:
	return RAIN_AMOUNT[clampi(level, 0, 2)]


## Graphics level the effects follow: the highest of the three quality rows.
static func level_for(s: Settings) -> int:
	return clampi(maxi(int(s.get_value("glow")), int(s.get_value("draw"))), 0, 2)


func _ready() -> void:
	add_to_group(GROUP)
	rain = float(Weather.get_look("rain"))
	if rain <= 0.0:
		set_process(false)
		return
	_build_rain()
	_build_spray_parts()
	_build_lens()
	apply_settings(Settings.get_current().effective())


func apply_settings(s: Settings) -> void:
	if rain <= 0.0 or _rain == null:
		return
	_level = level_for(s)
	_rain.amount = int(rain_amount(_level) * rain)
	var want := spray_count(_level)
	while _spray.size() < want:
		_spray.append(_new_spray())
	while _spray.size() > want:
		_spray.pop_back().queue_free()
	if _lens_mat:
		_lens_mat.set_shader_parameter("density", 1.0 if _level >= 1 else 0.8)


func _build_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.name = "Rain"
	_rain.local_coords = false
	_rain.lifetime = 0.9
	_rain.preprocess = 0.9
	_rain.fixed_fps = 0
	_rain.explosiveness = 0.0
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.visibility_aabb = AABB(Vector3(-60, -40, -120), Vector3(120, 80, 240))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = RAIN_BOX
	pm.direction = Vector3(0.15, -1.0, 0.0)
	pm.spread = 3.0
	pm.initial_velocity_min = 9.0
	pm.initial_velocity_max = 12.0
	pm.gravity = Vector3(0, -6.0, 0)
	_rain.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	_rain_mat = ShaderMaterial.new()
	_rain_mat.shader = load("res://scripts/world/rain_streak.gdshader")
	q.material = _rain_mat
	_rain.draw_pass_1 = q
	add_child(_rain)


func _build_spray_parts() -> void:
	_spray_proc = ParticleProcessMaterial.new()
	_spray_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_spray_proc.emission_box_extents = Vector3(0.85, 0.05, 0.2)
	_spray_proc.direction = Vector3(0, 1.0, 0.0)
	_spray_proc.spread = 40.0
	_spray_proc.initial_velocity_min = 0.8
	_spray_proc.initial_velocity_max = 2.2
	_spray_proc.gravity = Vector3(0, -1.2, 0)
	_spray_proc.damping_min = 1.5
	_spray_proc.damping_max = 3.0
	_spray_proc.scale_min = 0.9
	_spray_proc.scale_max = 1.5
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.6))
	grow.add_point(Vector2(1, 3.2))
	var gt := CurveTexture.new()
	gt.curve = grow
	_spray_proc.scale_curve = gt
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	fade.add_point(0.15, Color(1, 1, 1, 1.0))
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	_spray_proc.color_ramp = ft
	_spray_mesh = QuadMesh.new()
	_spray_mesh.size = Vector2(2.2, 1.4)
	_spray_mat = StandardMaterial3D.new()
	_spray_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_spray_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_spray_mat.vertex_color_use_as_albedo = true
	# Unshaded: at night the mist reads as the faint grey-pink haze lit by the tail lights.
	_spray_mat.albedo_color = Color(0.5, 0.46, 0.48, 0.2)
	_spray_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spray_mat.roughness = 1.0
	_spray_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_spray_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var soft := GradientTexture2D.new()
	soft.gradient = g
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.width = 64
	soft.height = 64
	_spray_mat.albedo_texture = soft
	_spray_mesh.material = _spray_mat


func _new_spray() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.local_coords = false
	p.amount = 48 if _level >= 1 else 28
	p.lifetime = 1.1
	p.process_material = _spray_proc
	p.draw_pass_1 = _spray_mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-8, -2, -40), Vector3(16, 10, 80))
	p.emitting = false
	add_child(p)
	return p


func _build_lens() -> void:
	_lens = CanvasLayer.new()
	_lens.layer = -1  # with SpeedFx: under the HUD
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lens_mat = ShaderMaterial.new()
	_lens_mat.shader = load("res://scripts/world/lens_drops.gdshader")
	_lens_mat.set_shader_parameter("amount", rain)
	r.material = _lens_mat
	_lens.add_child(r)
	add_child(_lens)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or delta <= 0.0:
		return
	var cp := cam.global_position
	if _last_cam != Vector3.INF:
		var v := (cp - _last_cam) / delta
		if v.length() < 150.0:  # larger jumps are teleports (restart, replay cut)
			_cam_vel = _cam_vel.lerp(v, clampf(delta * 5.0, 0.0, 1.0))
	_last_cam = cp
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	_rain.global_position = cp + fwd * RAIN_AHEAD + Vector3(0, 5.0, 0)
	# Streaks lean against the camera's motion (rain rushing at the lens at speed).
	var fall := Vector3(0.6, -11.0, 0.0)
	var rel := fall - _cam_vel * 0.22
	_rain_mat.set_shader_parameter("streak_dir", rel.normalized())
	_rain_mat.set_shader_parameter("streak_len", clampf(0.55 + rel.length() * 0.03, 0.55, 1.4))
	var cover := tunnel_cover(cp.z)
	_rain_mat.set_shader_parameter("cover_near", cover.x)
	_rain_mat.set_shader_parameter("cover_far", cover.y)
	var inside := cp.z < cover.x and cp.z > cover.y
	_lens_amount = move_toward(_lens_amount, 0.0 if inside else 1.0, delta * (0.5 if inside else 0.8))
	var kmh := _cam_vel.length() * 3.6
	if _lens_mat:
		_lens_mat.set_shader_parameter("speed", smoothstep(60.0, 220.0, kmh))
		_lens_mat.set_shader_parameter("amount", rain * _lens_amount)
	_place_spray(cp, fwd)


## World z range [near, far] (near > far) of the tunnel the camera is in or about to enter
## (WorldScenery zones), or an empty range. Pure, tested.
static func tunnel_cover(cam_z: float) -> Vector2:
	var i0 := int(floor(-cam_z / RoadSpec.CHUNK_LEN))
	for i in range(i0 - 1, i0 + 3):
		if WorldScenery.zone_for(i) == "tunnel":
			var a := i
			while WorldScenery.zone_for(a - 1) == "tunnel":
				a -= 1
			var b := i
			while WorldScenery.zone_for(b + 1) == "tunnel":
				b += 1
			return Vector2(-a * RoadSpec.CHUNK_LEN, -(b + 1) * RoadSpec.CHUNK_LEN)
	return Vector2(-1e9, 1e9)


## Spray on the player and the nearest cars ahead of the camera.
func _place_spray(cp: Vector3, fwd: Vector3) -> void:
	var main := get_parent().get_parent() if get_parent() else null
	if main == null:
		return
	var cars: Array = []
	var player = main.get("player")
	if player is Node3D and (player as Node3D).is_inside_tree():
		cars.append([0.0, player, float(player.get("speed"))])
	var traffic = main.get("traffic")
	if traffic is Node and traffic.get("cars") is Array:
		for c in traffic.cars:
			if not is_instance_valid(c) or not c.visible:
				continue
			var d: float = (c.global_position - cp).dot(fwd)
			if d < -5.0 or d > SPRAY_RANGE:
				continue
			cars.append([absf(d) + 1.0, c, float(c.speed)])
	cars.sort_custom(func(a, b): return a[0] < b[0])
	for i in _spray.size():
		var p := _spray[i]
		if i >= cars.size() or absf(cars[i][2]) < 4.0:
			p.emitting = false
			continue
		var car: Node3D = cars[i][1]
		var he: Vector2 = car.get("half_extents") if car.get("half_extents") is Vector2 else Vector2(0.9, 2.2)
		# Local +Z is the rear for the player and traffic (oncoming cars are turned by PI).
		var back := car.global_transform.basis.z.normalized()
		p.global_position = car.global_position + back * (he.y - 0.2) + Vector3(0, 0.15, 0)
		p.emitting = true

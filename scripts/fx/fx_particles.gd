# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name FxParticles extends Node3D
## World-space particle juice, all GPUParticles3D built in code and sized by FxConfig.count():
##   * tyre smoke from the rear wheels on hard steering at speed (children of the player car)
##   * a crash burst: body debris chunks, glass shards and a spark spray, thrown along the car's
##     motion so they tumble past the camera
## Nothing is built when FxConfig.particles is OFF.

var player: PlayerCar
var _smoke: Array[GPUParticles3D] = []
var _debris: GPUParticles3D
var _glass: GPUParticles3D
var _sparks: GPUParticles3D
var _prev_yaw := 0.0
var bursts := 0                     # crash bursts fired (proof logs / tests)
var smoke_frames := 0               # physics frames the tyre smoke ran (proof logs)
var force_smoke_until := -1.0       # proof: --fx-smoke-at keeps the smoke on until this ticks down


## Tyre smoke wanted for this frame: hard steering or a yaw slide at speed.
static func smoke_wanted(kmh: float, steer: float, yaw_rate: float) -> bool:
	return kmh > 95.0 and (absf(steer) > 0.72 or absf(yaw_rate) > 0.55)


func _ready() -> void:
	top_level = true
	if FxConfig.particles == FxConfig.OFF or player == null:
		return
	for side in [-1.0, 1.0]:
		var s := _make_smoke()
		s.position = Vector3(side * player.half_extents.x * 0.8, 0.25, player.half_extents.y - 0.55)
		player.add_child(s)
		_smoke.append(s)
	_debris = _make_burst(FxConfig.count(36), _debris_mesh(), 1.6, Vector3(0, -14, 0), 5.0, 13.0)
	_glass = _make_burst(FxConfig.count(48), _glass_mesh(), 1.1, Vector3(0, -12, 0), 4.0, 11.0)
	_sparks = _make_burst(FxConfig.count(64), _spark_mesh(), 0.32, Vector3(0, -10, 0), 6.0, 16.0)
	_sparks.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	for p in [_debris, _glass, _sparks]:
		add_child(p)


func _physics_process(delta: float) -> void:
	if _smoke.is_empty() or player == null or delta <= 0.0:
		return
	var yaw_rate := angle_difference(_prev_yaw, player.yaw) / delta
	_prev_yaw = player.yaw
	var on := smoke_wanted(player.kmh(), player.steer_input, yaw_rate) or force_smoke_until > 0.0
	force_smoke_until -= delta
	if on:
		smoke_frames += 1
	for s in _smoke:
		s.emitting = on


## Crash: k = 0..1 impact strength. Glass only on hard hits.
func burst(k: float) -> void:
	if _debris == null or player == null:
		return
	bursts += 1
	var at := player.global_position + Vector3(0, 0.6, -player.half_extents.y * 0.6)
	var vel := -player.global_basis.z * player.speed  # thrown along with the car
	for p: GPUParticles3D in ([_debris, _sparks, _glass] if k > 0.45 else [_debris, _sparks]):
		p.global_position = at
		var pm := p.process_material as ParticleProcessMaterial
		pm.direction = (vel.normalized() * 0.6 + Vector3(0, 0.8, 0)).normalized() if vel.length() > 1.0 else Vector3.UP
		pm.initial_velocity_min = 3.0 + vel.length() * 0.35
		pm.initial_velocity_max = 8.0 + vel.length() * 0.75
		p.amount_ratio = clampf(0.45 + k * 0.55, 0.0, 1.0)
		p.restart()
		p.emitting = true


func _make_smoke() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = FxConfig.count(28)
	p.lifetime = 0.9
	p.local_coords = false
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 10, 80))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.2
	pm.direction = Vector3(0, 0.6, 1)
	pm.spread = 30.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 2.2
	pm.gravity = Vector3(0, 0.7, 0)
	pm.damping_min = 0.8
	pm.damping_max = 1.6
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.35))
	sc.add_point(Vector2(1, 2.0))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.85, 0.85, 0.9, 0.12))
	ramp.set_color(1, Color(0.55, 0.55, 0.62, 0.0))
	var rt := GradientTexture1D.new()
	rt.gradient = ramp
	pm.color_ramp = rt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft_dot()
	q.material = m
	p.draw_pass_1 = q
	return p


func _make_burst(n: int, mesh: Mesh, life: float, grav: Vector3, vmin: float, vmax: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = maxi(1, n)
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.92
	p.local_coords = false
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-40, -4, -80), Vector3(80, 20, 160))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.8, 0.3, 0.6)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 60.0
	pm.initial_velocity_min = vmin
	pm.initial_velocity_max = vmax
	pm.gravity = grav
	pm.angular_velocity_min = -720.0
	pm.angular_velocity_max = 720.0
	pm.damping_min = 0.5
	pm.damping_max = 2.0
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	p.process_material = pm
	p.draw_pass_1 = mesh
	return p


func _debris_mesh() -> Mesh:
	var b := BoxMesh.new()
	b.size = Vector3(0.16, 0.05, 0.22)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.16, 0.16, 0.19)
	m.metallic = 0.8
	m.roughness = 0.35
	b.material = m
	return b


func _glass_mesh() -> Mesh:
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.11)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(0.65, 0.9, 1.0, 0.85)  # catches the night lights: reads as glass
	q.material = m
	return q


func _spark_mesh() -> Mesh:
	var q := QuadMesh.new()
	q.size = Vector2(0.012, 0.13)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.62, 0.25)
	q.material = m
	return q


static func _soft_dot() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t

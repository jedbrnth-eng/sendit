# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends Node3D
## Close-up QA renders of the Meshy community cars under the garage's night studio lighting:
## front 3/4, rear 3/4, side and a low nose shot per car, one PNG each (<out>/<name>_<view>.png).
## Built through the game's own CarModel / CarCatalog path, lamps lit. Real renderer: run windowed.
## usage: godot --path . --resolution 960x600 res://tools/meshy/closeup.tscn -- --out=/dir [--only=a,b]

const DIR := "res://assets/traffic/meshy_community/"
const GARAGE := ["zenko", "okari", "halo", "vesper"]
const VIEWS := {  # name: [direction from the car (car faces -Z), height, distance factor, fov]
	"front": [Vector3(-0.8, 0, -1.0), 1.25, 1.05, 40.0],
	"rear": [Vector3(0.85, 0, 1.0), 1.3, 1.05, 40.0],
	"side": [Vector3(-1.0, 0, 0.05), 0.95, 1.1, 40.0],
	"nose": [Vector3(0.35, 0, -1.0), 0.7, 0.75, 40.0],
}

var _rows: Array = []
var _out := "/tmp/sendit_closeup"
var _i := 0
var _v := 0
var _wait := 0
var _car: CarBody
var _cam: Camera3D


func _ready() -> void:
	var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			only = a.substr(7).split(",", false)
	DirAccess.make_dir_recursive_absolute(_out)
	for id in GARAGE:
		_rows.append([id, CarCatalog.spec(id).model, CarCatalog.spec(id).length, id])
	for m in TrafficManager.MODELS + PoliceFleet.MODELS:
		if String(m[0]).begins_with(DIR):
			_rows.append([String(m[0]).get_file().get_basename(), m[0], m[1], ""])
	if not only.is_empty():
		_rows = _rows.filter(func(r): return String(r[0]) in only)
	_stage()
	_next_car()


func _stage() -> void:
	var env := Environment.new()  # the garage stage (scripts/ui/car_select.gd)
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.018, 0.012, 0.035)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.33, 0.45)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.08
	env.ssr_enabled = true
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.25, 0.2, 0.4)
	psm.sky_horizon_color = Color(0.5, 0.35, 0.6)
	psm.ground_bottom_color = Color(0.02, 0.02, 0.03)
	psm.ground_horizon_color = Color(0.3, 0.2, 0.35)
	sky.sky_material = psm
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.03, 0.03, 0.04)
	fm.roughness = 0.4
	fm.metallic = 0.3
	floor_mi.material_override = fm
	add_child(floor_mi)
	var key := DirectionalLight3D.new()
	key.light_energy = 1.4
	key.rotation_degrees = Vector3(-48, 35, 0)
	key.shadow_enabled = true
	add_child(key)
	for spec in [[Vector3(-5, 3.2, -1), Color(1.0, 0.25, 0.6), 5.0], [Vector3(4, 3.5, -4.5), Color(0.3, 0.75, 1.0), 5.0],
			[Vector3(0, 5, 0), Color(1, 1, 1), 3.0]]:
		var o := OmniLight3D.new()
		o.position = spec[0]
		o.light_color = spec[1]
		o.light_energy = spec[2]
		o.omni_range = 14.0
		add_child(o)
	_cam = Camera3D.new()
	add_child(_cam)
	_cam.make_current()


func _next_car() -> void:
	if _car:
		_car.queue_free()
		_car = null
	if _i >= _rows.size():
		print("CLOSEUP done %d cars -> %s" % [_rows.size(), _out])
		CarModel.release()
		get_tree().quit(0)
		return
	var r: Array = _rows[_i]
	_car = CarCatalog.build(r[3]) if r[3] != "" else CarModel.build(r[1], r[2], 0.0, 0.0, Color(0, 0, 0, 0), true)
	add_child(_car)
	_v = 0
	_aim()


func _aim() -> void:
	var view: Array = VIEWS.values()[_v]
	var half: Vector2 = _car.get_meta("half_extents")
	var h: float = _car.get_meta("height")
	var d: Vector3 = (view[0] as Vector3).normalized()
	var dist: float = maxf(half.y * 2.0, 4.0) * float(view[2])
	_cam.fov = view[3]
	var target := Vector3(d.x * half.x * 0.2, h * 0.45, d.z * half.y * 0.15)
	_cam.position = target + d * dist + Vector3(0, float(view[1]) * maxf(h, 1.2) * 0.9, 0)
	_cam.look_at(target)
	_wait = 4


func _process(_dt: float) -> void:
	if _car == null:
		return
	_wait -= 1
	if _wait > 0:
		return
	await RenderingServer.frame_post_draw
	if _car == null:
		return
	var name: String = _rows[_i][0]
	var path := "%s/%s_%s.png" % [_out, name, VIEWS.keys()[_v]]
	get_viewport().get_texture().get_image().save_png(path)
	_v += 1
	if _v < VIEWS.size():
		_aim()
	else:
		_i += 1
		_next_car()


# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name CheckpointGate extends Node3D
## Time attack checkpoint: a lit arch across our carriageway (posts on the median and the outer
## edge, a glowing beam and a "+N S" sign). Visual only; TimeAttack decides when it
## counts. Built in code from RoadSpec so it always spans the real road.

const CYAN := Color(0.3, 0.88, 1.0)
const HEIGHT := 7.0

var bonus_s := 20.0
var index := 0
var _beam_mat: StandardMaterial3D
var _t := 0.0
var _passed := false


func _ready() -> void:
	var x0 := RoadSpec.inner_edge() + 0.3
	var x1 := RoadSpec.outer_edge() - 0.6
	var mid := (x0 + x1) * 0.5
	var span := x1 - x0
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.06, 0.06, 0.08)
	post_mat.metallic = 0.6
	post_mat.roughness = 0.35
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.albedo_color = CYAN
	_beam_mat.emission_enabled = true
	_beam_mat.emission = CYAN
	_beam_mat.emission_energy_multiplier = 3.0
	for x in [x0, x1]:
		_box(Vector3(x, HEIGHT * 0.5, 0), Vector3(0.45, HEIGHT, 0.45), post_mat)
		_box(Vector3(x, HEIGHT * 0.5, 0), Vector3(0.55, HEIGHT - 0.4, 0.2), _beam_mat)  # lit strip, reads from far
	_box(Vector3(mid, HEIGHT, 0), Vector3(span + 0.45, 0.7, 0.5), post_mat)
	_box(Vector3(mid, HEIGHT - 0.45, 0), Vector3(span, 0.22, 0.52), _beam_mat)
	_box(Vector3(mid, HEIGHT + 0.45, 0), Vector3(span, 0.22, 0.52), _beam_mat)
	var lbl := Label3D.new()
	lbl.text = "CHECKPOINT %d   +%d S" % [index + 1, int(round(bonus_s))]
	lbl.font = load("res://assets/fonts/RussoOne-Regular.ttf")
	lbl.font_size = 160
	lbl.pixel_size = 0.006
	lbl.outline_size = 24
	lbl.modulate = Color.WHITE
	lbl.outline_modulate = Color(0.02, 0.05, 0.1)
	lbl.position = Vector3(mid, HEIGHT, 0.3)
	lbl.shaded = false
	lbl.double_sided = false
	add_child(lbl)
	# A soft cyan pool on the road under the beam (sells "gate" from the chase cam).
	var pool := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(span, 3.0)
	pool.mesh = pm
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(CYAN, 0.22)
	pool.material_override = m
	pool.position = Vector3(mid, 0.03, 0)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pool)


func mark_passed() -> void:
	_passed = true
	_beam_mat.albedo_color = Color(0.55, 1.0, 0.2)
	_beam_mat.emission = Color(0.55, 1.0, 0.2)


func _process(delta: float) -> void:
	_t += delta
	_beam_mat.emission_energy_multiplier = (2.4 + 1.2 * (0.5 + 0.5 * sin(_t * 6.0))) * (2.0 if _passed else 1.0)


func _box(pos: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

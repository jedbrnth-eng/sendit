# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name CrateBox extends Node3D
## The 3D level-up crate, built in code: a carbon box with steel corner caps, neon edge trim and
## the SendIt slash on its faces. Four side panels hinge at the floor and a lid hinges at the
## back, so the crate can burst open (CrateScreen drives `open` 0..1 and `glow`). Origin = floor
## centre. Pure presentation: no game state.

const W := 2.5
const H := 1.45
const D := 1.95
const T := 0.09          # panel thickness
const LID_H := 0.26
const TRIM := 0.045

var neon: StandardMaterial3D      # edge trim + slashes (colour/energy set by glow)
var body: Node3D                  # squash/stretch + shake pivot
var lid: Node3D                   # lid hinge (back top edge)
var sides: Array[Node3D] = []     # front, back, left, right hinges
var light: OmniLight3D            # glow inside, leaking out of the seams
var _carbon: StandardMaterial3D
var _steel: StandardMaterial3D


func _init() -> void:
	_carbon = StandardMaterial3D.new()
	_carbon.albedo_color = Color(0.11, 0.1, 0.14)
	_carbon.metallic = 0.6
	_carbon.roughness = 0.26
	_carbon.clearcoat_enabled = true
	_carbon.clearcoat = 0.6
	_carbon.clearcoat_roughness = 0.15
	_steel = StandardMaterial3D.new()
	_steel.albedo_color = Color(0.5, 0.52, 0.58)
	_steel.metallic = 1.0
	_steel.roughness = 0.22
	neon = StandardMaterial3D.new()
	neon.albedo_color = Color(0.05, 0.05, 0.05)
	neon.emission_enabled = true
	neon.emission = Color(1.0, 0.24, 0.52)
	neon.emission_energy_multiplier = 2.5

	body = Node3D.new()
	add_child(body)
	_box(body, Vector3(W, T, D), Vector3(0, T * 0.5, 0), _carbon)  # floor of the crate
	# Front (+Z), back (-Z): hinge on the bottom edge, panel stands up inside it.
	for s in [1.0, -1.0]:
		var h := Node3D.new()
		h.position = Vector3(0, T, s * D * 0.5)
		body.add_child(h)
		_panel(h, Vector3(W, H, T), Vector3(0, H * 0.5, -s * T * 0.5), true)
		sides.append(h)
	# Left (-X), right (+X).
	for s in [-1.0, 1.0]:
		var h := Node3D.new()
		h.position = Vector3(s * W * 0.5, T, 0)
		body.add_child(h)
		_panel(h, Vector3(T, H, D - 2.0 * T), Vector3(-s * T * 0.5, H * 0.5, 0), false)
		sides.append(h)
	# Lid: hinge along the back top edge.
	lid = Node3D.new()
	lid.position = Vector3(0, T + H, -D * 0.5 - 0.05)
	body.add_child(lid)
	var lw := W + 0.12
	var ld := D + 0.12
	_box(lid, Vector3(lw, LID_H, ld), Vector3(0, LID_H * 0.5, ld * 0.5), _carbon)
	_frame(lid, Vector3(lw, LID_H, ld), Vector3(0, LID_H * 0.5, ld * 0.5))
	# Raised slash pair on the lid top.
	for i in 2:
		var bar := _box(lid, Vector3(0.16, 0.03, ld * 0.62), Vector3(-0.18 + i * 0.36, LID_H + 0.015, ld * 0.5), neon)
		bar.rotation.y = deg_to_rad(-28.0)
	for c in [Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(-1, 0, 1), Vector3(1, 0, 1)]:
		_box(lid, Vector3(0.22, LID_H + 0.04, 0.22), Vector3(c.x * lw * 0.5, LID_H * 0.5, c.z * ld), _steel)

	light = OmniLight3D.new()
	light.position = Vector3(0, H * 0.7, 0)
	light.omni_range = 7.0
	light.light_energy = 0.0
	light.shadow_enabled = false
	body.add_child(light)


## Side panel: carbon slab, neon trim around its face, steel corner caps, slash decal.
func _panel(parent: Node3D, size: Vector3, at: Vector3, front_back: bool) -> void:
	_box(parent, size, at, _carbon)
	_frame(parent, size, at)
	for sx in [-1.0, 1.0]:
		var cap := Vector3(size.x * 0.5 * sx, size.y * 0.5 - 0.1, 0) if front_back else Vector3(0, size.y * 0.5 - 0.1, size.z * 0.5 * sx)
		_box(parent, Vector3(0.2, 0.2, 0.2), at + cap, _steel)
		var low := Vector3(cap.x, -size.y * 0.5 + 0.1, cap.z)
		_box(parent, Vector3(0.2, 0.2, 0.2), at + low, _steel)
	# Two slanted neon slashes (SendIt's skewed type, as a mark) across the face.
	for i in 2:
		var off := -0.2 + i * 0.4
		if front_back:
			var b := _box(parent, Vector3(0.14, size.y * 0.62, size.z + 0.02), at + Vector3(off, 0, 0), neon)
			b.rotation.z = deg_to_rad(-24.0)
		else:
			var b := _box(parent, Vector3(size.x + 0.02, size.y * 0.62, 0.14), at + Vector3(0, 0, off), neon)
			b.rotation.x = deg_to_rad(24.0)


## Neon trim along the 12 edges of a box.
func _frame(parent: Node3D, size: Vector3, at: Vector3) -> void:
	var h := size * 0.5 + Vector3.ONE * 0.004
	for sy in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(parent, Vector3(size.x + 0.01, TRIM, TRIM), at + Vector3(0, sy * h.y, sz * h.z), neon)
		for sx in [-1.0, 1.0]:
			_box(parent, Vector3(TRIM, TRIM, size.z + 0.01), at + Vector3(sx * h.x, sy * h.y, 0), neon)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(parent, Vector3(TRIM, size.y + 0.01, TRIM), at + Vector3(sx * h.x, 0, sz * h.z), neon)


func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi


## Glow colour + strength (0 = idle trim, 1 = about to burst).
func set_glow(c: Color, k: float) -> void:
	neon.emission = c
	neon.emission_energy_multiplier = lerpf(2.2, 9.0, k)
	light.light_color = c
	light.light_energy = lerpf(0.0, 9.0, k)


## Burst pose: `p` 0 (shut) .. 1 (sides flat on the floor, lid launched). Sides fall with gravity
## (ease-in), each a few ms apart so they never move as one block; the lid flies up and back.
func set_open(p: float) -> void:
	var order := [0.0, 0.08, 0.04, 0.11]  # front, back, left, right start offsets
	for i in sides.size():
		var k := clampf((p - order[i]) / (1.0 - order[i]), 0.0, 1.0)
		var a := deg_to_rad(92.0) * k * k   # gravity: slow off the hinge, fast at the floor
		match i:
			0: sides[i].rotation.x = a
			1: sides[i].rotation.x = -a
			2: sides[i].rotation.z = a
			3: sides[i].rotation.z = -a
	var lp := clampf(p * 1.6, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - lp, 3.0)       # launch: fast off the box, slowing at the top
	lid.position = Vector3(0, T + H + e * 3.4, -D * 0.5 - 0.05 - e * 1.6)
	lid.rotation.x = -deg_to_rad(125.0) * e
	lid.rotation.z = deg_to_rad(14.0) * e

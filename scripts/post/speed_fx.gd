# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name SpeedFx extends CanvasLayer
## Screen-space post pass (scripts/post/speed_fx.gdshader). Sits below the HUD layer so UI stays
## crisp. Speed comes from the active camera's own motion, so it needs no link to the car.
## FxConfig.speed_fx picks the path: OFF hides the pass, LITE (phones) skips the blur taps and
## aberration, FULL is the whole pass. `punch` (0..1) is set by GameFeel for the slow-mo hit.

const START_KMH := 130.0
const FULL_KMH := 260.0

static var punch := 0.0

var _rect: ColorRect
var _mat: ShaderMaterial
var _last_pos := Vector3.INF
var _kmh := 0.0
var _level := -1


## Wind streaks come in earlier than the blur: they sell speed without softening the picture.
static func streaks_for(kmh: float) -> float:
	return smoothstep(110.0, 230.0, kmh)


## Effect intensity 0..1 for a speed; eased so it ramps in gently above cruising speed.
static func amount_for(kmh: float) -> float:
	return smoothstep(START_KMH, FULL_KMH, kmh)


## Blur taps for a speed-fx level (1 = no blur loop: the phone path).
static func taps_for(level: int) -> int:
	return 8 if level >= FxConfig.FULL else 1


func _ready() -> void:
	layer = -1
	punch = 0.0
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://scripts/post/speed_fx.gdshader")
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _mat
	add_child(_rect)


func _process(delta: float) -> void:
	if _level != FxConfig.speed_fx:
		_level = FxConfig.speed_fx
		_rect.visible = _level != FxConfig.OFF
		_mat.set_shader_parameter("taps", taps_for(_level))
	var cam := get_viewport().get_camera_3d()
	if cam == null or delta <= 0.0 or not _rect.visible:
		return
	var p := cam.global_position
	if _last_pos != Vector3.INF:
		var inst := (p - _last_pos).length() / delta * 3.6
		if inst < 600.0:  # larger jumps are camera teleports (restart), not speed
			_kmh = lerpf(_kmh, inst, clampf(delta * 4.0, 0.0, 1.0))  # smooth out shake
	_last_pos = p
	_mat.set_shader_parameter("amount", amount_for(_kmh))
	_mat.set_shader_parameter("punch", punch)
	_mat.set_shader_parameter("streaks", streaks_for(_kmh))

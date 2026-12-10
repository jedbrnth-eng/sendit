# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name ModeHud extends CanvasLayer
## Mode strip under the banked score (top-left): a skewed chip in the mode's colour, one live
## objective line (next gate, wave, daily status), and a short flash for mode moments
## (checkpoint +S, a new wave, an escape). Follows the main HUD's visibility. Reads ModeRunner.

const DISPLAY := "res://assets/fonts/RussoOne-Regular.ttf"
const BODY := "res://assets/fonts/ChakraPetch-Bold.ttf"

var runner: ModeRunner
var _root: Control
var _chip: PanelContainer
var _chip_label: Label
var _line: Label
var _flash: Label
var _flash_sub: Label
var _flash_t := 0.0


func _ready() -> void:
	layer = 3
	var display: Font = load(DISPLAY)
	var body: Font = load(BODY)
	var d := GameModes.def(runner.mode if runner else GameModes.DEFAULT)
	var col: Color = d.color
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_chip = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col, 0.92)
	sb.skew = Vector2(0.25, 0)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	_chip.add_theme_stylebox_override("panel", sb)
	_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_chip, 66, 178, 0, 34)
	_root.add_child(_chip)
	_chip_label = _label(_chip, display, 22, Color(0.03, 0.02, 0.06))
	_chip_label.add_theme_constant_override("shadow_outline_size", 0)
	_chip_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	_chip_label.text = String(d.name)
	_line = _label(_root, body, 22, Color(1, 1, 1, 0.85))
	_place(_line, 66, 216, 700, 30)
	_flash = _label(_root, display, 64, col)
	_place(_flash, 62, 250, 800, 76)
	_flash_sub = _label(_root, body, 24, Color(1, 1, 1, 0.8))
	_place(_flash_sub, 66, 322, 800, 30)
	_flash.modulate.a = 0.0
	_flash_sub.modulate.a = 0.0


func flash(big: String, small: String) -> void:
	if _flash == null:
		return
	_flash.text = big
	_flash_sub.text = small
	_flash_t = 1.8
	_flash.scale = Vector2.ONE * 1.3
	_flash.pivot_offset = Vector2(0, 38)
	create_tween().tween_property(_flash, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	var hud = runner.main.get("hud") if runner and runner.main else null
	visible = hud == null or bool(hud.visible)
	MobileSafeArea.inset(_root, get_viewport())  # phones: clear of the notch, like the main HUD
	if runner == null:
		return
	_line.text = objective_text()
	_flash_t = maxf(0.0, _flash_t - delta)
	var a := clampf(_flash_t / 0.4, 0.0, 1.0)
	_flash.modulate.a = a
	_flash_sub.modulate.a = a


## The live objective line for the current mode.
func objective_text() -> String:
	var r := runner
	match r.mode:
		"time":
			if r.ta == null:
				return ""
			var left := maxf(0.0, r.ta.next_gate_m() - (r._start_z - r.player.position.z)) \
				if r.session.is_running() else TimeAttack.gate_at_m(r.ta.gates)
			return "NEXT GATE  %d M   ·   +%d S   ·   GATES %d" % [int(left),
				int(round(TimeAttack.bonus_for(r.ta.gates))), r.ta.gates]
		"police":
			if r.pe == null:
				return ""
			return "WAVE %d   ·   HEAT %d   ·   SURVIVE THE CLOCK" % [r.pe.wave + 1, r.police.pursuit.heat]
		"zen":
			return "NO COPS   ·   NO WRECK LIMIT"
		"daily":
			var tag := "PRACTICE"
			if r.daily_ranked:
				tag = "RANKED ATTEMPT"
			elif r.assisted:
				tag = "AUTOPILOT PREVIEW"
			elif r.session.state == RunSession.State.COUNTDOWN and not _daily_used():
				tag = "RANKED ATTEMPT"
			return "%s   ·   %s" % [r.daily_key, tag]
	return "THREE MINUTES   ·   BANK THE COMBO"


func _daily_used() -> bool:
	var p := ProfileStore.get_current()
	Career.ensure(p)
	return DailyChallenge.attempted(p.career.daily, runner.daily_key)


func _place(c: Control, x: float, y: float, w: float, h: float) -> void:
	c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	c.offset_left = x
	c.offset_top = y
	c.offset_right = x + w
	c.offset_bottom = y + h


func _label(parent: Control, font: Font, size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.add_theme_constant_override("shadow_outline_size", 10)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

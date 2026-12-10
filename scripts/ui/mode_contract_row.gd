# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name ContractRow extends Control
## One contract line (mode select and results): icon disc, the job, a progress bar (what this run
## added glows lime and fills in), "3 / 5" and the reward, or a DONE stamp when it paid out.
## make(before, after, done, ...) builds it; animate() plays the fill on the results card.

const LIME := Color(0.55, 1.0, 0.2)
const GOLD := Color(1.0, 0.82, 0.35)
const PINK := Color(1.0, 0.24, 0.52)

var before := {}
var after := {}
var done := false
var shown := 0.0             # animated progress (results), in contract units
var width := 840.0
var _bar: Control
var _count: Label


static func make(c_before: Dictionary, c_after: Dictionary, is_done: bool, body: Font, semi: Font, width := 840.0) -> ContractRow:
	var r := ContractRow.new()
	r.width = width
	r.before = c_before
	r.after = c_after
	r.done = is_done
	r.shown = float(c_after.get("progress", 0))
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r._build(body, semi)
	return r


func _build(body: Font, semi: Font) -> void:
	var icon := Control.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(icon, 0, 8, 64, 64)
	var kind := String(after.get("kind", ""))
	icon.draw.connect(func():
		icon.draw_circle(Vector2(32, 32), 30, LIME if done else Color(1, 1, 1, 0.1))
		ModeBadges.draw_icon(icon, Rect2(Vector2(14, 14), Vector2(36, 36)),
			String(ModeBadges.CONTRACT_ICONS.get(kind, "contract")), Color(0.03, 0.02, 0.07) if done else Color.WHITE))
	add_child(icon)
	var t := _label(semi, 24, Color.WHITE)
	t.text = String(after.get("text", "?"))
	t.clip_text = true
	_place(t, 82, 0, width - 82, 34)
	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_bar, 82, 40, width - 82 - 130, 14)
	_bar.draw.connect(_draw_bar)
	add_child(_bar)
	_count = _label(body, 21, LIME if done else Color(1, 1, 1, 0.75))
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(_count, width - 124, 30, 124, 30)
	var rw := _label(body, 19, GOLD)
	rw.text = "+%d XP   +%d CR" % [int(after.get("xp", 0)), int(after.get("credits", 0))]
	_place(rw, 82, 58, width - 82, 26)
	_update_count()


func _draw_bar() -> void:
	var w := _bar.size.x
	var target := maxf(1.0, float(after.get("target", 1)))
	var b0 := clampf(float(before.get("progress", 0)) / target, 0.0, 1.0)
	var b1 := clampf(shown / target, 0.0, 1.0)
	_bar.draw_rect(Rect2(Vector2.ZERO, Vector2(w, 14)), Color(1, 1, 1, 0.1))
	_bar.draw_rect(Rect2(Vector2.ZERO, Vector2(w * b0, 14)), Color(1, 1, 1, 0.55))
	if b1 > b0:
		_bar.draw_rect(Rect2(Vector2(w * b0, 0), Vector2(w * (b1 - b0), 14)), LIME)


func _update_count() -> void:
	if done and shown >= float(after.get("target", 1)) - 0.001:
		_count.text = "DONE ✓"
	else:
		_count.text = "%d / %d" % [int(floor(shown)), int(after.get("target", 1))]


## Results card: fill from the old progress to the new one.
func animate(delay: float) -> void:
	shown = float(before.get("progress", 0))
	_update_count()
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_method(_set_shown, shown, float(after.get("progress", 0)), 0.7) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if done:
		tw.tween_callback(func(): UiSfx.play("unlock"))


func _set_shown(v: float) -> void:
	shown = v
	_update_count()
	_bar.queue_redraw()


func _place(c: Control, x: float, y: float, w: float, h: float) -> void:
	c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	c.offset_left = x
	c.offset_top = y
	c.offset_right = x + w
	c.offset_bottom = y + h


func _label(font: Font, size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.add_theme_constant_override("shadow_outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

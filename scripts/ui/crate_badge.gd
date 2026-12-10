# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name CrateBadge extends HBoxContainer
## "N CRATES TO OPEN" badge for the title, garage and results: a small drawn crate (same look as
## the 3D one: carbon faces, neon trim, the SendIt slashes) + the count + the key that opens them.
## The icon gives a short wiggle every few seconds (a box waiting to be opened), then rests.

const PINK := Color(1.0, 0.24, 0.52)

var count := 1
var _icon: Control
var _t := 0.0


static func make(n: int, display: Font, body: Font, touch := false, text := "") -> CrateBadge:
	var b := CrateBadge.new()
	b.count = n
	b.alignment = BoxContainer.ALIGNMENT_END
	b.add_theme_constant_override("separation", 14)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b._icon = Control.new()
	b._icon.custom_minimum_size = Vector2(54, 54)
	b._icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b._icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b._icon.draw.connect(func(): draw_crate(b._icon, Rect2(Vector2.ZERO, Vector2(54, 54)), PINK))
	b.add_child(b._icon)
	var l := Label.new()
	l.text = text if text != "" else ("%d CRATE%s TO OPEN" % [n, "" if n == 1 else "S"])
	l.add_theme_font_override("font", display)
	l.add_theme_font_size_override("font_size", 32)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.add_theme_constant_override("shadow_outline_size", 10)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	if not touch:
		var k := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = PINK
		sb.skew = Vector2(0.25, 0)
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		k.add_theme_stylebox_override("panel", sb)
		k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		k.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var kl := Label.new()
		kl.text = "C / Y"
		kl.add_theme_font_override("font", body)
		kl.add_theme_font_size_override("font_size", 24)
		kl.add_theme_color_override("font_color", Color.WHITE)
		k.add_child(kl)
		b.add_child(k)
	return b


func _process(delta: float) -> void:
	_t += delta
	if _icon == null:
		return
	# Wiggle 0.45 s out of every 2.6 s; rest otherwise.
	var p := fmod(_t, 2.6)
	var w := 0.0
	if p < 0.45:
		w = sin(p / 0.45 * PI * 3.0) * (1.0 - p / 0.45)
	_icon.pivot_offset = _icon.size * Vector2(0.5, 0.9)
	_icon.rotation = deg_to_rad(7.0 * w)
	_icon.scale = Vector2(1.0 + 0.03 * absf(w), 1.0 - 0.03 * absf(w))


## An isometric crate in `r` on canvas item `ci`: two carbon faces, a lighter lid, neon edges and
## two slanted slashes on the front face.
static func draw_crate(ci: CanvasItem, r: Rect2, neon: Color) -> void:
	var w := r.size.x
	var h := r.size.y
	var o := r.position
	var top := o + Vector2(w * 0.5, h * 0.06)
	var left := o + Vector2(w * 0.04, h * 0.28)
	var right := o + Vector2(w * 0.96, h * 0.28)
	var mid := o + Vector2(w * 0.5, h * 0.5)
	var bl := o + Vector2(w * 0.04, h * 0.74)
	var br := o + Vector2(w * 0.96, h * 0.74)
	var bm := o + Vector2(w * 0.5, h * 0.96)
	ci.draw_colored_polygon(PackedVector2Array([top, right, mid, left]), Color(0.16, 0.13, 0.22))
	ci.draw_colored_polygon(PackedVector2Array([left, mid, bm, bl]), Color(0.08, 0.07, 0.12))
	ci.draw_colored_polygon(PackedVector2Array([mid, right, br, bm]), Color(0.05, 0.045, 0.08))
	var lw := maxf(1.5, w * 0.045)
	for seg in [[top, right], [right, mid], [mid, left], [left, top], [left, bl], [bl, bm], [bm, br], [br, right], [mid, bm]]:
		ci.draw_line(seg[0], seg[1], neon, lw, true)
	# Slashes on the right face (it runs from mid/bm up to right/br).
	for i in 2:
		var f := 0.32 + 0.26 * i
		var a: Vector2 = mid.lerp(right, f - 0.1).lerp(bm.lerp(br, f - 0.1), 0.82)
		var b: Vector2 = mid.lerp(right, f + 0.06).lerp(bm.lerp(br, f + 0.06), 0.18)
		ci.draw_line(a, b, neon, lw * 1.4, true)

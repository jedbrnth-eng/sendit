# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name MobileSafeArea extends RefCounted
## The display's safe area (notch / Dynamic Island, rounded corners, home bar) in viewport units,
## and the inset that moves a full-rect HUD root inside it. Desktop: the whole viewport, unless
## `--safe-inset=l,t,r,b` (viewport px) fakes a phone's insets for proof captures.

## Safe rect in viewport (canvas) units for `vp`.
static func rect(vp: Viewport) -> Rect2:
	var size := vp.get_visible_rect().size if vp else Vector2(1920, 1080)
	var fake := String(LaunchArgs.get_value("safe-inset", ""))
	if fake != "":
		return from_insets(size, fake)
	if OS.has_feature("mobile"):
		return TouchLayout.safe_rect_in_viewport(Vector2(DisplayServer.window_get_size()),
			Rect2(DisplayServer.get_display_safe_area()), size)
	return Rect2(Vector2.ZERO, size)


## "l,t,r,b" insets -> safe rect (pure). Bad input gives the full viewport.
static func from_insets(size: Vector2, spec: String) -> Rect2:
	var p := spec.split(",", false)
	if p.size() != 4:
		return Rect2(Vector2.ZERO, size)
	var l := maxf(0.0, p[0].to_float())
	var t := maxf(0.0, p[1].to_float())
	var r := maxf(0.0, p[2].to_float())
	var b := maxf(0.0, p[3].to_float())
	if l + r >= size.x or t + b >= size.y:
		return Rect2(Vector2.ZERO, size)
	return Rect2(Vector2(l, t), size - Vector2(l + r, t + b))


## Offsets (left, top, right, bottom) that put a PRESET_FULL_RECT Control over `safe` (pure).
static func full_rect_offsets(size: Vector2, safe: Rect2) -> Array:
	return [safe.position.x, safe.position.y, safe.end.x - size.x, safe.end.y - size.y]


## Move a full-rect Control (a HUD root) inside the safe area. Returns true when it changed.
## Only HUD text and buttons go there: full-screen effects (edge flash, police strobe, shades)
## must be siblings of that root, never children, so they still cover the whole display.
static func inset(c: Control, vp: Viewport, safe := Rect2()) -> bool:
	if c == null or not is_instance_valid(c) or vp == null:
		return false
	var size := vp.get_visible_rect().size
	var o := full_rect_offsets(size, safe if safe.has_area() else rect(vp))
	if is_equal_approx(c.offset_left, o[0]) and is_equal_approx(c.offset_top, o[1]) \
			and is_equal_approx(c.offset_right, o[2]) and is_equal_approx(c.offset_bottom, o[3]):
		return false
	c.offset_left = o[0]
	c.offset_top = o[1]
	c.offset_right = o[2]
	c.offset_bottom = o[3]
	return true

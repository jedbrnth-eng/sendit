# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name ModeBadges
## Icons for modes, contracts and achievements, drawn in code (no image assets, so no licences and
## they stay sharp at any size): a medal in the tier's metal (bronze / silver / gold, dim when
## locked) with a white glyph. One flat 2-tone style, one stroke weight per size.
## draw_icon(ci, rect, icon, ink) draws just the glyph; draw_medal() the whole badge.

const BRONZE := Color(0.86, 0.55, 0.32)
const SILVER := Color(0.78, 0.84, 0.92)
const GOLD := Color(1.0, 0.82, 0.35)
const TIER_COLORS := [BRONZE, SILVER, GOLD]
const ICONS := ["road", "needle", "bus", "truck", "oncoming", "close", "split", "flame", "star", "speed",
	"map", "siren", "shield", "clock", "leaf", "calendar", "contract", "sparkle", "crown"]
## Contract kind -> icon.
const CONTRACT_ICONS := {"combo_mult": "flame", "bus": "bus", "truck": "truck", "oncoming": "oncoming",
	"close": "close", "split": "split", "cop": "siren", "escape_heat": "shield", "gaps_total": "needle",
	"score_run": "star", "gates": "clock", "zen_km": "leaf", "police_survive": "shield", "daily": "calendar"}
const MODE_ICONS := {"endless": "road", "police": "siren", "time": "clock", "zen": "leaf", "daily": "calendar"}


## A medal: hexagon in the tier colour (dim + outline only when locked) with the glyph.
static func draw_medal(ci: CanvasItem, r: Rect2, icon: String, tier: int, unlocked: bool) -> void:
	var c := r.get_center()
	var rad := minf(r.size.x, r.size.y) * 0.5
	var metal: Color = TIER_COLORS[clampi(tier, 0, 2)]
	var pts := PackedVector2Array()
	for i in 6:
		var a := PI / 6.0 + i * TAU / 6.0
		pts.append(c + Vector2(cos(a), sin(a)) * rad)
	if unlocked:
		ci.draw_colored_polygon(pts, metal.darkened(0.35))
		var inner := PackedVector2Array()
		for p in pts:
			inner.append(c + (p - c) * 0.84)
		ci.draw_colored_polygon(inner, metal)
		draw_icon(ci, Rect2(c - Vector2(rad, rad) * 0.56, Vector2(rad, rad) * 1.12), icon, Color(0.06, 0.04, 0.1))
	else:
		ci.draw_colored_polygon(pts, Color(1, 1, 1, 0.05))
		var loop := pts.duplicate()
		loop.append(pts[0])
		ci.draw_polyline(loop, Color(metal, 0.35), maxf(1.5, rad * 0.06), true)
		draw_icon(ci, Rect2(c - Vector2(rad, rad) * 0.56, Vector2(rad, rad) * 1.12), icon, Color(1, 1, 1, 0.25))


## The glyph alone, fitted in r (square-ish), in `ink`.
static func draw_icon(ci: CanvasItem, r: Rect2, icon: String, ink: Color) -> void:
	var s := minf(r.size.x, r.size.y)
	var o := r.get_center() - Vector2(s, s) * 0.5
	var w := maxf(1.5, s * 0.09)
	var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	match icon:
		"road":
			ci.draw_line(P.call(0.3, 1.0), P.call(0.44, 0.0), ink, w, true)
			ci.draw_line(P.call(0.7, 1.0), P.call(0.56, 0.0), ink, w, true)
			for y in [0.12, 0.42, 0.72]:
				ci.draw_line(P.call(0.5, y), P.call(0.5, y + 0.16), ink, w * 0.8, true)
		"needle":
			ci.draw_line(P.call(0.12, 0.88), P.call(0.78, 0.22), ink, w, true)
			ci.draw_arc(P.call(0.82, 0.18), s * 0.1, 0, TAU, 16, ink, w * 0.8, true)
			ci.draw_arc(P.call(0.5, 0.5), s * 0.36, PI * 0.15, PI * 0.85, 16, ink, w * 0.6, true)
		"bus":
			_rrect(ci, Rect2(P.call(0.08, 0.2), Vector2(0.84, 0.52) * s), ink)
			for i in 4:
				ci.draw_rect(Rect2(P.call(0.15 + i * 0.19, 0.28), Vector2(0.13, 0.16) * s), _bg(ink))
			ci.draw_circle(P.call(0.28, 0.76), s * 0.09, ink)
			ci.draw_circle(P.call(0.72, 0.76), s * 0.09, ink)
		"truck":
			ci.draw_rect(Rect2(P.call(0.06, 0.22), Vector2(0.56, 0.46) * s), ink)
			_rrect(ci, Rect2(P.call(0.64, 0.36), Vector2(0.28, 0.32) * s), ink)
			ci.draw_rect(Rect2(P.call(0.7, 0.42), Vector2(0.14, 0.1) * s), _bg(ink))
			for x in [0.22, 0.48, 0.8]:
				ci.draw_circle(P.call(x, 0.74), s * 0.08, ink)
		"oncoming":
			_arrow(ci, P.call(0.32, 0.9), P.call(0.32, 0.12), ink, w, s)
			_arrow(ci, P.call(0.68, 0.1), P.call(0.68, 0.88), ink, w, s)
		"close":
			ci.draw_rect(Rect2(P.call(0.18, 0.1), Vector2(0.22, 0.8) * s), ink)
			ci.draw_rect(Rect2(P.call(0.6, 0.1), Vector2(0.22, 0.8) * s), ink)
			ci.draw_line(P.call(0.5, 0.05), P.call(0.5, 0.95), ink, w * 0.5, true)
		"split":
			ci.draw_rect(Rect2(P.call(0.04, 0.2), Vector2(0.2, 0.6) * s), Color(ink, ink.a * 0.55))
			ci.draw_rect(Rect2(P.call(0.76, 0.2), Vector2(0.2, 0.6) * s), Color(ink, ink.a * 0.55))
			_arrow(ci, P.call(0.5, 0.95), P.call(0.5, 0.06), ink, w * 1.2, s)
		"flame":
			var f := PackedVector2Array([P.call(0.5, 0.04), P.call(0.74, 0.36), P.call(0.66, 0.3), P.call(0.8, 0.62),
				P.call(0.7, 0.88), P.call(0.5, 0.96), P.call(0.3, 0.88), P.call(0.2, 0.62), P.call(0.32, 0.42),
				P.call(0.4, 0.5), P.call(0.42, 0.24)])
			ci.draw_colored_polygon(f, ink)
		"star":
			ci.draw_colored_polygon(_star(P.call(0.5, 0.54), s * 0.46, s * 0.2, 5), ink)
		"speed":
			ci.draw_arc(P.call(0.5, 0.62), s * 0.4, PI, TAU, 24, ink, w, true)
			ci.draw_line(P.call(0.5, 0.62), P.call(0.8, 0.32), ink, w, true)
			ci.draw_circle(P.call(0.5, 0.62), s * 0.08, ink)
		"map":
			ci.draw_circle(P.call(0.5, 0.36), s * 0.28, ink)
			ci.draw_colored_polygon(PackedVector2Array([P.call(0.26, 0.48), P.call(0.74, 0.48), P.call(0.5, 0.96)]), ink)
			ci.draw_circle(P.call(0.5, 0.36), s * 0.11, _bg(ink))
		"siren":
			ci.draw_rect(Rect2(P.call(0.18, 0.74), Vector2(0.64, 0.14) * s), ink)
			ci.draw_circle(P.call(0.5, 0.74), s * 0.26, ink)
			for a in [-0.6, -0.3, 0.0, 0.3, 0.6]:
				var d := Vector2(sin(a), -cos(a))
				ci.draw_line(P.call(0.5, 0.62) + d * s * 0.36, P.call(0.5, 0.62) + d * s * 0.5, ink, w * 0.8, true)
		"shield":
			ci.draw_colored_polygon(PackedVector2Array([P.call(0.5, 0.04), P.call(0.88, 0.18), P.call(0.82, 0.6),
				P.call(0.5, 0.96), P.call(0.18, 0.6), P.call(0.12, 0.18)]), ink)
			ci.draw_colored_polygon(_star(P.call(0.5, 0.46), s * 0.2, s * 0.09, 5), _bg(ink))
		"clock":
			ci.draw_arc(P.call(0.5, 0.5), s * 0.42, 0, TAU, 28, ink, w, true)
			ci.draw_line(P.call(0.5, 0.5), P.call(0.5, 0.2), ink, w, true)
			ci.draw_line(P.call(0.5, 0.5), P.call(0.72, 0.6), ink, w, true)
		"leaf":
			var l := PackedVector2Array()
			for i in 17:
				var t := float(i) / 16.0
				l.append(P.call(0.14 + 0.72 * t, 0.86 - 0.72 * t) + Vector2(-1, -1).normalized() * sin(t * PI) * s * 0.22)
			for i in range(16, -1, -1):
				var t := float(i) / 16.0
				l.append(P.call(0.14 + 0.72 * t, 0.86 - 0.72 * t) + Vector2(1, 1).normalized() * sin(t * PI) * s * 0.22)
			ci.draw_colored_polygon(l, ink)
			ci.draw_line(P.call(0.08, 0.92), P.call(0.62, 0.38), _bg(ink), w * 0.6, true)
		"calendar":
			_rrect(ci, Rect2(P.call(0.1, 0.18), Vector2(0.8, 0.72) * s), ink)
			ci.draw_rect(Rect2(P.call(0.16, 0.38), Vector2(0.68, 0.46) * s), _bg(ink))
			for i in 3:
				for j in 2:
					ci.draw_rect(Rect2(P.call(0.22 + i * 0.2, 0.44 + j * 0.2), Vector2(0.14, 0.12) * s), ink)
			ci.draw_line(P.call(0.32, 0.08), P.call(0.32, 0.26), ink, w, true)
			ci.draw_line(P.call(0.68, 0.08), P.call(0.68, 0.26), ink, w, true)
		"contract":
			_rrect(ci, Rect2(P.call(0.18, 0.06), Vector2(0.64, 0.88) * s), ink)
			for y in [0.22, 0.36, 0.5]:
				ci.draw_line(P.call(0.3, y), P.call(0.7, y), _bg(ink), w * 0.7, true)
			ci.draw_polyline(PackedVector2Array([P.call(0.32, 0.72), P.call(0.44, 0.82), P.call(0.68, 0.62)]), _bg(ink), w, true)
		"sparkle":
			ci.draw_colored_polygon(_star(P.call(0.5, 0.5), s * 0.48, s * 0.12, 4), ink)
		"crown":
			ci.draw_colored_polygon(PackedVector2Array([P.call(0.1, 0.8), P.call(0.1, 0.3), P.call(0.32, 0.52),
				P.call(0.5, 0.18), P.call(0.68, 0.52), P.call(0.9, 0.3), P.call(0.9, 0.8)]), ink)
		_:
			ci.draw_circle(P.call(0.5, 0.5), s * 0.3, ink)


## The colour that reads as "cut out" of a glyph: the medal face for dark ink, dark for light ink.
static func _bg(ink: Color) -> Color:
	return Color(1.0, 0.86, 0.5, ink.a) if ink.get_luminance() < 0.3 else Color(0.06, 0.04, 0.1, 0.9)


static func _rrect(ci: CanvasItem, r: Rect2, ink: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = ink
	sb.set_corner_radius_all(int(minf(r.size.x, r.size.y) * 0.18))
	sb.draw(ci.get_canvas_item(), r)


static func _arrow(ci: CanvasItem, from: Vector2, to: Vector2, ink: Color, w: float, s: float) -> void:
	var d := (to - from).normalized()
	ci.draw_line(from, to - d * s * 0.12, ink, w, true)
	var n := Vector2(-d.y, d.x)
	ci.draw_colored_polygon(PackedVector2Array([to, to - d * s * 0.24 + n * s * 0.16, to - d * s * 0.24 - n * s * 0.16]), ink)


static func _star(c: Vector2, r_out: float, r_in: float, points: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points * 2:
		var a := -PI / 2.0 + i * PI / points
		out.append(c + Vector2(cos(a), sin(a)) * (r_out if i % 2 == 0 else r_in))
	return out

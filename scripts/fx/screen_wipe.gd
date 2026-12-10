# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name ScreenWipe extends CanvasLayer
## Screen-change transition: every screen opens behind two skewed bars (SendIt pink over
## near-black) that slash off to the right. Reveal only, so a scene reload stays instant.

const PINK := Color(1.0, 0.24, 0.52)
const INK := Color(0.02, 0.0, 0.05)
const TIME_S := 0.5

var _bars: Array[Polygon2D] = []
var _t := 0.0


## Bar x offset (fraction of screen width) `t` seconds in; delay staggers the second bar.
static func bar_x(t: float, delay: float) -> float:
	var k := clampf((t - delay) / (TIME_S - delay), 0.0, 1.0)
	return 1.4 * (1.0 - pow(1.0 - k, 3.0))


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	for c in [INK, PINK]:
		var p := Polygon2D.new()
		p.color = c
		add_child(p)
		_bars.append(p)
	_layout()


func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	var skew := vs.y * 0.35
	for i in _bars.size():
		var x := bar_x(_t, 0.0 if i == 1 else 0.08) * (vs.x + skew)
		# The pink bar leads (in front) as a thin slash; the ink panel behind it covers the screen.
		var w := vs.x + skew if i == 0 else vs.x * 0.06
		var x0 := x - (0.0 if i == 0 else vs.x * 0.02)
		_bars[i].polygon = PackedVector2Array([
			Vector2(x0 - skew, 0), Vector2(x0 + w, 0), Vector2(x0 + w - skew, vs.y), Vector2(x0 - skew * 2.0, vs.y)])
		_bars[i].position = Vector2(-skew * 0.0, 0)


func _process(delta: float) -> void:
	_t += minf(delta / maxf(Engine.time_scale, 0.05), 0.05)  # real time; one long first frame never skips it
	_layout()
	if _t >= TIME_S:
		queue_free()

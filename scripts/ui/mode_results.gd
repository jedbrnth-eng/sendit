# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name ModeResults extends Control
## The results card's two side columns (added under ResultsScreen by main.gd, so it hides with the
## card during the replay): left, the three contracts with what this run added (bars fill in,
## finished ones stamp DONE and pay); right, the mode block (mode, its best, the daily's ranked
## status, Time Attack gates / Police Escape waves) and achievements unlocked this run.

const DISPLAY := "res://assets/fonts/RussoOne-Regular.ttf"
const BODY := "res://assets/fonts/ChakraPetch-Bold.ttf"
const SEMI := "res://assets/fonts/ChakraPetch-SemiBold.ttf"
const GOLD := Color(1.0, 0.82, 0.35)
const LIME := Color(0.55, 1.0, 0.2)
const COL_W := 520.0
const EDGE := 44.0           # gap from the (safe) screen edge to each column

var settled := {}            # Career.settle() result
var extra := {}              # ModeRunner.extra_stats()
var profile: Profile
var assisted := false
var _display: Font
var _body: Font
var _semi: Font
var _safe := Rect2(0, 0, 1920, 1080)   # the viewport's safe area: columns hug its edges


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_display = load(DISPLAY)
	_body = load(BODY)
	_semi = load(SEMI)
	if get_viewport():
		_safe = MobileSafeArea.rect(get_viewport())
	_build_contracts()
	_build_mode()
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_interval(0.9)
	tw.tween_property(self, "modulate:a", 1.0, 0.3)


func _build_contracts() -> void:
	var x := column_x(_safe, false)
	var cap := _label(_body, 22, Color(1, 1, 1, 0.6))
	cap.text = "CONTRACTS"
	_place(cap, x, 120, COL_W, 30)
	var y := 158.0
	var i := 0
	for row in settled.get("contracts", []):
		var r := ContractRow.make(row.c, row.after, bool(row.done), _body, _semi, COL_W)
		_place(r, x, y, COL_W, 90)
		add_child(r)
		r.animate(1.3 + 0.25 * i)
		y += 96.0
		i += 1
	var fresh: Array = settled.get("new_contracts", [])
	if not fresh.is_empty():
		var nl := _label(_semi, 19, Color(1, 1, 1, 0.6))
		var names := []
		for c in fresh:
			names.append(String(c.text))
		nl.text = "NEW: " + "  ·  ".join(names)
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD
		_place(nl, x, y + 4, COL_W, 54)


func _build_mode() -> void:
	var x := column_x(_safe, true)
	var mode := String(settled.get("mode", extra.get("mode", GameModes.DEFAULT)))
	var d := GameModes.def(mode)
	var col: Color = d.color
	var chip := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.skew = Vector2(0.25, 0)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	chip.add_theme_stylebox_override("panel", sb)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(chip, x, 118, 0, 36)
	add_child(chip)
	var cl := Label.new()
	cl.add_theme_font_override("font", _display)
	cl.add_theme_font_size_override("font_size", 22)
	cl.add_theme_color_override("font_color", Color(0.03, 0.02, 0.07))
	cl.text = String(d.name)
	chip.add_child(cl)
	var lines := mode_lines(mode, settled, extra)
	var y := 166.0
	for ln in lines:
		var l := _label(_body if ln[1] else _semi, 26 if ln[1] else 22, col if ln[1] else Color(1, 1, 1, 0.82))
		l.text = String(ln[0])
		_place(l, x, y, COL_W, 34)
		y += 34.0 if ln[1] else 30.0
	y += 14.0
	var got: Array = settled.get("achievements", [])
	var cap := _label(_body, 22, Color(1, 1, 1, 0.6))
	cap.text = "ACHIEVEMENT UNLOCKED" if got.size() == 1 else ("%d ACHIEVEMENTS UNLOCKED" % got.size() if got.size() > 1 else "NEXT ACHIEVEMENT")
	_place(cap, x, y, COL_W, 30)
	y += 36.0
	var show: Array = []
	for id in got.slice(0, 3):
		show.append([Achievements.get_def(id), true])
	if show.is_empty() and profile:
		var nx := Achievements.next_up(profile.career.totals, profile.career.achievements)
		if not nx.is_empty():
			show.append([nx, false])
	for s in show:
		var a: Array = s[0]
		var on: bool = s[1]
		var medal := Control.new()
		medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(medal, x, y, 64, 64)
		medal.draw.connect(func(): ModeBadges.draw_medal(medal, Rect2(Vector2.ZERO, Vector2(64, 64)), String(a[3]), int(a[6]), on))
		add_child(medal)
		var n := _label(_display, 24, ModeBadges.TIER_COLORS[int(a[6])] if on else Color.WHITE)
		n.text = String(a[1])
		_place(n, x + 78, y + 2, COL_W - 78, 32)
		var dl := _label(_semi, 20, Color(1, 1, 1, 0.7))
		# Long descriptions used to run off the right screen edge: the reward goes on the name row
		# (right-aligned) and the description trims with an ellipsis inside the column.
		dl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		dl.clip_text = true
		if on:
			dl.text = String(a[2])
			var rw := _label(_semi, 20, GOLD)
			rw.text = "+%d XP  +%d CR" % [Achievements.xp_for(a[0]), Achievements.credits_for(a[0])]
			rw.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_place(rw, x + 78, y + 6, COL_W - 78, 28)
		else:
			dl.text = "%s   ·   %d%%" % [String(a[2]), int(round(Achievements.fraction(a, profile.career.totals) * 100.0))]
		_place(dl, x + 78, y + 34, COL_W - 78, 28)
		if on:
			medal.pivot_offset = Vector2(32, 32)
			medal.scale = Vector2.ONE * 0.2
			var tw := create_tween()
			tw.tween_interval(1.6)
			tw.tween_property(medal, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		y += 74.0
	if profile:
		var tot := _label(_body, 20, Color(1, 1, 1, 0.5))
		tot.text = "CAREER  %d / %d" % [(profile.career.achievements as Dictionary).size(), Achievements.count()]
		_place(tot, x, y + 4, COL_W, 28)


## The mode block's lines: [text, is_headline]. Pure enough to test.
static func mode_lines(mode: String, s: Dictionary, ex: Dictionary) -> Array:
	var out := []
	if bool(s.get("new_mode_best", false)) and int(s.get("prev_mode_best", 0)) > 0:
		out.append(["NEW MODE BEST!", true])
	out.append(["MODE BEST  %s" % Hud._fmt(int(s.get("mode_best", 0))), false])
	match mode:
		"time":
			out.append(["GATES PASSED  %d" % int(ex.get("gates", 0)), true])
		"police":
			var waves := int(ex.get("waves", 0))
			if bool(ex.get("survived", false)):
				out.append(["SURVIVED  ·  %d WAVE%s CLEARED" % [waves, "" if waves == 1 else "S"], true])
			else:
				out.append(["%d WAVE%s CLEARED" % [waves, "" if waves == 1 else "S"], true])
		"zen":
			out.append(["NO COPS  ·  NO LIMITS", false])
		"daily":
			var dd: Dictionary = s.get("daily", {})
			if bool(ex.get("assisted", false)):
				out.append(["AUTOPILOT PREVIEW  ·  NOT RANKED", true])
			elif bool(dd.get("ranked", false)):
				out.append(["RANKED RUN  ·  %s" % String(dd.get("key", "")), true])
				out.append(["DAILY BEST  %s%s" % [Hud._fmt(int(dd.get("best", 0))), "  ·  NEW!" if bool(dd.get("new_best", false)) else ""], false])
			else:
				out.append(["PRACTICE RUN  ·  RANKED RUN USED", true])
				var today := int(dd.get("today", -1))
				if today >= 0:
					out.append(["TODAY'S RANKED SCORE  %s" % Hud._fmt(today), false])
			var streak := int(dd.get("streak", 0))
			if streak > 0:
				out.append(["STREAK  %d DAY%s" % [streak, "" if streak == 1 else "S"], false])
	return out


## Left edge of the contracts (left) or mode (right) column, in viewport units (pure): inside the
## safe area and against its edge, so a 19.5:9 phone keeps the columns out of the notch and clear
## of the centred score instead of where a 1920-wide screen would put them.
static func column_x(safe: Rect2, right: bool) -> float:
	return safe.end.x - EDGE - COL_W if right else safe.position.x + EDGE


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

# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name TitleScreen extends CanvasLayer
## Attract-mode overlay: the autopilot weaves traffic behind a SEND IT wordmark, personal
## bests, and a blinking "press any key / A" prompt. main.gd starts the run on input.

const DISPLAY := "res://assets/fonts/RussoOne-Regular.ttf"
const BODY := "res://assets/fonts/ChakraPetch-Bold.ttf"
const SEMI := "res://assets/fonts/ChakraPetch-SemiBold.ttf"
const GOLD := Color(1.0, 0.82, 0.35)
const PINK := Color(1.0, 0.24, 0.52)

var best: BestStore
var _prompt: Control
var _logo: Logo
var _t := 0.0
var _notice: Label
var _notice_t := 0.0


func _ready() -> void:
	layer = 5
	var display: Font = load(DISPLAY)
	var body: Font = load(BODY)
	var semi: Font = load(SEMI)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Left-to-right darkening so the wordmark reads over the city, plus a floor fade.
	root.add_child(_gradient(Vector2(0, 0), Vector2(1, 0), Color(0.01, 0.0, 0.04, 0.82), Color(0.01, 0.0, 0.04, 0.0), Control.PRESET_LEFT_WIDE, 1250))
	root.add_child(_gradient(Vector2(0, 1), Vector2(0, 0), Color(0, 0, 0, 0.7), Color(0, 0, 0, 0), Control.PRESET_BOTTOM_WIDE, 300))

	_logo = Logo.new()
	_logo.font_size = 230
	_place(_logo, Control.PRESET_TOP_LEFT, 110, 170, 1300, 320)
	root.add_child(_logo)
	_logo.modulate.a = 0.0  # the entrance (_enter) fades and slides it in

	var blurb := _label(root, semi, 28, Color(1, 1, 1, 0.8))
	blurb.text = "Three minutes of night highway. Thread traffic at speed,\nchain the gaps, and bank the combo before you wreck."
	_place(blurb, Control.PRESET_TOP_LEFT, 152, 515, 1000, 90)

	# Personal best block.
	var cap := _label(root, body, 22, Color(1, 1, 1, 0.55))
	cap.text = "PERSONAL BEST"
	_place(cap, Control.PRESET_TOP_LEFT, 152, 640, 500, 30)
	var score := _label(root, display, 72, GOLD)
	score.text = Hud._fmt(best.best_score) if best and best.best_score > 0 else "NO RUNS YET"
	_place(score, Control.PRESET_TOP_LEFT, 148, 664, 700, 90)
	var rec := _label(root, body, 24, Color(1, 1, 1, 0.75))
	if best and best.best_score > 0:
		rec.text = "BEST COMBO  %s      TOP SPEED  %d KM/H" % [Hud._fmt(best.best_combo), best.best_kmh]
	else:
		score.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
		rec.text = "SET THE BAR."
	_place(rec, Control.PRESET_TOP_LEFT, 152, 756, 900, 34)

	# Prompt: "PRESS ANY KEY" + an A-button glyph built from a round panel.
	_prompt = HBoxContainer.new()
	_prompt.add_theme_constant_override("separation", 18)
	_place(_prompt, Control.PRESET_TOP_LEFT, 152, 850, 900, 64)
	root.add_child(_prompt)
	var p1 := _label(_prompt, display, 44, Color.WHITE)
	p1.text = "PRESS ANY KEY"
	var p2 := _label(_prompt, body, 30, Color(1, 1, 1, 0.6))
	p2.text = "OR"
	var a := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.2, 0.75, 0.35)
	sb.set_corner_radius_all(30)
	sb.content_margin_left = 17
	sb.content_margin_right = 17
	a.add_theme_stylebox_override("panel", sb)
	a.custom_minimum_size = Vector2(56, 56)
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_prompt.add_child(a)
	var al := _label(a, display, 32, Color.WHITE)
	al.text = "A"
	al.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	al.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for c in _prompt.get_children():
		if c is Label:
			(c as Label).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			(c as Label).size_flags_vertical = Control.SIZE_FILL

	# Multiplayer: F / pad X opens PLAY WITH FRIENDS (main.gd); touch has a button for it.
	var friends := HBoxContainer.new()
	friends.add_theme_constant_override("separation", 14)
	_place(friends, Control.PRESET_TOP_LEFT, 152, 924, 900, 44)
	root.add_child(friends)
	for k in ["F", "X"]:
		var kp := PanelContainer.new()
		var ksb := StyleBoxFlat.new()
		ksb.bg_color = Color(0.3, 0.88, 1.0) if k == "F" else Color(0.25, 0.45, 1.0)
		ksb.set_corner_radius_all(6 if k == "F" else 20)
		ksb.content_margin_left = 12
		ksb.content_margin_right = 12
		kp.add_theme_stylebox_override("panel", ksb)
		kp.custom_minimum_size = Vector2(40, 40)
		kp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		friends.add_child(kp)
		var kl := _label(kp, display, 24, Color(0.03, 0.02, 0.07) if k == "F" else Color.WHITE)
		kl.text = k
		kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var fl := _label(friends, display, 32, Color(0.3, 0.88, 1.0))
	fl.text = "PLAY WITH FRIENDS"
	fl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fl.size_flags_vertical = Control.SIZE_FILL
	var fs := _label(friends, body, 22, Color(1, 1, 1, 0.55))
	fs.text = "ONLINE  ·  UP TO 8"
	fs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fs.size_flags_vertical = Control.SIZE_FILL

	if TouchControls.wanted():
		p1.text = "TAP TO START"
		p2.visible = false
		a.visible = false
		friends.visible = false  # the PLAY WITH FRIENDS button sits top right (TouchLayout)

	_build_progress(root, display, body, semi)
	_build_notice(root, semi)

	var keys := _label(root, body, 22, Color(1, 1, 1, 0.6))
	keys.text = "W/S  THROTTLE · BRAKE      A/D  STEER      C  CAMERA      R  RESTART      F11  FULLSCREEN      ESC  SETTINGS · QUIT"
	if TouchControls.wanted():
		keys.text = "LEFT THUMB  STEER      RIGHT THUMB  GAS · BRAKE      II  PAUSE"
	_place(keys, Control.PRESET_BOTTOM_LEFT, 152, -84, 1300, 34)
	var ver := _label(root, body, 22, Color(PINK, 0.9))
	ver.text = AppInfo.version_label()
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(ver, Control.PRESET_BOTTOM_RIGHT, -364, -84, 300, 34)

	var credit := _label(root, semi, 16, Color(1, 1, 1, 0.55))
	credit.text = "   \u00b7   ".join(AppInfo.attribution_lines()) + "   \u00b7   More in CREDITS.md"
	_place(credit, Control.PRESET_BOTTOM_LEFT, 152, -44, 1600, 24)
	_enter.call_deferred(root)


## Game feel: the title builds itself in. Left column slides in from the left, the progress column
## from the right, staggered top to bottom; the logo lands with a skewed overshoot. Visual only.
func _enter(root: Control) -> void:
	var items: Array[Control] = []
	for c in root.get_children():
		if c is Control and not (c is TextureRect):
			items.append(c)
	items.sort_custom(func(a: Control, b: Control): return a.global_position.y < b.global_position.y)
	for i in items.size():
		var c := items[i]
		var from_right := c.global_position.x > root.size.x * 0.5
		var target := c.position
		var keep_a := c.modulate.a if c != _logo else 1.0
		c.modulate.a = 0.0
		c.position = target + Vector2(90.0 if from_right else -90.0, 0)
		var tw := c.create_tween().set_parallel()
		var delay := 0.12 + i * 0.035 + (0.1 if from_right else 0.0)
		tw.tween_property(c, "position", target, 0.55).set_delay(delay).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "modulate:a", keep_a, 0.3).set_delay(delay)
	_logo.pivot_offset = Vector2(0, _logo.size.y * 0.5)
	_logo.scale = Vector2(1.25, 1.0)
	_logo.create_tween().tween_property(_logo, "scale", Vector2.ONE, 0.6).set_delay(0.12) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Right column: level, XP bar, credits, the next unlock teaser and this session's three run goals.
func _build_progress(root: Control, display: Font, body: Font, semi: Font) -> void:
	var prof := ProfileStore.get_current()
	prof.ensure_goals()
	root.add_child(_gradient(Vector2(1, 0), Vector2(0, 0), Color(0.01, 0.0, 0.04, 0.78), Color(0.01, 0.0, 0.04, 0.0), Control.PRESET_RIGHT_WIDE, 820))
	var x := -700.0
	var p := XpCurve.progress(prof.xp)
	var lvl := _label(root, display, 64, Color.WHITE)
	lvl.text = "LVL %d" % p.level
	_place(lvl, Control.PRESET_TOP_RIGHT, x, 150, 300, 80)
	var cr := _label(root, display, 40, GOLD)
	cr.text = "%s CR" % Hud._fmt(prof.credits)
	cr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(cr, Control.PRESET_TOP_RIGHT, x + 300, 166, 300, 56)
	var back := ColorRect.new()
	back.color = Color(1, 1, 1, 0.12)
	_place(back, Control.PRESET_TOP_RIGHT, x, 240, 600, 16)
	root.add_child(back)
	var fill := ColorRect.new()
	fill.color = Color(0.55, 1.0, 0.2)
	_place(fill, Control.PRESET_TOP_RIGHT, x, 240, 600.0 * float(p.fraction), 16)
	root.add_child(fill)
	var xpl := _label(root, body, 20, Color(1, 1, 1, 0.6))
	xpl.text = "MAX LEVEL" if p.level >= XpCurve.MAX_LEVEL else "%s / %s XP" % [Hud._fmt(p.into), Hud._fmt(p.need)]
	_place(xpl, Control.PRESET_TOP_RIGHT, x, 262, 600, 28)
	var nu := prof.next_unlock()
	if not nu.is_empty():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_place(row, Control.PRESET_TOP_RIGHT, x, 300, 640, 40)
		root.add_child(row)
		var sw := ColorRect.new()
		sw.custom_minimum_size = Vector2(22, 22)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sw.color = GarageSwatch.color_of(nu.item)
		row.add_child(sw)
		var t := _label(row, body, 24, Color(PINK, 1.0))
		t.text = "NEXT UNLOCK  %s %s  IN %s XP" % [String(UnlockCatalog.SLOT_NAMES[nu.item.slot]), String(nu.item.name).to_upper(), Hud._fmt(nu.xp_left)]
	var gh := _label(root, body, 22, Color(1, 1, 1, 0.55))
	gh.text = "RUN GOALS"
	_place(gh, Control.PRESET_TOP_RIGHT, x, 380, 600, 30)
	var y := 414.0
	for g in prof.goals:
		var gl := _label(root, semi, 26, Color.WHITE)
		gl.text = "◆  " + String(g.text)
		_place(gl, Control.PRESET_TOP_RIGHT, x, y, 640, 34)
		var rw := _label(root, body, 20, GOLD)
		rw.text = "+%d XP   +%d CR" % [int(g.xp), int(g.credits)]
		_place(rw, Control.PRESET_TOP_RIGHT, x + 36, y + 34, 600, 26)
		y += 72.0
	if not prof.crates.is_empty():  # level-up crates waiting: C / pad Y opens them (main.gd)
		var badge := CrateBadge.make(prof.crates.size(), display, body, TouchControls.wanted())
		badge.alignment = BoxContainer.ALIGNMENT_BEGIN
		_place(badge, Control.PRESET_TOP_RIGHT, x, y + 14, 640, 60)
		root.add_child(badge)


## A save that could not be read (ProfileStore moved it aside): say so once, quietly, top centre.
func _build_notice(root: Control, semi: Font) -> void:
	var backup := ProfileStore.take_recovery_note()
	if backup == "":
		return
	_notice = _label(root, semi, 22, Color(1, 1, 1, 0.92))
	_notice.text = recovery_message(backup)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.02, 0.07, 0.88)
	sb.border_color = Color(PINK, 0.8)
	sb.border_width_left = 4
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	_notice.add_theme_stylebox_override("normal", sb)
	_place(_notice, Control.PRESET_CENTER_TOP, -560, 40, 1120, 76)
	_notice_t = 9.0
	print("PROFILE_RECOVERY ", backup)


static func recovery_message(backup: String) -> String:
	var where := ProjectSettings.globalize_path(backup) if backup.begins_with("user://") else backup
	return "Your save could not be read, so a fresh profile was started.\nThe old file was kept: %s" % where


func notice_text() -> String:
	return _notice.text if _notice else ""


func _process(delta: float) -> void:
	_t += delta
	if _notice:
		_notice_t -= delta
		_notice.modulate.a = clampf(_notice_t / 1.0, 0.0, 1.0)
	_prompt.modulate.a = 0.55 + 0.45 * (0.5 + 0.5 * sin(_t * 4.0))


func _gradient(from: Vector2, to: Vector2, a: Color, b: Color, preset: int, extent: float) -> TextureRect:
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, a)
	g.gradient.set_color(1, b)
	g.fill_from = from
	g.fill_to = to
	var r := TextureRect.new()
	r.texture = g
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(preset)
	if preset == Control.PRESET_LEFT_WIDE:
		r.offset_right = extent
	elif preset == Control.PRESET_RIGHT_WIDE:
		r.offset_left = -extent
	else:
		r.offset_top = -extent
	return r


func _place(c: Control, preset: int, x: float, y: float, w: float, h: float) -> void:
	c.set_anchors_preset(preset)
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

# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name MpHud extends CanvasLayer
## The multiplayer layer over the normal HUD (MpRace fills it): your place ("P2 / 4") with the gap
## to the rival ahead and behind, a live board of every racer in their grid colour, the rival ticker
## ("SNIPZ TOOK THE LEAD"), stingers (lead change, ELIMINATED, FINAL 10), the knockout cut clock,
## the drag progress bar, the grid/spectate banner, quick emotes, and the pause overlay that says
## the race keeps running. Layout keeps clear of Hud (score top left, combo top centre, clock top
## right, speedo bottom right) and the pursuit panel (bottom centre).

signal emote_pressed(index: int)
signal spectate_step(dir: int)
signal resume_pressed
signal leave_pressed

const DISPLAY := "res://assets/fonts/RussoOne-Regular.ttf"
const BODY := "res://assets/fonts/ChakraPetch-Bold.ttf"
const SEMI := "res://assets/fonts/ChakraPetch-SemiBold.ttf"
const GOLD := Color(1.0, 0.82, 0.35)
const PINK := Color(1.0, 0.24, 0.52)
const CYAN := Color(0.3, 0.88, 1.0)
const RED := Color(1.0, 0.22, 0.28)
const LIME := Color(0.55, 1.0, 0.2)
const INK := Color(0.03, 0.02, 0.07)
const BOARD_W := 330.0
const ROW_H := 38.0

var touch := false
var _display: Font
var _body: Font
var _semi: Font
var _root: Control
var _place_l: Label
var _of_l: Label
var _ahead_l: Label
var _behind_l: Label
var _board: VBoxContainer
var _ticker: VBoxContainer
var _stinger: Control
var _stinger_big: Label
var _stinger_sub: Label
var _cut_l: Label
var _drag_bar: Control
var _drag_fill: ColorRect
var _drag_l: Label
var _banner: Label
var _edge: ColorRect
var _pause: Control
var _pause_buttons: Array[Button] = []
var _spec_row: Control
var _t := 0.0
var _pulse := false
var _last_place := 0


func _ready() -> void:
	layer = 4
	_display = load(DISPLAY)
	_body = load(BODY)
	_semi = load(SEMI)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	# Final-seconds pulse: a red edge that breathes (under everything else).
	_edge = ColorRect.new()
	_edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = "shader_type canvas_item; uniform float k = 0.0; void fragment(){ vec2 d = abs(UV - 0.5) * 2.0; float e = smoothstep(0.72, 1.0, max(d.x, d.y)); COLOR = vec4(1.0, 0.13, 0.2, e * k); }"
	var sm := ShaderMaterial.new()
	sm.shader = sh
	_edge.material = sm
	_root.add_child(_edge)

	# Place block, left, under the banked score.
	var chip := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(INK, 0.72)
	sb.border_color = Color(GOLD, 0.9)
	sb.border_width_left = 6
	sb.set_corner_radius_all(4)
	chip.add_theme_stylebox_override("panel", sb)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(chip, Control.PRESET_TOP_LEFT, 56, 184, 360, 178)
	_root.add_child(chip)
	_place_l = _label(_root, _display, 96, Color.WHITE)
	_place(_place_l, Control.PRESET_TOP_LEFT, 80, 172, 220, 120)
	_place_l.text = "P-"
	_place_l.pivot_offset = Vector2(60, 60)
	_of_l = _label(_root, _display, 36, Color(1, 1, 1, 0.55))
	_place(_of_l, Control.PRESET_TOP_LEFT, 236, 222, 140, 50)
	_of_l.text = "/ -"
	_ahead_l = _label(_root, _body, 24, Color(1, 1, 1, 0.9))
	_place(_ahead_l, Control.PRESET_TOP_LEFT, 82, 286, 330, 32)
	_behind_l = _label(_root, _body, 24, Color(1, 1, 1, 0.6))
	_place(_behind_l, Control.PRESET_TOP_LEFT, 82, 318, 330, 32)
	_cut_l = _label(_root, _display, 34, Color.WHITE)
	_place(_cut_l, Control.PRESET_TOP_LEFT, 64, 372, 520, 46)
	_cut_l.visible = false

	# Ticker, left, under the place block.
	_ticker = VBoxContainer.new()
	_ticker.add_theme_constant_override("separation", 2)
	_ticker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_ticker, Control.PRESET_TOP_LEFT, 64, 424, 620, 170)
	_root.add_child(_ticker)

	# Live board, right, under the clock.
	var by := 96.0 if touch else 0.0  # touch: clear of the pause button in the top-right corner
	var cap := _label(_root, _body, 20, Color(1, 1, 1, 0.55))
	cap.text = "LIVE"
	_place(cap, Control.PRESET_TOP_RIGHT, -64 - BOARD_W, 182 + by, BOARD_W, 26)
	_board = VBoxContainer.new()
	_board.add_theme_constant_override("separation", 4)
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_board, Control.PRESET_TOP_RIGHT, -64 - BOARD_W, 210 + by, BOARD_W, 8 * (ROW_H + 4))
	_root.add_child(_board)

	# Drag progress, top centre under the combo meter.
	_drag_bar = Control.new()
	_drag_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_drag_bar, Control.PRESET_CENTER_TOP, -360, 196, 720, 40)
	_root.add_child(_drag_bar)
	var back := ColorRect.new()
	back.color = Color(1, 1, 1, 0.14)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(back, Control.PRESET_TOP_LEFT, 0, 26, 720, 10)
	_drag_bar.add_child(back)
	_drag_fill = ColorRect.new()
	_drag_fill.color = CYAN
	_drag_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_drag_fill, Control.PRESET_TOP_LEFT, 0, 26, 0, 10)
	_drag_bar.add_child(_drag_fill)
	_drag_l = _label(_drag_bar, _body, 22, Color(1, 1, 1, 0.8))
	_place(_drag_l, Control.PRESET_TOP_LEFT, 0, -4, 720, 28)
	_drag_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_drag_bar.visible = false

	# Banner (grid / waiting / spectating), bottom centre above the pursuit panel.
	_banner = _label(_root, _display, 34, Color.WHITE)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_banner, Control.PRESET_CENTER_BOTTOM, -700, -250, 1400, 50)
	_banner.visible = false

	# Stinger: a skewed band across the middle.
	_stinger = Control.new()
	_stinger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_stinger, Control.PRESET_CENTER, -960, -120, 1920, 170)
	_stinger.pivot_offset = Vector2(960, 85)
	_root.add_child(_stinger)
	_stinger.draw.connect(_draw_stinger)
	_stinger_big = _label(_stinger, _display, 92, Color.WHITE)
	_stinger_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_stinger_big, Control.PRESET_TOP_LEFT, 0, 4, 1920, 110)
	_stinger_sub = _label(_stinger, _body, 30, Color(1, 1, 1, 0.9))
	_stinger_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_stinger_sub, Control.PRESET_TOP_LEFT, 0, 112, 1920, 40)
	_stinger.visible = false

	if touch:
		_touch_buttons()
	_build_pause()


# --- filled by MpRace ---------------------------------------------------------------------------

## rows: [{id, name, slot, value (text), me (bool), out (bool), done (bool)}], in place order.
func set_board(rows: Array) -> void:
	while _board.get_child_count() < rows.size():
		_board.add_child(_board_row())
	for i in _board.get_child_count():
		var row := _board.get_child(i) as Control
		row.visible = i < rows.size()
		if i >= rows.size():
			continue
		var r: Dictionary = rows[i]
		var col := NetRoom.slot_color(int(r.slot))
		var bg := row.get_child(0) as ColorRect
		bg.color = Color(col, 0.28) if bool(r.me) else Color(INK, 0.62)
		(row.get_child(1) as ColorRect).color = col
		var pl := row.get_child(2) as Label
		pl.text = str(i + 1)
		var nm := row.get_child(3) as Label
		nm.text = String(r.name)
		nm.add_theme_color_override("font_color", Color(1, 1, 1, 0.4) if bool(r.out) else Color.WHITE)
		var v := row.get_child(4) as Label
		v.text = "OUT" if bool(r.out) else String(r.value)
		v.add_theme_color_override("font_color", RED if bool(r.out) else (GOLD if i == 0 else Color(1, 1, 1, 0.85)))


func _board_row() -> Control:
	var row := Control.new()
	row.custom_minimum_size = Vector2(BOARD_W, ROW_H)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bg)
	var chip := ColorRect.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(chip, Control.PRESET_TOP_LEFT, 0, 0, 6, ROW_H)
	row.add_child(chip)
	var pl := _label(row, _display, 24, Color(1, 1, 1, 0.75))
	_place(pl, Control.PRESET_TOP_LEFT, 16, 2, 34, ROW_H)
	var nm := _label(row, _body, 22, Color.WHITE)
	nm.clip_text = true
	_place(nm, Control.PRESET_TOP_LEFT, 52, 4, 160, ROW_H)
	var v := _label(row, _display, 22, Color.WHITE)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(v, Control.PRESET_TOP_LEFT, 196, 4, BOARD_W - 208, ROW_H)
	return row


func set_position(place: int, n: int, ahead: String, behind: String) -> void:
	if place != _last_place and _last_place != 0:
		_place_l.scale = Vector2.ONE * (1.35 if place < _last_place else 0.85)
		create_tween().tween_property(_place_l, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_last_place = place
	_place_l.text = "P%d" % place if place > 0 else "P-"
	_place_l.add_theme_color_override("font_color", GOLD if place == 1 else Color.WHITE)
	_of_l.text = "/ %d" % n
	_ahead_l.text = ahead
	_behind_l.text = behind


func ticker(text: String, color := Color.WHITE) -> void:
	var l := _label(_ticker, _semi, 26, color)
	l.text = text
	_ticker.move_child(l, 0)
	l.modulate.a = 0.0
	var tw := l.create_tween()
	tw.tween_property(l, "modulate:a", 1.0, 0.15)
	tw.tween_interval(4.5)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)
	while _ticker.get_child_count() > 5:
		var old := _ticker.get_child(_ticker.get_child_count() - 1)
		_ticker.remove_child(old)
		old.queue_free()


var _sting_col := GOLD


func stinger(big: String, sub: String, color: Color, hold := 1.3) -> void:
	_sting_col = color
	_stinger_big.text = big
	_stinger_sub.text = sub
	_stinger.visible = true
	_stinger.modulate.a = 1.0
	_stinger.scale = Vector2(1.0, 0.1)
	_stinger.queue_redraw()
	var tw := _stinger.create_tween()
	tw.tween_property(_stinger, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(_stinger, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func(): _stinger.visible = false)


func _draw_stinger() -> void:
	var w := 1920.0
	var h := 160.0
	var poly := PackedVector2Array([Vector2(120, 0), Vector2(w, 0), Vector2(w - 120, h), Vector2(0, h)])
	_stinger.draw_colored_polygon(poly, Color(INK, 0.86))
	_stinger.draw_colored_polygon(PackedVector2Array([Vector2(120, 0), Vector2(w, 0), Vector2(w - 4, 8), Vector2(116, 8)]), _sting_col)
	_stinger.draw_colored_polygon(PackedVector2Array([Vector2(4, h - 8), Vector2(w - 116, h - 8), Vector2(w - 120, h), Vector2(0, h)]), _sting_col)


## Knockout: seconds to the next cut; danger = you'd be the one cut right now.
func set_cut(seconds: float, danger: bool) -> void:
	_cut_l.visible = seconds >= 0.0
	if seconds < 0.0:
		return
	_cut_l.text = ("ON THE CUT · BANK IT  %d" if danger else "NEXT CUT  %d") % int(ceil(seconds))
	var hot := danger and seconds <= 10.0
	_cut_l.add_theme_color_override("font_color", RED if danger else Color(1, 1, 1, 0.85))
	_cut_l.scale = Vector2.ONE * (1.0 + 0.06 * absf(sin(_t * PI * 2.0)) if hot else 1.0)


func set_drag(done_m: float, target_m: float) -> void:
	_drag_bar.visible = target_m > 0.0
	var f := clampf(done_m / maxf(target_m, 1.0), 0.0, 1.0)
	_drag_fill.offset_right = 720.0 * f
	_drag_l.text = "%.2f / %.1f KM" % [done_m / 1000.0, target_m / 1000.0]


func set_banner(text: String, color := Color.WHITE) -> void:
	_banner.visible = text != ""
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)


func set_spectating(on: bool) -> void:
	if _spec_row:
		_spec_row.visible = on


func final_pulse(on: bool) -> void:
	_pulse = on


func _process(delta: float) -> void:
	_t += delta
	var k := (0.22 + 0.28 * absf(sin(_t * PI))) if _pulse else 0.0
	(_edge.material as ShaderMaterial).set_shader_parameter("k", k)


# --- emotes (touch), spectate (touch), pause overlay ------------------------------------------------

func _touch_buttons() -> void:
	# 2x2 on the left under the ticker, above the steering pads (clear of the combo pop-ups,
	# the live board, the pause button and the speedo).
	var row := GridContainer.new()
	row.columns = 2
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 12)
	_place(row, Control.PRESET_TOP_LEFT, 64, 596, 372, 188)
	_root.add_child(row)
	for i in NetProtocol.EMOTES.size():
		var b := SettingsMenu.make_button(row, _display)
		b.text = NetProtocol.EMOTES[i]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(180, TouchLayout.MIN_PAD)
		b.add_theme_font_size_override("font_size", 24)
		var idx := i
		b.pressed.connect(func(): emote_pressed.emit(idx))
	_spec_row = HBoxContainer.new()
	_spec_row.add_theme_constant_override("separation", 900)
	_place(_spec_row, Control.PRESET_CENTER_BOTTOM, -560, -330, 1120, TouchLayout.MIN_PAD)
	_root.add_child(_spec_row)
	for d in [-1, 1]:
		var b := SettingsMenu.make_button(_spec_row, _body)
		b.text = "◀" if d < 0 else "▶"
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(110, TouchLayout.MIN_PAD)
		var dir: int = d
		b.pressed.connect(func(): spectate_step.emit(dir))
	_spec_row.visible = false


func _build_pause() -> void:
	_pause = Control.new()
	_pause.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.visible = false
	add_child(_pause)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.0, 0.04, 0.5)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause.add_child(dim)
	var head := _label(_pause, _display, 64, Color.WHITE)
	head.text = "RACE STILL RUNNING"
	_place(head, Control.PRESET_CENTER_LEFT, 152, -200, 1200, 80)
	var sub := _label(_pause, _semi, 28, Color(1, 1, 1, 0.75))
	sub.text = "Online races don't pause. Your rivals are still driving."
	_place(sub, Control.PRESET_CENTER_LEFT, 156, -116, 1200, 40)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	_place(col, Control.PRESET_CENTER_LEFT, 152, -40, 520, 200)
	_pause.add_child(col)
	for it in [["BACK TO THE RACE", resume_pressed], ["LEAVE THE ROOM", leave_pressed]]:
		var b := SettingsMenu.make_button(col, _display)
		b.text = String(it[0])
		b.custom_minimum_size = Vector2(480, TouchLayout.MIN_PAD if touch else 64)
		var sig: Signal = it[1]
		b.pressed.connect(func(): sig.emit())
		_pause_buttons.append(b)


func pause_open() -> bool:
	return _pause.visible


func show_pause(on: bool) -> void:
	_pause.visible = on
	if on:
		UiSfx.play("ui_open")
		_pause_buttons[0].grab_focus()
	else:
		UiSfx.play("ui_close")
		for b in _pause_buttons:
			b.release_focus()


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

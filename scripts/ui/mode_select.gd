# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name ModeSelect extends CanvasLayer
## Mode select, between the title and the garage: five cards (Endless, Police Escape, Time Attack,
## Zen Cruise, Daily Challenge) over the attract run, with your best per mode and today's daily
## status; underneath, the three active contracts with progress, and the career ladder as a wall
## of medals. Keys: A/D or arrows choose, Enter/Space drive, Esc back. Pad: d-pad/stick, A, B.
## Touch/mouse: tap a card to choose it, tap it again (or DRIVE) to go.
## main.gd opens it as the "modes" screen; `--screen=modes` for proof shots.

signal chosen(mode_id: String)
signal cancelled

const DISPLAY := "res://assets/fonts/RussoOne-Regular.ttf"
const BODY := "res://assets/fonts/ChakraPetch-Bold.ttf"
const SEMI := "res://assets/fonts/ChakraPetch-SemiBold.ttf"
const GOLD := Color(1.0, 0.82, 0.35)
const PINK := Color(1.0, 0.24, 0.52)
const LIME := Color(0.55, 1.0, 0.2)
const INK := Color(0.03, 0.02, 0.07)
const CARD_W := 310.0
const CARD_H := 440.0
const CARD_GAP := 22.0
const CARD_Y := 178.0

var index := 0
var profile: Profile
var endless_best := 0       # main.gd: BestStore's best (the classic mode's record)
var _cards: Array[Control] = []
var _display: Font
var _body: Font
var _semi: Font
var _done := false
var _t := 0.0
var _touch := false


func _ready() -> void:
	layer = 6
	_display = load(DISPLAY)
	_body = load(BODY)
	_semi = load(SEMI)
	_touch = TouchControls.wanted()
	if profile == null:
		profile = ProfileStore.get_current()
	Career.ensure(profile)
	index = maxi(0, GameModes.IDS.find(GameModes.current))
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.0, 0.04, 0.66)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)

	var head := _label(root, _display, 58, Color.WHITE)
	head.text = "CHOOSE YOUR NIGHT"
	_place(head, 141, 62, 1000, 72)
	var lvl := _label(root, _body, 26, Color(1, 1, 1, 0.7))
	lvl.text = "LVL %d   ·   %s CR" % [profile.level(), Hud._fmt(profile.credits)]
	lvl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(lvl, 1179, 86, 600, 36)

	var x0 := (1920.0 - (CARD_W * GameModes.IDS.size() + CARD_GAP * (GameModes.IDS.size() - 1))) * 0.5
	for i in GameModes.IDS.size():
		var card := _card(String(GameModes.IDS[i]), i)
		_place(card, x0 + i * (CARD_W + CARD_GAP), CARD_Y, CARD_W, CARD_H)
		card.pivot_offset = Vector2(CARD_W * 0.5, CARD_H * 0.5)
		root.add_child(card)
		_cards.append(card)
		card.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_interval(0.05 * i)
		tw.tween_property(card, "modulate:a", 1.0, 0.2)

	_build_contracts(root, x0)
	_build_career(root)

	var hint := _label(root, _body, 22, Color(1, 1, 1, 0.6))
	hint.text = "A / D  CHOOSE       ENTER  DRIVE       ESC  BACK       PAD:  ◀ ▶   A DRIVE   B BACK"
	_place(hint, 141, 1012, 1400, 32)
	if _touch:
		hint.visible = false
		_touch_buttons(root)
	_select(index, false)


# --- cards -------------------------------------------------------------------------------------

func _card(id: String, i: int) -> Control:
	var d := GameModes.def(id)
	var col: Color = d.color
	var b := Button.new()  # a Button so a tap or click picks it; keyboard/pad go through _input
	b.focus_mode = Control.FOCUS_NONE
	b.flat = true
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.pressed.connect(func(): _tapped(i))
	var panel := Panel.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.03, 0.1, 0.9)
	sb.border_color = Color(col, 0.0)
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(10)
	sb.shadow_color = Color(col, 0.0)
	sb.shadow_size = 18
	panel.add_theme_stylebox_override("panel", sb)
	panel.name = "Panel"
	b.add_child(panel)
	var band := Control.new()  # colour band with the mode's icon, drawn
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(band, 0, 0, CARD_W, 132)
	band.draw.connect(func():
		var r := Rect2(Vector2(4, 4), Vector2(CARD_W - 8, 128))
		var sbb := StyleBoxFlat.new()
		sbb.bg_color = Color(col, 0.9)
		sbb.corner_radius_top_left = 7
		sbb.corner_radius_top_right = 7
		sbb.draw(band.get_canvas_item(), r)
		# Speed stripes behind the icon (the game's skewed-chip language).
		for k in 4:
			var x := 24.0 + k * 22.0
			band.draw_colored_polygon(PackedVector2Array([Vector2(x, 112), Vector2(x + 12, 112),
				Vector2(x + 44, 22), Vector2(x + 32, 22)]), Color(INK, 0.12))
		ModeBadges.draw_icon(band, Rect2(Vector2(CARD_W - 118, 22), Vector2(88, 88)),
			String(ModeBadges.MODE_ICONS.get(id, "road")), INK))
	b.add_child(band)
	var tag := _label(b, _body, 20, Color(INK, 0.85))
	tag.text = String(d.tag)
	tag.add_theme_constant_override("shadow_outline_size", 0)
	tag.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	_place(tag, 24, 92, 200, 30)
	var title_l := _label(b, _display, 33 if String(d.name).length() <= 12 else 28, Color.WHITE)
	title_l.text = String(d.name)
	_place(title_l, 22, 146, CARD_W - 40, 44)
	var blurb := _label(b, _semi, 21, Color(1, 1, 1, 0.78))
	blurb.text = String(d.blurb)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(blurb, 24, 198, CARD_W - 48, 130)
	var foot := _label(b, _body, 22, col)
	foot.text = footer_text(id, profile, endless_best)
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD
	_place(foot, 24, 344, CARD_W - 44, 80)
	return b


## The card's bottom line: best in that mode, or today's daily status.
static func footer_text(id: String, p: Profile, endless_best := 0) -> String:
	Career.ensure(p)
	if id == "daily":
		var key := DailyChallenge.today_key()
		var st: Dictionary = p.career.daily
		var streak := int(st.get("streak", 0))
		var s := "STREAK %d" % streak if streak > 0 else ""
		if DailyChallenge.attempted(st, key):
			return "TODAY  %s  ·  RANKED RUN USED\n%s" % [Hud._fmt(maxi(0, DailyChallenge.today_score(st, key))), s]
		return "%s  ·  RANKED RUN READY\n%s" % [key, s]
	var best := int((p.career.mode_best as Dictionary).get(id, 0))
	if id == "endless":
		best = maxi(best, endless_best)  # BestStore: endless bests from before modes existed
	return "BEST  %s" % Hud._fmt(best) if best > 0 else "NO RUNS YET"


func _select(i: int, sound := true) -> void:
	index = posmod(i, _cards.size())
	if sound:
		UiSfx.play("ui_move")
	for k in _cards.size():
		var on := k == index
		var c := _cards[k]
		var col: Color = GameModes.def(String(GameModes.IDS[k])).color
		var sb := (c.get_node("Panel") as Panel).get_theme_stylebox("panel") as StyleBoxFlat
		sb.border_color = Color(col, 1.0 if on else 0.0)
		sb.shadow_color = Color(col, 0.45 if on else 0.0)
		var tw := create_tween().set_parallel()
		tw.tween_property(c, "scale", Vector2.ONE * (1.05 if on else 0.96), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "self_modulate", Color(1, 1, 1, 1.0 if on else 0.72), 0.15)


func _tapped(i: int) -> void:
	if _done:
		return
	if i == index:
		_go()
	else:
		_select(i)


func _go() -> void:
	if _done:
		return
	_done = true
	UiSfx.play("ui_confirm")
	var id := String(GameModes.IDS[index])
	GameModes.set_current(id)
	print("MODE_SELECT chosen=%s" % id)
	chosen.emit(id)


func _back() -> void:
	if _done:
		return
	_done = true
	UiSfx.play("ui_back")
	cancelled.emit()


func _process(delta: float) -> void:
	_t += delta
	if _done:
		return
	# Axis-driven moves (keys, stick) edge-detected here, like the garage; buttons come as events.
	if Input.is_action_just_pressed("steer_left"):
		_select(index - 1)
	elif Input.is_action_just_pressed("steer_right"):
		_select(index + 1)


func _unhandled_input(e: InputEvent) -> void:
	if _done:
		return
	var key := e as InputEventKey
	var pad := e as InputEventJoypadButton
	var pressed := (key != null and key.pressed and not key.echo) or (pad != null and pad.pressed)
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if pad and pad.button_index == JOY_BUTTON_DPAD_LEFT:
		_select(index - 1)
	elif pad and pad.button_index == JOY_BUTTON_DPAD_RIGHT:
		_select(index + 1)
	elif (key and key.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]) or (pad and pad.button_index == JOY_BUTTON_A):
		_go()
	elif e.is_action_pressed("pause") or (pad and pad.button_index == JOY_BUTTON_B):
		_back()


# --- contracts + career ------------------------------------------------------------------------

func _build_contracts(root: Control, x0: float) -> void:
	var cap := _label(root, _body, 22, Color(1, 1, 1, 0.55))
	cap.text = "CONTRACTS   ·   CARRY OVER BETWEEN RUNS"
	_place(cap, x0, 652, 840, 30)
	var y := 690.0
	for c in profile.career.contracts:
		var row := ContractRow.make(c, c, false, _body, _semi)
		_place(row, x0, y, 840, 96)
		root.add_child(row)
		y += 102.0


func _build_career(root: Control) -> void:
	var ach: Dictionary = profile.career.achievements
	var x := 1060.0
	var cap := _label(root, _body, 22, Color(1, 1, 1, 0.55))
	cap.text = "CAREER   %d / %d" % [ach.size(), Achievements.count()]
	_place(cap, x, 652, 720, 30)
	var wall := Control.new()
	wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(wall, x, 690, 720, 190)
	wall.draw.connect(func():
		var cols := 11
		var sz := 56.0
		for i in Achievements.LIST.size():
			var a: Array = Achievements.LIST[i]
			var r := Rect2(Vector2((i % cols) * (sz + 8.0), (i / cols) * (sz + 6.0)), Vector2(sz, sz))
			ModeBadges.draw_medal(wall, r, String(a[3]), int(a[6]), ach.has(a[0])))
	root.add_child(wall)
	var nx := Achievements.next_up(profile.career.totals, ach)
	if not nx.is_empty():
		var nl := _label(root, _semi, 22, Color(1, 1, 1, 0.8))
		nl.text = "NEXT  %s  ·  %s  ·  %d%%" % [String(nx[1]), String(nx[2]),
			int(round(Achievements.fraction(nx, profile.career.totals) * 100.0))]
		_place(nl, x, 886, 720, 30)


func _touch_buttons(root: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.alignment = BoxContainer.ALIGNMENT_END
	_place(row, 960, 950, 900, TouchLayout.MIN_PAD)
	root.add_child(row)
	for it in [["BACK", _back], ["DRIVE  ▶", _go]]:
		var b := SettingsMenu.make_button(row, _display)
		b.text = String(it[0])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(260, TouchLayout.MIN_PAD)
		b.add_theme_font_size_override("font_size", 34)
		b.pressed.connect(it[1])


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

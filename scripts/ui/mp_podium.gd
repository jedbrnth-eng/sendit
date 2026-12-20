# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name MpPodium extends CanvasLayer
## Online results: the top three on a podium in their grid colours, every racer's numbers (score or
## time, best combo, top speed, wrecks, points), the series standings, and your night (rating move,
## XP with the placing bonus, head-to-head against each rival). Footer: READY UP for the next round
## (or a rematch after the last), the auto-start clock inside a series, LOBBY (host) and LEAVE.
## Keys: Enter/Space ready, L lobby (host), Esc leave. Pad: A ready, Y lobby, B leave. Touch: buttons.

signal leave_requested
signal lobby_requested

const DISPLAY := "res://assets/fonts/RussoOne-Regular.ttf"
const BODY := "res://assets/fonts/ChakraPetch-Bold.ttf"
const SEMI := "res://assets/fonts/ChakraPetch-SemiBold.ttf"
const GOLD := Color(1.0, 0.82, 0.35)
const PINK := Color(1.0, 0.24, 0.52)
const LIME := Color(0.55, 1.0, 0.2)
const RED := Color(1.0, 0.22, 0.28)
const INK := Color(0.03, 0.02, 0.07)
const BLOCK_W := 300.0
const HEIGHTS := [300.0, 220.0, 170.0]  # P1, P2, P3

var data := {}
var me := 1
var info := {}  # id -> {name, slot, car}
var booked := {}  # MpRace._book result
var ns: NetSession
var is_ready_up := false
var _display: Font
var _body: Font
var _semi: Font
var _status: Label
var _ready_b: Button
var _buttons: Array[Button] = []
var _auto := -1.0
var _gone := ""
var _t := 0.0


func _ready() -> void:
	layer = 7
	_display = load(DISPLAY)
	_body = load(BODY)
	_semi = load(SEMI)
	_auto = float(data.get("auto_s", -1.0))
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.0, 0.04, 0.0)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	create_tween().tween_property(dim, "color:a", 0.78, 0.4)
	var type := String(data.get("type", MpRules.DEFAULT))
	var tcol: Color = MpRules.def(type).color
	var last := bool(data.get("last", false))
	var cap := _label(root, _body, 28, tcol)
	cap.text = "ROUND %d / %d   ·   %s" % [int(data.get("round", 1)), int(data.get("rounds", 1)), String(MpRules.def(type).name)]
	_place(cap, 120, 56, 1100, 36)
	var head := _label(root, _display, 64, Color.WHITE)
	var rows: Array = data.get("rows", [])
	var series: Dictionary = data.get("series", {})
	var sorder := MpRules.series_order(series)
	if last and int(data.get("rounds", 1)) > 1 and not sorder.is_empty():
		head.text = "%s TAKES THE SERIES" % _nm(int(sorder[0]))
		head.add_theme_color_override("font_color", GOLD)
	elif not rows.is_empty():
		head.text = "%s WINS THE ROUND" % _nm(int(rows[0].id)) if int(rows[0].id) != me else "YOU WIN THE ROUND"
	_place(head, 116, 88, 1300, 84)

	# Podium: P2, P1, P3, bottom-aligned, rising in.
	var base_y := 560.0
	var cx := 640.0
	var xs := [cx - BLOCK_W * 0.5, cx - BLOCK_W * 1.5 - 24.0, cx + BLOCK_W * 0.5 + 24.0]
	for i in mini(3, rows.size()):
		var r: Dictionary = rows[i]
		var block := _block(r, i, type)
		var h: float = HEIGHTS[i]
		_place(block, xs[i], base_y - h, BLOCK_W, h)
		root.add_child(block)
		block.modulate.a = 0.0
		var y_to := base_y - h
		block.offset_top = base_y
		block.offset_bottom = base_y + h
		var tw := create_tween().set_parallel()
		var d := 0.25 + (2 - i) * 0.12
		tw.tween_property(block, "offset_top", y_to, 0.5).set_delay(d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(block, "offset_bottom", base_y, 0.5).set_delay(d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(block, "modulate:a", 1.0, 0.25).set_delay(d)
	# Name + car above each block.
	for i in mini(3, rows.size()):
		var r: Dictionary = rows[i]
		var col := NetRoom.slot_color(_slot(int(r.id)))
		var nl := _label(root, _display, 38 if i == 0 else 32, col)
		nl.text = _nm(int(r.id))
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_place(nl, xs[i] - 20.0, base_y - HEIGHTS[i] - 88.0, BLOCK_W + 40.0, 48)
		var car := _label(root, _body, 20, Color(1, 1, 1, 0.6))
		car.text = String(CarCatalog.spec(String(info.get(int(r.id), {}).get("car", ""))).name)
		car.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_place(car, xs[i] - 20.0, base_y - HEIGHTS[i] - 42.0, BLOCK_W + 40.0, 28)

	_table(root, rows, type)
	_side(root, series, sorder)
	_footer(root, last)
	UiSfx.play("level_up", -6.0)


func _nm(id: int) -> String:
	return String(data.get("names", {}).get(id, info.get(id, {}).get("name", "RACER")))


func _slot(id: int) -> int:
	return int(info.get(id, {}).get("slot", posmod(id, 8)))


func _value(r: Dictionary, type: String) -> String:
	if type == "drag":
		if float(r.finish_t) >= 0.0:
			return "%.2f S" % float(r.finish_t)
		return "%.2f KM" % (float(r.dist) / 1000.0)
	return Hud._fmt(int(r.score))


func _block(r: Dictionary, i: int, type: String) -> Control:
	var col := NetRoom.slot_color(_slot(int(r.id)))
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var w := c.size.x
		var h := c.size.y
		# The game's skewed-chip language: a leaning slab with a bright cap.
		c.draw_colored_polygon(PackedVector2Array([Vector2(18, 0), Vector2(w, 0), Vector2(w - 18, h), Vector2(0, h)]), Color(INK, 0.92))
		c.draw_colored_polygon(PackedVector2Array([Vector2(18, 0), Vector2(w, 0), Vector2(w - 3, 10), Vector2(15, 10)]), col)
		for k in 4:  # speed stripes
			var x := 30.0 + k * 20.0
			c.draw_colored_polygon(PackedVector2Array([Vector2(x, h - 14), Vector2(x + 10, h - 14), Vector2(x + 40, 26), Vector2(x + 30, 26)]),
				Color(col, 0.10)))
	var pl := _label(c, _display, 96 if i == 0 else 72, GOLD if i == 0 else Color.WHITE)
	pl.text = str(i + 1)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(pl, 0, 14, BLOCK_W, 110)
	var v := _label(c, _display, 34, Color.WHITE)
	v.text = _value(r, type)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(v, 0, (124 if i == 0 else 96), BLOCK_W, 44)
	if String(r.status) != "":
		var s := _label(c, _body, 20, col)
		s.text = {"WIN": "LAST ONE DRIVING", "FIN": "CROSSED THE LINE", "OUT": "CUT", "DNF": "DID NOT FINISH"}.get(String(r.status), "")
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_place(s, 0, (168 if i == 0 else 138), BLOCK_W, 26)
	return c


func _table(root: Control, rows: Array, type: String) -> void:
	var x0 := 120.0
	var y := 604.0
	var cols := [["POS", 0.0, 60.0], ["DRIVER", 70.0, 260.0], ["TIME" if type == "drag" else "SCORE", 330.0, 170.0],
		["BEST COMBO", 510.0, 170.0], ["TOP SPEED", 690.0, 150.0], ["WRECKS", 850.0, 110.0], ["PTS", 970.0, 80.0]]
	for c in cols:
		var l := _label(root, _body, 18, Color(1, 1, 1, 0.5))
		l.text = String(c[0])
		_place(l, x0 + float(c[1]), y, float(c[2]), 24)
	y += 30.0
	for i in rows.size():
		var r: Dictionary = rows[i]
		var mine := int(r.id) == me
		var col := NetRoom.slot_color(_slot(int(r.id)))
		var bg := ColorRect.new()
		bg.color = Color(col, 0.22) if mine else Color(INK, 0.55 if i % 2 == 0 else 0.35)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(bg, x0 - 12.0, y, 1080, 38)
		root.add_child(bg)
		var chip := ColorRect.new()
		chip.color = col
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(chip, x0 - 12.0, y, 5, 38)
		root.add_child(chip)
		var vals := [str(int(r.place)), _nm(int(r.id)), _value(r, type), Hud._fmt(int(r.best_combo)),
			"%d KM/H" % int(r.top_kmh), str(int(r.wrecks)), "+%d" % int(r.points)]
		if String(r.status) in ["DNF", "OUT"]:
			vals[2] = String(r.status) + "  " + vals[2]
		for k in cols.size():
			var l := _label(root, _display if k in [0, 2, 6] else _semi, 24, GOLD if (k == 6 and int(r.points) > 0) else Color.WHITE)
			l.text = String(vals[k])
			l.clip_text = true
			_place(l, x0 + float(cols[k][1]), y + 3.0, float(cols[k][2]), 34)
		y += 42.0


func _side(root: Control, series: Dictionary, order: Array) -> void:
	var x := 1360.0
	var panel := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(INK, 0.7)
	sb.border_color = Color(1, 1, 1, 0.08)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(panel, x - 24.0, 140, 520, 760)
	root.add_child(panel)
	var cap := _label(root, _body, 22, Color(1, 1, 1, 0.55))
	cap.text = "SERIES  ·  %d / %d" % [int(data.get("round", 1)), int(data.get("rounds", 1))]
	_place(cap, x, 160, 460, 30)
	var y := 198.0
	for i in order.size():
		var id := int(order[i])
		var e: Dictionary = series[order[i]]
		var col := NetRoom.slot_color(_slot(id))
		var chip := ColorRect.new()
		chip.color = col
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(chip, x, y + 6.0, 6, 28)
		root.add_child(chip)
		var n := _label(root, _display, 26, Color.WHITE if id != me else col)
		n.text = "%d  %s" % [i + 1, _nm(id)]
		_place(n, x + 18.0, y, 300, 38)
		var p := _label(root, _display, 26, GOLD if i == 0 else Color.WHITE)
		p.text = "%d PTS" % int(e.points)
		p.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_place(p, x + 300.0, y, 170, 38)
		y += 42.0
	y = maxf(y + 20.0, 560.0)
	var cap2 := _label(root, _body, 22, Color(1, 1, 1, 0.55))
	cap2.text = "YOUR NIGHT"
	_place(cap2, x, y, 460, 30)
	y += 34.0
	if not booked.is_empty() and int(booked.get("place", 0)) > 0:
		var rb := int(booked.rating_before)
		var ra := int(booked.rating_after)
		var rl := _label(root, _display, 30, LIME if ra >= rb else RED)
		rl.text = "RATING %d  %s%d" % [ra, "+" if ra >= rb else "-", absi(ra - rb)]
		_place(rl, x, y, 470, 40)
		y += 42.0
		var xl := _label(root, _semi, 24, GOLD)
		xl.text = "+%s XP   +%s CR%s" % [Hud._fmt(int(booked.get("xp", 0))), Hud._fmt(int(booked.get("credits", 0))),
			("   (PLACING +%d)" % int(booked.bonus)) if int(booked.get("bonus", 0)) > 0 else ""]
		_place(xl, x, y, 470, 32)
		y += 40.0
		var h2h: Dictionary = booked.get("h2h", {})
		for n in h2h:
			if y > 880.0:
				break
			var hl := _label(root, _semi, 22, Color(1, 1, 1, 0.8))
			hl.text = "VS %s   %s" % [String(n), MpRating.h2h_text(h2h[n])]
			_place(hl, x, y, 470, 30)
			y += 30.0


func _footer(root: Control, last: bool) -> void:
	_status = _label(root, _body, 26, Color(1, 1, 1, 0.8))
	_place(_status, 120, 950, 1000, 34)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.alignment = BoxContainer.ALIGNMENT_END
	_place(row, 880, 990, 980, TouchLayout.MIN_PAD if TouchControls.wanted() else 60)
	root.add_child(row)
	var items := []
	if ns:
		items.append(["REMATCH" if last else "READY UP", func(): set_ready(not is_ready_up)])
		if ns.is_host():
			items.append(["LOBBY", func(): lobby_requested.emit()])
	items.append(["LEAVE", func(): leave_requested.emit()])
	for it in items:
		var b := SettingsMenu.make_button(row, _display)
		b.text = String(it[0])
		b.custom_minimum_size = Vector2(240, TouchLayout.MIN_PAD if TouchControls.wanted() else 60)
		b.pressed.connect(it[1])
		_buttons.append(b)
	if ns:
		_ready_b = _buttons[0]
	_buttons[0].grab_focus.call_deferred()
	_update_status()


func set_ready(on: bool) -> void:
	if ns == null or _gone != "":
		return
	is_ready_up = on
	ns.set_ready(on)
	if _ready_b:
		_ready_b.text = "READY · WAITING" if on else ("REMATCH" if bool(data.get("last", false)) else "READY UP")
	UiSfx.play("ui_confirm" if on else "ui_back")
	print("MP_READY on=%s" % on)


func host_gone(reason: String) -> void:
	_gone = reason
	if _ready_b:
		_ready_b.disabled = true
	_update_status()


func _update_status() -> void:
	if _status == null:
		return
	if _gone != "":
		_status.text = "HOST LEFT · " + _gone
		_status.add_theme_color_override("font_color", Color(1.0, 0.55, 0.15))
		return
	if ns == null:
		_status.text = "ROUND OVER · NO ROOM"
		return
	var n := ns.room.size()
	var r := n - ns.room.not_ready()
	if bool(data.get("last", false)):
		_status.text = "SERIES OVER  ·  %d / %d READY FOR A REMATCH" % [r, n]
	elif _auto >= 0.0:
		_status.text = "NEXT ROUND IN %d  ·  %d / %d READY" % [int(ceil(_auto)), r, n]
	else:
		_status.text = "%d / %d READY" % [r, n]


func _process(delta: float) -> void:
	_t += delta
	if _auto > 0.0:
		_auto = maxf(0.0, _auto - delta)
	if fposmod(_t, 0.25) < delta:
		_update_status()


func _unhandled_input(e: InputEvent) -> void:
	var key := e as InputEventKey
	var pad := e as InputEventJoypadButton
	var pressed: bool = (key != null and key.pressed and not key.echo) or (pad != null and pad.pressed) \
		or (e is InputEventAction and e.pressed)
	if not pressed:
		return
	if e.is_action_pressed("pause") or (pad and pad.button_index == JOY_BUTTON_B):
		get_viewport().set_input_as_handled()
		leave_requested.emit()
	elif (key and key.physical_keycode == KEY_L) or (pad and pad.button_index == JOY_BUTTON_Y):
		get_viewport().set_input_as_handled()
		if ns and ns.is_host():
			lobby_requested.emit()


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

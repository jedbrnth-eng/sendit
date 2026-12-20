# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name MpLobby extends CanvasLayer
## PLAY WITH FRIENDS (main.gd "lobby" screen, over the attract run). Two pages:
## - connect: your racing name, HOST A ROOM (port) or JOIN A ROOM (host:port, remembered; names
##   such as a playit.gg address work), with a 10 s answer limit and a toast saying what went wrong;
## - room: the grid (up to 8: colour, name, car, rating, ping, READY, your record against them),
##   the race type and rounds (the host picks), READY, START (host, once everyone is ready),
##   CHANGE CAR (garage, then back here) and LEAVE. Late joiners wait here for the next round.
## Every control is a focusable Button or LineEdit: keys (arrows/WASD, Enter, Esc), pad (d-pad/stick,
## A, B) and touch all work. Launch args (proof runs, docs/MULTIPLAYER.md): --mp-host[=port],
## --mp-join=host:port, --mp-name=, --mp-type=duel|drag|knockout, --mp-rounds=1|3|5, --mp-autoready,
## --mp-expect=N (host starts once N are in and ready), --mp-round-s=, --mp-ko-s=, --mp-drag-m=, --mp-fuzz.

const DISPLAY := "res://assets/fonts/RussoOne-Regular.ttf"
const BODY := "res://assets/fonts/ChakraPetch-Bold.ttf"
const SEMI := "res://assets/fonts/ChakraPetch-SemiBold.ttf"
const GOLD := Color(1.0, 0.82, 0.35)
const PINK := Color(1.0, 0.24, 0.52)
const CYAN := Color(0.3, 0.88, 1.0)
const LIME := Color(0.55, 1.0, 0.2)
const RED := Color(1.0, 0.22, 0.28)
const INK := Color(0.03, 0.02, 0.07)

var main: Node
var ns: NetSession
var page := "connect"
var _display: Font
var _body: Font
var _semi: Font
var _root: Control
var _connect: Control
var _room: Control
var _name_in: LineEdit
var _port_in: LineEdit
var _addr_in: LineEdit
var _toast: Label
var _toast_t := 0.0
var _dial_l: Label
var _dial_t0 := -1.0
var _rows: VBoxContainer
var _head_r: Label
var _type_b: Button
var _rounds_b: Button
var _type_blurb: Label
var _type_tag: Label
var _ready_b: Button
var _start_b: Button
var _status: Label
var _is_ready := false
var _auto_ready := false
var _expect := 0
var _going := false


func _ready() -> void:
	layer = 6
	_display = load(DISPLAY)
	_body = load(BODY)
	_semi = load(SEMI)
	ns = NetSession.ensure(get_tree())
	ns.started.connect(_on_started)
	ns.ended.connect(_on_ended)
	ns.room_changed.connect(_refresh_room)
	ns.race_start.connect(_on_race_start)
	ns.note.connect(func(t: String): toast(t, Color(1, 1, 1, 0.85)))
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.0, 0.04, 0.7)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	_build_connect()
	_build_room()
	_toast = _label(_root, _semi, 26, Color.WHITE)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(INK, 0.92)
	tsb.border_color = Color(PINK, 0.9)
	tsb.border_width_left = 5
	tsb.set_corner_radius_all(6)
	tsb.content_margin_left = 22
	tsb.content_margin_right = 22
	tsb.content_margin_top = 10
	tsb.content_margin_bottom = 10
	_toast.add_theme_stylebox_override("normal", tsb)
	_place(_toast, 460, 960, 1000, 60)
	_toast.visible = false
	_auto_ready = LaunchArgs.has("mp-autoready")
	_expect = int(LaunchArgs.get_value("mp-expect", "0"))
	if ns.active():
		_show("room")  # back from the garage, or a round ended into the lobby
		_send_info()
		_set_ready.call_deferred(_auto_ready)
	else:
		_show("connect")
		_auto_connect.call_deferred()


func _auto_connect() -> void:
	if LaunchArgs.has("mp-host"):
		var p := String(LaunchArgs.get_value("mp-host"))
		if p.is_valid_int():
			_port_in.text = p
		_host()
	elif LaunchArgs.has("mp-join"):
		_addr_in.text = String(LaunchArgs.get_value("mp-join"))
		_join()


# --- connect page ----------------------------------------------------------------------------------

func _build_connect() -> void:
	_connect = Control.new()
	_connect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_connect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_connect)
	var store := MpStore.get_current()
	var head := _label(_connect, _display, 72, Color.WHITE)
	head.text = "PLAY WITH FRIENDS"
	_place(head, 141, 70, 1200, 90)
	var sub := _label(_connect, _semi, 28, Color(1, 1, 1, 0.75))
	sub.text = "Same road, live ghosts. Up to 8 drivers. Score Duel, Drag Run, Knockout."
	_place(sub, 146, 160, 1300, 40)
	var rec := _label(_connect, _display, 30, GOLD)
	rec.text = "RATING %d" % store.rating
	rec.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(rec, 1280, 92, 500, 40)
	var rec2 := _label(_connect, _body, 22, Color(1, 1, 1, 0.6))
	rec2.text = "%d ROUNDS  ·  %d WINS" % [store.rounds, store.wins]
	rec2.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(rec2, 1280, 136, 500, 30)

	var ncap := _label(_connect, _body, 22, Color(1, 1, 1, 0.55))
	ncap.text = "YOUR RACING NAME"
	_place(ncap, 146, 236, 600, 30)
	_name_in = _line_edit(_connect, store.name if store.name != "" else "", "TYPE A NAME")
	_name_in.max_length = NetProtocol.NAME_MAX
	if LaunchArgs.has("mp-name"):
		_name_in.text = String(LaunchArgs.get_value("mp-name"))
	_place(_name_in, 141, 270, 560, 72)

	var card_y := 380.0
	var host_card := _card(_connect, 141, card_y, 790, 440, CYAN)
	var hh := _label(host_card, _display, 44, Color.WHITE)
	hh.text = "HOST A ROOM"
	_place(hh, 32, 26, 700, 56)
	var hb := _label(host_card, _semi, 24, Color(1, 1, 1, 0.75))
	hb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hb.text = "Open a room on this machine. Friends on your Wi-Fi join with the address shown in the room. Over the internet, run a playit.gg UDP tunnel or Tailscale (docs/MULTIPLAYER.md)."
	_place(hb, 34, 90, 720, 130)
	var pc := _label(host_card, _body, 22, Color(1, 1, 1, 0.55))
	pc.text = "UDP PORT"
	_place(pc, 34, 232, 300, 30)
	_port_in = _line_edit(host_card, str(store.port), str(NetProtocol.DEFAULT_PORT))
	_port_in.max_length = 5
	_place(_port_in, 32, 266, 240, 72)
	var open_b := _button(host_card, "OPEN ROOM", _host)
	_place(open_b, 32, 356, 726, 64)

	var join_card := _card(_connect, 989, card_y, 790, 440, PINK)
	var jh := _label(join_card, _display, 44, Color.WHITE)
	jh.text = "JOIN A ROOM"
	_place(jh, 32, 26, 700, 56)
	var jb := _label(join_card, _semi, 24, Color(1, 1, 1, 0.75))
	jb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	jb.text = "Type the address your friend sent: 192.168.1.20:%d, a Tailscale name, or a playit.gg address. The port can be left off when it's %d." % [NetProtocol.DEFAULT_PORT, NetProtocol.DEFAULT_PORT]
	_place(jb, 34, 90, 720, 130)
	var ac := _label(join_card, _body, 22, Color(1, 1, 1, 0.55))
	ac.text = "HOST ADDRESS"
	_place(ac, 34, 232, 300, 30)
	_addr_in = _line_edit(join_card, store.last_address, "host:port")
	_addr_in.max_length = 120
	_place(_addr_in, 32, 266, 726, 72)
	var join_b := _button(join_card, "JOIN", _join)
	_place(join_b, 32, 356, 726, 64)
	_addr_in.text_submitted.connect(func(_t): _join())
	_port_in.text_submitted.connect(func(_t): _host())

	_dial_l = _label(_connect, _display, 30, Color.WHITE)
	_place(_dial_l, 146, 850, 1400, 40)
	_dial_l.visible = false
	var back := _button(_connect, "BACK", _back)
	_place(back, 141, 900, 300, 60)
	var keys := _label(_connect, _body, 22, Color(1, 1, 1, 0.55))
	keys.text = "ARROWS / D-PAD  MOVE      ENTER / A  SELECT      ESC / B  BACK"
	_place(keys, 470, 914, 1200, 32)
	if TouchControls.wanted():
		keys.visible = false


func _save_name() -> String:
	var store := MpStore.get_current()
	var n := NetProtocol.sanitize_name(_name_in.text)
	if n == "":
		n = store.race_name()
	store.name = n
	_name_in.text = n
	return n


func _info() -> Dictionary:
	var car := CarCatalog.current_id()
	return {"name": _save_name(), "car": car, "loadout": ProfileStore.get_current().loadout(car),
		"rating": MpStore.get_current().rating, "proto": NetProtocol.PROTOCOL}


func _host() -> void:
	if _going or ns.active():
		return
	var p := int(_port_in.text) if _port_in.text.strip_edges().is_valid_int() else NetProtocol.DEFAULT_PORT
	if not NetProtocol.valid_port(p):
		toast("Ports run from 1024 to 65535.", RED)
		return
	var err := ns.host(p, _info())
	if err != "":
		toast(err, RED)
		UiSfx.play("ui_deny")
		return
	var store := MpStore.get_current()
	store.port = p
	_save_store()
	_apply_debug()
	UiSfx.play("ui_confirm")


func _join() -> void:
	if _going or ns.active():
		return
	var addr := _addr_in.text.strip_edges()
	var err := ns.join(addr, _info())
	if err != "":
		toast(err, RED)
		UiSfx.play("ui_deny")
		return
	MpStore.get_current().last_address = addr
	_save_store()
	_dial_t0 = Time.get_ticks_msec() / 1000.0
	_dial_l.visible = true
	_dial_l.text = "JOINING %s ..." % addr
	UiSfx.play("ui_confirm")


func _save_store() -> void:
	if not LaunchArgs.has("autodrive"):
		MpStore.save_current()


## Proof args the host sends with START (shorter clocks for the headless net smoke).
func _apply_debug() -> void:
	for k in ["round_s", "ko_s", "drag_m"]:
		var a: String = "mp-" + String(k).replace("_", "-")
		if LaunchArgs.has(a):
			ns.debug[k] = float(LaunchArgs.get_value(a))
	var sets := {"type": String(LaunchArgs.get_value("mp-type", ns.settings.type)),
		"rounds": int(LaunchArgs.get_value("mp-rounds", str(ns.settings.rounds)))}
	ns.set_settings(sets)


func _on_started() -> void:
	_dial_l.visible = false
	_dial_t0 = -1.0
	if LaunchArgs.has("mp-fuzz"):
		ns.fuzz()
	_show("room")
	toast("ROOM OPEN · TELL YOUR FRIENDS THE ADDRESS" if ns.is_host() else "YOU'RE IN · READY UP", LIME)
	if _auto_ready:
		_set_ready.call_deferred(true)


func _on_ended(reason: String) -> void:
	_dial_l.visible = false
	_dial_t0 = -1.0
	_is_ready = false
	_show("connect")
	toast(reason, RED)
	UiSfx.play("ui_deny")
	if LaunchArgs.has("mp-join") and LaunchArgs.has("autodrive"):
		main.call("_finish")  # proof runs: a refused/failed join ends the run (tools/net_smoke.sh)


func _on_race_start(cfg: Dictionary) -> void:
	if _going:
		return
	_going = true
	MpRace.pending = cfg
	main.call("_go", "mp_run")


func _back() -> void:
	UiSfx.play("ui_back")
	if ns.active():
		ns.leave()
		_show("connect")
		return
	main.call("_go", "title")


# --- room page -------------------------------------------------------------------------------------

func _build_room() -> void:
	_room = Control.new()
	_room.set_anchors_preset(Control.PRESET_FULL_RECT)
	_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_room)
	_head_r = _label(_room, _display, 58, Color.WHITE)
	_place(_head_r, 141, 62, 1300, 72)
	var cap := _label(_room, _body, 22, Color(1, 1, 1, 0.55))
	cap.text = "THE GRID"
	_place(cap, 146, 150, 400, 30)
	var cols := [["DRIVER", 70], ["CAR", 380], ["RATING", 640], ["PING", 780], ["YOU VS", 880], ["", 1010]]
	for c in cols:
		var l := _label(_room, _body, 18, Color(1, 1, 1, 0.45))
		l.text = String(c[0])
		_place(l, 146 + float(c[1]), 182, 200, 24)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 8)
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_rows, 141, 210, 1120, 8 * 70)
	_room.add_child(_rows)
	for i in NetProtocol.MAX_PLAYERS:
		_rows.add_child(_grid_row())

	var x := 1320.0
	var tcard := _card(_room, x, 150, 460, 330, GOLD)
	var tc := _label(tcard, _body, 20, Color(1, 1, 1, 0.55))
	tc.text = "RACE"
	_place(tc, 28, 20, 300, 26)
	_type_tag = _label(tcard, _body, 22, GOLD)
	_place(_type_tag, 28, 108, 400, 30)
	_type_blurb = _label(tcard, _semi, 22, Color(1, 1, 1, 0.78))
	_type_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(_type_blurb, 28, 144, 404, 170)
	_type_b = _button(tcard, "SCORE DUEL", func(): _cycle_type(1))
	_type_b.add_theme_font_override("font", _body)  # ◀ ▶ live in Chakra Petch, not Russo One
	_type_b.add_theme_font_size_override("font_size", 34)
	_place(_type_b, 20, 46, 420, 60)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	_place(col, x, 500, 460, 420)
	_room.add_child(col)
	_rounds_b = _button(col, "ROUNDS  1", func(): _cycle_rounds(1))
	_rounds_b.add_theme_font_override("font", _body)
	_ready_b = _button(col, "READY UP", func(): _set_ready(not _is_ready))
	_start_b = _button(col, "START", _start)
	_button(col, "CHANGE CAR", func():
		_set_ready(false)  # nobody starts the round while you're in the garage
		main.call("_go", "select"))
	_button(col, "LEAVE ROOM", _back)
	for b in col.get_children():
		(b as Button).custom_minimum_size = Vector2(460, TouchLayout.MIN_PAD if TouchControls.wanted() else 62)
	_status = _label(_room, _display, 30, Color.WHITE)
	_place(_status, 146, 790, 1100, 44)
	var hint := _label(_room, _body, 22, Color(1, 1, 1, 0.55))
	hint.text = "IN THE RACE:  1-4 / D-PAD  EMOTES      ESC  MENU (THE RACE KEEPS RUNNING)"
	_place(hint, 146, 840, 1100, 30)
	if TouchControls.wanted():
		hint.text = "IN THE RACE: TAP THE EMOTE BUTTONS · II OPENS THE MENU (THE RACE KEEPS RUNNING)"


func _grid_row() -> Control:
	var row := Control.new()
	row.custom_minimum_size = Vector2(1120, 62)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bg)
	var chip := ColorRect.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(chip, 0, 0, 8, 62)
	row.add_child(chip)
	var num := _label(row, _display, 30, Color(1, 1, 1, 0.5))
	_place(num, 22, 10, 40, 44)
	var nm := _label(row, _display, 30, Color.WHITE)
	nm.clip_text = true
	_place(nm, 70, 10, 300, 44)
	var car := _label(row, _semi, 22, Color(1, 1, 1, 0.75))
	car.clip_text = true
	_place(car, 380, 16, 250, 34)
	var rating := _label(row, _display, 24, GOLD)
	_place(rating, 640, 14, 130, 34)
	var ping := _label(row, _semi, 22, Color(1, 1, 1, 0.75))
	_place(ping, 780, 16, 100, 34)
	var h2h := _label(row, _semi, 22, Color(1, 1, 1, 0.75))
	_place(h2h, 880, 16, 120, 34)
	var st := _label(row, _display, 24, LIME)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(st, 960, 14, 140, 34)
	return row


func _refresh_room() -> void:
	if not is_instance_valid(_rows) or not ns.active():
		return
	var ids := ns.room.ids()
	var store := MpStore.get_current()
	for i in _rows.get_child_count():
		var row := _rows.get_child(i)
		var bg := row.get_child(0) as ColorRect
		var labels: Array[Label] = []
		for k in range(2, 9):
			labels.append(row.get_child(k) as Label)
		if i < ids.size():
			var id: int = ids[i]
			var e: Dictionary = ns.room.peers[id]
			var col := NetRoom.slot_color(int(e.slot))
			var mine := id == ns.my_id()
			bg.color = Color(col, 0.2) if mine else Color(INK, 0.66)
			(row.get_child(1) as ColorRect).color = col
			labels[0].text = str(i + 1)
			labels[1].text = String(e.name) + ("  (HOST)" if id == 1 else "")
			labels[1].add_theme_color_override("font_color", col if mine else Color.WHITE)
			labels[2].text = String(CarCatalog.spec(String(e.car)).name)
			labels[3].text = str(int(e.rating))
			labels[4].text = "—" if id == ns.my_id() or id == 1 and ns.is_host() else "%d MS" % int(e.ping)
			labels[5].text = "" if mine else MpRating.h2h_text(store.h2h.get(String(e.name), [0, 0]))
			labels[6].text = "READY" if bool(e.ready) else "—"
			labels[6].add_theme_color_override("font_color", LIME if bool(e.ready) else Color(1, 1, 1, 0.35))
		else:
			bg.color = Color(INK, 0.3)
			(row.get_child(1) as ColorRect).color = Color(1, 1, 1, 0.08)
			for l in labels:
				l.text = ""
			labels[1].text = "OPEN SLOT"
			labels[1].add_theme_color_override("font_color", Color(1, 1, 1, 0.2))
	var t := String(ns.settings.type)
	var d := MpRules.def(t)
	_type_b.text = "◀  %s  ▶" % String(d.name) if ns.is_host() else String(d.name)
	_type_b.disabled = not ns.is_host()
	_type_tag.text = String(d.tag)
	_type_tag.add_theme_color_override("font_color", d.color)
	_type_blurb.text = String(d.blurb)
	_rounds_b.text = ("ROUNDS  ◀ %d ▶" if ns.is_host() else "ROUNDS  %d") % int(ns.settings.rounds)
	_rounds_b.disabled = not ns.is_host()
	_start_b.visible = ns.is_host()
	_start_b.disabled = not ns.room.all_ready()
	var lan := NetProtocol.pick_lan_ip(IP.get_local_addresses())
	if ns.is_host():
		_head_r.text = "YOUR ROOM  ·  %s:%d" % [lan if lan != "" else "127.0.0.1", MpStore.get_current().port]
	else:
		_head_r.text = "IN %s'S ROOM" % ns.room.name_of(1)
	var waiting := ns.room.not_ready()
	if ns.phase == "racing":
		_status.text = "A ROUND IS RUNNING · YOU'RE IN THE NEXT ONE"
		_status.add_theme_color_override("font_color", GOLD)
	elif waiting > 0:
		_status.text = "WAITING FOR %d TO READY UP" % waiting
		_status.add_theme_color_override("font_color", Color.WHITE)
	else:
		_status.text = "EVERYONE'S READY" + (" · START IT" if ns.is_host() else " · HOST STARTS")
		_status.add_theme_color_override("font_color", LIME)
	if ns.is_host() and _expect > 0 and ns.room.size() >= _expect and ns.room.all_ready() and ns.phase != "racing":
		_start.call_deferred()


func _cycle_type(dir: int) -> void:
	if not ns.is_host():
		return
	UiSfx.play("ui_move")
	ns.set_settings({"type": MpRules.step(String(ns.settings.type), dir), "rounds": ns.settings.rounds})


func _cycle_rounds(dir: int) -> void:
	if not ns.is_host():
		return
	UiSfx.play("ui_move")
	ns.set_settings({"type": ns.settings.type, "rounds": MpRules.step_rounds(int(ns.settings.rounds), dir)})


func _set_ready(on: bool) -> void:
	if not ns.active():
		return
	_is_ready = on
	ns.set_ready(on)
	_ready_b.text = "READY · WAITING" if on else "READY UP"
	UiSfx.play("ui_confirm" if on else "ui_back")


func _start() -> void:
	if _going:
		return
	var err := ns.start_round()
	if err != "":
		toast(err, GOLD)
		UiSfx.play("ui_deny")


func _send_info() -> void:
	if ns.active():
		ns.update_info(_info())


func _show(p: String) -> void:
	page = p
	_connect.visible = p == "connect"
	_room.visible = p == "room"
	if p == "connect":
		_name_in.grab_focus.call_deferred()
	else:
		_refresh_room()
		_ready_b.grab_focus.call_deferred()


func toast(text: String, color := Color.WHITE) -> void:
	_toast.text = text
	_toast.add_theme_color_override("font_color", color)
	_toast.visible = true
	_toast_t = 4.5
	print("MP_TOAST ", text)


func _process(delta: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= delta
		_toast.modulate.a = clampf(_toast_t / 0.5, 0.0, 1.0)
		_toast.visible = _toast_t > 0.0
	if _dial_t0 >= 0.0:
		var s := Time.get_ticks_msec() / 1000.0 - _dial_t0
		_dial_l.text = "JOINING %s ...  %d" % [_addr_in.text.strip_edges(), maxi(0, int(ceil(NetSession.DIAL_SECS - s)))]


func _unhandled_input(e: InputEvent) -> void:
	var pad := e as InputEventJoypadButton
	var back := e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel") or (pad and pad.pressed and pad.button_index == JOY_BUTTON_B)
	if back:
		get_viewport().set_input_as_handled()
		_back()
	elif page == "room" and ns.is_host() and e is InputEventKey and e.pressed and not e.echo:
		var k := (e as InputEventKey).physical_keycode
		if k == KEY_Q or k == KEY_E:
			_cycle_type(-1 if k == KEY_Q else 1)


# --- widgets ---------------------------------------------------------------------------------------

func _card(parent: Control, x: float, y: float, w: float, h: float, accent: Color) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.03, 0.1, 0.9)
	sb.border_color = Color(accent, 0.9)
	sb.border_width_top = 6
	sb.set_corner_radius_all(10)
	sb.shadow_color = Color(accent, 0.18)
	sb.shadow_size = 14
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(p, x, y, w, h)
	parent.add_child(p)
	return p


func _line_edit(parent: Control, text: String, placeholder: String) -> LineEdit:
	var le := LineEdit.new()
	le.text = text
	le.placeholder_text = placeholder
	le.add_theme_font_override("font", _display)
	le.add_theme_font_size_override("font_size", 34)
	le.add_theme_color_override("font_color", Color.WHITE)
	le.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.3))
	var n := StyleBoxFlat.new()
	n.bg_color = Color(1, 1, 1, 0.07)
	n.set_corner_radius_all(6)
	n.content_margin_left = 18
	n.content_margin_right = 18
	var f := n.duplicate() as StyleBoxFlat
	f.bg_color = Color(PINK, 0.18)
	f.border_color = PINK
	f.set_border_width_all(2)
	le.add_theme_stylebox_override("normal", n)
	le.add_theme_stylebox_override("focus", f)
	parent.add_child(le)
	return le


func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := SettingsMenu.make_button(parent, _display)
	b.text = text
	b.add_theme_font_size_override("font_size", 30)
	b.pressed.connect(cb)
	return b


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

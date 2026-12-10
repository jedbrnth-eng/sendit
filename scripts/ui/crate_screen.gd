# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name CrateScreen extends CanvasLayer
## Level-up crate opening (scripts/progress/crates.gd holds the rules). One crate at a time in its
## own lit 3D world: the crate drops in and jiggles while it waits; OPEN makes it shake harder and
## glow in its rarity colour, then it bursts (flash, lid launch, sides fall, light beam, sparks)
## and the reward rises in the beam: the car itself on the turntable, the part fitted to your
## current car with its swatch, or a gold credits coin. EQUIP fits it, CONTINUE goes to the next
## crate or back. The reward is granted and saved the moment the crate starts opening, so
## skipping or quitting mid-animation never loses it.
## Keys: Enter / Space / A open, skip, then press the focused button; ◀ ▶ move focus; Esc / B
## later / continue. Touch and mouse: the buttons. Safe area respected on phones.
## Proof: --crate-demo=<item id>|credits|next opens a demo crate (never saved) that auto-opens
## after --crate-autoopen=<s> (default 1.0); see main.gd.

signal finished

const DISPLAY := "res://assets/fonts/RussoOne-Regular.ttf"
const BODY := "res://assets/fonts/ChakraPetch-Bold.ttf"
const SEMI := "res://assets/fonts/ChakraPetch-SemiBold.ttf"
const PINK := Color(1.0, 0.24, 0.52)
const CYAN := Color(0.3, 0.88, 1.0)
const GOLD := Color(1.0, 0.82, 0.35)
const INK := Color(0.03, 0.02, 0.07)

## Beats (seconds). Intro: the crate drops in. Open: anticipation, burst, reward rises, card.
const DROP := [0.0, 0.55]
const SHAKE := [0.0, 1.25]
const BURST := 1.25
const SIDES := [1.25, 1.62]
const SHRINK := [1.5, 1.8]       # the opened crate drops away into the beam
const RISE := [1.55, 2.25]       # ... while the reward grows out of it
const CARD := 2.0
const CARD_END := 2.75

enum Phase { CLOSED, OPENING, REVEAL }

var profile: Profile
var demo := ""                    # --crate-demo value ("" = the player's real crates)
var autoopen := -1.0              # seconds until a demo crate opens by itself (<0: never)
var phase := Phase.CLOSED
var crate := {}                   # the crate on screen (Crates.roll dictionary)
var result := {}                  # what opening it granted (Crates.grant)
var _t := 0.0                     # clock since the crate appeared
var _ot := 0.0                    # clock since OPEN
var _burst_done := false
var _vp: SubViewport
var _cam: Camera3D
var _box: CrateBox
var _ring_mat: StandardMaterial3D
var _beam: MeshInstance3D
var _beam_mat: StandardMaterial3D
var _shock: MeshInstance3D
var _shock_mat: StandardMaterial3D
var _sparks: CPUParticles3D
var _spark_mat: StandardMaterial3D
var _turntable: Node3D
var _reward: Node3D
var _ui: Control
var _safe: Control
var _flash: ColorRect
var _head_cap: Label
var _head: Label
var _count: Label
var _wallet: Label
var _teaser: Label
var _card: Control
var _tag: PanelContainer
var _tag_label: Label
var _name: Label
var _swatch: Panel
var _sub: Label
var _buttons: HBoxContainer
var _btns: Array[Button] = []
var _hints: Array[Label] = []
var _focus := 0
var _toast: Label
var _display: Font
var _body: Font
var _semi: Font
var _touch := false
var _shake_tick := -1


func _ready() -> void:
	layer = 6
	_touch = TouchControls.wanted()
	_display = load(DISPLAY)
	_body = load(BODY)
	_semi = load(SEMI)
	_build_stage()
	_build_ui()
	if profile == null:
		profile = ProfileStore.get_current()
	_next()


## Show the next crate (the demo one, or the oldest the player has).
func _next() -> void:
	if demo != "":
		crate = demo_crate(profile, demo)
	elif profile.crates.is_empty():
		finished.emit()
		return
	else:
		crate = profile.crates[0]
	phase = Phase.CLOSED
	result = {}
	_t = 0.0
	_ot = 0.0
	_burst_done = false
	_shake_tick = -1
	if _reward:
		_reward.queue_free()
		_reward = null
	if _box:
		_box.queue_free()
	_box = CrateBox.new()
	_turntable.get_parent().add_child(_box)
	_box.set_glow(PINK, 0.0)
	_box.set_open(0.0)
	_ring_mat.albedo_color = PINK * 2.2
	_beam.visible = false
	_shock.visible = false
	_card.visible = false
	_teaser.visible = true
	var lvl := int(crate.get("level", 1))
	_head_cap.text = "WELCOME CRATE" if String(crate.get("salt", "")) == "welcome" else "LEVEL-UP CRATE"
	_head.text = "LEVEL %d" % lvl
	_refresh_count()
	_refresh_wallet()
	_set_buttons([["OPEN", "ENTER · A"], ["LATER", "ESC · B"]])
	_cam.position = Vector3(0, 2.35, 7.6)
	_cam.look_at(Vector3(0, 0.95, 0), Vector3.UP)


## A crate for the proof screen: an item id (car or part), "credits", or "next" (the player's
## oldest real crate, opened on a copy so nothing is saved).
static func demo_crate(p: Profile, what: String) -> Dictionary:
	if what == "next" and not p.crates.is_empty():
		return p.crates[0]
	if what == "credits":
		return {"level": maxi(2, p.level()), "salt": "demo", "kind": "credits", "id": "", "tier": "common",
			"credits": Crates.fallback_credits(maxi(2, p.level()))}
	var it := UnlockCatalog.get_item(what)
	if it.is_empty():
		return Crates.roll(p, maxi(2, p.level()), "demo")
	return {"level": maxi(2, int(it.level)), "salt": "demo", "kind": "car" if String(it.slot) == "car" else "part",
		"id": what, "tier": Crates.tier_of(it), "credits": 0}


# --- 3D stage ------------------------------------------------------------------------------------

func _build_stage() -> void:
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	holder.add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.018, 0.012, 0.035)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.33, 0.45)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.12
	env.ssr_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color(0.018, 0.012, 0.035)
	env.fog_density = 0.055
	env.fog_sky_affect = 0.0
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.25, 0.2, 0.4)
	psm.sky_horizon_color = Color(0.5, 0.35, 0.6)
	psm.ground_bottom_color = Color(0.02, 0.02, 0.03)
	psm.ground_horizon_color = Color(0.3, 0.2, 0.35)
	sky.sky_material = psm
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)

	var stage := Node3D.new()
	_vp.add_child(stage)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)  # far edge lost in the fog: no horizon line
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.03, 0.03, 0.04)
	fm.roughness = 0.35
	fm.metallic = 0.35
	floor_mi.material_override = fm
	stage.add_child(floor_mi)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 3.3
	cm.bottom_radius = 3.3
	cm.height = 0.04
	cm.radial_segments = 96
	disc.mesh = cm
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.06, 0.06, 0.075)
	dm.roughness = 0.3
	dm.metallic = 0.5
	disc.material_override = dm
	stage.add_child(disc)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 3.35
	tm.outer_radius = 3.42
	tm.rings = 96
	ring.mesh = tm
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.albedo_color = PINK * 2.2
	ring.material_override = _ring_mat
	ring.position.y = 0.01
	stage.add_child(ring)

	_turntable = Node3D.new()
	_turntable.position.y = 0.02
	stage.add_child(_turntable)

	# Light beam (soft vertical fade, additive) and a floor shockwave ring, both shown at the burst.
	_beam = MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 2.2
	bm.bottom_radius = 1.25
	bm.height = 14.0
	bm.radial_segments = 48
	bm.cap_top = false
	bm.cap_bottom = false
	_beam.mesh = bm
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(1, 1, 1, 0.0))
	g.gradient.set_color(1, Color(1, 1, 1, 1.0))
	g.fill_from = Vector2(0, 0)
	g.fill_to = Vector2(0, 1)
	_beam_mat.albedo_texture = g
	_beam.material_override = _beam_mat
	_beam.position.y = 7.0
	_beam.visible = false
	stage.add_child(_beam)
	_shock = MeshInstance3D.new()
	var wm := TorusMesh.new()
	wm.inner_radius = 0.92
	wm.outer_radius = 1.0
	wm.rings = 96
	_shock.mesh = wm
	_shock_mat = StandardMaterial3D.new()
	_shock_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shock_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shock_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_shock.material_override = _shock_mat
	_shock.position.y = 0.04
	_shock.scale = Vector3(1, 0.08, 1)
	_shock.visible = false
	stage.add_child(_shock)
	_sparks = CPUParticles3D.new()
	_sparks.emitting = false
	_sparks.one_shot = true
	_sparks.amount = 140
	_sparks.lifetime = 1.4
	_sparks.explosiveness = 0.95
	_sparks.randomness = 0.6
	_sparks.local_coords = false
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_sparks.emission_sphere_radius = 0.8
	_sparks.direction = Vector3(0, 1, 0)
	_sparks.spread = 70.0
	_sparks.initial_velocity_min = 4.0
	_sparks.initial_velocity_max = 11.0
	_sparks.gravity = Vector3(0, -12, 0)
	_sparks.damping_min = 1.0
	_sparks.damping_max = 3.0
	_sparks.scale_amount_min = 0.5
	_sparks.scale_amount_max = 1.0
	var sc := Curve.new()
	sc.add_point(Vector2(0, 1))
	sc.add_point(Vector2(1, 0))
	_sparks.scale_amount_curve = sc
	var sm := BoxMesh.new()
	sm.size = Vector3(0.03, 0.03, 0.26)
	_spark_mat = StandardMaterial3D.new()
	_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spark_mat.albedo_color = Color.WHITE
	sm.material = _spark_mat
	_sparks.mesh = sm
	_sparks.particle_flag_align_y = true
	_sparks.position.y = 1.2
	stage.add_child(_sparks)

	var key := DirectionalLight3D.new()
	key.light_energy = 1.3
	key.rotation_degrees = Vector3(-50, 30, 0)
	key.shadow_enabled = true
	stage.add_child(key)
	for spec in [[Vector3(-5, 3.2, 1), PINK, 6.0], [Vector3(5, 3.5, -3), CYAN, 6.0], [Vector3(0, 5, 3), Color.WHITE, 2.5]]:
		var o := OmniLight3D.new()
		o.position = spec[0]
		o.light_color = spec[1]
		o.light_energy = spec[2]
		o.omni_range = 14.0
		stage.add_child(o)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	stage.add_child(_cam)
	_cam.current = true


# --- UI ------------------------------------------------------------------------------------------

func _build_ui() -> void:
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ui)
	# Vignette + a floor fade so the card text reads over the stage.
	_ui.add_child(_vignette())
	var floor_fade := _gradient(Color(0.01, 0.0, 0.03, 0.0), Color(0.01, 0.0, 0.03, 0.85))
	floor_fade.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	floor_fade.offset_top = -430
	_ui.add_child(floor_fade)
	_safe = Control.new()
	_safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(_safe)

	_head_cap = _label(_safe, _body, 26, Color(PINK, 0.95))
	_place(_head_cap, Control.PRESET_TOP_LEFT, 120, 64, 700, 36)
	_head = _label(_safe, _display, 84, Color.WHITE)
	_place(_head, Control.PRESET_TOP_LEFT, 114, 96, 900, 104)
	_count = _label(_safe, _body, 24, Color(1, 1, 1, 0.6))
	_place(_count, Control.PRESET_TOP_LEFT, 120, 200, 700, 32)
	_wallet = _label(_safe, _display, 34, GOLD)
	_wallet.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(_wallet, Control.PRESET_TOP_RIGHT, -520, 70, 400, 44)

	_teaser = _label(_safe, _semi, 28, Color(1, 1, 1, 0.75))
	_teaser.text = "A NEW CAR, A PART OR CREDITS.  RARITY SHOWS WHEN IT OPENS."
	_teaser.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_teaser, Control.PRESET_CENTER_BOTTOM, -700, -268, 1400, 40)

	# Reveal card (bottom centre): rarity tag, swatch + name, one detail line.
	_card = Control.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_card, Control.PRESET_CENTER_BOTTOM, -900, -462, 1800, 270)
	_safe.add_child(_card)
	_tag = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = GOLD
	sb.skew = Vector2(0.25, 0)
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	_tag.add_theme_stylebox_override("panel", sb)
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag_label = _label(_tag, _display, 34, INK)
	_tag_label.remove_theme_color_override("font_shadow_color")
	_tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.add_child(_tag)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 26)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(row, Control.PRESET_TOP_LEFT, 0, 58, 1800, 132)
	_card.add_child(row)
	_swatch = Panel.new()
	_swatch.custom_minimum_size = Vector2(84, 84)
	_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_swatch)
	_name = _label(row, _display, 112, Color.WHITE)
	_name.add_theme_constant_override("outline_size", 12)
	_name.add_theme_color_override("font_outline_color", Color(INK, 0.9))
	_sub = _label(_card, _semi, 30, Color(1, 1, 1, 0.82))
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_sub, Control.PRESET_TOP_LEFT, 0, 196, 1800, 44)

	_buttons = HBoxContainer.new()
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 36)
	_place(_buttons, Control.PRESET_CENTER_BOTTOM, -700, -196, 1400, 130)
	_safe.add_child(_buttons)

	_toast = _label(_safe, _display, 30, Color(0.55, 1.0, 0.2))
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_toast, Control.PRESET_CENTER_BOTTOM, -700, -62, 1400, 42)
	_toast.modulate.a = 0.0

	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(1, 1, 1, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_flash)
	_apply_safe_area()


## Phones: keep text and buttons inside the display's safe area (notch, home bar).
func _apply_safe_area() -> void:
	var vp := get_viewport().get_visible_rect().size if get_viewport() else Vector2(1920, 1080)
	var r := Rect2(Vector2.ZERO, vp)
	if OS.has_feature("mobile"):
		r = TouchLayout.safe_rect_in_viewport(Vector2(DisplayServer.window_get_size()),
			Rect2(DisplayServer.get_display_safe_area()), vp)
	_safe.offset_left = r.position.x
	_safe.offset_top = r.position.y
	_safe.offset_right = r.end.x - vp.x
	_safe.offset_bottom = r.end.y - vp.y


## Buttons: [[text, key hint], ...]; the first is the primary (pink, skewed), focused by default.
func _set_buttons(spec: Array) -> void:
	for b in _buttons.get_children():
		b.queue_free()
	_btns.clear()
	_hints.clear()
	for i in spec.size():
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_buttons.add_child(col)
		var b := Button.new()
		b.text = String(spec[i][0])
		b.focus_mode = Control.FOCUS_NONE  # focus is drawn by us (works the same for keys, pad, touch)
		b.add_theme_font_override("font", _display)
		b.add_theme_font_size_override("font_size", 40)
		b.custom_minimum_size = Vector2(maxf(300.0, 30.0 * b.text.length() + 110.0), 92.0 if _touch else 84.0)
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		var idx := i
		b.pressed.connect(func(): _press(idx))
		col.add_child(b)
		_btns.append(b)
		var h := _label(col, _body, 20, Color(1, 1, 1, 0.5))
		h.text = String(spec[i][1])
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.visible = not _touch
		_hints.append(h)
	_focus = 0
	_style_buttons()


func _style_buttons() -> void:
	for i in _btns.size():
		var b := _btns[i]
		var on := i == _focus
		var sb := StyleBoxFlat.new()
		sb.skew = Vector2(0.25, 0)
		sb.bg_color = PINK if on else Color(0.04, 0.03, 0.1, 0.8)
		sb.border_color = PINK if on else Color(1, 1, 1, 0.45)
		sb.set_border_width_all(0 if on else 2)
		sb.content_margin_left = 34
		sb.content_margin_right = 34
		sb.shadow_color = Color(PINK, 0.45) if on else Color(0, 0, 0, 0)
		sb.shadow_size = 18 if on else 0
		for s in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(s, sb)
		var fc := Color.WHITE if on else Color(1, 1, 1, 0.85)
		for s in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(s, fc)
		b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.4))


func _refresh_count() -> void:
	var left := profile.crates.size() if demo == "" else (1 if phase == Phase.CLOSED else 0)
	if phase == Phase.CLOSED:
		_count.text = "%d CRATE%s TO OPEN" % [left, "" if left == 1 else "S"]
	else:
		_count.text = "%d MORE TO OPEN" % left if left > 0 else "ALL CRATES OPENED"


func _refresh_wallet() -> void:
	_wallet.text = "%s CR" % UnlockCatalog._fmt(profile.credits)


# --- flow ----------------------------------------------------------------------------------------

func _press(i: int) -> void:
	_focus = i
	_style_buttons()
	match phase:
		Phase.CLOSED:
			if i == 0:
				open()
			else:
				UiSfx.play("ui_back")
				finished.emit()
		Phase.OPENING:
			skip()
		Phase.REVEAL:
			if _ot < CARD_END:
				skip()
				return
			var label := _btns[i].text
			if label == "EQUIP" or label == "DRIVE IT":
				equip()
			elif not _btns[i].disabled:
				continue_on()


## Start opening: the reward is granted (and saved) now, before any animation plays.
func open() -> void:
	if phase != Phase.CLOSED:
		return
	if demo != "":
		result = Crates.grant(profile, crate)
	else:
		result = Crates.open_next(profile)
		ProfileStore.save_current()
	print("CRATE_OPEN level=%d kind=%s id=%s tier=%s credits=%d duplicate=%s demo=%s" % [int(crate.level),
		result.kind, result.id, result.tier, int(result.credits), result.dupe, demo != ""])
	phase = Phase.OPENING
	_ot = 0.0
	_refresh_count()
	_teaser.visible = false
	_set_buttons([["SKIP", "ENTER · A"]])
	UiSfx.play("ui_open")


## Jump to the end of the open sequence (any time after OPEN).
func skip() -> void:
	if phase == Phase.CLOSED:
		return
	if not _burst_done:
		_burst()
	_ot = CARD_END
	_update_open(0.0)


func equip() -> void:
	var id := String(result.get("id", ""))
	var it := UnlockCatalog.get_item(id)
	if it.is_empty():
		return
	var msg := ""
	if String(it.slot) == "car":
		var car := String(it.car)
		CarCatalog.chosen = car
		if demo == "":
			GarageStore.save_last(car)
		msg = "%s IS YOUR RIDE" % String(it.name).to_upper()
	else:
		var car := _display_car()
		profile.equip(car, id)
		if demo == "":
			ProfileStore.save_current()
		msg = "FITTED TO %s" % String(CarCatalog.spec(car).name).to_upper()
	UiSfx.play("ui_confirm")
	_say(msg)
	_btns[0].text = "EQUIPPED"
	_btns[0].disabled = true
	_focus = 1
	_style_buttons()


func continue_on() -> void:
	UiSfx.play("ui_confirm")
	if demo == "" and not profile.crates.is_empty():
		_next()
	else:
		finished.emit()


func _say(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.5)


## The car a part is shown on (and fitted to): the car the player drives now.
func _display_car() -> String:
	return CarCatalog.current_id()


# --- animation -----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if phase == Phase.CLOSED:
		_update_closed()
		if autoopen >= 0.0 and _t >= autoopen:
			open()
	else:
		_ot += delta
		_update_open(delta)


## Waiting crate: drops in (gravity, squash on landing), then a small jiggle + sway while it waits.
func _update_closed() -> void:
	var b := _box.body
	var drop := _seg(_t, DROP[0], DROP[1])
	var land := _seg(_t, DROP[1], DROP[1] + 0.35)
	b.position.y = 3.2 * (1.0 - drop * drop)
	var squash := 0.0
	if drop >= 1.0:
		squash = 0.16 * sin(land * PI) * (1.0 - land) * 1.6 + 0.02 * _wave(_t, 0.32) * clampf(land * 2.0 - 1.0, 0.0, 1.0)
	b.scale = Vector3(1.0 / pow(1.0 - squash, 0.6), 1.0 - squash, 1.0 / pow(1.0 - squash, 0.6))
	_box.rotation.y = deg_to_rad(-18.0 + 7.0 * _wave(_t, 4.2))
	b.rotation.z = deg_to_rad(0.8 * _wave(_t, 0.64)) * clampf(land, 0.0, 1.0)
	_box.set_glow(PINK, 0.08 + 0.06 * (0.5 + 0.5 * _wave(_t, 2.0)))


func _update_open(_delta: float) -> void:
	var tier := String(result.get("tier", "common"))
	var tc := Crates.color_of(tier)
	var b := _box.body
	if _ot < BURST:
		# Anticipation: shake bursts that grow, a crouch, the glow turning to the rarity colour.
		var k := _seg(_ot, SHAKE[0], SHAKE[1])
		var amp := lerpf(1.5, 7.5, k * k)
		var beat := 0.5 + 0.5 * sin(_ot * TAU * lerpf(5.0, 11.0, k))
		b.rotation.z = deg_to_rad(amp * sin(_ot * 47.0) * beat)
		b.rotation.x = deg_to_rad(amp * 0.5 * sin(_ot * 39.0 + 1.3) * beat)
		var crouch := 0.06 * k
		b.scale = Vector3(1.0 + crouch * 0.6, 1.0 - crouch, 1.0 + crouch * 0.6)
		b.position.y = 0.0
		_box.set_glow(PINK.lerp(tc, clampf(k * 1.4, 0.0, 1.0)), k)
		_ring_mat.albedo_color = (PINK.lerp(tc, k)) * (2.2 + 2.0 * k)
		var tick := int(_ot * lerpf(4.0, 10.0, k))
		if tick != _shake_tick:
			_shake_tick = tick
			UiSfx.play("ui_tick", -14.0 + 8.0 * k)
		return
	if not _burst_done:
		_burst()
	# Burst: sides fall, lid launched, beam + shockwave fade, the reward rises in the beam.
	var sp := _seg(_ot, SIDES[0], SIDES[1])
	_box.set_open(sp)
	b.rotation = Vector3.ZERO
	var settle := _seg(_ot, BURST, BURST + 0.3)
	b.scale = Vector3.ONE * (1.0 + 0.08 * sin(settle * PI))
	_box.set_glow(tc, 1.0 - _seg(_ot, BURST, BURST + 1.2))
	var fade_box := _seg(_ot, SHRINK[0], SHRINK[1])
	_box.visible = fade_box < 1.0
	_box.scale = Vector3.ONE * maxf(0.001, 1.0 - fade_box * fade_box)
	var bf := _seg(_ot, BURST, BURST + 1.6)
	_beam_mat.albedo_color = Color(tc, (1.0 - bf) * 0.8 + 0.05)
	_beam.scale = Vector3(1.0 + 0.4 * bf, 1.0, 1.0 + 0.4 * bf)
	var wf := _seg(_ot, BURST, BURST + 0.7)
	_shock.scale = Vector3(1.0 + 7.0 * _out(wf), 0.08, 1.0 + 7.0 * _out(wf))
	_shock_mat.albedo_color = Color(tc * 1.5, 1.0 - wf)
	var fl := _seg(_ot, BURST, BURST + 0.32)
	_flash.color = Color(Color.WHITE.lerp(tc, 0.25), 0.62 * (1.0 - fl) * (1.0 - fl))
	_ring_mat.albedo_color = tc * (2.2 + 3.0 * (1.0 - bf))
	# Reward: rises out of the beam with an ease-out, turntable spin.
	var rp := _out(_seg(_ot, RISE[0], RISE[1]))
	if _reward:
		_reward.position.y = lerpf(-0.2, 0.0, rp) + (0.0 if result.kind != "credits" else 1.02 + 0.08 * _wave(_ot, 2.4))
		var s: float = _reward.get_meta("base_scale", 1.0)
		var grow := _seg(_ot, RISE[0], RISE[1])
		_reward.visible = grow > 0.0
		_reward.scale = Vector3.ONE * s * maxf(0.001, lerpf(0.25, 1.0, _back(grow)))
		_reward.rotation.y = 0.5 + _ot * (0.35 if result.kind != "credits" else 1.6) + (1.0 - rp) * 2.2
	# Camera eases back so the whole reward fits above the card.
	var cp := _inout(_seg(_ot, BURST, RISE[1] + 0.3))
	_cam.position = Vector3(0, 2.35, 7.6).lerp(Vector3(0, 2.15, 8.1), cp)
	_cam.look_at(Vector3(0, 0.95, 0).lerp(Vector3(0, -0.2, 0), cp), Vector3.UP)
	# Card: tag pops, name rises, detail fades, buttons arrive.
	var c1 := _seg(_ot, CARD, CARD + 0.28)
	var c2 := _seg(_ot, CARD + 0.08, CARD + 0.42)
	var c3 := _seg(_ot, CARD + 0.18, CARD + 0.52)
	_card.visible = true
	_tag.modulate.a = c1
	_tag.scale = Vector2.ONE * lerpf(1.35, 1.0, _back(c1))
	_name.get_parent().modulate.a = c2
	(_name.get_parent() as Control).position.y = 58.0 + 26.0 * (1.0 - _out(c2))
	_sub.modulate.a = c3
	_buttons.modulate.a = _seg(_ot, CARD + 0.3, CARD_END)
	if phase == Phase.OPENING and _ot >= CARD + 0.3:
		phase = Phase.REVEAL
		_reveal_buttons()


## The burst moment: flash, shockwave, sparks, beam, sound; the reward node is built now.
func _burst() -> void:
	_burst_done = true
	var tc := Crates.color_of(String(result.get("tier", "common")))
	_beam.visible = true
	_shock.visible = true
	_spark_mat.albedo_color = tc * 2.5
	_sparks.restart()
	_sparks.emitting = true
	UiSfx.play("unlock", -3.0)
	UiSfx.play("level_up", -6.0)
	if String(result.tier) == "legendary":
		UiSfx.play("new_best", -6.0)
	_build_reward()
	_fill_card()


func _build_reward() -> void:
	if _reward:
		_reward.queue_free()
	var kind := String(result.kind)
	if kind == "credits":
		_reward = _coin()
		_reward.set_meta("base_scale", 1.0)
	else:
		var it := UnlockCatalog.get_item(String(result.id))
		var car := String(it.car) if kind == "car" else _display_car()
		var body := CarCatalog.build(car, false)
		var lo := profile.loadout(car)
		if kind == "part" and lo.has(String(it.slot)):
			lo[String(it.slot)] = String(it.id)  # show the new part fitted
		var he: Vector2 = body.get_meta("half_extents")
		body.set_meta("base_scale", clampf(2.2 / maxf(he.y, 0.5), 1.0, 1.3))
		_turntable.add_child(body)
		CarStyle.apply(body, car, lo, profile.plate(car))
		_reward = body
	if _reward.get_parent() == null:
		_turntable.add_child(_reward)
	_reward.scale = Vector3.ONE * 0.001
	_reward.visible = false


## Gold credits coin: a thick metal disc on edge with a CR mark on both faces.
func _coin() -> Node3D:
	var root := Node3D.new()
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.05
	cm.bottom_radius = 1.05
	cm.height = 0.2
	cm.radial_segments = 64
	disc.mesh = cm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(1.0, 0.76, 0.3)
	gm.metallic = 1.0
	gm.roughness = 0.18
	gm.emission_enabled = true
	gm.emission = Color(1.0, 0.6, 0.15)
	gm.emission_energy_multiplier = 0.35
	disc.material_override = gm
	disc.rotation.x = PI * 0.5
	root.add_child(disc)
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.86
	tm.outer_radius = 0.94
	tm.rings = 64
	rim.mesh = tm
	rim.material_override = gm
	rim.rotation.x = PI * 0.5
	rim.scale = Vector3(1, 3.2, 1)
	root.add_child(rim)
	for s in [1.0, -1.0]:
		var l := Label3D.new()
		l.text = "CR"
		l.font = _display
		l.font_size = 220
		l.pixel_size = 0.004
		l.modulate = Color(0.35, 0.2, 0.02)
		l.outline_size = 0
		l.position = Vector3(0, 0, s * 0.105)
		l.rotation.y = 0.0 if s > 0.0 else PI
		root.add_child(l)
	return root


func _fill_card() -> void:
	var kind := String(result.kind)
	var tier := String(result.tier)
	var tc := Crates.color_of(tier)
	(_tag.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = tc
	var it := UnlockCatalog.get_item(String(result.id))
	match kind:
		"car":
			_tag_label.text = "%s  ·  NEW CAR" % Crates.TIER_NAMES[tier]
			_name.text = String(it.name).to_upper()
			_sub.text = String(CarCatalog.spec(String(it.car)).tagline).to_upper()
			_swatch.visible = false
		"part":
			_tag_label.text = "%s  ·  %s" % [Crates.TIER_NAMES[tier], String(UnlockCatalog.SLOT_NAMES[it.slot])]
			_name.text = String(it.name).to_upper()
			var tab := ""
			for t in UnlockCatalog.TABS:
				if UnlockCatalog.TABS[t].has(String(it.slot)):
					tab = t
			_sub.text = "NEW IN YOUR GARAGE  ·  %s TAB  ·  WORTH %s CR" % [tab, UnlockCatalog._fmt(int(it.price))]
			_swatch.visible = true
			var sw := StyleBoxFlat.new()
			sw.bg_color = GarageSwatch.color_of(it)
			sw.set_corner_radius_all(10)
			sw.border_color = Color(1, 1, 1, 0.9)
			sw.set_border_width_all(3)
			sw.shadow_color = Color(sw.bg_color, 0.6)
			sw.shadow_size = 14
			_swatch.add_theme_stylebox_override("panel", sw)
		_:
			_tag_label.text = "CREDITS" if not result.dupe else "%s  ·  DUPLICATE" % Crates.TIER_NAMES[tier]
			_name.text = "+%s CR" % UnlockCatalog._fmt(int(result.credits))
			_name.add_theme_color_override("font_color", GOLD)
			_sub.text = ("ALREADY OWNED %s  ·  PAID OUT IN CREDITS" % String(it.get("name", "")).to_upper()) if result.dupe \
				else "EVERYTHING FOR THIS LEVEL IS YOURS  ·  SPEND IT IN THE GARAGE"
			_swatch.visible = false
	if kind != "credits":
		_name.add_theme_color_override("font_color", Color.WHITE)
	_tag.size = Vector2.ZERO
	_tag.reset_size()
	var w := _tag.get_combined_minimum_size().x
	_place(_tag, Control.PRESET_TOP_LEFT, 900.0 - w * 0.5, 0, w, 48)
	_tag.pivot_offset = Vector2(w * 0.5, 24)
	_refresh_wallet()


func _reveal_buttons() -> void:
	var more := demo == "" and not profile.crates.is_empty()
	var cont := "NEXT CRATE  (%d)" % profile.crates.size() if more else "CONTINUE"
	if String(result.kind) == "credits":
		_set_buttons([[cont, "ENTER · A"]])
	else:
		var label := "DRIVE IT" if String(result.kind) == "car" else "EQUIP"
		_set_buttons([[label, "ENTER · A"], [cont, "ESC · B"]])


# --- input ---------------------------------------------------------------------------------------

func _unhandled_input(e: InputEvent) -> void:
	var key := e as InputEventKey
	var pad := e as InputEventJoypadButton
	var act := e as InputEventAction
	var pressed: bool = (key != null and key.pressed and not key.echo) or (pad != null and pad.pressed) or (act != null and act.pressed)
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	var accept: bool = (key and key.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]) or (pad and pad.button_index == JOY_BUTTON_A) \
		or (act and String(act.action) == "ui_accept")
	var back: bool = (key and key.physical_keycode == KEY_ESCAPE) or (pad and pad.button_index == JOY_BUTTON_B) \
		or (act and String(act.action) in ["pause", "ui_cancel"])
	var left: bool = (key and key.physical_keycode in [KEY_LEFT, KEY_A]) or (pad and pad.button_index == JOY_BUTTON_DPAD_LEFT)
	var right: bool = (key and key.physical_keycode in [KEY_RIGHT, KEY_D]) or (pad and pad.button_index == JOY_BUTTON_DPAD_RIGHT)
	if phase == Phase.OPENING or (phase == Phase.REVEAL and _ot < CARD_END):
		if accept or back:
			skip()
		return
	if left or right:
		if _btns.size() > 1:
			_focus = posmod(_focus + (1 if right else -1), _btns.size())
			if _btns[_focus].disabled:
				_focus = posmod(_focus + 1, _btns.size())
			UiSfx.play("ui_move")
			_style_buttons()
	elif accept:
		_press(_focus)
	elif back:
		_press(_btns.size() - 1)


# --- helpers -------------------------------------------------------------------------------------

## Window [a, b] of a clock as 0..1.
static func _seg(t: float, a: float, b: float) -> float:
	return clampf((t - a) / maxf(b - a, 0.0001), 0.0, 1.0)


static func _wave(t: float, period: float) -> float:
	return sin(t / period * TAU)


static func _out(p: float) -> float:
	return 1.0 - pow(1.0 - p, 3.0)


static func _inout(p: float) -> float:
	return 3.0 * p * p - 2.0 * p * p * p


static func _back(p: float) -> float:
	var c := 1.70158
	return 1.0 + (c + 1.0) * pow(p - 1.0, 3.0) + c * pow(p - 1.0, 2.0)


func _vignette() -> TextureRect:
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(0, 0, 0, 0.0))
	g.gradient.set_color(1, Color(0.01, 0.0, 0.03, 0.75))
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.45)
	g.fill_to = Vector2(1.15, 1.1)
	var r := TextureRect.new()
	r.texture = g
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _gradient(top: Color, bottom: Color) -> TextureRect:
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, top)
	g.gradient.set_color(1, bottom)
	g.fill_from = Vector2(0, 0)
	g.fill_to = Vector2(0, 1)
	var r := TextureRect.new()
	r.texture = g
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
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

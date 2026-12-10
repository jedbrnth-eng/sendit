# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name ScreenFx extends CanvasLayer
## Screen-space juice between the speed post pass (layer -1) and the HUD:
##   * a screen-edge flash in the live combo's heat colour on every scored gap
##   * the police lights: red/blue strobing in from every screen edge while a cop is close (the only
##     police screen effect: PursuitHud draws none), in step with the light bars (LightBar.strobe)
##   * slow-mo: a white hit flash and letterbox bars that slide in and out
##   * world-anchored score pop-ups ("+250") that float up off the car you just passed
## One full-screen ColorRect + one small shader for the edge, lights and hit (hidden when all three
## are off, so it costs no fill on phones), a few Labels for the pop-ups.

const BODY := "res://assets/fonts/ChakraPetch-Bold.ttf"
const DISPLAY := "res://assets/fonts/RussoOne-Regular.ttf"
const MAX_POPS := 6
const GLOW := 0.3                 # police lights between flashes (share of full)
const POP_PAD_CLEAR := 380.0      # touch: pop-ups stay this far above the bottom (the pads' row)
const SHADER := """
shader_type canvas_item;
uniform vec4 tint : source_color = vec4(1.0, 0.82, 0.35, 1.0);
uniform float amount = 0.0;      // combo edge flash 0..1
uniform float red = 0.0;         // police light: red strobe x wash strength 0..1 (LightBar.strobe)
uniform float blue = 0.0;        // police light: blue strobe x wash strength 0..1
uniform float hit = 0.0;         // slow-mo white hit 0..1
void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 d = (UV - 0.5) * vec2(1.78, 1.0);
	float e = smoothstep(0.68, 1.1, length(d) * 1.1);
	vec3 col = tint.rgb * amount * e;
	float a = amount * e;
	// Police lights: one frame of light on every screen edge, sized in screen heights so 16:9
	// desktop, 19.5:9 phones and 4:3 iPads all get the same band (no aspect assumed); red washes
	// in from the left half, blue from the right, flashing in step with the cop cars' light bars.
	float dist = min(min(UV.x, 1.0 - UV.x) * aspect, min(UV.y, 1.0 - UV.y));
	float frame = pow(1.0 - smoothstep(0.0, 0.34, dist), 1.6);
	float side = smoothstep(0.32, 0.0, min(UV.x, 1.0 - UV.x) * aspect / max(aspect, 1.0)) * 0.35;
	float pe = clamp(frame + side, 0.0, 1.0);
	float r = red * (1.0 - smoothstep(0.3, 0.7, UV.x));
	float b = blue * smoothstep(0.3, 0.7, UV.x);
	float pa = pe * max(r, b) * 0.7;
	col += (vec3(1.0, 0.08, 0.1) * r + vec3(0.15, 0.35, 1.0) * b) / max(r + b, 0.001) * pa;
	a += pa;
	col += vec3(1.0) * hit;
	a += hit;
	COLOR = vec4(col / max(a, 0.001), clamp(a, 0.0, 1.0));
}
"""

var _mat: ShaderMaterial
var _amount := 0.0
var _wash := 0.0
var _wash_target := 0.0
var _t := 0.0                     # police strobe clock (real seconds)
var _rect: ColorRect
var _hit := 0.0
var _bars: Array[ColorRect] = []
var _bar_k := 0.0
var _bar_target := 0.0
var _pops: Control
var _body: Font
var _display: Font
var _touch := false
var pops_shown := 0               # world pop-ups spawned (proof logs / tests)


func _ready() -> void:
	layer = 0
	_touch = TouchControls.wanted()
	_body = load(BODY)
	_display = load(DISPLAY)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	rect.material = _mat
	rect.name = "EdgeLights"
	rect.visible = false
	add_child(rect)  # a direct child of the layer: never inset to the safe area, edge to edge
	_rect = rect
	for top in [true, false]:
		var b := ColorRect.new()
		b.color = Color(0, 0, 0, 0.92)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		b.visible = false
		add_child(b)
		_bars.append(b)
	_pops = Control.new()
	_pops.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pops.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pops)


## Edge flash in the combo's colour, strength 0..1.
func combo_flash(color: Color, strength: float) -> void:
	if not FxConfig.flash:
		return
	_mat.set_shader_parameter("tint", color)
	_amount = maxf(_amount, clampf(strength, 0.0, 1.0))


## Police lights target 0..1 (eases toward it). Off with Settings > GAME FEEL > FLASH.
func set_wash(strength: float) -> void:
	_wash_target = strength if FxConfig.flash else 0.0


## Slow-mo started (true) / ended (false): hit flash + letterbox bars.
func slowmo(on: bool) -> void:
	_bar_target = 1.0 if on else 0.0
	if on and FxConfig.flash:
		_hit = 0.32


## "+250" floating up off a world position, in the call-out's colour.
func world_pop(world_pos: Vector3, text: String, color: Color, big: bool) -> void:
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	if cam == null or cam.is_position_behind(world_pos):
		return
	if _pops.get_child_count() >= MAX_POPS:
		_pops.get_child(0).queue_free()
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _display if big else _body)
	l.add_theme_font_size_override("font_size", 46 if big else 36)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.1, 0.9))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_meta("world", world_pos)
	l.set_meta("age", 0.0)
	_pops.add_child(l)
	l.size = l.get_minimum_size()
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2.ONE * 1.7
	_place_pop(l, cam)
	pops_shown += 1


func _place_pop(l: Label, cam: Camera3D) -> void:
	var wp: Vector3 = l.get_meta("world")
	var age: float = l.get_meta("age")
	if cam.is_position_behind(wp):
		l.visible = false
		return
	var p := cam.unproject_position(wp + Vector3(0, 1.4 + age * 1.6, 0))
	# Keep it on screen: a car passed at the edge still shows its points.
	var vs := get_viewport().get_visible_rect().size
	var area := Rect2(Vector2.ZERO, vs)
	var bottom := vs.y - l.size.y
	if _touch:  # phones: inside the safe area and above the touch pads
		area = MobileSafeArea.rect(get_viewport())
		bottom = area.end.y - POP_PAD_CLEAR
	p.x = clampf(p.x, area.position.x + l.size.x * 0.6, area.end.x - l.size.x * 0.6)
	p.y = clampf(p.y, l.size.y + 160.0, bottom)
	l.position = p - l.size * 0.5 - Vector2(0, age * 90.0)


## Is the full-screen pass drawing anything this frame? (Hidden otherwise: no fill cost.)
func lights_on() -> bool:
	return _amount > 0.002 or _wash > 0.002 or _hit > 0.002


## Current police light strength 0..1 (tests / proof logs).
func wash() -> float:
	return _wash


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)  # fades run in real time through slow-mo
	_amount = maxf(0.0, _amount - real * 2.2)
	_wash = lerpf(_wash, _wash_target, clampf(real * 3.0, 0.0, 1.0))
	if _wash < 0.002 and _wash_target == 0.0:
		_wash = 0.0
	_t += real
	_hit = maxf(0.0, _hit - real * 2.0)
	_mat.set_shader_parameter("amount", _amount)
	# A steady glow under the light-bar flashes, so the wash never blinks fully off between them.
	_mat.set_shader_parameter("red", _wash * maxf(LightBar.strobe(0, _t), GLOW))
	_mat.set_shader_parameter("blue", _wash * maxf(LightBar.strobe(1, _t), GLOW))
	_mat.set_shader_parameter("hit", _hit)
	_rect.visible = lights_on()
	_bar_k = move_toward(_bar_k, _bar_target, real * 5.0)
	if get_viewport() == null:
		return
	var vs := get_viewport().get_visible_rect().size
	for i in _bars.size():
		var b := _bars[i]
		b.visible = _bar_k > 0.0
		var h := vs.y * 0.085 * _bar_k * _bar_k * (3.0 - 2.0 * _bar_k)
		if i == 0:
			b.offset_top = 0.0
			b.offset_bottom = h
		else:
			b.offset_top = -h
			b.offset_bottom = 0.0
	var cam := get_viewport().get_camera_3d()
	for l: Label in _pops.get_children():
		var age: float = l.get_meta("age") + real
		l.set_meta("age", age)
		if age > 1.0 or cam == null:
			l.queue_free()
			continue
		l.scale = Vector2.ONE * lerpf(1.7, 1.0, clampf(age / 0.14, 0.0, 1.0))
		l.modulate.a = clampf((1.0 - age) / 0.35, 0.0, 1.0)
		_place_pop(l, cam)

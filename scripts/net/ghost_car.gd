# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name GhostCar extends Node3D
## A rival on your road: their real garage car and paint, see-through, with a glow pool in their
## grid colour under it and a name tag ("P2 SNIPZ") above. Visual only: no collision, traffic and
## police never see it. MpRace moves it from the rival's interpolated state every frame.
## Lights the style adds (underglow omni) are removed: ghosts must stay cheap (tools/perf.sh).

const ALPHA := 0.42  # GeometryInstance3D.transparency of the body (0 = solid)

var peer_id := 0
var slot := 0
var car_id := ""
var display_name := "RACER"
var car: CarBody
var tag: Label3D
var bubble: Label3D
var _pool: MeshInstance3D
var _bubble_t := 0.0
var _out := false


static func make(id: int, info: Dictionary) -> GhostCar:
	var g := GhostCar.new()
	g.peer_id = id
	g.slot = int(info.get("slot", 0))
	g.car_id = String(info.get("car", CarCatalog.ids()[0]))
	g.display_name = String(info.get("name", "RACER"))
	g.name = "Ghost%d" % id
	g._build(info.get("loadout", {}))
	return g


func _build(loadout: Dictionary) -> void:
	var col := NetRoom.slot_color(slot)
	car = CarCatalog.build(car_id)
	add_child(car)
	CarStyle.apply(car, car_id, loadout, display_name.substr(0, PlateText.MAX_LEN))
	_ghostify(car)
	var half: Vector2 = car.get_meta("half_extents", Vector2(1.0, 2.3))
	# Glow pool: an unshaded additive quad on the road in the rival's colour, readable in a mirror
	# and at distance without a light.
	_pool = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(half.x * 2.0 + 1.6, half.y * 2.0 + 2.0)
	q.orientation = PlaneMesh.FACE_Y
	_pool.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(col, 0.55)
	m.albedo_texture = _pool_tex()
	_pool.material_override = m
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pool.position.y = 0.04
	add_child(_pool)
	tag = Label3D.new()
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.fixed_size = true
	tag.pixel_size = 0.0011
	tag.font_size = 30
	tag.outline_size = 10
	tag.font = load("res://assets/fonts/RussoOne-Regular.ttf")
	tag.modulate = col
	tag.outline_modulate = Color(0.02, 0.0, 0.05, 0.85)
	tag.position.y = 2.3
	tag.text = display_name
	add_child(tag)
	bubble = Label3D.new()
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.no_depth_test = true
	bubble.fixed_size = true
	bubble.pixel_size = 0.0014
	bubble.font_size = 34
	bubble.outline_size = 12
	bubble.font = load("res://assets/fonts/RussoOne-Regular.ttf")
	bubble.modulate = Color.WHITE
	bubble.outline_modulate = Color(col, 0.9)
	bubble.position.y = 3.0
	bubble.visible = false
	add_child(bubble)


## See-through body, no shadows, no lights (style underglow omni removed).
static func _ghostify(n: Node) -> void:
	for c in n.get_children():
		_ghostify(c)
	if n is Light3D:
		n.queue_free()
	elif n is GeometryInstance3D:
		var gi := n as GeometryInstance3D
		gi.transparency = ALPHA
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static var _pool_texture: GradientTexture2D


static func _pool_tex() -> GradientTexture2D:
	if _pool_texture == null:
		var g := GradientTexture2D.new()
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(1.0, 0.5)
		g.width = 64
		g.height = 64
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
		g.gradient = gr
		_pool_texture = g
	return _pool_texture


static func release() -> void:
	_pool_texture = null


## Place it: road position (x, z), heading, speed (wheel spin), and the tag text.
func drive(x: float, z: float, yaw: float, speed: float, delta: float) -> void:
	position = Vector3(x, 0.0, z)
	rotation.y = yaw
	if car:
		car.roll(speed, delta)
	if _bubble_t > 0.0:
		_bubble_t -= delta
		bubble.visible = _bubble_t > 0.0
		bubble.modulate.a = clampf(_bubble_t / 0.4, 0.0, 1.0)


func set_place(place: int) -> void:
	tag.text = ("P%d  %s" % [place, display_name]) if place > 0 else display_name
	if _out:
		tag.text = "OUT  " + display_name


func set_out(on: bool) -> void:
	_out = on
	visible = not on
	tag.modulate = Color(NetRoom.slot_color(slot), 0.45 if on else 1.0)


func show_emote(text: String) -> void:
	bubble.text = text
	bubble.visible = true
	_bubble_t = 2.6

# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name WorldScenery extends Node3D
## Set-piece scenery streamed with the highway (Highway owns it and calls update_stream): a fixed
## 3.6 km rhythm of construction zones, tunnels, a cable-stayed bridge, an electronic toll plaza and
## variable-message signs, plus lit billboards with fictional ads on the plain stretches. Tunnel and
## bridge chunks swap the Highway's baked furniture set (tunnel shell / bridge deck), everything else
## lives here. Visual only: nothing on the lanes or the shoulder, no collision. Repeated props are
## MultiMeshes, small ones get visibility ranges, so a chunk adds a handful of draws.
## Layout is a pure function of the chunk index (tests/test_world_scenery.gd).

const CYCLE := 36                  # chunks (3.6 km) per rhythm
## Chunk index (mod CYCLE) -> zone. Never on a route-sign gantry (mod 6 == 2) or a lane-signal
## gantry (mod 6 == 5) chunk; the first chunks around the spawn stay plain.
const ZONES := {6: "works", 7: "works", 9: "tunnel", 10: "tunnel", 12: "toll", 15: "vms",
	18: "bridge", 19: "bridge", 21: "vms", 24: "works", 25: "works", 27: "tunnel", 28: "tunnel", 33: "vms"}
const TUNNEL_H := 7.6              # ceiling height (Highway tunnel set)
const BB_X := 17.5                 # billboard pole beyond the road edge
const BB_W := 12.0
const BB_H := 4.5
const BB_Y := 12.5                 # panel centre height
const BB_VIS := 900.0
const SMALL_VIS := 320.0
## Fictional brands only (some in-jokes on the game's own name). [brand, line, bg0, bg1, accent, fg, art]
const ADS := [
	["TRIP 777", "LUCKY NIGHTS  ·  EXIT 21", Color(0.22, 0.0, 0.03), Color(0.55, 0.02, 0.06), Color(1.0, 0.78, 0.2), Color(1.0, 0.88, 0.45), 3.0],
	["SENDIT", "NO HESITATION.", Color(0.01, 0.01, 0.012), Color(0.04, 0.05, 0.03), Color(0.55, 1.0, 0.1), Color(0.75, 1.0, 0.25), 1.0],
	["KAIJU NOODLE", "OPEN ALL NIGHT  ·  24H", Color(0.06, 0.02, 0.0), Color(0.3, 0.08, 0.0), Color(1.0, 0.45, 0.05), Color(1.0, 0.8, 0.5), 0.0],
	["IRONSIDE TYRES", "GRIP THE RAIN", Color(0.0, 0.03, 0.08), Color(0.0, 0.12, 0.25), Color(0.1, 0.8, 1.0), Color(0.85, 0.97, 1.0), 3.0],
	["KOVA BANK", "YOUR MONEY, FASTER", Color(0.02, 0.03, 0.08), Color(0.06, 0.1, 0.25), Color(0.95, 0.95, 1.0), Color(1.0, 1.0, 1.0), 0.0],
	["SILVERMOUTH AIR", "NEON BAY  →  PORT ARDEN  2H", Color(0.12, 0.02, 0.12), Color(0.6, 0.15, 0.25), Color(1.0, 0.55, 0.3), Color(1.0, 0.9, 0.95), 1.0],
	["GHOST FM 88.7", "NIGHT DRIVE HITS", Color(0.05, 0.0, 0.08), Color(0.25, 0.0, 0.3), Color(1.0, 0.2, 0.8), Color(1.0, 0.7, 0.95), 3.0],
	["HALCYON DOCKS", "FERRIES EVERY 20 MIN", Color(0.0, 0.06, 0.06), Color(0.0, 0.2, 0.18), Color(0.3, 1.0, 0.85), Color(0.85, 1.0, 0.97), 1.0],
	["SENDIT", "BRAKES ARE A SUGGESTION", Color(0.02, 0.0, 0.0), Color(0.18, 0.0, 0.02), Color(1.0, 0.15, 0.2), Color(1.0, 0.85, 0.85), 1.0],
	["TRIP 777", "THE HOUSE ALWAYS DRIVES", Color(0.0, 0.0, 0.0), Color(0.12, 0.08, 0.0), Color(1.0, 0.75, 0.1), Color(1.0, 0.85, 0.35), 0.0],
]
## Variable-message sign text per weather: two lines, amber LEDs.
const VMS := {
	"clear": [["SPEED CAMERAS", "IN USE"], ["TAKE A BREAK", "NEXT EXIT 2 KM"], ["SEND IT?", "MAYBE DON'T"]],
	"rain": [["WET ROAD", "REDUCE SPEED"], ["SURFACE WATER", "KEEP YOUR DISTANCE"], ["SPRAY AHEAD", "LIGHTS ON"]],
	"fog": [["FOG", "USE LOW BEAMS"], ["POOR VISIBILITY", "SLOW DOWN"], ["FOG", "NEXT 5 KM"]],
	"dusk": [["SUNSET GLARE", "TAKE CARE"], ["DRIVE SAFE", "ARRIVE HOME"], ["EVENT TONIGHT", "NEON BAY"]],
	"neon": [["EVENT TRAFFIC", "NEON BAY"], ["TRIP 777 EXPO", "EXIT 21"], ["SEND IT?", "MAYBE DON'T"]],
}
const FONT_BRAND := "res://assets/fonts/RussoOne-Regular.ttf"
const FONT_BODY := "res://assets/fonts/ChakraPetch-Bold.ttf"
const TUNNEL_NAMES := ["KOVA TUNNEL", "RIVERGATE TUNNEL", "IRONSIDE TUNNEL"]

var neon := 0.0
var weather := "clear"
var _chunks := {}
var _mats := {}
var _boxes := {}
var _font_brand: Font
var _font_body: Font
var _props := {}          # id -> [Mesh, Material, Transform3D] (for MultiMesh)
var _crane: ArrayMesh
var _pylon: ArrayMesh
var _cable_sets := {}     # side -> ArrayMesh (built once: building them per chunk was a 24 ms hitch)


# --- pure layout -------------------------------------------------------------------------------

static func zone_for(index: int) -> String:
	if index >= -1 and index <= 2:
		return "plain"
	return ZONES.get(posmod(index, CYCLE), "plain")


static func is_first(index: int) -> bool:
	return zone_for(index) != zone_for(index - 1)


static func is_last(index: int) -> bool:
	return zone_for(index) != zone_for(index + 1)


## Billboards in chunk `index`: [{side, z (local), ad}]. Plain and VMS stretches only.
static func billboards(index: int, neon_v := 0.0) -> Array:
	var out: Array = []
	var z := zone_for(index)
	if z != "plain" and z != "vms":
		return out
	var r := RandomNumberGenerator.new()
	r.seed = hash([index, 9091])
	for side: float in [1.0, -1.0]:
		if r.randf() < 0.42 + 0.35 * neon_v:
			out.append({"side": side, "z": r.randf_range(-30.0, 30.0), "ad": r.randi_range(0, ADS.size() - 1)})
	return out


static func vms_lines(index: int, w: String) -> Array:
	var set_: Array = VMS.get(w, VMS["clear"])
	return set_[posmod(floori(float(index) / CYCLE) * 3 + posmod(index, 7), set_.size())]


# --- runtime -----------------------------------------------------------------------------------

func _ready() -> void:
	weather = Weather.current
	neon = float(Weather.get_look("neon"))
	_font_brand = load(FONT_BRAND)
	_font_body = load(FONT_BODY)
	_mats.steel = _std(Color(0.3, 0.31, 0.33), 0.5, 0.8)
	_mats.dark = _std(Color(0.035, 0.035, 0.04), 0.6, 0.3)
	_mats.yellow = _std(Color(0.95, 0.62, 0.05), 0.45, 0.3)
	_mats.concrete = _concrete(Color(0.55, 0.55, 0.53))
	_mats.earth = _std(Color(0.05, 0.06, 0.035), 0.95, 0.0)
	_mats.dirt = _std(Color(0.11, 0.085, 0.06), 0.95, 0.0)
	_mats.lamp = _glow(Color(1.0, 0.92, 0.8), 14.0)
	_mats.amber = _glow(Color(1.0, 0.55, 0.08), 3.2)
	_mats.green = _glow(Color(0.2, 1.0, 0.35), 5.0)
	_mats.red = _glow(Color(1.0, 0.08, 0.05), 6.0)
	_mats.canopy_light = _glow(Color(0.85, 0.92, 1.0), 9.0)
	_mats.cable = _glow(Color(0.75, 0.85, 1.0) if neon < 0.5 else Color(0.4, 0.9, 1.0), 0.9 + neon * 1.5)
	_mats.fascia = _glow(Color(0.02, 0.35, 0.22), 1.2)
	var bm := ShaderMaterial.new()
	bm.shader = load("res://scripts/world/billboard.gdshader")
	bm.set_shader_parameter("neon", neon)
	_mats.board = bm
	var beacon := ShaderMaterial.new()
	beacon.shader = load("res://scripts/world/beacon.gdshader")
	_mats.beacon = beacon
	var amber_beacon := ShaderMaterial.new()
	amber_beacon.shader = beacon.shader
	amber_beacon.set_shader_parameter("color", Color(1.0, 0.5, 0.05))
	amber_beacon.set_shader_parameter("energy", 10.0)
	_mats.amber_beacon = amber_beacon
	_crane = _build_crane()
	_pylon = _build_pylon()
	for side in [-1.0, 1.0]:
		_cable_sets[side] = _cables(side)
	PropKit.warm()


func _std(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _glow(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.BLACK
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m


func _concrete(tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var d := "res://assets/textures/concrete/Concrete042A_2K-JPG_"
	m.albedo_texture = load(d + "Color.jpg")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load(d + "NormalGL.jpg")
	m.roughness_texture = load(d + "Roughness.jpg")
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.25, 0.25, 0.25)
	return m


func update_stream(player_z: float) -> void:
	var r := Highway.chunk_range(player_z)
	for i in range(r.x, r.y + 1):
		if not _chunks.has(i):
			var t0 := Time.get_ticks_usec()
			_build_chunk(i)
			PerfProbe.mark("scenery_chunk:%.1f" % ((Time.get_ticks_usec() - t0) / 1000.0))
	for i in _chunks.keys():
		if i < r.x or i > r.y:
			(_chunks[i] as Node3D).queue_free()
			_chunks.erase(i)


func _build_chunk(index: int) -> void:
	var c := Node3D.new()
	c.name = "Scenery%d" % index
	c.position = Vector3(0, 0, -index * RoadSpec.CHUNK_LEN - RoadSpec.CHUNK_LEN * 0.5)
	add_child(c)
	_chunks[index] = c
	match zone_for(index):
		"tunnel":
			_tunnel(c, index)
		"bridge":
			if is_first(index):
				_bridge_pylons(c)
				_bank(c, RoadSpec.CHUNK_LEN * 0.5)
			if is_last(index):
				_bank(c, -RoadSpec.CHUNK_LEN * 0.5)
		"toll":
			_toll(c, index)
		"works":
			_works(c, index)
		"vms":
			_vms(c, index)
	for b in billboards(index, neon):
		_billboard(c, b.side, b.z, ADS[b.ad])


# --- helpers -----------------------------------------------------------------------------------

func _box(c: Node3D, size: Vector3, pos: Vector3, mat: Material, vis_end := 0.0, shadows := false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	if not _boxes.has(size):
		var b := BoxMesh.new()
		b.size = size
		_boxes[size] = b
	m.mesh = _boxes[size]
	m.material_override = mat
	m.position = pos
	m.visibility_range_end = vis_end
	if not shadows:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.add_child(m)
	return m


func _label(c: Node3D, text: String, font: Font, size: int, pos: Vector3, col: Color, max_w := 0.0,
		px := 0.01, yaw := 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = font
	l.font_size = size
	l.pixel_size = px
	if max_w > 0.0:
		# Label3D draws a little wider than the plain string size (glyph advances + spacing).
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * px * 1.15
		if w > max_w:
			l.pixel_size = px * max_w / w
	l.modulate = col
	l.outline_size = 0
	l.position = pos
	l.rotation.y = yaw
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.add_child(l)
	return l


## [Mesh, Material, Transform3D] of a PropKit prop, for MultiMesh use. Null when not shipped.
func _prop(id: String) -> Array:
	if _props.has(id):
		return _props[id]
	var out: Array = []
	var n := PropKit.make(id, false)
	if n != null:
		var mi := _first_mesh(n, Transform3D.IDENTITY)
		if not mi.is_empty():
			out = mi
		n.free()
	_props[id] = out
	return out


func _first_mesh(n: Node, xf: Transform3D) -> Array:
	var here := xf * (n as Node3D).transform if n is Node3D else xf
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mi := n as MeshInstance3D
		var mat: Material = mi.material_override if mi.material_override else mi.mesh.surface_get_material(0)
		return [mi.mesh, mat, here]
	for ch in n.get_children():
		var r := _first_mesh(ch, here)
		if not r.is_empty():
			return r
	return []


## One MultiMeshInstance3D drawing prop `id` at every transform (chunk-local).
func _multi(c: Node3D, id: String, xfs: Array, vis_end := SMALL_VIS, shadows := false) -> void:
	var p := _prop(id)
	if p.is_empty() or xfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = p[0]
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, (xfs[i] as Transform3D) * (p[2] as Transform3D))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = p[1]
	mmi.visibility_range_end = vis_end
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.add_child(mmi)


func _place(c: Node3D, id: String, pos: Vector3, yaw: float, vis_end := SMALL_VIS) -> Node3D:
	var n := PropKit.make(id, false, vis_end)
	if n == null:
		return null
	n.position = pos
	n.rotation.y = yaw
	c.add_child(n)
	return n


static func _xf(pos: Vector3, yaw := 0.0, s := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s)), pos)


# --- billboards --------------------------------------------------------------------------------

## A lit billboard on a monopole facing the oncoming player (+Z), turned slightly toward the road.
func _billboard(c: Node3D, side: float, z: float, ad: Array) -> void:
	var W := RoadSpec.outer_edge()
	var b := Node3D.new()
	b.position = Vector3(side * (W + BB_X), 0, z)
	b.rotation.y = -side * deg_to_rad(18.0)
	c.add_child(b)
	_box(b, Vector3(0.9, BB_Y - BB_H * 0.5, 0.9), Vector3(0, (BB_Y - BB_H * 0.5) * 0.5, -0.4), _mats.steel, BB_VIS)
	_box(b, Vector3(BB_W + 0.5, BB_H + 0.5, 0.5), Vector3(0, BB_Y, -0.45), _mats.dark, BB_VIS)
	_box(b, Vector3(BB_W + 0.6, 0.12, 1.3), Vector3(0, BB_Y - BB_H * 0.5 - 0.35, 0.45), _mats.steel, BB_VIS)
	for k in 3:
		var lx := -BB_W * 0.5 + BB_W * (0.18 + 0.32 * k)
		_box(b, Vector3(0.08, 0.08, 1.0), Vector3(lx, BB_Y - BB_H * 0.5 - 0.15, 0.9), _mats.steel, BB_VIS)
		_box(b, Vector3(0.5, 0.18, 0.3), Vector3(lx, BB_Y - BB_H * 0.5, 1.35), _mats.lamp, BB_VIS)
	var face := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(BB_W, BB_H)
	face.mesh = q
	face.material_override = _mats.board
	face.position = Vector3(0, BB_Y, -0.18)
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.visibility_range_end = BB_VIS
	face.set_instance_shader_parameter("bg0", ad[2])
	face.set_instance_shader_parameter("bg1", ad[3])
	face.set_instance_shader_parameter("accent", ad[4])
	face.set_instance_shader_parameter("art", ad[6])
	b.add_child(face)
	var fg: Color = ad[5] * (1.8 + neon)
	var brand := _label(b, ad[0], _font_brand, 220, Vector3(0, BB_Y + 0.45, -0.15), fg, BB_W * 0.66, 0.0105)
	brand.visibility_range_end = BB_VIS
	var line := _label(b, ad[1], _font_body, 110, Vector3(0, BB_Y - 1.25, -0.15), (ad[4] as Color) * 1.6 + Color(0.2, 0.2, 0.2), BB_W * 0.66, 0.0085)
	line.visibility_range_end = BB_VIS


# --- variable-message sign ---------------------------------------------------------------------

func _vms(c: Node3D, index: int) -> void:
	var W := RoadSpec.outer_edge()
	var g := Node3D.new()
	g.name = "VMS"
	c.add_child(g)
	var x0 := RoadSpec.MEDIAN_HALF + 0.5
	var x1 := W + 0.4
	var y := 7.0
	for x in [x0, x1]:
		_box(g, Vector3(0.4, y + 1.2, 0.4), Vector3(x, (y + 1.2) * 0.5, 0), _mats.steel, 0.0, true)
	for dy in [0.0, 1.0]:
		_box(g, Vector3(x1 - x0, 0.2, 0.2), Vector3((x0 + x1) * 0.5, y + dy, 0), _mats.steel)
	var cx := (RoadSpec.lane_x(1) + RoadSpec.lane_x(2)) * 0.5
	_box(g, Vector3(9.5, 2.3, 0.7), Vector3(cx, y + 0.6, 0.25), _mats.dark, 0.0, true)
	_box(g, Vector3(9.7, 0.08, 0.8), Vector3(cx, y + 1.8, 0.25), _mats.steel)
	var lines := vms_lines(index, weather)
	var amber := Color(1.0, 0.62, 0.12) * 2.4
	_label(g, lines[0], _font_body, 120, Vector3(cx, y + 1.05, 0.61), amber, 8.6, 0.008)
	_label(g, lines[1], _font_body, 120, Vector3(cx, y + 0.15, 0.61), amber, 8.6, 0.008)
	# Flashing amber lanterns in the top corners.
	for sx in [-4.45, 4.45]:
		var f := _box(g, Vector3(0.28, 0.28, 0.12), Vector3(cx + sx, y + 1.5, 0.62), _mats.amber_beacon)
		f.set_instance_shader_parameter("phase", 0.0 if sx < 0.0 else 0.5)


# --- toll plaza --------------------------------------------------------------------------------

## Open-road (electronic) toll plaza: a lit canopy over both carriageways between the lamp poles,
## booths beyond the rails, lane lights on the fascia. No barriers on the lanes.
func _toll(c: Node3D, _index: int) -> void:
	var W := RoadSpec.outer_edge()
	var g := Node3D.new()
	g.name = "Toll"
	c.add_child(g)
	var span := W + 4.5
	var y := 7.8
	var depth := 18.0
	_box(g, Vector3(span * 2.0, 0.9, depth), Vector3(0, y + 0.45, 0), _mats.dark, 0.0, true)
	_box(g, Vector3(span * 2.0 + 0.2, 1.5, 0.4), Vector3(0, y + 0.45, depth * 0.5), _mats.fascia, 0.0)
	_box(g, Vector3(span * 2.0 + 0.2, 1.5, 0.4), Vector3(0, y + 0.45, -depth * 0.5), _mats.fascia, 0.0)
	# Underside light panels: rows across the road.
	for k in 5:
		var z := -depth * 0.5 + depth * (k + 0.5) / 5.0
		_box(g, Vector3(span * 2.0 - 2.0, 0.06, 0.9), Vector3(0, y - 0.02, z), _mats.canopy_light)
	for x in [-(W + 1.6), 0.0, W + 1.6]:
		for z in [-depth * 0.35, depth * 0.35]:
			_box(g, Vector3(0.7, y, 0.7), Vector3(x, y * 0.5, z), _mats.concrete, 0.0, true)
	# Lane lights (green arrows) over every lane on the approach face, both carriageways.
	for lane in RoadSpec.LANES:
		for onc in [false, true]:
			var lx := RoadSpec.lane_x(lane, onc)
			var zf := depth * 0.5 + 0.22 if not onc else -depth * 0.5 - 0.22
			_box(g, Vector3(0.7, 0.5, 0.06), Vector3(lx, y + 0.45, zf), _mats.green)
	_label(g, "SENDIT EXPRESSWAY", _font_brand, 120, Vector3(RoadSpec.lane_x(1), y + 0.55, depth * 0.5 + 0.22),
		Color(0.9, 1.0, 0.95) * 1.6, 11.0, 0.008)
	_label(g, "TOLL  ·  ฿40  ·  ETC ONLY", _font_body, 90, Vector3(RoadSpec.lane_x(3) - 0.5, y + 0.55, depth * 0.5 + 0.22),
		Color(1.0, 0.85, 0.3) * 1.8, 7.0, 0.007)
	for side in [-1.0, 1.0]:
		_place(g, "toll_booth", Vector3(side * (W + 3.2), 0, depth * 0.15), PI * 0.5 * side, 600.0)
		_place(g, "toll_booth", Vector3(side * (W + 3.2), 0, -depth * 0.25), PI * 0.5 * side, 600.0)
	for i in 3:
		var l := OmniLight3D.new()
		l.light_color = Color(0.85, 0.92, 1.0)
		l.light_energy = 7.0
		l.omni_range = 22.0
		l.shadow_enabled = false
		l.light_volumetric_fog_energy = 0.4
		l.distance_fade_enabled = true
		l.distance_fade_begin = 300.0
		l.distance_fade_length = 60.0
		l.position = Vector3((i - 1) * W * 0.75, y - 0.6, 0)
		g.add_child(l)


# --- construction zone -------------------------------------------------------------------------

## Roadworks beyond the rail on our side: a cone and barricade line along the rail, chevron and
## A-frame warning boards, an excavator and a dump truck under a lighting tower, stacked containers,
## and a tower crane on the first chunk. Amber beacons flash along the barricades.
func _works(c: Node3D, index: int) -> void:
	var W := RoadSpec.outer_edge()
	var L := RoadSpec.CHUNK_LEN
	var r := RandomNumberGenerator.new()
	r.seed = hash([index, 4040])
	var first := is_first(index)
	# Dirt yard.
	_box(c, Vector3(26.0, 0.04, L), Vector3(W + 14.0, 0.0, 0), _mats.dirt, 0.0)
	var cones: Array = []
	var bars: Array = []
	var z := -L * 0.5 + 2.0
	while z < L * 0.5:
		cones.append(_xf(Vector3(W + 0.75, 0, z), r.randf_range(-0.4, 0.4)))
		z += 4.0
	z = -L * 0.5 + 6.0
	while z < L * 0.5:
		bars.append(_xf(Vector3(W + 2.2, 0, z), PI * 0.5))
		z += 12.0
	_multi(c, "cone_a", cones)
	_multi(c, "barricade", bars)
	_place(c, "excavator", Vector3(W + 7.5, 0, r.randf_range(-30.0, -15.0)), deg_to_rad(r.randf_range(-120.0, -60.0)), 600.0)
	_place(c, "dump_truck", Vector3(W + 9.0, 0, r.randf_range(18.0, 32.0)), PI * r.randf_range(0.9, 1.1), 600.0)
	var stack: Array = []
	for k in 3:
		stack.append(_xf(Vector3(W + 22.0, 2.6 * float(k == 2), -30.0 + 6.5 * float(k % 2)), 0.0))
	_multi(c, "container", stack, 600.0)
	_multi(c, "chevron_board", [_xf(Vector3(W + 1.4, 0, -L * 0.5 + 3.0), 0.0), _xf(Vector3(W + 1.4, 0, 0.0), 0.0)], 400.0)
	_multi(c, "atype_light", [_xf(Vector3(W + 1.4, 0, L * 0.5 - 8.0), 0.0), _xf(Vector3(W + 1.4, 0, -L * 0.25), 0.0)], 400.0)
	if first:
		var cr := MeshInstance3D.new()
		cr.mesh = _crane
		cr.material_override = _mats.yellow
		cr.position = Vector3(W + 40.0, 0, 10.0)
		cr.rotation.y = deg_to_rad(-25.0)
		c.add_child(cr)
		var bc := _box(c, Vector3(0.6, 0.6, 0.6), Vector3(W + 40.0, 47.5, 10.0), _mats.beacon)
		bc.set_instance_shader_parameter("phase", 0.3)
	# Two lighting towers: mast, four floodlight heads, one down-angled spot on the yard each.
	for tz in [r.randf_range(-35.0, -20.0), r.randf_range(15.0, 30.0)]:
		_light_tower(c, Vector3(W + 3.6, 0, tz))
	# Amber lamps flashing in sequence on every barricade (the "follow me" chase).
	var k := 0
	for xf: Transform3D in bars:
		var b := _box(c, Vector3(0.3, 0.3, 0.3), xf.origin + Vector3(0, 1.45, 0), _mats.amber_beacon, 500.0)
		b.set_instance_shader_parameter("phase", 0.12 * k)
		k += 1


func _light_tower(c: Node3D, p: Vector3) -> void:
	_box(c, Vector3(1.6, 1.0, 2.4), p + Vector3(0, 0.5, 0), _mats.yellow, SMALL_VIS)
	_box(c, Vector3(0.16, 7.5, 0.16), p + Vector3(0, 4.5, 0), _mats.steel, SMALL_VIS)
	_box(c, Vector3(1.6, 0.1, 0.1), p + Vector3(0, 8.0, 0), _mats.steel, SMALL_VIS)
	for k in 4:
		_box(c, Vector3(0.36, 0.36, 0.2), p + Vector3(-0.55 + 0.37 * k, 8.3, 0), _mats.lamp, 600.0)
	var s := SpotLight3D.new()
	s.light_color = Color(1.0, 0.93, 0.82)
	s.light_energy = 16.0
	s.spot_range = 36.0
	s.spot_angle = 62.0
	s.spot_attenuation = 0.7
	s.shadow_enabled = false
	s.light_volumetric_fog_energy = 0.6
	s.distance_fade_enabled = true
	s.distance_fade_begin = 260.0
	s.distance_fade_length = 60.0
	s.position = p + Vector3(0, 8.2, 0)
	s.rotation = Vector3(deg_to_rad(-55.0), deg_to_rad(-90.0), 0)
	c.add_child(s)


func _build_crane() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mast_h := 44.0
	var a := 1.0  # half width of the lattice mast
	var parts: Array = []
	for cx in [-a, a]:
		for cz in [-a, a]:
			parts.append([Vector3(0.18, mast_h, 0.18), Vector3(cx, mast_h * 0.5, cz)])
	var y := 2.0
	while y < mast_h:
		for d in [[Vector3(2.0 * a, 0.1, 0.1), Vector3(0, y, -a)], [Vector3(2.0 * a, 0.1, 0.1), Vector3(0, y, a)],
				[Vector3(0.1, 0.1, 2.0 * a), Vector3(-a, y, 0)], [Vector3(0.1, 0.1, 2.0 * a), Vector3(a, y, 0)]]:
			parts.append(d)
		y += 2.5
	# Jib, counter-jib, counterweight, cab, apex and tie bars.
	parts.append([Vector3(1.0, 1.2, 42.0), Vector3(0, mast_h + 0.6, -19.0)])
	parts.append([Vector3(1.4, 0.9, 13.0), Vector3(0, mast_h + 0.45, 7.5)])
	parts.append([Vector3(2.2, 2.4, 3.0), Vector3(0, mast_h - 0.6, 12.0)])
	parts.append([Vector3(1.8, 2.0, 2.0), Vector3(1.4, mast_h - 1.2, 0.0)])
	parts.append([Vector3(0.5, 6.0, 0.5), Vector3(0, mast_h + 3.6, 0)])
	parts.append([Vector3(0.8, 0.6, 1.4), Vector3(0, mast_h - 0.3, -28.0)])
	parts.append([Vector3(0.06, 18.0, 0.06), Vector3(0, mast_h - 9.3, -28.0)])
	parts.append([Vector3(0.8, 0.8, 0.8), Vector3(0, mast_h - 18.6, -28.0)])
	for p in parts:
		var b := BoxMesh.new()
		b.size = p[0]
		st.append_from(b, 0, Transform3D(Basis(), p[1]))
	# Tie bars from the apex to the jib and counter-jib.
	for end: Vector3 in [Vector3(0, mast_h + 1.2, -26.0), Vector3(0, mast_h + 0.9, 12.0)]:
		var top := Vector3(0, mast_h + 6.4, 0)
		var mid := (top + end) * 0.5
		var ln := top.distance_to(end)
		var b := BoxMesh.new()
		b.size = Vector3(0.08, 0.08, ln)
		st.append_from(b, 0, Transform3D(Basis.looking_at(end - top, Vector3.UP), mid))
	return st.commit()


# --- tunnel ------------------------------------------------------------------------------------

## Tunnel chunk: the Highway's tunnel set is the shell (walls, ceiling, lights); here: the earth
## and the portal faces at the entrance / exit with the tunnel's (fictional) name.
func _tunnel(c: Node3D, index: int) -> void:
	var W := RoadSpec.outer_edge()
	var L := RoadSpec.CHUNK_LEN
	_box(c, Vector3((W + 40.0) * 2.0, 6.0, L), Vector3(0, TUNNEL_H + 3.5, 0), _mats.earth, 0.0)
	for side in [-1.0, 1.0]:
		_box(c, Vector3(20.0, TUNNEL_H + 6.0, L), Vector3(side * (W + 12.0), (TUNNEL_H + 6.0) * 0.5, 0), _mats.earth, 0.0)
	var tname: String = TUNNEL_NAMES[posmod(floori(float(index) / CYCLE), TUNNEL_NAMES.size())]
	if is_first(index):
		_portal(c, L * 0.5, 1.0, tname)
	if is_last(index):
		_portal(c, -L * 0.5, -1.0, tname)


func _portal(c: Node3D, z: float, facing: float, title: String) -> void:
	var W := RoadSpec.outer_edge()
	var face := z + facing * 0.6
	_box(c, Vector3((W + 3.0) * 2.0, 4.5, 1.4), Vector3(0, TUNNEL_H + 2.25, face), _mats.concrete, 0.0, true)
	for side in [-1.0, 1.0]:
		_box(c, Vector3(3.0, TUNNEL_H + 4.5, 1.4), Vector3(side * (W + 1.5), (TUNNEL_H + 4.5) * 0.5, face), _mats.concrete, 0.0, true)
		# Wing walls flaring out.
		var w := _box(c, Vector3(0.8, 6.0, 14.0), Vector3(side * (W + 6.0), 3.0, z + facing * 7.5), _mats.concrete, 0.0, true)
		w.rotation.y = side * facing * deg_to_rad(30.0)
	_box(c, Vector3((W + 3.0) * 2.0, 0.3, 0.4), Vector3(0, TUNNEL_H + 0.15, face + facing * 0.75), _mats.amber)
	if facing > 0.0:
		_label(c, title, _font_body, 140, Vector3(RoadSpec.lane_x(1), TUNNEL_H + 2.6, face + 0.72), Color(1, 1, 1) * 1.4, 12.0, 0.009)
		_label(c, "HEADLIGHTS ON", _font_body, 90, Vector3(RoadSpec.lane_x(3), TUNNEL_H + 1.3, face + 0.72),
			Color(1.0, 0.8, 0.3) * 1.6, 7.0, 0.007)


# --- bridge ------------------------------------------------------------------------------------

## Cable-stayed pylons at the middle of the bridge: one tower beyond each edge, a fan of lit
## stays down to the deck edge on both sides of it, red aviation lights on top.
func _bridge_pylons(c: Node3D) -> void:
	var W := RoadSpec.outer_edge()
	var z := -RoadSpec.CHUNK_LEN * 0.5
	for side in [-1.0, 1.0]:
		var p := MeshInstance3D.new()
		p.mesh = _pylon
		p.material_override = _mats.concrete
		p.position = Vector3(side * (W + 3.0), 0, z)
		c.add_child(p)
		var cables := MeshInstance3D.new()
		cables.mesh = _cable_sets[side]
		cables.material_override = _mats.cable
		cables.position = Vector3(0, 0, z)
		cables.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.add_child(cables)
		var b := _box(c, Vector3(0.7, 0.7, 0.7), Vector3(side * (W + 3.0), 62.5, z), _mats.beacon)
		b.set_instance_shader_parameter("phase", 0.5 if side > 0.0 else 0.0)


## River bank where the ground ends at either end of the bridge.
func _bank(c: Node3D, z: float) -> void:
	var W := RoadSpec.outer_edge()
	for side in [-1.0, 1.0]:
		_box(c, Vector3(900.0, 16.0, 6.0), Vector3(side * (W + 1.2 + 450.0), -8.05, z), _mats.earth)
	_box(c, Vector3(W * 2.0 + 2.4, 16.0, 6.0), Vector3(0, -9.7, z), _mats.concrete)


func _build_pylon() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b := CylinderMesh.new()
	b.top_radius = 1.1
	b.bottom_radius = 2.2
	b.height = 78.0
	b.radial_segments = 8
	b.rings = 1
	st.append_from(b, 0, Transform3D(Basis(), Vector3(0, 62.0 - 39.0, 0)))
	var cap := BoxMesh.new()
	cap.size = Vector3(2.6, 3.0, 2.6)
	st.append_from(cap, 0, Transform3D(Basis(), Vector3(0, 60.5, 0)))
	return st.commit()


func _cables(side: float) -> ArrayMesh:
	var W := RoadSpec.outer_edge()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var px := side * (W + 3.0)
	for k in 9:
		for dir in [-1.0, 1.0]:
			var top := Vector3(px, 58.0 - k * 2.6, 0)
			var low := Vector3(side * (W + 0.7), 0.6, dir * (12.0 + k * 9.0))
			var ln := top.distance_to(low)
			var bx := BoxMesh.new()
			bx.size = Vector3(0.09, 0.09, ln)
			st.append_from(bx, 0, Transform3D(Basis.looking_at(low - top, Vector3.UP), (top + low) * 0.5))
	return st.commit()


func _exit_tree() -> void:
	_props.clear()

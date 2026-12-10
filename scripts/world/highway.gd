# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name Highway extends Node3D
## Streams 100 m road chunks around the player: asphalt, lane paint, median barrier,
## guard rails, sodium street lamps, and a procedural lit skyline (TowerKit). Deterministic per chunk index.
## Weather (scripts/world/weather.gd) tints the road, lamps and skyline; WorldScenery (a child)
## adds the set pieces, and tunnel / bridge chunks use their own baked furniture set.

const ASPHALT_DIR := "res://assets/textures/asphalt/Asphalt025B_2K-JPG_"
const BARRIER_SCENE := "res://assets/road/concrete_road_barrier/concrete_road_barrier_2k.gltf"
const LAMP_SPACING := 50.0
const POLE_H := 11.0
const ARM_REACH := 6.0           # head x offset from the median, each side
const SODIUM := Color(1.0, 0.6, 0.28)
const GANTRY_EVERY := 6          # chunks (600 m)
const GANTRY_PHASE := 2          # first gantry 250 m ahead of the spawn
const GANTRY_H := 7.4            # sign beam height
const STUD_SPACING := 12.0       # cat's eyes, one per dash cycle
const SIGN_FONT := "res://assets/fonts/ChakraPetch-Bold.ttf"
## Fictional destinations only.
const PLACES := ["NEON BAY", "KOVA HEIGHTS", "SILVERMOUTH", "PORT ARDEN", "LUMEN CITY",
	"HALCYON DOCKS", "VESPER HILL", "RIVERGATE", "SOLACE PARK", "IRONSIDE"]
const THROUGH := ["CITY CENTRE", "AIRPORT", "HARBOUR", "RING ROAD"]

## Settings: share of RoadSpec.VIEW_AHEAD to build (graphics draw distance).
static var draw_scale := 1.0
## Weather: share of the draw distance worth building (fog hides the far chunks anyway).
static var weather_draw := 1.0
## SSR on (HIGH shadows): the analytic lamp streaks on the wet road step back so the
## screen-space reflections of the real lamp heads don't double them.
static var ssr_on := false
static var _live: Highway

var chunks := {}  # index -> Node3D
var _asphalt_mat: ShaderMaterial
var _paint_mat: StandardMaterial3D
var _rail_mat: StandardMaterial3D
var _ground_mat: ShaderMaterial
var _skyline_mat: ShaderMaterial
var _barrier: PackedScene
var _barrier_len := 4.0
var _pole_mesh: Mesh
var _arm_mesh: Mesh
var _head_mesh: Mesh
var _lens_mesh: Mesh
var _cone_mesh: Mesh
var _cone_mat: ShaderMaterial
var _metal_mat: StandardMaterial3D
var _lens_mat: StandardMaterial3D
var _sign_mat: StandardMaterial3D
var _beacon_mesh: Mesh
var _beacon_mat: ShaderMaterial
var _sign_edge_mat: StandardMaterial3D
var _sign_lamp_mat: StandardMaterial3D
var _sign_font: Font
var _stud_mesh: Mesh
var _stud_mats := {}  # name -> StandardMaterial3D
var _lamp_col := SODIUM
var _streaks := 0.6
var _tunnel_wall_mat: StandardMaterial3D
var _tunnel_tile_mat: StandardMaterial3D
var _tunnel_light_mat: StandardMaterial3D
var _water_mat: ShaderMaterial
var _deck_mat: StandardMaterial3D
var scenery: WorldScenery


func _ready() -> void:
	_asphalt_mat = ShaderMaterial.new()
	_asphalt_mat.shader = load("res://scripts/world/wet_road.gdshader")
	_asphalt_mat.set_shader_parameter("albedo_tex", load(ASPHALT_DIR + "Color.jpg"))
	_asphalt_mat.set_shader_parameter("normal_tex", load(ASPHALT_DIR + "NormalGL.jpg"))
	_asphalt_mat.set_shader_parameter("rough_tex", load(ASPHALT_DIR + "Roughness.jpg"))
	_asphalt_mat.set_shader_parameter("lane0", RoadSpec.MEDIAN_HALF + RoadSpec.INNER_SHOULDER)
	_asphalt_mat.set_shader_parameter("lane_w", RoadSpec.LANE_W)
	var look: Dictionary = Weather.LOOK.get(Weather.current, Weather.LOOK["clear"])
	_lamp_col = look.lamp
	_streaks = look.streaks
	weather_draw = look.draw
	_asphalt_mat.set_shader_parameter("wetness", look.wet)
	_asphalt_mat.set_shader_parameter("rain", look.rain)
	_asphalt_mat.set_shader_parameter("lamp_color", _lamp_col)
	_asphalt_mat.set_shader_parameter("lamp_x", ARM_REACH)
	_asphalt_mat.set_shader_parameter("lamp_h", POLE_H - 0.1)
	_asphalt_mat.set_shader_parameter("lamp_pitch", LAMP_SPACING)
	_live = self
	set_ssr(ssr_on)

	_paint_mat = StandardMaterial3D.new()
	_paint_mat.albedo_color = Color(0.92, 0.92, 0.88)
	_paint_mat.roughness = 0.35
	_paint_mat.emission_enabled = true
	_paint_mat.emission = Color(0.9, 0.9, 0.85)
	_paint_mat.emission_energy_multiplier = 0.08  # retro-reflective hint, not glowing

	_rail_mat = StandardMaterial3D.new()
	_rail_mat.albedo_color = Color(0.62, 0.64, 0.66)
	_rail_mat.metallic = 0.9
	_rail_mat.roughness = 0.35

	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = load("res://scripts/world/city/city_ground.gdshader")

	_skyline_mat = ShaderMaterial.new()
	_skyline_mat.shader = load("res://scripts/world/city/tower_facade.gdshader")
	_skyline_mat.set_shader_parameter("haze_low", look.city_haze_low)
	_skyline_mat.set_shader_parameter("haze_high", look.city_haze_high)
	_skyline_mat.set_shader_parameter("window_energy", look.windows)
	_skyline_mat.set_shader_parameter("haze_density", 0.0024 * maxf(1.0, float(look.fog_density) * 0.6))
	_ground_mat.set_shader_parameter("haze_color", look.city_haze_low)
	var fade: Vector2 = look.get("fade", Vector2(380.0, 560.0))
	_skyline_mat.set_shader_parameter("haze_max", look.get("haze_max", 0.8))
	_skyline_mat.set_shader_parameter("emit_keep", look.get("emit_keep", 0.2))
	_skyline_mat.set_shader_parameter("high_thin", look.get("high_thin", 0.6))
	_skyline_mat.set_shader_parameter("fade_start", fade.x)
	_skyline_mat.set_shader_parameter("fade_end", fade.y)
	_ground_mat.set_shader_parameter("haze_max", maxf(0.85, float(look.get("haze_max", 0.85))))
	_ground_mat.set_shader_parameter("haze_density", 0.0028 * maxf(1.0, float(look.fog_density) * 0.6))

	_barrier = load(BARRIER_SCENE)
	_barrier_len = _measure_length(_barrier, 4.0)
	_build_lamp_parts()
	_build_furniture_parts()
	_build_set_piece_parts()
	_bake_shared()
	scenery = WorldScenery.new()
	scenery.name = "Scenery"
	add_child(scenery)


## Analytic wet-road lamp streaks: full without SSR, a light touch on top of it.
static func set_ssr(on: bool) -> void:
	ssr_on = on
	if _live and is_instance_valid(_live) and _live._asphalt_mat:
		_live._asphalt_mat.set_shader_parameter("streaks", _live._streaks * (0.45 if on else 1.0))


## Chunk index range [x, y] to keep alive. Chunk i spans z in [-(i+1)*L, -i*L].
static func chunk_range(player_z: float) -> Vector2i:
	return Vector2i(int(floor(-(player_z + RoadSpec.VIEW_BEHIND) / RoadSpec.CHUNK_LEN)),
		int(floor(-(player_z - RoadSpec.VIEW_AHEAD * draw_scale * weather_draw) / RoadSpec.CHUNK_LEN)))


func update_stream(player_z: float) -> void:
	var r := chunk_range(player_z)
	var first := r.x
	var last := r.y
	for i in range(first, last + 1):
		if not chunks.has(i):
			var t0 := Time.get_ticks_usec()
			chunks[i] = _build_chunk(i)
			PerfProbe.mark("highway_chunk:%.1f" % ((Time.get_ticks_usec() - t0) / 1000.0))
	for i in chunks.keys():
		if i < first or i > last:
			chunks[i].queue_free()
			chunks.erase(i)
	if scenery:
		scenery.update_stream(player_z)


func _build_chunk(index: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(index * 7919 + 13)
	var c := Node3D.new()
	c.name = "Chunk%d" % index
	var z0 := -index * RoadSpec.CHUNK_LEN  # chunk spans z0 .. z0 - CHUNK_LEN
	c.position = Vector3(0, 0, z0 - RoadSpec.CHUNK_LEN * 0.5)
	add_child(c)
	var L := RoadSpec.CHUNK_LEN
	var W := RoadSpec.outer_edge()

	# Road, ground, paint, median, rails, lamps and cat's eyes are identical in every chunk: one
	# baked set of shared meshes (a few draws per chunk instead of ~170 nodes built per chunk).
	var zone := WorldScenery.zone_for(index)
	var variant: String = zone if zone in ["tunnel", "bridge"] else "std"
	if bake:
		_add_shared(c, variant)
	else:
		_add_furniture(c, L, W, variant)  # A/B path (--no-bake): main's ~170 nodes per chunk
	if is_gantry_chunk(index) and variant == "std":
		_add_gantry(c, index, W)
	if variant != "tunnel":
		# Bridge: only the far towers across the river; works / toll: keep the yard and booths open.
		_add_skyline(c, rng, L, W, 2 if variant == "bridge" else (1 if zone in ["works", "toll"] else 0))
	return c


## The per-chunk furniture that never varies, baked once from a template chunk built by the
## same _add_* builders: meshes merged per (material, shadow casting) into one ArrayMesh per
## casting mode, MultiMeshes and the light cones shared, spot lights duplicated per chunk.
## Streaming a chunk then adds ~10 nodes instead of ~170 (and no new mesh resources), which was
## the 5-25 ms highway_chunk hitch (tools/probe_stream_cost.gd).
var _shared_meshes: Array = []      # [ArrayMesh, cast_shadow setting]
var _shared_multi: Array = []       # [MultiMesh, Material, cast_shadow setting]
var _shared_lights: Array[Node3D] = []
var _shared_instances: Array = []   # [Mesh, Transform3D, cast_shadow]: big meshes kept as instances
## Every baked set: "std" (the arrays above), "tunnel" (no lamps; walls, ceiling, tunnel lights)
## and "bridge" (no ground; deck, girders, piers, river).
var _sets := {}
## Meshes with more triangles than this are never merged: an imported model (the 61k-triangle
## median barrier) keeps its automatic LODs and per-instance culling only as its own instance.
## Merging the barriers made each chunk a 4M-triangle mesh drawn at full detail at any distance
## (~86M primitives/frame vs ~0.9M on main, measured with PERF prims_avg).
const MERGE_MAX_TRIS := 2000
## --no-bake A/B: build the furniture per chunk like main (measured: same primitives, +53% draws).
static var bake := true


func _bake_shared() -> void:
	for variant in ["tunnel", "bridge", "std"]:  # std last: it stays in the _shared_* arrays
		_shared_meshes = []
		_shared_multi = []
		_shared_lights = []
		_shared_instances = []
		_bake_set(variant)
		_sets[variant] = {"meshes": _shared_meshes, "multi": _shared_multi, "lights": _shared_lights,
			"instances": _shared_instances}


func _bake_set(variant: String) -> void:
	var L := RoadSpec.CHUNK_LEN
	var W := RoadSpec.outer_edge()
	var t := Node3D.new()
	_add_furniture(t, L, W, variant)
	var groups := {}   # [cast_shadow, material] -> SurfaceTool
	var cones := {}    # [mesh, material] -> Array[Transform3D]  (shader reads local VERTEX)
	_collect(t, Transform3D.IDENTITY, groups, cones)
	var by_shadow := {}
	for key: Array in groups:
		var m: ArrayMesh = by_shadow.get(key[0], ArrayMesh.new())
		(groups[key] as SurfaceTool).commit(m)
		m.surface_set_material(m.get_surface_count() - 1, key[1])
		by_shadow[key[0]] = m
	for cs in by_shadow:
		_shared_meshes.append([by_shadow[cs], cs])
	for key: Array in cones:
		var xfs: Array = cones[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = key[0]
		mm.instance_count = xfs.size()
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i])
		_shared_multi.append([mm, key[1], GeometryInstance3D.SHADOW_CASTING_SETTING_OFF])
	t.free()


## Road, ground, paint, median, rails, lamps and cat's eyes: the furniture every chunk has.
## Tunnel chunks swap the lamps for the tunnel shell, bridge chunks the ground for the deck.
func _add_furniture(t: Node3D, L: float, W: float, variant := "std") -> void:
	var road := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(W * 2.0, L)
	road.mesh = pm
	road.material_override = _asphalt_mat
	t.add_child(road)
	if variant != "bridge":
		for side in [-1, 1]:
			var g := MeshInstance3D.new()
			var gm := PlaneMesh.new()
			gm.size = Vector2(900, L)
			g.mesh = gm
			g.position = Vector3(side * (W + 450.0), -0.05, 0)
			g.material_override = _ground_mat
			t.add_child(g)
	_add_paint(t, L)
	_add_median(t, L)
	_add_rails(t, L, W)
	if variant == "tunnel":
		_add_tunnel_shell(t, L, W)
	else:
		_add_lamps(t, 0, L, W)
	if variant == "bridge":
		_add_bridge_deck(t, L, W)
	_add_studs(t, L, W)

func _collect(n: Node, xf: Transform3D, groups: Dictionary, cones: Dictionary) -> void:
	var here := xf * (n as Node3D).transform if n is Node3D else xf
	if n is MeshInstance3D and (n as MeshInstance3D).mesh and _tris(n.mesh) > MERGE_MAX_TRIS:
		var big := n as MeshInstance3D
		_shared_instances.append([big.mesh, here, big.cast_shadow, big.material_override])
	elif n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var mat: Material = mi.material_override
			if mat == null:
				mat = mi.get_surface_override_material(s)
			if mat == null:
				mat = mi.mesh.surface_get_material(s)
			if mat == _cone_mat:
				var k := [mi.mesh, mat]
				if not cones.has(k):
					cones[k] = []
				cones[k].append(here)
				continue
			var key := [mi.cast_shadow, mat]
			if not groups.has(key):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				groups[key] = st
			(groups[key] as SurfaceTool).append_from(mi.mesh, s, here)
	elif n is MultiMeshInstance3D:
		var mmi := n as MultiMeshInstance3D
		_shared_multi.append([mmi.multimesh, mmi.material_override, mmi.cast_shadow])
	elif n is Light3D:
		var l := (n as Light3D).duplicate() as Light3D
		l.transform = here
		_shared_lights.append(l)
		return
	for ch in n.get_children():
		_collect(ch, here, groups, cones)


static func _tris(m: Mesh) -> int:
	# Only imported/baked ArrayMeshes can be big; PrimitiveMeshes (boxes, planes) are low-poly and
	# have no surface_get_array_index_len.
	if not m is ArrayMesh:
		return 0
	var am := m as ArrayMesh
	var n := 0
	for s in am.get_surface_count():
		var k: int = am.surface_get_array_index_len(s)
		if k <= 0:
			k = am.surface_get_array_len(s)
		n += k / 3
	return n


func _add_shared(c: Node3D, variant := "std") -> void:
	var set_: Dictionary = _sets.get(variant, _sets.get("std", {}))
	for e in set_.get("instances", _shared_instances):
		var bi := MeshInstance3D.new()
		bi.mesh = e[0]
		bi.transform = e[1]
		bi.cast_shadow = e[2]
		bi.material_override = e[3]
		c.add_child(bi)
	for e in set_.get("meshes", _shared_meshes):
		var mi := MeshInstance3D.new()
		mi.mesh = e[0]
		mi.cast_shadow = e[1]
		c.add_child(mi)
	for e in set_.get("multi", _shared_multi):
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = e[0]
		mmi.material_override = e[1]
		mmi.cast_shadow = e[2]
		c.add_child(mmi)
	for l in set_.get("lights", _shared_lights):
		c.add_child(l.duplicate())


func _exit_tree() -> void:
	var freed := {}
	for set_ in _sets.values():
		for l in set_.lights:
			if not freed.has(l):
				freed[l] = true
				l.free()
	for l in _shared_lights:
		if not freed.has(l):
			l.free()
	_shared_lights.clear()
	_sets.clear()
	if _live == self:
		_live = null
	# Drop the shared mesh refs now: imported meshes held past tree exit leaked an RID at quit.
	_shared_instances.clear()
	_shared_meshes.clear()
	_shared_multi.clear()


func _strip(c: Node3D, x: float, z: float, w: float, l: float) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(w, 0.02, l)
	m.mesh = b
	m.material_override = _paint_mat
	m.position = Vector3(x, 0.011, z)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.add_child(m)


func _add_paint(c: Node3D, L: float) -> void:
	for oncoming in [false, true]:
		var s := -1.0 if oncoming else 1.0
		var inner := (RoadSpec.MEDIAN_HALF + RoadSpec.INNER_SHOULDER) * s
		var outer := (RoadSpec.MEDIAN_HALF + RoadSpec.INNER_SHOULDER + RoadSpec.LANE_W * RoadSpec.LANES) * s
		_strip(c, inner, 0, 0.15, L)
		_strip(c, outer, 0, 0.15, L)
		for lane in range(1, RoadSpec.LANES):
			var x := (RoadSpec.MEDIAN_HALF + RoadSpec.INNER_SHOULDER + RoadSpec.LANE_W * lane) * s
			var z := -L * 0.5 + 3.0
			while z < L * 0.5:
				_strip(c, x, z, 0.13, 3.0)  # 3 m dash, 9 m gap (12 m cycle)
				z += 12.0


func _add_median(c: Node3D, L: float) -> void:
	var z := -L * 0.5 + _barrier_len * 0.5
	while z < L * 0.5:
		var b := _barrier.instantiate() as Node3D
		b.position = Vector3(0, 0, z)
		b.rotation.y = PI * 0.5 if _barrier_along_x else 0.0
		c.add_child(b)
		z += _barrier_len


func _add_rails(c: Node3D, L: float, W: float) -> void:
	for side in [-1, 1]:
		var rail := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.08, 0.32, L)
		rail.mesh = b
		rail.material_override = _rail_mat
		rail.position = Vector3(side * (W - 0.3), 0.6, 0)
		c.add_child(rail)
		var z := -L * 0.5
		while z < L * 0.5:
			var post := MeshInstance3D.new()
			var pb := BoxMesh.new()
			pb.size = Vector3(0.12, 0.75, 0.12)
			post.mesh = pb
			post.material_override = _rail_mat
			post.position = Vector3(side * (W - 0.18), 0.37, z)
			c.add_child(post)
			z += 4.0


func _build_lamp_parts() -> void:
	_metal_mat = StandardMaterial3D.new()
	_metal_mat.albedo_color = Color(0.32, 0.33, 0.35)
	_metal_mat.metallic = 0.8
	_metal_mat.roughness = 0.45
	_lens_mat = StandardMaterial3D.new()
	_lens_mat.albedo_color = Color.BLACK
	_lens_mat.emission_enabled = true
	_lens_mat.emission = _lamp_col.lightened(0.35)
	_lens_mat.emission_energy_multiplier = 40.0
	var pole := CylinderMesh.new()
	pole.top_radius = 0.09
	pole.bottom_radius = 0.17
	pole.height = POLE_H
	pole.radial_segments = 10
	pole.rings = 1
	_pole_mesh = pole
	var arm := BoxMesh.new()
	arm.size = Vector3(ARM_REACH, 0.1, 0.1)
	_arm_mesh = arm
	var head := BoxMesh.new()
	head.size = Vector3(1.5, 0.22, 0.6)
	_head_mesh = head
	var lens := BoxMesh.new()
	lens.size = Vector3(1.3, 0.05, 0.44)
	_lens_mesh = lens
	var cone := CylinderMesh.new()
	cone.top_radius = 0.5
	cone.bottom_radius = 5.2
	cone.height = POLE_H - 0.6
	cone.radial_segments = 20
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	_cone_mesh = cone
	_cone_mat = ShaderMaterial.new()
	_cone_mat.shader = load("res://scripts/world/light_cone.gdshader")
	_cone_mat.set_shader_parameter("color", _lamp_col)
	_cone_mat.set_shader_parameter("intensity", 0.1 * float(Weather.get_look("cone")))
	_cone_mat.set_shader_parameter("height", cone.height)


func _part(c: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_z := 0.0, shadows := true) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.rotation.z = rot_z
	if not shadows:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.add_child(m)


## Median double-arm lamp poles: glowing sodium heads over each carriageway, a down-facing
## spot per head for the road pool and the volumetric cone.
func _add_lamps(c: Node3D, _index: int, L: float, _W: float) -> void:
	var n := int(L / LAMP_SPACING)
	for k in n:
		var z := -L * 0.5 + LAMP_SPACING * (k + 0.5)
		_part(c, _pole_mesh, _metal_mat, Vector3(0, POLE_H * 0.5, z))
		for side in [-1.0, 1.0]:
			var hx: float = side * ARM_REACH
			_part(c, _arm_mesh, _metal_mat, Vector3(hx * 0.5, POLE_H - 0.15, z), side * 0.05)
			_part(c, _head_mesh, _metal_mat, Vector3(hx, POLE_H + 0.02, z))
			_part(c, _lens_mesh, _lens_mat, Vector3(hx, POLE_H - 0.1, z), 0.0, false)
			_part(c, _cone_mesh, _cone_mat, Vector3(hx, (POLE_H - 0.6) * 0.5, z), 0.0, false)
			var light := SpotLight3D.new()
			light.light_color = _lamp_col
			light.light_energy = 16.0
			light.spot_range = 19.0
			light.spot_angle = 58.0
			light.spot_attenuation = 0.6
			light.spot_angle_attenuation = 1.6
			light.shadow_enabled = false
			light.light_specular = 1.0
			light.light_volumetric_fog_energy = 0.7
			light.distance_fade_enabled = true
			light.distance_fade_begin = 260.0
			light.distance_fade_length = 60.0
			light.position = Vector3(hx, POLE_H - 0.2, z)
			light.rotation.x = -PI * 0.5
			c.add_child(light)


## Materials for the tunnel shell and the bridge deck (baked into their own furniture sets).
func _build_set_piece_parts() -> void:
	var d := "res://assets/textures/concrete/Concrete042A_2K-JPG_"
	_tunnel_wall_mat = StandardMaterial3D.new()
	_tunnel_wall_mat.albedo_texture = load(d + "Color.jpg")
	_tunnel_wall_mat.albedo_color = Color(0.42, 0.42, 0.42)
	_tunnel_wall_mat.normal_enabled = true
	_tunnel_wall_mat.normal_texture = load(d + "NormalGL.jpg")
	_tunnel_wall_mat.roughness = 0.85
	_tunnel_wall_mat.uv1_triplanar = true
	_tunnel_wall_mat.uv1_world_triplanar = true
	_tunnel_wall_mat.uv1_scale = Vector3(0.3, 0.3, 0.3)
	_deck_mat = _tunnel_wall_mat.duplicate()
	_deck_mat.albedo_color = Color(0.5, 0.5, 0.48)
	_tunnel_tile_mat = StandardMaterial3D.new()  # glazed wall tiles: catch the lights as streaks
	_tunnel_tile_mat.albedo_color = Color(0.62, 0.6, 0.55)
	_tunnel_tile_mat.roughness = 0.18
	_tunnel_tile_mat.metallic = 0.0
	_tunnel_light_mat = StandardMaterial3D.new()
	_tunnel_light_mat.albedo_color = Color.BLACK
	_tunnel_light_mat.emission_enabled = true
	_tunnel_light_mat.emission = _lamp_col.lightened(0.25)
	_tunnel_light_mat.emission_energy_multiplier = 12.0
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = load("res://scripts/world/water.gdshader")


func _shell_box(t: Node3D, size: Vector3, pos: Vector3, mat: Material, shadows := true) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = mat
	m.position = pos
	if not shadows:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.add_child(m)


## Tunnel shell: concrete walls with glazed tiles to 3 m, a dark ceiling, fixtures every 4 m over
## each carriageway (the strobe at speed), wall lamps, jet fans, green exit signs, four lights.
func _add_tunnel_shell(t: Node3D, L: float, W: float) -> void:
	var H := WorldScenery.TUNNEL_H
	for s in [-1.0, 1.0]:
		_shell_box(t, Vector3(0.6, H, L), Vector3(s * (W + 0.9), H * 0.5, 0), _tunnel_wall_mat)
		_shell_box(t, Vector3(0.08, 2.8, L), Vector3(s * (W + 0.58), 1.7, 0), _tunnel_tile_mat, false)
		_shell_box(t, Vector3(0.1, 0.25, L), Vector3(s * (W + 0.57), 0.2, 0), _metal_mat, false)
		var lx: float = s * (RoadSpec.lane_x(1) + RoadSpec.lane_x(2)) * 0.5
		var z := -L * 0.5 + 2.0
		while z < L * 0.5:
			_shell_box(t, Vector3(0.45, 0.1, 1.5), Vector3(lx, H - 0.08, z), _tunnel_light_mat, false)
			z += 4.0
		z = -L * 0.5 + 4.0
		while z < L * 0.5:
			_shell_box(t, Vector3(0.12, 0.3, 0.9), Vector3(s * (W + 0.55), 5.0, z), _tunnel_light_mat, false)
			z += 8.0
		_shell_box(t, Vector3(0.1, 0.45, 0.9), Vector3(s * (W + 0.55), 2.6, -L * 0.25), _stud_mats.get("white", _lens_mat), false)
		for fz in [-L * 0.25, L * 0.25]:
			var fan := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.55
			cm.bottom_radius = 0.55
			cm.height = 3.2
			cm.radial_segments = 12
			cm.rings = 1
			fan.mesh = cm
			fan.material_override = _metal_mat
			fan.position = Vector3(s * 4.0, H - 0.9, fz)
			fan.rotation.x = PI * 0.5
			t.add_child(fan)
		for lz in [-L * 0.25, L * 0.25]:
			var l := OmniLight3D.new()
			l.light_color = _lamp_col
			l.light_energy = 5.5
			l.omni_range = 19.0
			l.omni_attenuation = 1.1
			l.shadow_enabled = false
			l.light_volumetric_fog_energy = 0.3
			l.distance_fade_enabled = true
			l.distance_fade_begin = 260.0
			l.distance_fade_length = 60.0
			l.position = Vector3(lx, H - 0.7, lz)
			t.add_child(l)
	_shell_box(t, Vector3((W + 1.2) * 2.0, 0.6, L), Vector3(0, H + 0.3, 0), _tunnel_wall_mat)


## Bridge deck: concrete slab and fascia girders with a lit edge line, parapets beyond the rails,
## one pier pair per chunk down to the river.
func _add_bridge_deck(t: Node3D, L: float, W: float) -> void:
	var water_y := -16.0
	_shell_box(t, Vector3(W * 2.0 + 1.6, 1.6, L), Vector3(0, -0.85, 0), _deck_mat)
	for s in [-1.0, 1.0]:
		_shell_box(t, Vector3(0.5, 2.4, L), Vector3(s * (W + 0.55), -0.6, 0), _deck_mat)
		_shell_box(t, Vector3(0.35, 1.05, L), Vector3(s * (W + 0.45), 0.52, 0), _deck_mat)
		_shell_box(t, Vector3(0.1, 0.1, L), Vector3(s * (W + 0.85), -1.7, 0), _tunnel_light_mat, false)
		_shell_box(t, Vector3(3.2, -water_y - 1.6, 3.2), Vector3(s * W * 0.45, (water_y - 1.6) * 0.5, 0), _deck_mat)
	var w := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1900.0, L)
	w.mesh = pm
	w.material_override = _water_mat
	w.position = Vector3(0, water_y, 0)
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.add_child(w)


## True for chunks that carry an overhead sign gantry (every GANTRY_EVERY chunks).
static func is_gantry_chunk(index: int) -> bool:
	return posmod(index, GANTRY_EVERY) == GANTRY_PHASE


## Text for the gantry in chunk `index`: exit numbers count up along the drive.
static func sign_for(index: int) -> Dictionary:
	var n := floori(float(index - GANTRY_PHASE) / GANTRY_EVERY)
	return {
		"exit": "EXIT %d" % (12 + n),
		"place": PLACES[posmod(n, PLACES.size())],
		"dist": "%d km" % (1 + posmod(n, 3)),
		"through": THROUGH[posmod(n, THROUGH.size())],
	}


## Local z of the cat's-eye studs in a chunk: centred in each 9 m gap between 3 m dashes.
static func cat_eye_offsets(L: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var z := -L * 0.5 + 3.0 + 6.0
	while z < L * 0.5:
		out.append(z)
		z += STUD_SPACING
	return out


func _build_furniture_parts() -> void:
	_sign_mat = StandardMaterial3D.new()
	_sign_mat.albedo_color = Color(0.0, 0.3, 0.15)
	_sign_mat.roughness = 0.45
	_sign_mat.emission_enabled = true  # retro-reflective sheeting catching headlights
	_sign_mat.emission = Color(0.0, 0.42, 0.2)
	_sign_mat.emission_energy_multiplier = 0.35
	_sign_edge_mat = StandardMaterial3D.new()
	_sign_edge_mat.albedo_color = Color(0.9, 0.92, 0.9)
	_sign_edge_mat.emission_enabled = true
	_sign_edge_mat.emission = Color(0.9, 0.92, 0.9)
	_sign_edge_mat.emission_energy_multiplier = 0.5
	_sign_lamp_mat = StandardMaterial3D.new()
	_sign_lamp_mat.albedo_color = Color.BLACK
	_sign_lamp_mat.emission_enabled = true
	_sign_lamp_mat.emission = Color(0.85, 0.92, 1.0)
	_sign_lamp_mat.emission_energy_multiplier = 8.0
	_sign_font = load(SIGN_FONT)
	var bm := SphereMesh.new()
	bm.radius = 1.6
	bm.height = 3.2
	bm.radial_segments = 8
	bm.rings = 4
	_beacon_mesh = bm
	_beacon_mat = ShaderMaterial.new()
	_beacon_mat.shader = load("res://scripts/world/beacon.gdshader")
	var stud := BoxMesh.new()
	stud.size = Vector3(0.1, 0.02, 0.05)
	_stud_mesh = stud
	var colours := {"white": Color(0.9, 0.95, 1.0), "amber": Color(1.0, 0.55, 0.1), "red": Color(1.0, 0.08, 0.05)}
	for k in colours:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color.BLACK
		m.emission_enabled = true
		m.emission = colours[k]
		m.emission_energy_multiplier = 1.0
		_stud_mats[k] = m


## Cat's eyes: white on lane lines, amber on the median edge, red on the outer edge, plus amber
## reflectors on both faces of the median barrier. One MultiMesh per colour per chunk.
func _add_studs(c: Node3D, L: float, _W: float) -> void:
	var zs := cat_eye_offsets(L)
	var xs := {"white": [], "amber": [], "red": []}
	var base := RoadSpec.MEDIAN_HALF + RoadSpec.INNER_SHOULDER
	for s in [-1.0, 1.0]:
		xs.amber.append(Vector3(s * base, 0.015, 0))
		xs.amber.append(Vector3(s * 0.34, 0.62, 3.0))  # barrier face reflector
		xs.red.append(Vector3(s * (base + RoadSpec.LANE_W * RoadSpec.LANES), 0.015, 0))
		for lane in range(1, RoadSpec.LANES):
			xs.white.append(Vector3(s * (base + RoadSpec.LANE_W * lane), 0.015, 0))
	for colour in xs:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _stud_mesh
		mm.instance_count = xs[colour].size() * zs.size()
		var i := 0
		for p: Vector3 in xs[colour]:
			for z in zs:
				mm.set_instance_transform(i, Transform3D(Basis(), p + Vector3(0, 0, z)))
				i += 1
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _stud_mats[colour]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.add_child(mmi)


func _box(c: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = mat
	m.position = pos
	c.add_child(m)
	return m


func _label(c: Node3D, text: String, pos: Vector3, size: int) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = _sign_font
	l.font_size = size
	l.pixel_size = 0.006
	l.outline_size = 0
	l.modulate = Color(0.95, 0.97, 0.95)
	l.position = pos
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	c.add_child(l)


## Overhead gantry spanning our carriageway with two fictional green route signs facing traffic.
func _add_gantry(c: Node3D, index: int, W: float) -> void:
	var g := Node3D.new()
	g.name = "Gantry"
	c.add_child(g)
	var x0 := RoadSpec.MEDIAN_HALF + 0.5
	var x1 := W - 0.7
	for x in [x0, x1]:
		_box(g, Vector3(0.45, GANTRY_H + 1.6, 0.45), Vector3(x, (GANTRY_H + 1.6) * 0.5, 0), _metal_mat)
	for y in [GANTRY_H, GANTRY_H + 1.4]:
		_box(g, Vector3(x1 - x0, 0.22, 0.22), Vector3((x0 + x1) * 0.5, y, 0), _metal_mat)
	var sign := sign_for(index)
	var lane_l := RoadSpec.lane_x(0)
	var lane_r := RoadSpec.lane_x(RoadSpec.LANES - 1)
	# Right panel: the exit. Left panel: straight-on destination.
	var panels := [
		[(RoadSpec.lane_x(2) + lane_r) * 0.5, 6.4, [sign.exit, sign.place, sign.dist]],
		[(lane_l + RoadSpec.lane_x(1)) * 0.5, 5.6, ["", sign.through, "KEEP LANE"]],
	]
	for p in panels:
		var px: float = p[0]
		var pw: float = p[1]
		var py := GANTRY_H + 0.55
		var lines: Array = p[2]
		_box(g, Vector3(pw + 0.16, 2.96, 0.06), Vector3(px, py, 0.16), _sign_edge_mat)
		_box(g, Vector3(pw, 2.8, 0.08), Vector3(px, py, 0.18), _sign_mat)
		_box(g, Vector3(pw * 0.8, 0.06, 0.12), Vector3(px, py - 1.62, 0.5), _sign_lamp_mat)
		if lines[0] != "":
			_box(g, Vector3(1.9, 0.62, 0.06), Vector3(px + pw * 0.5 - 1.05, py + 1.78, 0.17), _sign_mat)
			_label(g, lines[0], Vector3(px + pw * 0.5 - 1.05, py + 1.78, 0.22), 64)
		_label(g, lines[1], Vector3(px, py + 0.35, 0.23), 128)
		_label(g, lines[2], Vector3(px, py - 0.75, 0.23), 72)


## Skyline rows per side, outward from the road edge: [min dist, max dist, height class, count range].
## Low-rise blocks close in, towers in the middle, landmark heights at the back so the 3D city
## steps up into the HDRI skyline instead of standing in front of it.
const CITY_ROWS := [
	[25.0, 70.0, 26.0, Vector2i(0, 1)],
	[70.0, 120.0, 48.0, Vector2i(1, 1)],
	[120.0, 280.0, 170.0, Vector2i(1, 2)],
	[300.0, 520.0, 240.0, Vector2i(1, 2)],
]


func _add_skyline(c: Node3D, rng: RandomNumberGenerator, L: float, W: float, from_row := 0) -> void:
	var kit := TowerKit.new()
	for side in [-1, 1]:
		for ri in CITY_ROWS.size():
			var row: Array = CITY_ROWS[ri]
			if ri < from_row:
				continue
			var cr: Vector2i = row[3]
			var count := rng.randi_range(cr.x, cr.y)
			for k in count:
				var dist := rng.randf_range(row[0], row[1])
				var plan := TowerKit.plan(rng.randi(), row[2])
				var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.25, 0.25)),
					Vector3(side * (W + dist), -0.1, rng.randf_range(-L * 0.45, L * 0.45)))
				kit.add_tower(plan, xf)
	var mesh := kit.commit()
	if mesh == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = "City"
	mi.mesh = mesh
	mi.material_override = _skyline_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.add_child(mi)
	if kit.beacons.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _beacon_mesh
	mm.instance_count = kit.beacons.size()
	for i in kit.beacons.size():
		mm.set_instance_transform(i, Transform3D(Basis(), kit.beacons[i]))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Beacons"
	mmi.multimesh = mm
	mmi.material_override = _beacon_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.add_child(mmi)


var _barrier_along_x := false


func _measure_length(scene: PackedScene, fallback: float) -> float:
	var inst := scene.instantiate() as Node3D
	var aabb := _aabb(inst, Transform3D.IDENTITY)
	inst.free()
	if aabb.size == Vector3.ZERO:
		return fallback
	_barrier_along_x = aabb.size.x > aabb.size.z
	return max(aabb.size.x, aabb.size.z)


func _aabb(n: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var t := xf
	if n is Node3D:
		t = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		out = t * (n as MeshInstance3D).mesh.get_aabb()
	for ch in n.get_children():
		var a := _aabb(ch, t)
		if a.size != Vector3.ZERO:
			out = a if out.size == Vector3.ZERO else out.merge(a)
	return out

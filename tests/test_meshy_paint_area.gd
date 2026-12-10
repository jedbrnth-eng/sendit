# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends RefCounted
## Custom paint must cover a Meshy garage car's body, not a sliver of it. The pipeline splits one
## baked texture per face into "Paint <Car>" (repaintable) and "Trim <Car>" (kept as baked); a spec
## whose is_paint() misses the livery left RAIJIN blue under Midnight Black. Two checks per car:
## 1. visible Paint area >= visible Trim area. "Visible" leaves out faces that point down: every scan
##    has a black floor (7-10 m^2 of Trim) that no paint should touch and no player sees.
## 2. the paint texture has light to recolour: CarStyle recolours by texel luminance (linear, as the
##    shader samples it), so a near-black body (median linear luminance ~0.003) stayed black under
##    pink. meshy_build's DARK_PAINT lift fixes that; this catches a car that needs it.

var runner

const GARAGE := CarCatalog.COMMUNITY
## Cars allowed to break check 1, with the reason. Empty: every community car passes today.
const AREA_ALLOW := {}
const MIN_PAINT_LUM := 0.02


func _walk(n: Node, xf: Transform3D, out: Dictionary, tex: Array) -> void:
	var t := xf
	if n is Node3D:
		t = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s)
			if m == null:
				continue
			var key: String = m.resource_name.split(" ")[0]
			if key != "Paint" and key != "Trim":
				continue
			var arr := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var nv: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var idx = arr[Mesh.ARRAY_INDEX]
			var count: int = (idx as PackedInt32Array).size() if idx != null else v.size()
			var nb := t.basis.inverse().transposed()
			var area := 0.0
			for i in range(0, count, 3):
				var i0: int = idx[i] if idx != null else i
				var i1: int = idx[i + 1] if idx != null else i + 1
				var i2: int = idx[i + 2] if idx != null else i + 2
				var a := t * v[i0]
				# Facing from the vertex normals (import winding is not a reliable side).
				var fn := (nb * (nv[i0] + nv[i1] + nv[i2])).normalized()
				var w := (t * v[i1] - a).cross(t * v[i2] - a).length() * 0.5
				if fn.y > -0.5:
					area += w
			out[key] = float(out.get(key, 0.0)) + area
			if key == "Paint" and m is BaseMaterial3D and (m as BaseMaterial3D).albedo_texture:
				tex.append([(m as BaseMaterial3D).albedo_texture, arr[Mesh.ARRAY_TEX_UV]])
	for c in n.get_children():
		_walk(c, t, out, tex)


## Median linear luminance of the paint texture where the paint faces sample it.
func _paint_lum(tex: Array) -> float:
	var lums := PackedFloat32Array()
	for e in tex:
		var img: Image = (e[0] as Texture2D).get_image()
		if img == null:
			continue
		if img.is_compressed():
			img = img.duplicate() as Image
			img.decompress()
		img.resize(256, 256, Image.INTERPOLATE_BILINEAR)
		var uv: PackedVector2Array = e[1]
		for i in range(0, uv.size(), maxi(1, uv.size() / 3000)):
			var c := img.get_pixel(clampi(int(fposmod(uv[i].x, 1.0) * 256), 0, 255), clampi(int(fposmod(uv[i].y, 1.0) * 256), 0, 255)).srgb_to_linear()
			lums.append(0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b)
	if lums.is_empty():
		return 0.0
	lums.sort()
	return lums[lums.size() / 2]


func test_paint_covers_the_visible_body() -> void:
	for id in GARAGE:
		var car := CarCatalog.build(id, false)
		var areas := {}
		var tex := []
		_walk(car, Transform3D(), areas, tex)
		var p := float(areas.get("Paint", 0.0))
		var t := float(areas.get("Trim", 0.0))
		print("PAINT_AREA %s paint %.2f trim %.2f (m^2, faces not facing down)" % [id, p, t])
		runner.check(p > 0.0, "%s has a Paint surface" % id)
		if not AREA_ALLOW.has(id):
			runner.check(p >= t, "%s visible Paint %.2f m^2 >= Trim %.2f m^2 (spec is_paint misses the livery?)" % [id, p, t])
		car.free()
	CarModel.release()


func test_paint_texture_has_light_to_recolour() -> void:
	for id in GARAGE:
		var car := CarCatalog.build(id, false)
		var areas := {}
		var tex := []
		_walk(car, Transform3D(), areas, tex)
		if tex.is_empty():
			car.free()
			continue   # untextured paint is a flat fill: always recolours
		var l := _paint_lum(tex)
		runner.check(l >= MIN_PAINT_LUM, "%s paint texture median linear luminance %.4f >= %.2f (near-black body: set DARK_PAINT)" % [id, l, MIN_PAINT_LUM])
		car.free()
	CarModel.release()

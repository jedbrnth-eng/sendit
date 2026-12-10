# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends RefCounted
## Lamps and glass on the Meshy community cars (garage, traffic, police): every lit lamp part sits
## on the body (no light pads floating in front of a curved nose), generated strips hug the surface,
## and baked (textured) glass is never swapped for flat black glass.

var runner

const DIR := "res://assets/traffic/meshy_community/"
const GARAGE := ["zenko", "okari", "halo", "vesper"]


static func rows() -> Array:
	var out: Array = []
	for id in GARAGE:
		out.append([id, CarCatalog.spec(id).model, CarCatalog.spec(id).length])
	for m in TrafficManager.MODELS + PoliceFleet.MODELS:
		if String(m[0]).begins_with(DIR):
			out.append([String(m[0]).get_file().get_basename(), m[0], m[1]])
	return out


func test_every_lamp_sits_on_the_body() -> void:
	for r in rows():
		var car := CarModel.build(r[1], r[2])
		var info := CarModel.lamp_report(car)
		var worst := 0.0
		for g in info.gaps:
			worst = maxf(worst, g)
		runner.check(not info.gaps.is_empty(), "%s has lamps" % r[0])
		runner.check(worst <= CarModel.LAMP_MAX_GAP,
			"%s: every flare / strip within %d cm of the body (worst %.1f cm)" % [r[0], int(CarModel.LAMP_MAX_GAP * 100), worst * 100.0])
		var cl: Dictionary = car.get_meta("lamp_clusters")
		runner.check(cl.has("tl") and cl.has("tr"), "%s has tail lamps on both sides (%s)" % [r[0], cl.keys()])
		car.free()
	CarModel.release()


## Garage cars light up on all four corners: their own lamp faces, or (OKARI GT's texture has no
## tail lamps) slim strips that hug the body.
func test_garage_cars_have_lamps_on_all_corners() -> void:
	for id in GARAGE:
		var car := CarCatalog.build(id)
		var info := CarModel.lamp_report(car)
		var cl: Dictionary = car.get_meta("lamp_clusters")
		runner.check(cl.has("hl") and cl.has("hr") and cl.has("tl") and cl.has("tr"), "%s lamps on all corners (%s)" % [id, cl.keys()])
		runner.check(info.head > 0, "%s headlights are its own lamp faces (%d tris)" % [id, info.head])
		car.free()
	CarModel.release()


## Paint, trim and glass are one baked texture split per face: they must shade alike, or every face
## border shows as a sawtooth (the paint alone had clearcoat).
func test_body_surfaces_share_one_finish() -> void:
	for id in GARAGE:
		var car := CarCatalog.build(id)
		var finishes := {}
		_finishes(car, finishes)
		var paint: Array = finishes.get("Paint", [])
		runner.check(not paint.is_empty(), "%s paint finish found" % id)
		for k in ["Trim", "Glass"]:
			runner.check(finishes.get(k, []) == paint, "%s %s shades like the paint (%s vs %s)" % [id, k, finishes.get(k), paint])
		car.free()
	CarModel.release()
	CarCatalog.release()


func _finishes(n: Node, out: Dictionary) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s) as BaseMaterial3D
			if m == null:
				continue
			var key: String = m.resource_name.split(" ")[0]
			if key in ["Paint", "Trim", "Glass"]:
				out[key] = [snappedf(m.metallic, 0.01), snappedf(m.roughness, 0.01), m.clearcoat_enabled,
					snappedf(m.clearcoat, 0.01), snappedf(m.clearcoat_roughness, 0.01)]
	for c in n.get_children():
		_finishes(c, out)


func test_baked_glass_keeps_its_texture() -> void:
	for id in GARAGE:
		var car := CarCatalog.build(id)
		var found := [0, 0]
		_glass(car, found)
		runner.check(found[0] > 0, "%s has a Glass surface" % id)
		runner.check(found[1] == found[0], "%s glass keeps its baked texture (%d of %d)" % [id, found[1], found[0]])
		car.free()
	CarModel.release()


func _glass(n: Node, found: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			if src and src.resource_name == "Glass":
				found[0] += 1
				var m := mi.get_active_material(s) as BaseMaterial3D
				if m and m.albedo_texture != null:
					found[1] += 1
	for c in n.get_children():
		_glass(c, found)


## A strip on a flat rear panel follows it 1 cm out; with nothing behind it there is no strip.
func test_hug_strip_follows_the_surface() -> void:
	var tris := PackedVector3Array()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.0, 1.2, 4.0)
	for v in bm.get_faces():
		tris.append(v + Vector3(0, 0.6, 0))
	var half := Vector2(1.0, 2.0)
	var grid := CarModel._grid(tris, half)
	var strip := CarModel._hug_strip(tris, grid, Vector3(0.5, 0.6, 0), 0.4, 0.07, false, half)
	runner.check(not strip.is_empty(), "strip built on a flat rear panel")
	var off := 0.0
	for v in strip:
		off = maxf(off, absf(v.z - 2.0))
	runner.check(absf(off - 0.01) < 0.002, "strip stands 1 cm off the panel (%.3f)" % off)
	var miss := CarModel._hug_strip(tris, grid, Vector3(1.4, 0.6, 0), 0.4, 0.07, false, half)
	runner.check(miss.is_empty(), "no strip where part of it would hang past the body")

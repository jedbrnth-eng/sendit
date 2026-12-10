# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends SceneTree
## Lists every garage car's materials: name, surface area (m^2, car space), texture, albedo, and the
## body-texture median luminance CarStyle uses as recolor_ref. Also prints the auto rig CarStyle
## derives. Usage: godot --headless --path . -s tools/probe_car_materials.gd [-- --car=<id>]

func _init() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--car="):
			only = a.substr(6)
	for id in CarCatalog.ids():
		if only != "" and id != only:
			continue
		var car := CarCatalog.build(id, false)
		var areas := CarStyle.material_areas(car)
		print("== %s" % id)
		var names := areas.keys()
		names.sort_custom(func(a, b): return areas[a].area > areas[b].area)
		for n in names:
			var e: Dictionary = areas[n]
			var m: Material = e.mat
			var tex := ""
			var col := ""
			if m is BaseMaterial3D:
				var bm := m as BaseMaterial3D
				tex = "tex" if bm.albedo_texture else "-"
				col = "%.2f,%.2f,%.2f" % [bm.albedo_color.r, bm.albedo_color.g, bm.albedo_color.b]
			print("   %-22s area=%6.2f  %s  %s  %s" % [n, e.area, tex, col, m.get_class()])
		var rig := CarStyle.rig_for(car, id)
		print("   RIG body=%s rims=%s lip=%s recolor_ref=%s exhaust_x=%s" % [rig.body, rig.rims, rig.lip, rig.get("recolor_ref", "-"), rig.exhaust_x])
		car.free()
	CarModel.release()
	quit()

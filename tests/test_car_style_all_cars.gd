# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends RefCounted
## Garage customisation works on EVERY car in CarCatalog (bug: Midnight Black bought on a Meshy car
## changed nothing, because CarStyle only had hand-written rigs for two cars). A new catalog car that
## the auto rig can't handle fails here, not in the player's garage.

var runner

const PAINT_SHADER := "res://scripts/vehicle/car_paint.gdshader"
const LOOK := {"paint": "paint_black", "finish": "finish_gloss", "pattern": "pattern_tiger",
	"wheels": "wheels_gold", "headlights": "head_xenon", "underglow": "glow_ice", "flame": "flame_blue",
	"engine": "engine_deep", "plate": "plate_gold"}


## [ShaderMaterial] of every car-paint surface on the car.
func _paint_mats(n: Node) -> Array:
	var out := []
	_paint_walk(n, out)
	return out


func _paint_walk(n: Node, out: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if m is ShaderMaterial and (m as ShaderMaterial).shader and (m as ShaderMaterial).shader.resource_path == PAINT_SHADER:
				out.append(m)
	for c in n.get_children():
		_paint_walk(c, out)


func _has_albedo(n: Node, col: Color) -> bool:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as StandardMaterial3D
			if m and m.albedo_color.is_equal_approx(col):
				return true
	for c in n.get_children():
		if _has_albedo(c, col):
			return true
	return false


## The catalog's own paint material for the car (its "coat"/"paints" entry): it must be what changes.
func _catalog_paint(id: String) -> String:
	var s := CarCatalog.spec(id)
	for n in s.coat:
		return String(n)
	for n in s.paints:
		if String(n).begins_with("Paint"):
			return String(n)
	return ""


func test_every_catalog_car_takes_paint_rims_and_extras() -> void:
	var black: Color = UnlockCatalog.get_item("paint_black").color
	var pink: Color = UnlockCatalog.get_item("paint_pink").color
	var gold: Color = UnlockCatalog.get_item("wheels_gold").color
	for id in CarCatalog.ids():
		var car := CarCatalog.build(id, true)
		CarStyle.apply(car, id, LOOK, "TEST 1")
		var mats := _paint_mats(car)
		runner.check(not mats.is_empty(), "%s: Midnight Black put car paint on the body" % id)
		var named := false
		for m in mats:
			var sm := m as ShaderMaterial
			if sm.resource_name == _catalog_paint(id):
				named = true
				var a: Color = sm.get_shader_parameter("albedo")
				runner.check(a.is_equal_approx(Color(black.r, black.g, black.b)), "%s: body albedo is Midnight Black (%s)" % [id, a])
				runner.check(int(sm.get_shader_parameter("pattern")) == 6, "%s: tiger wrap on the body" % id)
				var src := CarCatalog.build(id, false)
				var tex := CarStyle._body_texture(CarStyle._model(src), [sm.resource_name])
				src.free()
				if tex:  # a baked colour texture must be recoloured, not shown as-is
					runner.check(bool(sm.get_shader_parameter("recolor")), "%s: baked texture recoloured" % id)
		runner.check(named, "%s: the catalog paint material %s took the paint" % [id, _catalog_paint(id)])
		runner.check(_has_albedo(car, gold), "%s: gold rims fitted" % id)
		runner.check(car.get_node_or_null("StyleFx") is CarStyleFx, "%s: StyleFx (underglow/flames) exists" % id)
		var fx := car.get_node_or_null("StyleFx")
		var glow := false
		var flames := 0
		if fx:
			for c in fx.get_children():
				glow = glow or c is OmniLight3D
				flames += 1 if c is MeshInstance3D and (c as MeshInstance3D).mesh is CylinderMesh else 0
		runner.check(glow, "%s: underglow light" % id)
		runner.check(flames >= 2, "%s: exhaust flames (%d)" % [id, flames])
		var plate := car.get_node_or_null("Plate")
		runner.check(plate != null, "%s: number plate" % id)
		if plate:
			var half: Vector2 = car.get_meta("half_extents")
			runner.check(plate.position.z > 0.0 and plate.position.z < half.y + 0.5, "%s: plate on the rear (z %.2f)" % [id, plate.position.z])
		runner.check(is_equal_approx(float(car.get_meta("engine_pitch", 1.0)), 0.86), "%s: engine tone" % id)
		runner.check((car.get_meta("head_color", Color.BLACK) as Color).is_equal_approx(UnlockCatalog.get_item("head_xenon").color), "%s: headlight colour" % id)
		# Re-apply (garage hover) with a bright paint: the same car changes again.
		CarStyle.apply(car, id, {"paint": "paint_pink"}, "TEST 1")
		var pinked := false
		for m in _paint_mats(car):
			var a: Color = (m as ShaderMaterial).get_shader_parameter("albedo")
			pinked = pinked or a.is_equal_approx(Color(pink.r, pink.g, pink.b))
		runner.check(pinked, "%s: re-applied Hot Pink" % id)
		car.free()
	CarModel.release()


func test_every_catalog_car_has_a_full_rig() -> void:
	for id in CarCatalog.ids():
		var car := CarCatalog.build(id, false)
		var rig := CarStyle.rig_for(car, id)
		runner.check(not (rig.body as Array).is_empty(), "%s: rig has a body paint surface" % id)
		runner.check(not (rig.rims as Array).is_empty(), "%s: rig has rims" % id)
		runner.check((rig.exhaust_x as Array).size() >= 1, "%s: rig has exhaust tips" % id)
		for slot in UnlockCatalog.SLOTS:
			if slot != "car":
				runner.check(CarStyle.supports(car, id, slot), "%s supports %s" % [id, slot])
		if CarStyle._body_texture(CarStyle._model(car), rig.body):
			var ref := float(rig.get("recolor_ref", 0.0))
			runner.check(ref >= CarStyle.REF_MIN and ref <= CarStyle.REF_MAX, "%s: measured linear recolor_ref %.4f in range" % [id, ref])
		var half: Vector2 = car.get_meta("half_extents")
		var tip_z := half.y + float(rig.exhaust_z)
		runner.check(tip_z > half.y * 0.6 and tip_z < half.y + 0.3, "%s: flames start at the rear (z %.2f of %.2f)" % [id, tip_z, half.y])
		car.free()
	CarModel.release()


func test_auto_rig_reads_the_meshy_naming() -> void:
	var car := CarCatalog.build("zenko", false)
	var rig := CarStyle.rig_for(car, "zenko")
	runner.check(rig.body == ["Paint Zenko"], "zenko body = Paint Zenko (%s)" % [rig.body])
	runner.check(rig.rims == ["Rim Silver"], "zenko rims = Rim Silver (%s)" % [rig.rims])
	runner.check(rig.trim == ["Trim Zenko"], "zenko light trim recolours too (%s)" % [rig.trim])
	car.free()
	CarModel.release()


func test_factory_paint_restores_baked_trim() -> void:
	var car := CarCatalog.build("kaze", false)
	CarStyle.apply(car, "kaze", {"paint": "paint_black"})
	var found := {"trim_shader": false}
	for m in _paint_mats(car):
		if (m as ShaderMaterial).resource_name == "Trim Kaze":
			found.trim_shader = true
			runner.check(float((m as ShaderMaterial).get_shader_parameter("recolor_min")) > 0.0, "kaze trim recolours light texels only")
	runner.check(found.trim_shader, "kaze white skirts (baked trim) take Midnight Black")
	CarStyle.apply(car, "kaze", {"paint": "paint_factory"})
	for m in _paint_mats(car):
		runner.check((m as ShaderMaterial).resource_name != "Trim Kaze", "factory paint puts the baked trim back")
	car.free()
	CarModel.release()


func test_garage_never_sells_an_item_the_car_cant_take() -> void:
	var p := Profile.new()
	p.credits = 5000
	var st := CarSelect.status(p, "zenko", "paint_black", false)
	runner.check(st.kind == "locked", "unsupported slot shows greyed out (%s)" % st.kind)
	CarSelect.activate(p, "zenko", "paint_black", false)
	runner.check(p.credits == 5000 and not p.owns("paint_black"), "unsupported item is not sold")
	runner.check(CarSelect.status(p, "zenko", "paint_black", true).kind == "buy", "supported item is for sale")


func test_buy_equip_save_reload_rebuild_wears_it() -> void:
	var path := OS.get_user_data_dir() + "/test_style_profile.cfg"
	DirAccess.remove_absolute(path)
	var p := Profile.new()
	p.credits = 5000
	for id in CarCatalog.ids():
		var msg := CarSelect.activate(p, id, "paint_black")
		runner.check(msg.begins_with("BOUGHT") or msg.begins_with("EQUIPPED"), "%s: Midnight Black bought/equipped (%s)" % [id, msg])
		runner.check(p.loadout(id).paint == "paint_black", "%s: loadout holds it" % id)
	runner.check(ProfileStore.save_to(p, path) == OK, "profile saved to a temp file")
	var q := ProfileStore.load_from(path)
	var black: Color = UnlockCatalog.get_item("paint_black").color
	for id in CarCatalog.ids():
		runner.check(q.loadout(id).paint == "paint_black", "%s: saved loadout survives reload" % id)
		var car := CarCatalog.build(id, false)
		CarStyle.apply(car, id, q.loadout(id))
		var ok := false
		for m in _paint_mats(car):
			var a: Color = (m as ShaderMaterial).get_shader_parameter("albedo")
			ok = ok or a.is_equal_approx(Color(black.r, black.g, black.b))
		runner.check(ok, "%s: rebuilt car wears the saved Midnight Black" % id)
		car.free()
	DirAccess.remove_absolute(path)
	CarModel.release()

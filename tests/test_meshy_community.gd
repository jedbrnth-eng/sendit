# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends RefCounted
## Meshy community cars (CC0; tools/meshy/traffic_cars.py + specs/<car>.py): every traffic row,
## police row and new garage car points at a file that loads, stays inside its triangle and file-size
## budget (they ship to iPhone too), carries only fictional names, and has a CREDITS.md row.

var runner

const DIR := "res://assets/traffic/meshy_community/"
const GARAGE := ["zenko", "okari", "halo", "vesper"]
## Real makes, models and the source titles' real-car words: none may appear in a shipped file
## name, a node/material/image name inside the GLB, a catalogue name or a CREDITS.md asset title.
const BRANDS := ["toyota", "honda", "nissan", "mazda", "subaru", "mitsubishi", "suzuki", "lexus", "acura",
	"ferrari", "lamborghini", "porsche", "bmw", "mercedes", "benz", "audi", "volkswagen", "vw", "tesla",
	"bugatti", "mclaren", "ford", "chevrolet", "chevy", "dodge", "hellcat", "jeep", "kia", "hyundai",
	"volvo", "byd", "togg", "avatr", "smart", "ikarus", "proton", "satria", "satrio", "skoda", "seat",
	"opel", "peugeot", "renault", "citroen", "fiat", "alfa", "maserati", "lotus", "jaguar", "bentley",
	"rolls", "cadillac", "lincoln", "gmc", "ram", "isuzu", "hino", "scania", "man", "iveco", "freightliner",
	"kenworth", "peterbilt", "sprinter", "hiace", "c10", "arst", "bao", "volo"]


static func _has_word(haystack: String, word: String) -> bool:
	return RegEx.create_from_string("(^|[^a-z0-9])" + word + "([^a-z0-9]|$)").search(haystack.to_lower()) != null


static func community_traffic() -> Array:
	var out: Array = []
	for m in TrafficManager.MODELS:
		if String(m[0]).begins_with(DIR):
			out.append(m)
	return out


static func community_police() -> Array:
	var out: Array = []
	for m in PoliceFleet.MODELS:
		if String(m[0]).begins_with(DIR):
			out.append(m)
	return out


static func tris(n: Node) -> int:
	var t := 0
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mesh := (n as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(s)
			var idx = a[Mesh.ARRAY_INDEX]
			var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			t += (idx.size() if idx != null and not (idx as PackedInt32Array).is_empty() else verts.size()) / 3
	for c in n.get_children():
		t += tris(c)
	return t


## Names stored inside a GLB (nodes, meshes, materials, images).
static func glb_names(path: String) -> Array:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < 20:
		return []
	var doc = JSON.parse_string(bytes.slice(20, 20 + bytes.decode_u32(12)).get_string_from_utf8())
	var out: Array = []
	if doc is Dictionary:
		for k in ["nodes", "meshes", "materials", "images"]:
			for item in doc.get(k, []):
				out.append(String(item.get("name", "")))
	return out


func test_community_traffic_is_the_majority() -> void:
	var rows := community_traffic()
	runner.check(rows.size() >= 20, "at least 20 Meshy community traffic models (got %d)" % rows.size())
	var new_w := 0
	var all_w := 0
	for m in TrafficManager.MODELS:
		all_w += int(m[3])
		if String(m[0]).begins_with(DIR):
			new_w += int(m[3])
	runner.check(new_w * 100 >= all_w * 65, "community cars are >= 65%% of spawns (%d of %d)" % [new_w, all_w])
	var seen := {}
	for m in rows:
		runner.check(not seen.has(m[0]), "listed once: " + String(m[0]))
		seen[m[0]] = true
		runner.check(m.size() == 7 and not bool(m[6]), "%s: full row, baked livery (no repaint)" % String(m[0]).get_file())
		runner.check(int(m[3]) >= 1 and float(m[4]) >= 0.75 and float(m[4]) <= 1.1, "%s: sane weight/speed" % String(m[0]).get_file())


func test_every_row_points_at_a_real_file() -> void:
	for m in community_traffic() + community_police():
		runner.check(ResourceLoader.exists(m[0]), "exists: " + String(m[0]))
	for id in GARAGE:
		runner.check(CarCatalog.has(id), "garage has " + id)
		runner.check(ResourceLoader.exists(CarCatalog.spec(id).model), "exists: " + String(CarCatalog.spec(id).model))
		runner.check(UnlockCatalog.has_item("car_" + id), "unlock entry for " + id)


func test_traffic_models_load_build_and_fit_budgets() -> void:
	for m in community_traffic():
		var path: String = m[0]
		var bytes := FileAccess.get_file_as_bytes(path).size()
		runner.check(bytes > 0 and bytes <= int(2.5 * 1024 * 1024), "%s <= 2.5 MB (%d)" % [path.get_file(), bytes])
		var body := CarModel.build(path, m[1])
		runner.check(body != null, "%s builds" % path.get_file())
		if body == null:
			continue
		var big: bool = float(m[1]) > 6.0   # buses, coach, box truck, semi tractor
		var t := tris(body)
		runner.check(t >= 4000 and t <= (35000 if big else 25000), "%s tris %d within budget" % [path.get_file(), t])
		var he: Vector2 = body.get_meta("half_extents")
		runner.check(absf(he.y * 2.0 - float(m[1])) < 0.05, "%s normalised to %.2f m" % [path.get_file(), m[1]])
		# body + mirrors: cars ~1.8-2.5 m, buses and trucks up to ~3.3 m over their mirrors
		runner.check(he.x * 2.0 > 1.4 and he.x * 2.0 < (3.3 if big else 2.6), "%s width %.2f m" % [path.get_file(), he.x * 2.0])
		runner.check(body.wheels.size() >= 4, "%s has spinning wheels (%d)" % [path.get_file(), body.wheels.size()])
		body.free()
	CarModel.release()


func test_police_variants_fit_budgets() -> void:
	for m in community_police():
		var bytes := FileAccess.get_file_as_bytes(m[0]).size()
		runner.check(bytes > 0 and bytes <= int(2.5 * 1024 * 1024), "%s <= 2.5 MB (%d)" % [String(m[0]).get_file(), bytes])
		runner.check(int(m[3]) >= 3, "%s joins at heat 3+" % String(m[0]).get_file())


func test_garage_cars_fit_budgets() -> void:
	for id in GARAGE:
		var s := CarCatalog.spec(id)
		var bytes := FileAccess.get_file_as_bytes(s.model).size()
		runner.check(bytes > 0 and bytes <= 4 * 1024 * 1024, "%s <= 4 MB (%d)" % [id, bytes])
		var car := CarCatalog.build(id, false)
		var t := tris(car)
		runner.check(t > 20000 and t <= 60000, "%s tris %d <= 60k" % [id, t])
		runner.check(car.wheels.size() == 4, "%s has four procedural wheels" % id)
		car.free()
	CarModel.release()


func test_no_real_brand_names_anywhere() -> void:
	var files: Array = []
	for f in DirAccess.get_files_at(DIR):
		files.append(f)
	for id in GARAGE:
		for f in DirAccess.get_files_at("res://assets/cars/" + id):
			files.append(f)
	runner.check(files.size() > 20, "found community files (%d)" % files.size())
	for f in files:
		for b in BRANDS:
			runner.check(not _has_word(String(f).get_basename().replace("_", " "), b), "no '%s' in file %s" % [b, f])
	var names: Array = []
	for m in community_traffic() + community_police():
		names.append_array(glb_names(m[0]))
	for id in GARAGE:
		names.append_array(glb_names(CarCatalog.spec(id).model))
		names.append(String(CarCatalog.spec(id).name))
		names.append(String(CarCatalog.spec(id).tagline))
		names.append(String(UnlockCatalog.get_item("car_" + id).name))
	for nm in names:
		for b in BRANDS:
			runner.check(not _has_word(String(nm).replace("_", " "), b), "no '%s' in name '%s'" % [b, nm])


func test_every_community_asset_has_its_own_credit_row() -> void:
	var credits := FileAccess.get_file_as_string("res://CREDITS.md")
	var rows := credits.split("\n")
	var paths: Array = []
	for m in community_traffic() + community_police():
		paths.append(String(m[0]).trim_prefix("res://").trim_suffix(".glb"))
	for id in GARAGE:
		paths.append("assets/cars/" + id)
	for p in paths:
		var row := ""
		for line in rows:
			if line.begins_with("| ") and (line.contains("| " + p + "* |") or line.contains("| " + p + " |")):
				row = line
		runner.check(row != "", "CREDITS.md row for " + p)
		runner.check(row.contains("CC0") and row.contains("Meshy community model") and row.contains("https://www.meshy.ai/")
			and row.contains("task "), "%s credit names the licence, post and task" % p)
		if row == "":
			continue
		for b in BRANDS:
			runner.check(not _has_word(row.split("|")[1], b), "credit title for %s has no '%s'" % [p, b])


# Phones run these too (iOS port): every texture the community cars ship is at most 1024 px.
func test_community_textures_fit_the_phone_budget() -> void:
	var dirs: Array = ["res://assets/traffic/meshy_community/"]
	for id in GARAGE:
		dirs.append("res://assets/cars/%s/" % id)
	var seen := 0
	for d in dirs:
		for f in DirAccess.get_files_at(d):
			if f.get_extension() in ["jpg", "png"]:
				var tex := load(d + f) as Texture2D
				runner.check(tex != null, "%s%s loads" % [d, f])
				if tex:
					seen += 1
					runner.check(tex.get_width() <= 1024 and tex.get_height() <= 1024,
						"%s%s is %dx%d (<= 1024 px)" % [d, f, tex.get_width(), tex.get_height()])
	runner.check(seen >= dirs.size(), "found the community textures (%d)" % seen)

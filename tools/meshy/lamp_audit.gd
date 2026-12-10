# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends SceneTree
## Lamp audit for the Meshy community cars: for every garage car, community traffic row and police
## row, builds the car through CarModel and prints one LAMP line per car: authored head/tail
## triangles, generated body-hugging strips, which corners are lit, and the worst gap (cm) between a
## flare / strip and the body surface (CarModel.lamp_report). ok = every gap <= 4 cm, 4 corners lit. usage:
##   godot --headless --path . -s tools/meshy/lamp_audit.gd

const DIR := "res://assets/traffic/meshy_community/"


func _init() -> void:
	var rows: Array = []
	for id in ["zenko", "okari", "halo", "vesper"]:
		var s := CarCatalog.spec(id)
		rows.append([id, s.model, s.length])
	for m in TrafficManager.MODELS + PoliceFleet.MODELS:
		if String(m[0]).begins_with(DIR):
			rows.append([String(m[0]).get_file().get_basename(), m[0], m[1]])
	var bad := 0
	for r in rows:
		var car := CarModel.build(r[1], r[2], 0.0, 0.0, Color(0, 0, 0, 0), true)
		var info := CarModel.lamp_report(car)
		var worst := 0.0
		for g in info.gaps:
			worst = maxf(worst, g)
		var cl: Dictionary = car.get_meta("lamp_clusters")
		var ok: bool = worst <= CarModel.LAMP_MAX_GAP and cl.has("hl") and cl.has("hr") and cl.has("tl") and cl.has("tr")
		if not ok:
			bad += 1
		print("LAMP %-20s head %5d tail %5d strips %d corners %s worst_gap_cm %6.1f %s" % [
			r[0], info.head, info.tail, info.strips, ",".join(cl.keys()), worst * 100.0, "ok" if ok else "BAD"])
		if OS.get_environment("LAMP_VERBOSE") != "":
			print("   gaps cm ", info.gaps.map(func(g): return snappedf(g * 100.0, 0.1)))
		car.free()
	print("LAMP_AUDIT cars=%d bad=%d" % [rows.size(), bad])
	CarModel.release()
	quit(0)

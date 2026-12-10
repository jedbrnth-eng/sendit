# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends Node3D
## World-only proof shots of the scenery set pieces and weather (no cars, no HUD). Real renderer:
##   godot --path . --resolution 1920x1080 res://scripts/world/world_probe.tscn -- --out=<dir> \
##     [--weather=clear|rain|fog|dusk|neon] [--shots=road,works,...] [--settings-file=<cfg>]
## Saves <shot>.png per shot and prints WORLD_SHOT lines, then quits. Shot poses use the chunk
## indices of WorldScenery.ZONES (first cycle), so they follow the layout if it changes.

const SHOTS := ["road", "works", "works_wide", "tunnel_portal", "tunnel_in", "toll", "vms", "bridge",
	"bridge_side", "billboard", "skyline"]


func _chunk_z(index: int) -> float:
	return -index * RoadSpec.CHUNK_LEN - RoadSpec.CHUNK_LEN * 0.5


func _first(zone: String) -> int:
	for i in range(3, 3 + WorldScenery.CYCLE):
		if WorldScenery.zone_for(i) == zone:
			return i
	return 5


## [camera position, look target] for a shot.
func _pose(shot: String) -> Array:
	var W := RoadSpec.outer_edge()
	var lx := RoadSpec.lane_x(1)
	match shot:
		"works":
			var z := _chunk_z(_first("works"))
			return [Vector3(lx + 7.0, 2.6, z + 48.0), Vector3(W + 8.0, 2.5, z + 5.0)]
		"works_wide":
			var z := _chunk_z(_first("works"))
			return [Vector3(lx, 2.3, z + 130.0), Vector3(W + 14.0, 9.0, z - 40.0)]
		"tunnel_portal":
			var z := _chunk_z(_first("tunnel"))
			return [Vector3(lx, 2.4, z + 82.0), Vector3(lx + 1.0, 7.0, z + 50.0)]
		"tunnel_in":
			var z := _chunk_z(_first("tunnel"))
			return [Vector3(lx, 2.2, z + 20.0), Vector3(lx - 0.5, 3.0, z - 60.0)]
		"toll":
			var z := _chunk_z(_first("toll"))
			return [Vector3(lx, 2.4, z + 70.0), Vector3(lx + 2.0, 6.0, z)]
		"vms":
			var z := _chunk_z(_first("vms"))
			return [Vector3(lx, 2.2, z + 55.0), Vector3(lx + 2.0, 7.0, z)]
		"bridge":
			var z := _chunk_z(_first("bridge")) - RoadSpec.CHUNK_LEN * 0.5
			return [Vector3(lx, 2.5, z + 140.0), Vector3(lx + 4.0, 22.0, z)]
		"bridge_side":
			var z := _chunk_z(_first("bridge")) - RoadSpec.CHUNK_LEN * 0.5
			return [Vector3(W + 70.0, -6.0, z + 90.0), Vector3(0.0, 12.0, z)]
		"billboard":
			for i in range(3, 60):
				for b in WorldScenery.billboards(i, float(Weather.get_look("neon"))):
					if b.side > 0.0:
						var z := _chunk_z(i) + float(b.z)
						return [Vector3(W - 1.0, 2.6, z + 26.0), Vector3(W + WorldScenery.BB_X, WorldScenery.BB_Y - 1.5, z)]
		"skyline":
			return [Vector3(lx, 3.5, -300.0), Vector3(160.0, 40.0, -520.0)]
	return [Vector3(lx, 2.2, -300.0), Vector3(lx, 4.0, -600.0)]


func _ready() -> void:
	var out := String(LaunchArgs.get_value("out", "/tmp/sendit_world"))
	var shots: PackedStringArray = String(LaunchArgs.get_value("shots", ",".join(SHOTS))).split(",", false)
	if LaunchArgs.has("settings-file"):
		Settings.file = String(LaunchArgs.get_value("settings-file"))
		Settings.get_current().load_from()
	Settings.get_current().apply(get_tree())
	DirAccess.make_dir_recursive_absolute(out)
	add_child(NightEnvironment.new())
	var h := Highway.new()
	add_child(h)
	var rp := RoadsideProps.new()
	rp.setup(7)
	add_child(rp)
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.far = 4000.0
	add_child(cam)
	cam.make_current()
	for shot in shots:
		var pose := _pose(shot)
		cam.position = pose[0]
		cam.look_at(pose[1])
		h.update_stream(cam.position.z)
		rp.update_stream(cam.position.z)
		for f in 30:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var path := "%s/%s.png" % [out, shot]
		get_viewport().get_texture().get_image().save_png(path)
		print("WORLD_SHOT %s weather=%s" % [path, Weather.current])
	CarModel.release()
	PropKit.release()
	get_tree().quit()

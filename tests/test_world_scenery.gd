# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends RefCounted
## Set-piece scenery (scripts/world/world_scenery.gd): the zone rhythm keeps clear of the sign
## gantries and the spawn, billboards stay beyond the road with fictional brands, the tunnel and
## bridge chunks bake their own furniture, and streaming builds every zone without errors.

var runner

const BRANDS := ["coca", "pepsi", "shell", "mobil", "texaco", "7-eleven", "mcdonald", "starbucks", "nike",
	"toyota", "honda", "nissan", "bmw", "ferrari", "red bull", "monster", "visa", "samsung", "apple",
	"emirates", "qatar", "thai airways", "singha", "chang", "leo beer", "meshy"]


func test_zones_avoid_gantries_and_the_spawn() -> void:
	var kinds := {}
	for i in range(-2, 3):
		runner.check(WorldScenery.zone_for(i) == "plain", "chunk %d around the spawn is plain" % i)
	for i in range(0, 4 * WorldScenery.CYCLE):
		var z := WorldScenery.zone_for(i)
		kinds[z] = true
		if z != "plain":
			runner.check(not Highway.is_gantry_chunk(i), "chunk %d: %s not on a sign gantry" % [i, z])
			runner.check(not RoadsideProps.is_signal_chunk(i), "chunk %d: %s not on a lane-signal gantry" % [i, z])
	for k in ["works", "tunnel", "bridge", "toll", "vms"]:
		runner.check(kinds.has(k), "%s appears" % k)


func test_tunnels_and_bridges_are_whole_runs() -> void:
	for i in range(3, 3 + WorldScenery.CYCLE):
		var z := WorldScenery.zone_for(i)
		if z in ["tunnel", "bridge"] and WorldScenery.is_first(i):
			var n := 0
			while WorldScenery.zone_for(i + n) == z:
				n += 1
			runner.check(n >= 2, "%s at chunk %d spans %d chunks" % [z, i, n])


func test_billboards_are_fictional_and_off_the_road() -> void:
	var count := 0
	for i in range(0, 200):
		var a := WorldScenery.billboards(i)
		runner.check(a == WorldScenery.billboards(i), "billboards are deterministic")
		for b in a:
			count += 1
			runner.check(WorldScenery.zone_for(i) in ["plain", "vms"], "billboard only on plain road")
			runner.check(absf(float(b.z)) + WorldScenery.BB_W * 0.5 < RoadSpec.CHUNK_LEN * 0.5 + 6.0, "billboard inside its chunk")
	runner.check(count > 40, "plenty of billboards in 20 km (%d)" % count)
	runner.check(WorldScenery.BB_X - WorldScenery.BB_W * 0.5 > RoadsideProps.NEAR.y + 1.0, "billboards stand behind the roadside props")
	for ad in WorldScenery.ADS:
		for line in [ad[0], ad[1]]:
			var low := String(line).to_lower()
			for b in BRANDS:
				runner.check(not low.contains(b), "ad '%s' names no brand" % line)
	var more := 0
	for i in range(0, 200):
		more += WorldScenery.billboards(i, 1.0).size()
	runner.check(more > count, "NEON CITY puts up more billboards (%d > %d)" % [more, count])


func test_every_weather_has_sign_messages() -> void:
	for w in Weather.IDS:
		var l := WorldScenery.vms_lines(15, w)
		runner.check(l.size() == 2 and String(l[0]) != "", "%s has a two-line message" % w)


func test_roadside_frontage_leaves_set_pieces_alone() -> void:
	for i in range(3, 3 + WorldScenery.CYCLE):
		var z := WorldScenery.zone_for(i)
		for it in RoadsideProps.layout(i, 7):
			if it.id == "signal_head" or (it.id == "pier" and z == "toll"):
				continue
			runner.check(not z in ["tunnel", "bridge", "toll"], "chunk %d (%s) has no roadside %s" % [i, z, it.id])
			if z == "works":
				runner.check(float(it.x) < 0.0, "construction side stays clear (%s)" % it.id)


func test_tunnel_and_bridge_sets_bake() -> void:
	var h := Highway.new()
	h._ready()
	runner.check(h._sets.has("std") and h._sets.has("tunnel") and h._sets.has("bridge"), "three furniture sets")
	var spots := func(set_: Dictionary) -> int:
		var n := 0
		for l in set_.lights:
			if l is SpotLight3D:
				n += 1
		return n
	runner.check(spots.call(h._sets.std) > 0, "street lamps on the open road")
	runner.check(spots.call(h._sets.tunnel) == 0, "no lamp poles inside the tunnel")
	runner.check(h._sets.tunnel.lights.size() >= 2, "the tunnel has its own lights")
	runner.check(h._sets.bridge.meshes.size() > 0 and h._sets.std.meshes.size() > 0, "both sets merged")
	h._exit_tree()
	for c in h.get_children():
		c.free()
	h.free()


func test_streaming_builds_every_zone() -> void:
	var h := Highway.new()
	h._ready()
	var s := WorldScenery.new()
	s._ready()
	var built := {}
	var z := 0.0
	while z > -WorldScenery.CYCLE * RoadSpec.CHUNK_LEN:
		s.update_stream(z)
		for i in s._chunks:
			built[WorldScenery.zone_for(i)] = true
		z -= 400.0
	for k in ["works", "tunnel", "bridge", "toll", "vms", "plain"]:
		runner.check(built.has(k), "streamed a %s chunk" % k)
	for c in s.get_children():
		c.free()
	s._exit_tree()
	s.free()
	h._exit_tree()
	for c in h.get_children():
		c.free()
	h.free()
	PropKit.release()

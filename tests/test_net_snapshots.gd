# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends RefCounted
## Rival playback (scripts/net/snapshot_buffer.gd): ~100 ms behind, between real states, smooth
## through jitter and a lost packet, never backwards, a clean cut on the GO jump.

var runner


func _st(t: float, progress: float, x := 6.0) -> Dictionary:
	return NetProtocol.unpack_state(NetProtocol.pack_state(t, progress, x, 0.0, 60.0, 0, 0, 0, 1, 200.0))


func test_plays_back_between_states() -> void:
	var b := SnapshotBuffer.new()
	runner.check(b.sample(0.0, 0.016).is_empty(), "nothing before the first state")
	# Sender clock = ours + 50 s; 20 Hz states of a car at 60 m/s.
	for i in 20:
		b.push(_st(50.0 + i * 0.05, i * 3.0), i * 0.05 + 0.03)
	var s := b.sample(0.95 + 0.03, 0.0)
	# 0.1 s behind the newest (progress 57 at 0.95): about 51 m.
	runner.check(absf(float(s.progress) - 51.0) < 1.0, "~100 ms behind: %.2f" % float(s.progress))


func test_drops_old_and_duplicate_states() -> void:
	var b := SnapshotBuffer.new()
	runner.check(b.push(_st(1.0, 0.0), 0.0), "first")
	runner.check(not b.push(_st(1.0, 3.0), 0.01), "duplicate time dropped")
	runner.check(not b.push(_st(0.9, 3.0), 0.02), "older dropped (reordered UDP)")
	runner.check(not b.push({}, 0.03), "junk dropped")
	runner.check(b.size() == 1, "one kept")


func test_never_goes_backwards_through_jitter_and_loss() -> void:
	var b := SnapshotBuffer.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var last := -INF
	var back := 0
	var t := 0.0
	var arrive := []
	for i in 200:
		if i % 17 == 5:
			continue  # lost packet
		arrive.append([i * 0.05 + rng.randf_range(0.02, 0.09), i])
	arrive.sort_custom(func(a, c): return a[0] < c[0])
	var k := 0
	while t < 10.0:
		while k < arrive.size() and arrive[k][0] <= t:
			b.push(_st(float(arrive[k][1]) * 0.05, float(arrive[k][1]) * 3.0), arrive[k][0])
			k += 1
		var s := b.sample(t, 1.0 / 60.0)
		if not s.is_empty():
			if float(s.progress) < last - 0.001:
				back += 1
			last = float(s.progress)
		t += 1.0 / 60.0
	runner.check(back == 0, "progress never runs backwards (%d)" % back)
	runner.check(last > 150.0, "kept up: %.1f" % last)


func test_go_jump_is_a_cut_not_a_slide() -> void:
	var b := SnapshotBuffer.new()
	b.push(_st(0.0, 0.0), 0.0)
	b.push(_st(0.05, 0.0), 0.05)
	b.push(_st(0.10, 400.0), 0.10)  # a 400 m jump in one step (never driving)
	b.push(_st(0.15, 403.0), 0.15)
	var s := b.sample(0.17, 0.0)  # render time ~0.07: between the jump's two states
	runner.check(float(s.progress) == 0.0 or float(s.progress) == 400.0, "no slide across a jump: %.1f" % float(s.progress))


func test_extrapolates_briefly_then_holds() -> void:
	var b := SnapshotBuffer.new()
	for i in 5:
		b.push(_st(i * 0.05, i * 3.0), i * 0.05)
	var a := b.sample(0.2 + 0.1 + 0.05, 0.0)
	runner.check(float(a.progress) > 12.0 and float(a.progress) <= 12.0 + 60.0 * SnapshotBuffer.EXTRAPOLATE + 0.01, "a little ahead")
	var far := b.sample(5.0, 0.0)
	runner.check(float(far.progress) <= 12.0 + 60.0 * SnapshotBuffer.EXTRAPOLATE + 0.01, "then holds")

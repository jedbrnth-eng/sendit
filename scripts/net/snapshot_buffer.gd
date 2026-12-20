# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name SnapshotBuffer extends RefCounted
## One rival's recent states and where to draw them now (pure; tests/test_net_snapshots.gd).
## States carry the sender's clock. The buffer learns the gap between that clock and ours (the
## smallest gap seen lately = the fastest delivery) and plays the rival back `delay` s behind the
## newest state, between two real states, so jitter and a lost packet never show. The playback
## clock only moves forward, at 0.9x-1.1x real time while it catches up, so a late burst bends the
## speed a little instead of jumping. Adapted from the Smoke Room Casino's buffer (same author).

const KEEP := 40  # states kept (2 s at 20 Hz)
const EXTRAPOLATE := 0.15  # s past the newest state it will guess ahead
const TELEPORT := 40.0  # m between two states: a jump (the GO reset), not driving

var delay := NetProtocol.INTERP_DELAY
var _snaps: Array = []  # unpacked states (NetProtocol.unpack_state), oldest first
var _gaps: Array = []  # local arrival - sender t, the last KEEP
var _offset := 0.0
var _render := -1.0  # playback time on the sender's clock; < 0 = not started


## `s` is an unpacked state; `now` our clock (s). Old or repeated states are dropped.
func push(s: Dictionary, now: float) -> bool:
	if s.is_empty():
		return false
	var t := float(s.t)
	if not _snaps.is_empty() and t <= float(_snaps[-1].t):
		return false
	_snaps.append(s)
	if _snaps.size() > KEEP:
		_snaps.pop_front()
	_gaps.append(now - t)
	if _gaps.size() > KEEP:
		_gaps.pop_front()
	_offset = _gaps.min()
	return true


func size() -> int:
	return _snaps.size()


func newest() -> Dictionary:
	return {} if _snaps.is_empty() else _snaps[-1]


## Where the rival is at our time `now`, `dt` s after the last call: {progress, x, yaw, speed};
## {} before the first state.
func sample(now: float, dt: float) -> Dictionary:
	if _snaps.is_empty():
		return {}
	var target := now - _offset - delay
	if _render < 0.0 or absf(target - _render) > 1.0:
		_render = target  # first frame, or a long stall: start over rather than fast-forward
	else:
		_render += maxf(dt, 0.0) * clampf(1.0 + (target - _render) * 2.0, 0.9, 1.1)
	var rt := _render
	if rt <= float(_snaps[0].t):
		return _pick(_snaps[0])
	for i in range(_snaps.size() - 1):
		var a: Dictionary = _snaps[i]
		var b: Dictionary = _snaps[i + 1]
		if rt < float(b.t):
			var span := float(b.t) - float(a.t)
			var f := clampf((rt - float(a.t)) / maxf(span, 0.0001), 0.0, 1.0)
			if absf(float(b.progress) - float(a.progress)) > TELEPORT:
				return _pick(a if f < 0.5 else b)
			return {"progress": lerpf(float(a.progress), float(b.progress), f), "x": lerpf(float(a.x), float(b.x), f),
				"yaw": lerp_angle(float(a.yaw), float(b.yaw), f), "speed": lerpf(float(a.speed), float(b.speed), f)}
	# Ran past the newest (a late or lost packet): carry on at the last velocity for up to
	# EXTRAPOLATE s, then hold, so one missing state is a non-event rather than a stop-and-jump.
	var last: Dictionary = _snaps[-1]
	if _snaps.size() >= 2:
		var prev: Dictionary = _snaps[-2]
		var span := float(last.t) - float(prev.t)
		var ahead := minf(rt - float(last.t), EXTRAPOLATE)
		if span > 0.0 and absf(float(last.progress) - float(prev.progress)) < TELEPORT:
			var out := _pick(last)
			out.progress = float(last.progress) + (float(last.progress) - float(prev.progress)) / span * ahead
			out.x = float(last.x) + (float(last.x) - float(prev.x)) / span * ahead
			return out
	return _pick(last)


static func _pick(s: Dictionary) -> Dictionary:
	return {"progress": float(s.progress), "x": float(s.x), "yaw": float(s.yaw), "speed": float(s.speed)}

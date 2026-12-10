# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name PerfOverlay extends CanvasLayer
## On-device performance telemetry (phones first, works on desktop too).
##  - Overlay (Settings > DEBUG > PERF OVERLAY, or `--perf-overlay`): FPS, frame ms (mean / p99 of the
##    last second), draw calls, primitives, 3D scale, quality tier. Top-centre inside the safe area.
##  - File log (Settings > DEBUG > PERF LOG, or `--perf-log`): one CSV row per second to
##    user://perf_log.csv (rewritten each app start, flushed every row so a killed app keeps it).
##    Pull it from a phone with
##      xcrun devicectl device copy from --device <UDID> --domain-type appDataContainer \
##        --domain-identifier com.jedbrown.sendit --source Documents/perf_log.csv --destination perf.csv
##    (Godot's user:// on iOS is the app's Documents folder.) tools/perf_device.py summarises it.
## Pure maths: PerfOverlay.window_stats() (tests/test_mobile.gd).

const LOG_PATH := "user://perf_log.csv"
const HEADER := "t_s,screen,fps,mean_ms,p99_ms,max_ms,draws,prims,objects,gpu_ms,cpu_ms,scale,quality,refresh_hz,max_fps,uneven"

var main: Node
var _label: Label
var _ms := PackedFloat32Array()
var _acc := 0.0
var _last_us := 0
var _t0_us := 0
var _file: FileAccess
var _rows := 0
var show_overlay := false
var log_enabled := false
static var _log_started := false   # first open this app run truncates; scene reloads append


## mean / p99 / max frame ms and fps for one window of frame times (pure).
## The beat frames should land on (pure): the frame cap, else the display rate or half of it
## (a 120 Hz panel driven at 60 Hz reports 120), whichever the window's mean is closer to.
static func pacing_target(ms: PackedFloat32Array, max_fps: int, refresh: float) -> float:
	if max_fps > 0:
		return float(max_fps)
	if refresh <= 0.0:
		refresh = 60.0
	if ms.is_empty():
		return refresh
	var mean := 0.0
	for v in ms:
		mean += v
	var fps := 1000.0 / (mean / ms.size())
	return refresh if absf(fps - refresh) < absf(fps - refresh * 0.5) else refresh * 0.5


## `uneven`: share of frames more than 25% off the target interval (frame pacing; 0 = smooth).
static func window_stats(ms: PackedFloat32Array, target_hz := 60.0) -> Dictionary:
	if ms.is_empty():
		return {"fps": 0.0, "mean": 0.0, "p99": 0.0, "max": 0.0, "uneven": 0.0}
	var s := FrameStats.summary(ms)
	return {"fps": 1000.0 / s.mean if s.mean > 0.0 else 0.0, "mean": s.mean, "p99": s.p99, "max": s.max,
		"uneven": FrameStats.pacing_jitter(ms, target_hz)}


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	if main == null:
		main = get_parent()
	_label = Label.new()
	_label.add_theme_font_override("font", load(SettingsMenu.BODY))
	_label.add_theme_font_size_override("font_size", 24)
	_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.2))
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_label.add_theme_constant_override("shadow_offset_y", 2)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_label.offset_left = -520
	_label.offset_right = 520
	add_child(_label)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_t0_us = 0  # t_s = seconds since app start (ticks), so rows from scene reloads line up
	refresh_settings()


## Re-read the toggles (Settings menu calls this through the mobile_feel group on apply).
func refresh_settings() -> void:
	var st := Settings.get_current()
	show_overlay = LaunchArgs.has("perf-overlay") or bool(st.get_value("perf_overlay"))
	log_enabled = LaunchArgs.has("perf-log") or bool(st.get_value("perf_log"))
	_label.visible = show_overlay
	if log_enabled and _file == null:
		if _log_started and FileAccess.file_exists(LOG_PATH):
			_file = FileAccess.open(LOG_PATH, FileAccess.READ_WRITE)
			if _file:
				_file.seek_end()
		else:
			_file = FileAccess.open(LOG_PATH, FileAccess.WRITE)
			if _file:
				_file.store_line(HEADER)
				_file.flush()
				_log_started = true
				print("PERF_LOG ", ProjectSettings.globalize_path(LOG_PATH))
	elif not log_enabled and _file != null:
		_file.close()
		_file = null


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _last_us > 0:
		_ms.append((now - _last_us) / 1000.0)
	_last_us = now
	_acc += delta
	if _acc < 1.0:
		return
	_acc = 0.0
	if get_tree().paused and not show_overlay:
		_ms.clear()
		return
	var w := window_stats(_ms, pacing_target(_ms, Engine.max_fps, DisplayServer.screen_get_refresh_rate()))
	_ms.clear()
	var rid := get_viewport().get_viewport_rid()
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var objs := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(rid)
	var cpu := RenderingServer.viewport_get_measured_render_time_cpu(rid)
	var scale := get_viewport().scaling_3d_scale
	var q := Settings.get_current().effective().quality()
	var screen := String(main.get("screen")) if main != null and is_instance_valid(main) else ""
	var hz := DisplayServer.screen_get_refresh_rate()
	if show_overlay:
		_label.offset_top = MobileSafeArea.rect(get_viewport()).position.y + 8.0
		_label.offset_bottom = _label.offset_top + 36.0
		_label.text = "%d FPS  ·  %.1f ms  (p99 %.1f)  ·  %d draws  ·  %.0fk tris  ·  3D %d%%  ·  %s" % [
			roundi(w.fps), w.mean, w.p99, draws, prims / 1000.0, roundi(scale * 100.0),
			Settings.LEVELS[q] if q >= 0 else "CUSTOM"]
	if _file:
		_file.store_line("%.1f,%s,%.1f,%.2f,%.2f,%.2f,%d,%d,%d,%.2f,%.2f,%.2f,%d,%.0f,%d,%.3f" % [
			(now - _t0_us) / 1e6, screen, w.fps, w.mean, w.p99, w.max, draws, prims, objs, gpu, cpu, scale, q, hz,
			Engine.max_fps, w.uneven])
		_file.flush()
		_rows += 1


func _exit_tree() -> void:
	if _file:
		_file.close()
		_file = null

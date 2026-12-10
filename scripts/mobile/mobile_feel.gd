# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name MobileFeel extends Node
## Phone polish hub, added once by main.gd: haptics on the big moments, the perf overlay + log,
## the HUD kept inside the safe area, and pause + save when the app goes to the background.
## Listens to main's existing signals only (scorer, player, police) and polls the crate screen, so
## no gameplay file needs a hook. Settings changes reach it through GROUP (Settings.apply).

const GROUP := &"mobile_feel"

var main: Node
var haptics := Haptics.new()
var perf := PerfOverlay.new()
var backgrounded := 0            # times the app went to the background (probe)
var _crate_burst := {}           # CrateScreen instance id -> burst already buzzed


func _ready() -> void:
	add_to_group(GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	if main == null:
		main = get_parent()
	add_child(haptics)
	perf.main = main
	add_child(perf)
	_wire.call_deferred()


func _wire() -> void:
	if main == null or not is_instance_valid(main):
		return
	var scorer = main.get("scorer")
	if scorer != null:
		scorer.gap_scored.connect(func(_p, _m, _c, _s): haptics.play("gap"))
		scorer.banked.connect(func(_p, n):
			if n > 0:
				haptics.play("bank"))
	var player = main.get("player")
	if player != null:
		player.crashed.connect(func(_k):
			if _live():
				haptics.play("crash"))
	var police = main.get("police")
	if police != null:
		police.busted.connect(func(): haptics.play("bust"))


## Only the player's own driving buzzes (attract mode crashes are silent on the hands).
func _live() -> bool:
	var session = main.get("session")
	return session != null and session.is_running()


func refresh_settings() -> void:
	haptics.refresh_settings()
	perf.refresh_settings()
	for n in get_tree().get_nodes_in_group(&"touch_controls"):
		n.refresh_settings()


func _process(_delta: float) -> void:
	if main == null or not is_instance_valid(main):
		return
	# HUD roots follow the safe area (notch / Dynamic Island / home bar); cheap no-op once set.
	for k in ["hud", "pursuit_hud"]:
		var layer = main.get(k)
		if layer != null and is_instance_valid(layer):
			MobileSafeArea.inset(layer.get("_root"), get_viewport())
	for n in main.get_children():
		if n is CrateScreen and bool(n.get("_burst_done")) and not _crate_burst.has(n.get_instance_id()):
			_crate_burst[n.get_instance_id()] = true
			haptics.play("crate")


## iOS/Android: the app is going to the background (home swipe, call, lock). Save settings and the
## profile, and pause a live run (FOCUS_OUT usually got there first; never open a second menu).
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		on_app_paused()


func on_app_paused() -> void:
	backgrounded += 1
	Settings.get_current().save()
	ProfileStore.save_current()
	print("APP_PAUSED saved settings + profile (screen=%s)" % (String(main.get("screen")) if main else ""))
	# The engine delivers this with propagate_notification, which locks every node's children:
	# adding the pause menu now fails ("Parent node is busy"). Open it right after.
	_pause_run.call_deferred()


func _pause_run() -> void:
	if main == null or not is_instance_valid(main) or not main.is_inside_tree():
		return
	var session = main.get("session")
	var menu = main.get("_menu")
	var busy: bool = (menu != null and is_instance_valid(menu)) or get_tree().paused
	if session != null and not LaunchArgs.has("no-focus-pause") \
			and session.pauses_on_focus_loss(bool(main.get("_assisted")), busy):
		main.open_pause()

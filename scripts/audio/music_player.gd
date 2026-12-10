# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name MusicPlayer
## Music bed on the Music bus (Settings MUSIC VOLUME). Lives on the scene root as a static, so a
## track keeps playing through the scene reloads between title, garage and run, and crossfades
## when the screen wants a different one. Tracks are SendIt's own synthesis (tools/audio/
## synth_music.py), Ogg Vorbis with the importer loop on. Silent under the headless driver.
##   MusicPlayer.play_for("title")   MusicPlayer.release()  (before quit)

const DIR := "res://assets/music/"
const TRACKS := {
	"menu": "night_drive_menu.ogg",   # title, garage, crates: slow, pads and arps
	"run": "night_drive_run.ogg",     # countdown + run: driving 124 BPM
}
const LEVEL_DB := {"menu": -9.0, "run": -12.0}  # under the engine; the bus carries the player's level
const FADE_S := 1.2

static var _players: Array[AudioStreamPlayer] = []
static var _current := ""
static var _tweens: Array[Tween] = []


## Which track a main.gd screen plays ("" = keep whatever is on).
static func track_for(screen: String) -> String:
	match screen:
		"title", "select", "crate":
			return "menu"
		"run", "drive", "results":
			return "run"
	return ""


static func current() -> String:
	return _current


static func play_for(screen: String) -> void:
	play(track_for(screen))


static func play(track: String) -> void:
	if track == "" or track == _current or not TRACKS.has(track):
		return
	if DisplayServer.get_name() == "headless":
		_current = track  # tests can still read the choice
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	AudioMix.ensure_buses()
	_players = _players.filter(func(p): return is_instance_valid(p))
	while _players.size() < 2:
		var p := AudioStreamPlayer.new()
		p.bus = AudioMix.MUSIC
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.root.add_child.call_deferred(p)
		_players.append(p)
	var st := load(DIR + TRACKS[track]) as AudioStream
	if st == null:
		return
	for t in _tweens:
		if t and t.is_valid():
			t.kill()
	_tweens.clear()
	# The one playing fades out; the other one takes the new track.
	var outgoing: AudioStreamPlayer = _players[0] if _players[0].playing else _players[1]
	var incoming: AudioStreamPlayer = _players[1] if outgoing == _players[0] else _players[0]
	incoming.stream = st
	incoming.volume_db = -40.0
	_start.call_deferred(incoming)
	_fade(incoming, float(LEVEL_DB[track]), false)
	if outgoing.playing:
		_fade(outgoing, -40.0, true)
	_current = track


static func _start(p: AudioStreamPlayer) -> void:
	if is_instance_valid(p) and p.is_inside_tree():
		p.play()


static func _fade(p: AudioStreamPlayer, to_db: float, stop_after: bool) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var tw := tree.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_ignore_time_scale(true)
	tw.tween_property(p, "volume_db", to_db, FADE_S).set_trans(Tween.TRANS_SINE)
	if stop_after:
		tw.tween_callback(p.stop)
	_tweens.append(tw)


## Before quit: stop and drop the players (statics holding nodes/resources must be released).
static func release() -> void:
	for t in _tweens:
		if t and t.is_valid():
			t.kill()
	_tweens.clear()
	for p in _players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
			p.queue_free()
	_players.clear()
	_current = ""

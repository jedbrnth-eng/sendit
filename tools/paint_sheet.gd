# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

extends Node
## Garage customisation contact sheet: every CarCatalog car in the REAL garage (CarSelect, its
## turntable camera and lights) wearing each loadout below, one PNG per tile
## (<out>/<car>__<look>.png), then tools/paint_sheet.py stitches them into one sheet.
## Scratch profile, nothing saved. Real renderer, so it opens a window (put it on the side screen):
##   godot --path . --resolution 1280x720 res://tools/paint_sheet.tscn -- --out=/dir [--only=a,b] [--angle=0.6] [--looks=factory,black]

const LOOKS := {
	"factory": {},
	"black": {"paint": "paint_black", "finish": "finish_gloss"},
	"pink": {"paint": "paint_pink", "finish": "finish_pearl", "wheels": "wheels_gold"},
	"white_wrap": {"paint": "paint_white", "pattern": "pattern_tiger", "wheels": "wheels_neon",
		"underglow": "glow_ice", "headlights": "head_xenon"},
	# extra looks, only with --looks=<a,b>
	"pink_gloss": {"paint": "paint_pink", "finish": "finish_gloss"},
	"cobalt_twin": {"paint": "paint_cobalt", "pattern": "pattern_twin", "finish": "finish_metallic"},
}
const DEFAULT_LOOKS := ["factory", "black", "pink", "white_wrap"]

var _out := "/tmp/sendit_paint_sheet"
var _ids: Array[String] = []
var _sel: CarSelect
var _angle := 0.6
var _looks: Array = DEFAULT_LOOKS


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--angle="):
			_angle = float(a.substr(8))
		elif a.begins_with("--looks="):
			_looks = Array(a.substr(8).split(","))
	var only := String(LaunchArgs.get_value("only", ""))
	for id in CarCatalog.ids():
		if only == "" or id in only.split(","):
			_ids.append(id)
	DirAccess.make_dir_recursive_absolute(_out)
	ProfileStore.file = OS.get_user_data_dir() + "/paint_sheet_profile.cfg"
	ProfileStore.current = Profile.new()
	GarageStore.file = OS.get_user_data_dir() + "/paint_sheet_garage.cfg"
	_sel = CarSelect.new()
	add_child(_sel)
	_run()


func _look(name: String) -> Dictionary:
	var lo: Dictionary = {}
	var want: Dictionary = LOOKS[name]
	for slot in want:
		var id := String(want[slot])
		if not UnlockCatalog.has_item(id):  # fall back to the first non-default item of the slot
			var list := UnlockCatalog.items(slot)
			id = list[mini(1, list.size() - 1)].id
		lo[slot] = id
	return lo


func _run() -> void:
	for f in 4:
		await get_tree().process_frame
	for id in _ids:
		_sel._show(CarCatalog.index_of(id), false)
		_sel.set_process(false)
		for look in _looks:
			CarStyle.apply(_sel._car, id, _look(look))
			_sel._turntable.rotation.y = _angle
			for f in 6:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var path := "%s/%s__%s.png" % [_out, id, look]
			img.save_png(path)
			print("SHEET_TILE ", path)
	print("SHEET_DONE ", _ids.size())
	get_tree().quit()

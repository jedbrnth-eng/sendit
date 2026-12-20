# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name TouchLayout extends RefCounted
## On-screen driving controls (pure, unit-tested by tests/test_touch.gd): where each pad sits,
## which pad a finger is on, which input action each pad drives, and which menu buttons a screen
## shows. All rects are in viewport (canvas) units, inside the display's safe area (notch, rounded
## corners, home bar). TouchControls (scripts/mobile/touch_controls.gd) draws and feeds them.
##
## Layout, landscape: STEER LEFT / STEER RIGHT bottom-left under the left thumb; BRAKE and the
## taller GAS pad bottom-right, left of the HUD speedometer; PAUSE top-right under the clock.

const MARGIN := 28.0        # gap to the safe-area edge and between pads
const STEER := Vector2(220, 220)
const GAS := Vector2(210, 300)
const BRAKE := Vector2(190, 210)
const PAUSE := Vector2(104, 104)
const SPEEDO_W := 400.0     # HUD speedo (scripts/ui/hud.gd: 330 px at -384 from the right edge)
const PAUSE_TOP := 176.0    # below the HUD clock and wreck pips
const MIN_PAD := 88.0       # ~36 pt at iPhone scale (Apple asks for 44 pt; pads are 220+)
const RESULTS_BAR_Y := 900.0  # results card: the bar replaces the "press any key" prompt line

## Pad -> input action (the same actions Boot builds). PAUSE is a tap, the rest are held.
const ACTIONS := {
	"steer_left": "steer_left",
	"steer_right": "steer_right",
	"gas": "throttle",
	"brake": "brake",
	"pause": "pause",
}
const HELD := ["steer_left", "steer_right", "gas", "brake"]


## The display's safe area (screen pixels) mapped into the viewport. Empty or unknown inputs give
## the whole viewport. Works for stretch mode canvas_items + aspect expand (uniform scale).
static func safe_rect_in_viewport(screen_size: Vector2, safe: Rect2, vp_size: Vector2) -> Rect2:
	var full := Rect2(Vector2.ZERO, vp_size)
	if screen_size.x <= 0.0 or screen_size.y <= 0.0 or safe.size.x <= 0.0 or safe.size.y <= 0.0:
		return full
	var k := vp_size / screen_size
	var r := Rect2(safe.position * k, safe.size * k)
	return r.intersection(full) if r.intersects(full) else full


## Pad rects for the driving controls inside `safe` (viewport units).
static func drive_zones(safe: Rect2) -> Dictionary:
	var l := safe.position.x + MARGIN
	var r := safe.end.x - MARGIN
	var b := safe.end.y - MARGIN
	var gas_x := r - SPEEDO_W - GAS.x
	return {
		"steer_left": Rect2(Vector2(l, b - STEER.y), STEER),
		"steer_right": Rect2(Vector2(l + STEER.x + MARGIN, b - STEER.y), STEER),
		"gas": Rect2(Vector2(gas_x, b - GAS.y), GAS),
		"brake": Rect2(Vector2(gas_x - MARGIN - BRAKE.x, b - BRAKE.y), BRAKE),
		"pause": Rect2(Vector2(r - PAUSE.x, safe.position.y + PAUSE_TOP), PAUSE),
	}


## Pads for a steering mode (pure): TILT and WHEEL drop the steer pads, auto-throttle drops GAS.
static func zones_for(safe: Rect2, steer_mode: int, auto_throttle: bool) -> Dictionary:
	var z := drive_zones(safe)
	if steer_mode != 0:  # SteerInput.Mode.PADS
		z.erase("steer_left")
		z.erase("steer_right")
	if auto_throttle:
		z.erase("gas")
	return z


## WHEEL: the left part of the screen below the top HUD band, up to the first right-hand pad.
static func wheel_zone(safe: Rect2, zones: Dictionary) -> Rect2:
	var right := safe.position.x + safe.size.x * 0.5
	for k in ["brake", "gas"]:
		if zones.has(k):
			right = minf(right, (zones[k] as Rect2).position.x - MARGIN)
	var top := safe.position.y + PAUSE_TOP + PAUSE.y
	return Rect2(Vector2(safe.position.x, top), Vector2(maxf(right - safe.position.x, 0.0), maxf(safe.end.y - top, 0.0)))


## The pad under `p`, or "" for none. A slightly grown hit box forgives a thumb that slips off.
static func hit(zones: Dictionary, p: Vector2, grow := 16.0) -> String:
	for z in zones:
		if (zones[z] as Rect2).grow(grow).has_point(p):
			return z
	return ""


## Menu buttons per screen context: [label, kind, value]. kind "key" sends that physical key (the
## menu screens read raw keys, e.g. Q/E for garage tabs), "action" taps an input action.
## `crates` > 0 adds a button that opens the level-up crates (key C, read by main.gd / the garage).
static func menu_buttons(ctx: String, can_replay := false, crates := 0) -> Array:
	var crate_btn := ["CRATES (%d)" % crates, "key", KEY_C]
	match ctx:
		"title":
			# PLAY WITH FRIENDS: the title's F key (main.gd opens the multiplayer lobby).
			return ([crate_btn] if crates > 0 else []) + [["SETTINGS", "action", "pause"], ["PLAY WITH FRIENDS", "key", KEY_F]]
		"garage":
			return ([crate_btn] if crates > 0 else []) + [["BACK", "key", KEY_ESCAPE], ["‹ TAB", "key", KEY_Q], ["TAB ›", "key", KEY_E],
				["▲", "action", "ui_up"], ["▼", "action", "ui_down"], ["◀", "action", "steer_left"],
				["▶", "action", "steer_right"], ["SELECT", "key", KEY_ENTER], ["DRIVE", "key", KEY_SPACE]]
		"results":
			var out := [["TITLE", "action", "pause"]]
			if can_replay:
				out.append(["REPLAY", "key", KEY_R])
			if crates > 0:
				out.append(["OPEN CRATE", "key", KEY_C])
			out.append(["RUN AGAIN", "action", "ui_accept"])
			return out
		"replay":
			return [["SKIP", "key", KEY_ENTER]]
	return []


## Which controls a screen gets (pure). "menu": a pause/settings menu is open (its own buttons are
## tappable), so the overlay hides. "drive" shows the pads.
static func context(screen: String, menu_open: bool, has_results: bool, replay_playing: bool) -> String:
	if menu_open:
		return "menu"
	if replay_playing:
		return "replay"
	if has_results:
		return "results"
	match screen:
		"title":
			return "title"
		"select":
			return "garage"
		"run", "drive", "mp_run":
			return "drive"
	return "none"

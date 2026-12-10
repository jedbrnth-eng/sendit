# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

class_name ChaseCamera extends Camera3D
## Low chase cam: lags on lateral moves, widens FOV with speed (FxConfig.fov_for) and kicks it on
## near misses, shakes on crashes (always) and on near misses / at top speed (FxConfig.shake),
## and a hood cam toggle ("camera" action). Proof shots: launch arg --cam=rear|front|side|wheel
## parks the camera close to the player car. `cinematic` (title attract mode) cuts between
## tracking shots around the autopilot car instead of chasing it.

## Settings: degrees added to the speed-widened FOV, and whether runs start in the hood cam.
static var fov_offset := 0.0
static var start_hood := false

var target: PlayerCar
var shake := 0.0
var hood := false
var proof := ""
var _vel_x := 0.0
var _noise := FastNoiseLite.new()
var _t := 0.0
var _kick := Vector3.ZERO           # crash recoil offset, springs back
var _fov_kick := 0.0                # degrees, near-miss widen (+) / crash punch-in (-), decays
var cinematic := false              # title attract: cut between tracking shots
var _shot := -1
var _shot_t := 0.0

## Attract shots in car space: [from offset, to offset (drift over the shot), look-at offset, fov].
## x > 0 is toward the road's centre (flipped per shot so the camera never sits in the barrier).
## Behind, beside or above only: a camera ahead of the car looks into its headlights (a white-out).
const SHOTS := [
	[Vector3(2.6, 1.2, 8.0), Vector3(1.8, 1.0, 6.2), Vector3(-1.6, 0.8, -6.0), 50.0],   # rear quarter, low
	[Vector3(6.5, 1.0, 1.5), Vector3(6.0, 1.1, -2.5), Vector3(0.0, 0.6, 3.5), 42.0],    # side tracking (car right of frame)
	[Vector3(1.5, 5.0, 12.0), Vector3(1.0, 4.0, 9.0), Vector3(0, 0.0, -14.0), 55.0],    # high crane
	[Vector3(0.0, 11.0, 5.0), Vector3(0.0, 8.5, 3.5), Vector3(0, 0.0, -7.0), 50.0],     # drone, top down
]
const SHOT_S := 4.2

const PROOF := {
	"rear": [Vector3(-2.6, 0.9, 5.2), Vector3(0, 0.6, -1.0)],
	"front": [Vector3(2.8, 1.0, -6.0), Vector3(0, 0.5, 0.0)],
	"side": [Vector3(4.6, 0.8, 0.4), Vector3(0, 0.5, 0.0)],
	"wheel": [Vector3(2.2, 0.45, -2.8), Vector3(0.9, 0.35, -1.4)],
}


var _steer := 0.0                    # camera's own smoothed steer (bank / look offset)


func _ready() -> void:
	# Updated every rendered frame from the target's interpolated transform; interpolating the
	# camera itself again would add a frame of lag.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	near = 0.1
	far = 4000.0
	_noise.frequency = 3.0
	proof = String(LaunchArgs.get_value("cam", ""))
	hood = start_hood
	if proof == "hood":
		hood = true  # proof shot of the in-car view the "camera" action toggles


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("camera"):
		hood = not hood


func _process(delta: float) -> void:
	if target == null:
		return
	_t += delta
	if PROOF.has(proof):
		var basis_t := target.global_basis
		global_position = target.global_position + basis_t * PROOF[proof][0]
		look_at(target.global_position + basis_t * PROOF[proof][1], Vector3.UP)
		fov = 50.0
		return
	if cinematic:
		_cinematic(delta)
		return
	var kmh := target.kmh()
	var sp := clampf(kmh / 280.0, 0.0, 1.0)
	_fov_kick = lerpf(_fov_kick, 0.0, clampf(delta * 3.5, 0.0, 1.0))
	_base_fov = lerpf(_base_fov, FxConfig.fov_for(kmh, fov_offset, 0.0), delta * 3.0)
	fov = clampf(_base_fov + _fov_kick, 30.0, 110.0)
	# Physics runs at 120 Hz, rendering at the display rate: follow the *interpolated* car or it
	# judders against the camera (the "laggy, shaky" steering players reported).
	var xf := target.get_global_transform_interpolated()
	var tp := xf.origin
	var heading := -xf.basis.z
	heading.y = 0.0
	heading = heading.normalized()
	_steer = lerpf(_steer, target.steer_input, clampf(delta * 4.0, 0.0, 1.0))
	var want: Vector3
	var look: Vector3
	cull_mask = (0xFFFFF & ~2) if hood else 0xFFFFF  # layer 2 = hero DRL blades
	if hood:
		want = tp + xf.basis * target.hood_offset  # NFS-style hood cam (rider's eye on the moped) (the old in-cabin view showed a flat red interior)
		look = want + xf.basis * Vector3(0, -0.02, -10)
	else:
		var back := lerpf(6.4, 7.6, sp) * target.cam_scale
		var up := lerpf(2.0, 1.75, sp) * lerpf(1.0, target.cam_scale, 0.6) + target.cam_lift
		want = tp + Vector3(0, up, 0) - heading * back
		# Look a touch into the turn so lane darts read without the horizon swinging.
		look = tp + Vector3(0, 1.0 + target.cam_lift * 0.5, 0) + heading * 12.0 + Vector3(_steer * sp * 0.5, 0, 0)
	var p := global_position
	p.x = lerpf(p.x, want.x, delta * (30.0 if hood else 7.0))
	p.y = lerpf(p.y, want.y, delta * 10.0)
	p.z = want.z  # never lag along the road: at 300 km/h lag reads as stutter
	_kick = _kick.lerp(Vector3.ZERO, clampf(delta * 6.0, 0.0, 1.0))
	var jitter := Vector3.ZERO
	shake = maxf(0.0, shake - delta * 1.8)
	var rumble := FxConfig.speed_rumble(kmh) if FxConfig.shake else sp * sp * 0.003
	var amp := shake * shake * 0.45 + rumble
	if amp > 0.0:
		jitter = Vector3(_noise.get_noise_2d(_t * 18.0, 0.0), _noise.get_noise_2d(0.0, _t * 18.0), 0) * amp
	global_position = p + jitter + _kick
	look_at(look + jitter * 0.5, Vector3.UP)
	# Bank slightly with the car's yaw rate for a sense of lateral g.
	rotate_object_local(Vector3.BACK, -_steer * sp * 0.015)


var _base_fov := 62.0               # speed FOV, smoothed; the kick rides on top of it


## Title attract mode: hard cuts between slow tracking shots, each drifting across SHOT_S seconds.
func _cinematic(delta: float) -> void:
	_shot_t += delta
	if _shot < 0 or _shot_t >= SHOT_S:
		_shot = (_shot + 1) % SHOTS.size()
		_shot_t = 0.0 if _shot_t < SHOT_S else _shot_t - SHOT_S
	var xf := target.get_global_transform_interpolated()
	var heading := -xf.basis.z
	heading.y = 0.0
	heading = heading.normalized()
	var right := heading.cross(Vector3.UP).normalized()
	var mid := (RoadSpec.inner_edge() + RoadSpec.outer_edge()) * 0.5
	var toward := 1.0 if xf.origin.x < mid else -1.0  # +x in shot space = toward the road centre
	var s: Array = SHOTS[_shot]
	var k := smoothstep(0.0, 1.0, _shot_t / SHOT_S)
	var off: Vector3 = (s[0] as Vector3).lerp(s[1], k)
	var look_off: Vector3 = s[2]
	var tp := xf.origin
	global_position = tp + right * off.x * toward + Vector3.UP * off.y - heading * off.z
	look_at(tp + right * look_off.x * toward + Vector3.UP * look_off.y - heading * look_off.z, Vector3.UP)
	fov = s[3]


## Current shot index in attract mode (-1 before the first frame): tests and proof logs.
func shot_index() -> int:
	return _shot


## Near-miss juice: a small shake (FxConfig.shake) and an FOV kick (degrees).
func add_gap_feel(shake_amount: float, kick_deg: float) -> void:
	if FxConfig.shake:
		shake = clampf(shake + shake_amount, 0.0, 1.2)
	_fov_kick = maxf(_fov_kick, kick_deg)


func add_shake(amount: float) -> void:
	shake = clampf(shake + amount, 0.0, 1.2)
	# Big hits also punch the camera back and up a little.
	if amount > 0.25:
		_kick += Vector3(0, amount * 0.25, amount * 0.9)
		_fov_kick = minf(_fov_kick, -5.0 * amount)  # punch in on the impact, then spring back out

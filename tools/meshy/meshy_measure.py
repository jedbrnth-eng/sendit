# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Measure a raw Meshy car for a new tools/meshy/specs/<id>.py (axles, wheel radius/track, lamps).

Blender -b -P tools/meshy/meshy_measure.py -- <raw.glb> <out_prefix> --length 4.5 [--yaw 90] [--width-scale 1.0]
Same frame as meshy_bake.py (front -Y, metres, tyres on z = 0). Prints MEASURE lines with suggested
AXLE_F/AXLE_R, WHEEL_R, WHEEL_X, CUT_X and the body size, and renders ortho side/front/rear/top
views (<prefix>_<view>.png, 100 px per metre, origin noted in <prefix>.json) to check them against.
Tyres are found as the dark faces low on the outer flanks; check the numbers on the side view.
"""
import json
import math
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:]
src, prefix = argv[0], argv[1]


def arg(k, d):
    return float(argv[argv.index(k) + 1]) if k in argv else d


LENGTH, YAW, WS = arg("--length", 4.5), arg("--yaw", 90.0), arg("--width-scale", 1.0)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
ob = [o for o in bpy.data.objects if o.type == "MESH"][0]
me = ob.data
me.transform(ob.matrix_world)
ob.matrix_world = Matrix()
me.transform(Matrix.Rotation(math.radians(YAW), 4, "Z"))
co = np.empty(len(me.vertices) * 3, np.float32)
me.vertices.foreach_get("co", co)
co = co.reshape(-1, 3)
s = LENGTH / (co[:, 1].max() - co[:, 1].min())
me.transform(Matrix.Scale(s, 4))
me.transform(Matrix.Scale(WS, 4, (1, 0, 0)))
co *= s
co[:, 0] *= WS
me.transform(Matrix.Translation((-(co[:, 0].max() + co[:, 0].min()) / 2, -(co[:, 1].max() + co[:, 1].min()) / 2, -co[:, 2].min())))
me.vertices.foreach_get("co", co.ravel())
mn, mx = co.min(0), co.max(0)
print("MEASURE size l %.3f w %.3f h %.3f scale %.4f" % (mx[1] - mn[1], mx[0] - mn[0], mx[2] - mn[2], s))

# Per-face colour from the base colour texture.
img = None
for n in me.materials[0].node_tree.nodes:
    if n.type == "BSDF_PRINCIPLED" and n.inputs["Base Color"].links:
        img = n.inputs["Base Color"].links[0].from_node.image
img.scale(1024, 1024)
px = np.array(img.pixels[:], np.float32).reshape(1024, 1024, 4)
nf = len(me.polygons)
cen = np.empty(nf * 3, np.float32)
me.polygons.foreach_get("center", cen)
cen = cen.reshape(-1, 3)
uv = np.empty(len(me.loops) * 2, np.float32)
me.uv_layers.active.data.foreach_get("uv", uv)
uv = uv.reshape(-1, 2)
ls = np.empty(nf, np.int32)
me.polygons.foreach_get("loop_start", ls)
pc = (uv[ls] + uv[ls + 1] + uv[ls + 2]) / 3
col = px[np.clip((pc[:, 1] * 1024).astype(int), 0, 1023), np.clip((pc[:, 0] * 1024).astype(int), 0, 1023), :3]
lum = col.max(1)
hw = (mx[0] - mn[0]) / 2
x, y, z = cen[:, 0], cen[:, 1], cen[:, 2]
# Geometric estimate: contact patches give the axle y; the chord of the tyre's outer flank at a
# few low heights gives the radius (chord half-width c at height h: r = (c^2 + h^2) / 2h).
vx, vy, vz = co[:, 0], co[:, 1], co[:, 2]
for name, sel in (("F", vy < 0), ("R", vy > 0)):
    low = sel & (vz < 0.025) & (np.abs(vx) > hw * 0.45)
    if low.sum() < 5:
        print("MEASURE %s no contact patch" % name)
        continue
    ay = float(np.median(vy[low]))
    xo = float(np.percentile(np.abs(vx[low]), 95))
    xi = float(np.percentile(np.abs(vx[low]), 5))
    rs = []
    for hgt in (0.08, 0.12, 0.16, 0.2):
        sl = sel & (np.abs(vz - hgt) < 0.008) & (np.abs(vx) > xi - 0.02) & (np.abs(vy - ay) < 0.6)
        if sl.sum() < 4:
            continue
        # the tyre is the contiguous run of y around ay: take the gap-free span
        ys = np.sort(vy[sl])
        k = np.searchsorted(ys, ay)
        lo_i, hi_i = max(k - 1, 0), min(k, len(ys) - 1)
        while lo_i > 0 and ys[lo_i] - ys[lo_i - 1] < 0.03:
            lo_i -= 1
        while hi_i < len(ys) - 1 and ys[hi_i + 1] - ys[hi_i] < 0.03:
            hi_i += 1
        c = (ys[hi_i] - ys[lo_i]) / 2
        rs.append((c * c + hgt * hgt) / (2 * hgt))
    print("MEASURE geo axle %s y %.3f  r %s  tyre |x| %.3f..%.3f (centre %.3f, width %.3f)" % (
        name, ay, " ".join("%.3f" % r for r in rs), xi, xo, (xi + xo) / 2, xo - xi))
for name, sel in (("F", y < 0), ("R", y > 0)):
    tyre = sel & (np.abs(x) > hw * 0.6) & (z < 0.9) & (lum < 0.18)
    if tyre.sum() < 50:
        print("MEASURE %s tyre faces too few (%d)" % (name, tyre.sum()))
        continue
    ty, tz, tx = y[tyre], z[tyre], np.abs(x[tyre])
    # axle y: the median of the low dark ring; radius: half the y spread of the ring
    y0, y1 = np.percentile(ty, 2), np.percentile(ty, 98)
    zt = np.percentile(tz, 98)
    r = ((y1 - y0) / 2 + zt / 2) / 2
    ay = (y0 + y1) / 2
    xo = np.percentile(tx, 98)
    xi = np.percentile(tx, 5)
    print("MEASURE axle %s y %.3f  r %.3f (y-span %.3f, top %.3f)  tyre |x| %.3f..%.3f -> centre %.3f width %.3f  faces %d" % (
        name, ay, r, (y1 - y0) / 2, zt / 2, xi, xo, (xi + xo) / 2, xo - xi, tyre.sum()))

# Ortho renders at a fixed 100 px/m with the frame origin recorded.
sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"
sc.display.shading.light = "FLAT"
sc.display.shading.color_type = "TEXTURE"
sc.world = bpy.data.worlds.new("w")
sc.world.color = (0.55, 0.6, 0.65)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.type = "ORTHO"
sc.collection.objects.link(cam)
sc.camera = cam
L, W, H = mx[1] - mn[1], mx[0] - mn[0], mx[2] - mn[2]
meta = {}
PPM = 160
for view, loc, span in (("left", (-20, 0, H / 2), (L + 0.4, H + 0.4)), ("right", (20, 0, H / 2), (L + 0.4, H + 0.4)),
                        ("front", (0, -20, H / 2), (W + 0.4, H + 0.4)), ("rear", (0, 20, H / 2), (W + 0.4, H + 0.4)),
                        ("top", (0, 0.0001, 20), (W + 0.4, L + 0.4))):
    sc.render.resolution_x, sc.render.resolution_y = int(span[0] * PPM), int(span[1] * PPM)
    cam.data.ortho_scale = max(span)
    cam.location = Vector(loc)
    tgt = Vector((0, 0, H / 2)) if view != "top" else Vector((0, 0, 0))
    cam.rotation_euler = (tgt - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = "%s_%s.png" % (prefix, view)
    bpy.ops.render.render(write_still=True)
    meta[view] = {"ppm": PPM, "w": sc.render.resolution_x, "h": sc.render.resolution_y, "centre_z": float(H / 2)}
json.dump({"size": [float(L), float(W), float(H)], "views": meta}, open(prefix + ".json", "w"))
print("MEASURE renders", prefix + "_{left,right,front,rear,top}.png")

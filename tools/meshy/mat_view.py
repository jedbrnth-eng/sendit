# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Material-split inspector: renders a built car GLB twice from the same views, once with the
texture colour and once with a flat colour per material (Glass blue, Headlight yellow, TailLight
red, others grey), so a ragged per-face split shows up next to the texture it came from.

Blender -b -P tools/meshy/mat_view.py -- <car.glb> <out prefix>
"""
import math
import sys

import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
src, prefix = argv[0], argv[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
obs = [o for o in bpy.data.objects if o.type == "MESH"]
mn = Vector((1e9, 1e9, 1e9))
mx = -mn
for o in obs:
    for c in o.bound_box:
        w = o.matrix_world @ Vector(c)
        mn = Vector(map(min, mn, w))
        mx = Vector(map(max, mx, w))
ctr = (mn + mx) / 2
size = (mx - mn).length
sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"
sc.display.shading.light = "FLAT"
sc.render.resolution_x, sc.render.resolution_y = 900, 560
sc.world = bpy.data.worlds.new("w")
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.lens = 40
sc.collection.objects.link(cam)
sc.camera = cam
FLAT = {"glass": (0.1, 0.3, 1.0), "glaze": (0.1, 0.3, 1.0), "headlight": (1.0, 0.9, 0.1), "taillight": (1.0, 0.05, 0.05)}
for o in obs:
    for m in o.data.materials:
        if m is None:
            continue
        k = next((v for key, v in FLAT.items() if key in m.name.lower()), (0.6, 0.6, 0.6))
        m.diffuse_color = (*k, 1)
# glTF is Y-up imported Z-up; car front is glTF +Z -> Blender -Y
views = {"q": (Vector((-0.75, -1.0, 0.55)), 0.62), "q2": (Vector((0.75, -1.0, 0.55)), 0.62), "r": (Vector((0.8, 1.0, 0.55)), 0.62),
         "top": (Vector((0.0, -0.25, 1.0)), 0.62), "f": (Vector((0, -1, 0.25)), 0.55),
         "b": (Vector((0, 1, 0.25)), 0.55)}
for mode in ("tex", "mat"):
    sc.display.shading.color_type = "TEXTURE" if mode == "tex" else "MATERIAL"
    for k, (d, f) in views.items():
        cam.location = ctr + d.normalized() * size * 1.15 * f / 0.62
        cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = "%s_%s_%s.png" % (prefix, k, mode)
        bpy.ops.render.render(write_still=True)
print("MATVIEW", prefix)

# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Stage 3 of the Meshy car pipeline: cleaned body + procedural wheels -> game GLB.

Blender --background --python tools/meshy/meshy_build.py -- <work_dir> --spec <car id> [--out <glb>] [--preview <prefix>]
Reads <work>/low.blend + <work>/base_clean.png (stages 1 and 2). Splits the single Meshy surface into
materials CarModel/CarStyle understand, by the baked colour under each face and where it sits:
  S.PAINT_MAT  the paint/livery (spec is_paint; repaintable)   S.TRIM_MAT  everything else, baked
  "Glass"      dark cab glass                                  "Headlight" / "TailLight" lamp lenses
Adds four procedural wheels (Empties "WheelFL/FR/RL/RR", tyre + rim) and dark arch discs so the
cut-out Meshy tyres never show daylight. Exports a GLB with a 2048 JPEG texture.
"""
import math
import os
import sys

import bpy
import numpy as np

sys.dont_write_bytecode = True  # tools/blender/__pycache__ is tracked; do not touch it
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "blender"))
import specs  # noqa: E402
import common as C  # noqa: E402
import face_split as FS  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:]
S = specs.load(argv)
work = argv[0]
out = argv[argv.index("--out") + 1] if "--out" in argv else os.path.join(C.ROOT, S.OUT)
bpy.ops.wm.open_mainfile(filepath=os.path.join(work, "low.blend"))
C._MATS.clear()
body = bpy.data.objects["Body"]
me = body.data

import shutil  # noqa: E402
shutil.copyfile(os.path.join(work, "base_clean.png"), os.path.join(work, S.IMAGE + ".png"))  # exported image name
img = bpy.data.images.load(os.path.join(work, S.IMAGE + ".png"))
img.name = S.IMAGE
tex = np.array(img.pixels[:], np.float32).reshape(img.size[1], img.size[0], 4)[..., :3]  # row 0 = bottom


def textured(name, metallic, roughness, coat=0.0):
    m = C.mat(name, (1.0, 1.0, 1.0), metallic, roughness, coat=coat, image=img)
    return m


MATS = {
    "wrap": textured(S.PAINT_MAT, 0.35, 0.35, coat=0.6),
    # Trim shades exactly like the paint: the paint/trim split is per face, so a rougher trim drew
    # every split edge that crosses dark texels as a grey matte sawtooth against glossy paint.
    "trim": textured(S.TRIM_MAT, 0.35, 0.35, coat=0.6),
    # Glass too: the baked texture already holds the dark glass, and any gloss step at a per-face
    # border shows as a sawtooth at night, so the panes only differ by name (CarModel keeps them).
    "glass": textured("Glass", 0.35, 0.35, coat=0.6),
    "head": C.mat("Headlight", (0.9, 0.92, 0.95), 0.0, 0.1),
    "tail": C.mat("TailLight", (0.6, 0.02, 0.02), 0.0, 0.1),
}
me.materials.clear()
order = ["wrap", "trim", "glass", "head", "tail"]
for k in order:
    me.materials.append(MATS[k])

# --- per-face colour + position --------------------------------------------------------------------
n = len(me.polygons)
cen = np.empty(n * 3, np.float32)
me.polygons.foreach_get("center", cen)
cen = cen.reshape(-1, 3)
nrm = np.empty(n * 3, np.float32)
me.polygons.foreach_get("normal", nrm)
nrm = nrm.reshape(-1, 3)
uv = np.empty(len(me.loops) * 2, np.float32)
me.uv_layers.active.data.foreach_get("uv", uv)
uv = uv.reshape(-1, 2)
ls = np.empty(n, np.int32)
me.polygons.foreach_get("loop_start", ls)
H, W = tex.shape[:2]
col = np.zeros((n, 3), np.float32)
for k in range(3):   # triangles: average the three corners and the centroid
    p = uv[ls + k]
    col += tex[np.clip((p[:, 1] * H).astype(int), 0, H - 1), np.clip((p[:, 0] * W).astype(int), 0, W - 1)]
pc = uv[ls] / 3 + uv[ls + 1] / 3 + uv[ls + 2] / 3
col += tex[np.clip((pc[:, 1] * H).astype(int), 0, H - 1), np.clip((pc[:, 0] * W).astype(int), 0, W - 1)]
col /= 4
mx, mn = col.max(1), col.min(1)
sat = (mx - mn) / np.maximum(mx, 1e-4)
x, y, z = cen[:, 0], cen[:, 1], cen[:, 2]
ax = np.abs(x)

dark = (mx < 0.13) | ((mx < 0.2) & (sat < 0.35))
# Glass and lamps: a face joins only when (nearly) all of it agrees, then specks are dropped
# (tools/meshy/face_split.py). The old average-colour test let decimation slivers that straddle the
# window edge into Glass, which drew black sawtooth "teeth" over the paint.
smp = FS.samples(tex, uv, ls)
area = np.empty(n, np.float32)
me.polygons.foreach_get("area", area)
pairs = FS.face_pairs(me)


def in_boxes(boxes):
    m = np.zeros(n, bool)
    for x0, x1, y0, y1, z0, z1 in boxes:
        m |= (x >= x0) & (x <= x1) & (y >= y0) & (y <= y1) & (z >= z0) & (z <= z1)
    return m


def lamp(zone, pred, boxes, facing):
    """Lamp faces: the spec's explicit boxes (both sides) if any, else the colour finder in the zone."""
    if boxes:
        m = in_boxes(boxes) & facing
        if pred is not None:
            m &= FS.agree(pred, smp, getattr(S, "LAMP_SHARE", 0.6))
    else:
        m = zone & facing & FS.agree(pred, smp)
    return FS.keep_regions(m, pairs, area, getattr(S, "LAMP_MIN_AREA", 0.0006))


head = lamp((y < S.HEAD["y_max"]) & (z > S.HEAD["z"][0]) & (z < S.HEAD["z"][1])
            & (ax > S.HEAD["ax"][0]) & (ax < S.HEAD["ax"][1]), getattr(S, "HEAD_PRED", S.is_head),
            getattr(S, "HEAD_BOXES", None), nrm[:, 1] < -0.15)
tail = lamp((y > S.TAIL["y_min"]) & (z > S.TAIL["z"][0]) & (z < S.TAIL["z"][1])
            & (ax > S.TAIL["ax"][0]) & (ax < S.TAIL["ax"][1]), getattr(S, "TAIL_PRED", S.is_tail),
            getattr(S, "TAIL_BOXES", None), nrm[:, 1] > 0.15)
# Glass: the cab greenhouse above the beltline, except the roof skin (faces pointing up); every
# face must be mostly glass-coloured (default: dark AND grey; white paint is not glass).
cab = (z > S.GLASS["z_min"]) & (y > S.GLASS["y"][0]) & (y < S.GLASS["y"][1]) & (ax < S.GLASS["ax_max"])
# (very dark texels count whatever their hue: saturation is noise at that level, and tinted glass
# read as "coloured" left most of a windscreen matte.)
is_glass = getattr(S, "is_glass", lambda c, sa, m: (m < 0.3) & ((sa < 0.35) | (m < 0.14)))
glass = cab & (np.abs(nrm[:, 2]) < S.GLASS["max_up"]) & FS.agree(is_glass, smp, 0.5)
glass = FS.keep_regions(glass, pairs, area, 0.01)
# Grow the panes over every connected dark face of the greenhouse (no zone box cuts them: a
# windscreen that runs below z_min used to split into glossy Glass above and matte Trim below, a
# sawtooth of grey "teeth" at night). The texture under Glass is the baked one, so an edge face
# that also carries a little paint keeps its paint colour; only the gloss changes.
grow = (z > S.GLASS["z_min"] - 0.3) & (y > S.GLASS["y"][0] - 0.3) & (y < S.GLASS["y"][1] + 0.3) \
    & (nrm[:, 2] > -0.3) & FS.agree(is_glass, smp, 0.5)   # not onto a black bonnet or tail panel
if getattr(S, "DARK_PAINT", False):
    # On a near-black car the roof is as dark as the glass, so the grow crept over it and the roof
    # became Glass (it kept the factory black under any custom paint). Panes are never flat on top.
    grow &= nrm[:, 2] < 0.88
glass = FS.dilate(glass, pairs, grow, 60)
livery = S.is_paint(col, sat, mx)
idx = np.ones(n, np.int32)                  # trim
# A near-black car (spec DARK_PAINT = True) keeps its dark body texels as paint, or the whole body
# would fall to trim and the garage paint could not recolour it.
idx[livery & (~dark | getattr(S, "DARK_PAINT", False))] = 0   # wrap
idx[glass] = 2
idx[head] = 3
idx[tail] = 4
me.polygons.foreach_set("material_index", idx)
me.update()
for k, i in zip(order, range(5)):
    sel = idx == i
    if sel.any():
        print("REPORT mat %-6s faces %6d  x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f" % (
            k, sel.sum(), x[sel].min(), x[sel].max(), y[sel].min(), y[sel].max(), z[sel].min(), z[sel].max()))

# --- wheels + arch discs ---------------------------------------------------------------------------
P = C.palette()
RIM = C.mat(*S.RIM)
CAL = C.mat(S.CALIPER[0], S.CALIPER[1], 0.2, 0.35)
TRIM = MATS["trim"]
for nm, ay, s in (("WheelFL", S.AXLE_F, -1), ("WheelFR", S.AXLE_F, 1), ("WheelRL", S.AXLE_R, -1), ("WheelRR", S.AXLE_R, 1)):
    wx = S.WHEEL_X[ay]
    C.wheel(nm, (s * wx, ay, S.WHEEL_R), S.WHEEL_R, S.WHEEL_W, S.WHEEL_R * 0.7, RIM, P["tyre"],
            spokes=S.SPOKES, dish=0.07, side=s, spoke_w=0.03, caliper=CAL, segs=32)
    # Dark disc inboard of the tyre: the cut-out arch never shows the road through the body.
    C.cyl("ArchDisc", S.CUT_R + 0.04, 0.03, (s * (wx - S.WHEEL_W * 0.5 - 0.04), ay, S.WHEEL_R + 0.02),
          C.mat("Arch Black", (0.012, 0.012, 0.014), 0.0, 0.9), segs=24)
discs = [o for o in bpy.data.objects if o.name.startswith("ArchDisc")]
body_name = getattr(S, "BODY", "Body")
body.name = body_name
me.name = body_name
C.join([body] + discs, body_name)

for o in list(bpy.data.objects):
    if o.type == "MESH" and o.data.materials and o.data.materials[0].name == "Bake":
        bpy.data.objects.remove(o)


def _to_lin(s):
    return np.where(s <= 0.04045, s / 12.92, ((s + 0.055) / 1.055) ** 2.4)


# Linear light, like CarStyle.measure_ref and car_paint.gdshader (they recolour in linear).
lum = _to_lin(col) @ np.array([0.2126, 0.7152, 0.0722], np.float32)
print("REPORT wrap luminance median %.4f linear (CarStyle RIG recolor_ref)" % float(np.median(lum[idx == 0])))
print("REPORT tris", C.tri_count())


def _to_srgb(v):
    return np.where(v <= 0.0031308, v * 12.92, 1.055 * np.power(np.maximum(v, 0.0), 1 / 2.4) - 0.055)


# PAINT_LIFT (DARK_PAINT cars): the garage recolours paint by texel luminance / the body's median, and
# a near-black body has next to none (it stayed black under any custom paint). The paint surface gets
# its own copy of the texture brightened k x in linear light, with baseColorFactor 1/k, so the factory
# look is unchanged (texture x factor) while a custom paint has real shading to work with. Trim and
# glass keep the original image.
lift = 1.0
if getattr(S, "DARK_PAINT", False) and (idx == 0).any():
    plin = _to_lin(col[idx == 0])
    med = float(np.median(plin @ np.array([0.2126, 0.7152, 0.0722], np.float32)))
    top = float(np.percentile(plin.max(1), getattr(S, "LIFT_KEEP_PCT", 98)))   # paint highlights above this clip
    lift = float(np.clip(min(0.25 / max(med, 1e-4), 1.0 / max(top, 1e-4)), 1.0, 64.0))
    if lift > 1.5:
        px = np.array(img.pixels[:], np.float32).reshape(-1, 4)
        lin = _to_lin(px[:, :3]) * lift
        clipped = float((_to_lin(col[idx == 0]) * lift > 1.0).any(axis=1).mean())
        px[:, :3] = _to_srgb(np.minimum(lin, 1.0))
        limg = bpy.data.images.new(S.IMAGE + "_livery", img.size[0], img.size[1], alpha=False)
        limg.pixels[:] = px.ravel()
        limg.filepath_raw = os.path.join(work, S.IMAGE + "_livery.png")
        limg.file_format = "PNG"
        limg.save()
        for node in MATS["wrap"].node_tree.nodes:
            if node.type == "TEX_IMAGE":
                node.image = limg
        print("REPORT paint lift x%.1f (paint median linear lum %.4f; %.1f%% of paint faces clip)" % (lift, med, clipped * 100))
    else:
        lift = 1.0

os.makedirs(os.path.dirname(out), exist_ok=True)
for o in bpy.context.scene.objects:
    o.select_set(False)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                          export_extras=False, export_cameras=False, export_lights=False,
                          export_image_format="JPEG", export_image_quality=88)
if lift > 1.0:   # the lifted paint texture x baseColorFactor 1/k = the factory colour
    import json
    import struct
    raw = open(out, "rb").read()
    jl = struct.unpack("<I", raw[12:16])[0]
    gj = json.loads(raw[20:20 + jl])
    rest = raw[20 + jl:]
    for m in gj["materials"]:
        if m["name"] == S.PAINT_MAT:
            m.setdefault("pbrMetallicRoughness", {})["baseColorFactor"] = [1.0 / lift, 1.0 / lift, 1.0 / lift, 1.0]
    js = json.dumps(gj, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    body_ = struct.pack("<I", len(js)) + b"JSON" + js + rest
    open(out, "wb").write(raw[:8] + struct.pack("<I", 12 + len(body_)) + body_)
print("EXPORTED", out, "bytes", os.path.getsize(out))
if "--preview" in argv:
    C.preview(argv[argv.index("--preview") + 1], S.LENGTH, S.HEIGHT)

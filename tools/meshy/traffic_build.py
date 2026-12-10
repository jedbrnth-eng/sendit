# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Meshy community car -> SendIt traffic/police GLB (catalogue: tools/meshy/traffic_cars.py).

Blender -b -P tools/meshy/traffic_build.py -- <raw model.glb> <name> [--out <glb>] [--preview <prefix>]
  - join every mesh, weld Meshy's UV-seam splits, decimate to the catalogue triangle budget
  - orient with the catalogue yaw so the car's front is Blender -Y (glTF +Z: CarModel turns it to -Z)
  - uniform scale to the catalogue length (metres), centred, tyres on z = 0
  - keeps the Meshy UVs; base colour only, downscaled to TEX px JPEG (iPhone-friendly)
  - paints out the catalogue `blank` boxes (real badges/plates/lettering) with the colour around them
  - splits faces into Body / Glass / Headlight / TailLight by baked colour + where they sit, so
    CarModel lights the lamps (no lamp found = CarModel's own lamp strips)
  - --preview renders front/back/left/right/top/quarter (Workbench, texture colour) for the eyes-on check
Prints REPORT lines (tris, size, lamp faces, file bytes). Raw Meshy files stay outside the repo.
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import traffic_cars as T  # noqa: E402
import face_split as FS  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
argv = sys.argv[sys.argv.index("--") + 1:]
src, name = argv[0], argv[1]
row = dict(T.DEFAULTS)
if name in T.CARS:
    row.update(T.CARS[name])
if "--row" in argv:   # probing a new car before it has a catalogue row: --row '{"length": 4.7}'
    import json
    row.update(json.loads(argv[argv.index("--row") + 1]))
out = argv[argv.index("--out") + 1] if "--out" in argv else os.path.join(ROOT, T.out_path(name))
preview = argv[argv.index("--preview") + 1] if "--preview" in argv else ""
TEX = row["tex"]
TAG = "".join(w.capitalize() for w in name.split("_"))

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
meshes = [o for o in bpy.data.objects if o.type == "MESH"]
for o in meshes:
    o.data.transform(o.matrix_world)
    o.matrix_world = Matrix()
    o.parent = None
for o in [o for o in bpy.data.objects if o.type != "MESH"]:
    bpy.data.objects.remove(o, do_unlink=True)
bpy.context.view_layer.objects.active = meshes[0]
for o in meshes:
    o.select_set(True)
if len(meshes) > 1:
    bpy.ops.object.join()
ob = bpy.context.view_layer.objects.active
me = ob.data

# Base colour image before anything else touches the materials.
img = None
for m in me.materials:
    if m and m.use_nodes:
        for n in m.node_tree.nodes:
            if n.type == "BSDF_PRINCIPLED":
                link = n.inputs["Base Color"].links
                if link and link[0].from_node.type == "TEX_IMAGE":
                    img = link[0].from_node.image
if img is None:
    raise SystemExit("no base colour texture in " + src)

# Orientation: catalogue yaw (deg, about Blender Z) puts the front on -Y. Meshy fronts are usually -X
# (yaw 90) or +X (yaw -90).
me.transform(Matrix.Rotation(math.radians(row["yaw"]), 4, "Z"))

import bmesh  # noqa: E402

bm = bmesh.new()
bm.from_mesh(me)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0004)
if row.get("drop_below"):   # a baked ground plate / plinth under the tyres
    zs = [v.co.z for v in bm.verts]
    cut = min(zs) + (max(zs) - min(zs)) * row["drop_below"]
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().z < cut], context="FACES")
bm.to_mesh(me)
bm.free()
tris = sum(len(p.vertices) - 2 for p in me.polygons)
budget = row["tris"]
if tris > budget:
    md = ob.modifiers.new("dec", "DECIMATE")
    md.ratio = budget / tris * 0.97
    md.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier="dec")
low = sum(len(p.vertices) - 2 for p in me.polygons)
print("REPORT tris %d -> %d (budget %d)" % (tris, low, budget))

# Scale to length (Blender y), centre, tyres on z = 0.
co = np.empty(len(me.vertices) * 3, np.float32)
me.vertices.foreach_get("co", co)
co = co.reshape(-1, 3)
mn, mx = co.min(0), co.max(0)
s = row["length"] / (mx[1] - mn[1])
me.transform(Matrix.Translation(Vector((-(mn[0] + mx[0]) / 2, -(mn[1] + mx[1]) / 2, -mn[2]))))
me.transform(Matrix.Scale(s, 4))
if row.get("width_scale", 1.0) != 1.0:
    me.transform(Matrix.Scale(row["width_scale"], 4, (1, 0, 0)))
if row.get("height_scale", 1.0) != 1.0:   # a toy-tall source (low-poly bus) squeezed to real height
    me.transform(Matrix.Scale(row["height_scale"], 4, (0, 0, 1)))
dim = (mx - mn) * s
dim[0] *= row.get("width_scale", 1.0)
dim[2] *= row.get("height_scale", 1.0)
L, W, H = float(dim[1]), float(dim[0]), float(dim[2])
print("REPORT size l %.2f w %.2f h %.2f (scale %.4f)" % (L, W, H, s))
for p in me.polygons:
    p.use_smooth = True

# --- texture: downscale, paint out badges ---------------------------------------------------------
img.scale(TEX, TEX)
px = np.array(img.pixels[:], np.float32).reshape(TEX, TEX, 4)   # row 0 = bottom (v = 0)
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
lt = np.empty(n, np.int32)
me.polygons.foreach_get("loop_total", lt)


def sample(p):
    return px[np.clip((p[:, 1] * TEX).astype(int), 0, TEX - 1), np.clip((p[:, 0] * TEX).astype(int), 0, TEX - 1), :3]


col = np.zeros((n, 3), np.float32)
for k in range(3):
    col += sample(uv[ls + k])
col += sample((uv[ls] + uv[ls + 1] + uv[ls + 2]) / 3)
col /= 4
x, y, z = cen[:, 0], cen[:, 1], cen[:, 2]


def fill_tri(t, c):
    """Rasterise one UV triangle (3x2, 0..1) into px with colour c (bounding box + barycentric)."""
    p = t * TEX
    x0, y0 = np.floor(p.min(0)).astype(int) - 1
    x1, y1 = np.ceil(p.max(0)).astype(int) + 1
    x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, TEX - 1), min(y1, TEX - 1)
    if x1 < x0 or y1 < y0:
        return
    gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
    a, b, c3 = p
    d = (b[1] - c3[1]) * (a[0] - c3[0]) + (c3[0] - b[0]) * (a[1] - c3[1])
    if abs(d) < 1e-9:
        return
    l1 = ((b[1] - c3[1]) * (gx - c3[0]) + (c3[0] - b[0]) * (gy - c3[1])) / d
    l2 = ((c3[1] - a[1]) * (gx - c3[0]) + (a[0] - c3[0]) * (gy - c3[1])) / d
    l3 = 1 - l1 - l2
    pad = -1.5 / max(np.abs(p.max(0) - p.min(0)).max(), 1.0)   # grow ~1.5 px so seams do not leak
    inside = (l1 >= pad) & (l2 >= pad) & (l3 >= pad)
    px[y0:y1 + 1, x0:x1 + 1, :3][inside] = c


def expand(box):
    """Catalogue boxes -> (x0, x1, y0, y1, z0, z1[, fill]) in car space (traffic_cars.F/R/S)."""
    kind = box[0]
    if kind == "front":
        return [(box[1], box[2], -L, -L / 2 + 0.8, box[3], box[4]) + tuple(box[5:])]
    if kind == "rear":
        return [(box[1], box[2], L / 2 - 0.8, L, box[3], box[4]) + tuple(box[5:])]
    if kind == "sides":
        return [(-9, -0.5, box[1], box[2], box[3], box[4]) + tuple(box[5:]),
                (0.5, 9, box[1], box[2], box[3], box[4]) + tuple(box[5:])]
    return [box]


blanked = 0
for box in [b for raw in row.get("blank", []) for b in expand(raw)]:
    # (x0, x1, y0, y1, z0, z1) car space metres, front -Y; optional 7th item = fill colour.
    x0, x1, y0, y1, z0, z1 = box[:6]
    inb = (x >= x0) & (x <= x1) & (y >= y0) & (y <= y1) & (z >= z0) & (z <= z1)
    if not inb.any():
        continue
    if len(box) > 6:
        c = np.array(box[6], np.float32)
    else:
        m = 0.12
        ring = (x >= x0 - m) & (x <= x1 + m) & (y >= y0 - m) & (y <= y1 + m) & (z >= z0 - m) & (z <= z1 + m) & ~inb
        c = np.median(col[ring], 0) if ring.any() else np.median(col[inb], 0)
    for f in np.nonzero(inb)[0]:
        fill_tri(uv[ls[f]:ls[f] + 3], c)
    col[inb] = c
    blanked += int(inb.sum())
print("REPORT blanked faces", blanked)
img.pixels.foreach_set(px.ravel())
img.name = TAG
img.file_format = "JPEG"

# --- material split ---------------------------------------------------------------------------------
mxc, mnc = col.max(1), col.min(1)
sat = (mxc - mnc) / np.maximum(mxc, 1e-4)
r, g, b = col[:, 0], col[:, 1], col[:, 2]
lamp = row.get("lamps", {})
hz = lamp.get("head_z", (0.25, 0.62))
tz = lamp.get("tail_z", (0.25, 0.75))
end = lamp.get("end", 0.09)                 # share of the length counted as the nose / tail
# Lamps and glass: a face joins only when (nearly) every sample across it agrees, then specks are
# dropped (tools/meshy/face_split.py). The old average-colour test let decimation slivers straddle
# lamp and window edges (ragged lenses, black teeth on the paint).
smp = FS.samples(px[..., :3], uv, ls)
hmin = lamp.get("head_min", 0.72)
# Headlights sit outboard: the bright chrome grille between them is not a lamp.
head = (y < -L / 2 + L * end) & (nrm[:, 1] < -0.2) & (z > H * hz[0]) & (z < H * hz[1]) \
    & (np.abs(x) > W / 2 * lamp.get("head_ax", 0.45)) & FS.agree(lambda c, sa, m: (m > hmin) & (sa < 0.3), smp)
tail = (y > L / 2 - L * end) & (nrm[:, 1] > 0.2) & (z > H * tz[0]) & (z < H * tz[1]) \
    & FS.agree(lambda c, sa, m: (c[:, 0] > 0.28) & (c[:, 0] > c[:, 1] * 2.0) & (c[:, 0] > c[:, 2] * 2.0), smp)
area = np.empty(n, np.float32)
me.polygons.foreach_get("area", area)
# A red car's whole rear panel matches the tail colour: then keep only the brightest reds; failing
# that, no authored lamps (CarModel adds strips that hug the body).
front_a = area[(y > L / 2 - L * end) & (nrm[:, 1] > 0.2)].sum()
if tail.any() and area[tail].sum() > 0.35 * front_a:
    tail = tail & FS.agree(lambda c, sa, m: (c[:, 0] > 0.6) & (sa > 0.75), smp)
    if area[tail].sum() > 0.35 * front_a:
        tail[:] = False
back_zone = (y < -L / 2 + L * end) & (nrm[:, 1] < -0.2) & (z > H * hz[0]) & (z < H * hz[1]) \
    & (np.abs(x) > W / 2 * lamp.get("head_ax", 0.45))
back_a = area[back_zone].sum()     # a white nose fills most of its own lamp band: that is paint
print("REPORT head share of its band %.2f" % (area[head].sum() / max(back_a, 1e-6)))
if head.any() and area[head].sum() > 0.4 * back_a:
    head = head & FS.agree(lambda c, sa, m: m > 0.88, smp)
    if area[head].sum() > 0.4 * back_a:
        head[:] = False
if lamp.get("off"):
    head[:] = False
    tail[:] = False


def in_boxes(raws):
    m = np.zeros(n, bool)
    for bx in [b for raw in raws for b in expand(raw)]:
        x0, x1, y0, y1, z0, z1 = bx[:6]
        m |= (x >= x0) & (x <= x1) & (y >= y0) & (y <= y1) & (z >= z0) & (z <= z1)
    return m


# Explicit lamp boxes (catalogue "head"/"tail" lists of F()/R()) win over the colour finder, so a car
# whose lamp colour the finder misses (police, red cars) still gets lit lenses on both sides.
if lamp.get("head"):
    head = in_boxes(lamp["head"]) & (nrm[:, 1] < -0.2)
if lamp.get("tail"):
    tail = in_boxes(lamp["tail"]) & (nrm[:, 1] > 0.2)
# Optional "body_diff": inside the boxes keep only faces whose texture clearly differs from the body
# paint (median colour of the flanks), so a loose box lights the lens and not the paint around it.
if lamp.get("body_diff") and (lamp.get("head") or lamp.get("tail")):
    flank = (np.abs(nrm[:, 0]) > 0.7) & (z > H * 0.3) & (z < H * 0.6) & (np.abs(y) < L * 0.3)
    body_c = np.median(col[flank], 0) if flank.any() else np.median(col, 0)
    d = float(lamp["body_diff"])
    differs = FS.agree(lambda c, sa, m: np.linalg.norm(c - body_c, axis=-1) > d, smp, 0.7)
    # A lens the same colour as the paint (red tail on a red car) would vanish: keep the plain box then.
    if lamp.get("head") and (head & differs).sum() >= 24:
        head &= differs
    if lamp.get("tail") and (tail & differs).sum() >= 24:
        tail &= differs
    print("REPORT body colour %s, lamp faces kept where they differ by > %.2f" % (np.round(body_c, 2), d))
pairs = FS.face_pairs(me)
min_lamp = lamp.get("min_area", 0.0006)       # m^2: smaller lit regions are specks, not lamps
head = FS.keep_regions(head, pairs, area, min_lamp)
tail = FS.keep_regions(tail, pairs, area, min_lamp)
# Lamps come in pairs: a lens found on one side only (the other side's colour missed) would light
# one corner, so drop both and let CarModel lay a symmetric pair of body-hugging strips instead.
for lm in (head, tail):
    la, ra = area[lm & (x < 0)].sum(), area[lm & (x > 0)].sum()
    if min(la, ra) < 0.3 * max(la, ra):
        lm[:] = False
gl = row.get("glass")   # optional (z_min share of height, |x| max share of half width)
glass = np.zeros(n, bool)
if gl:   # every sample across the face must be dark grey (FS.agree share 1.0), then no specks
    glass = (z > H * gl[0]) & (np.abs(x) < W / 2 * gl[1]) & (np.abs(nrm[:, 2]) < 0.93) \
        & FS.agree(lambda c, sa, m: (m < 0.35) & (sa < 0.35), smp, 1.0)
    glass = FS.keep_regions(glass, pairs, area, 0.01)


def textured(nm, metallic, rough):
    m = bpy.data.materials.new(nm)
    m.use_nodes = True
    bs = m.node_tree.nodes["Principled BSDF"]
    bs.inputs["Roughness"].default_value = rough
    bs.inputs["Metallic"].default_value = metallic
    t = m.node_tree.nodes.new("ShaderNodeTexImage")
    t.image = img
    m.node_tree.links.new(t.outputs["Color"], bs.inputs["Base Color"])
    return m


def flat(nm, c):
    m = bpy.data.materials.new(nm)
    m.use_nodes = True
    bs = m.node_tree.nodes["Principled BSDF"]
    bs.inputs["Base Color"].default_value = (*c, 1)
    bs.inputs["Roughness"].default_value = 0.1
    return m


old = list(bpy.data.materials)
mats = [textured("Shell " + TAG, row["metal"], row["rough"]), textured("Glaze " + TAG, 0.3, 0.06),
        flat("Headlight", (0.9, 0.92, 0.95)), flat("TailLight", (0.6, 0.02, 0.02))]
me.materials.clear()
for m in mats:
    me.materials.append(m)
for m in old:
    bpy.data.materials.remove(m)
idx = np.zeros(n, np.int32)
idx[glass] = 1
idx[head] = 2
idx[tail] = 3
me.polygons.foreach_set("material_index", idx)
me.update()
print("REPORT faces glass %d head %d tail %d | head L/R %d/%d tail L/R %d/%d" % (
    glass.sum(), head.sum(), tail.sum(), (head & (x < 0)).sum(), (head & (x > 0)).sum(),
    (tail & (x < 0)).sum(), (tail & (x > 0)).sum()))
ob.name = "Body" + TAG
me.name = "Body" + TAG

# --- wheels: split the Meshy tyres into WheelFL/FR/RL/RR objects so CarModel can spin them ----------
# Axles from the tyre contact patches (vertices on the road, outboard), clustered along the length
# (tandem truck axles are separate clusters). Radius from the catalogue, else by vehicle size.
vco = np.empty(len(me.vertices) * 3, np.float32)
me.vertices.foreach_get("co", vco)
vco = vco.reshape(-1, 3)
hw = W / 2
if row.get("axles"):
    axles = list(row["axles"])
else:
    lowv = vco[(vco[:, 2] < 0.03) & (np.abs(vco[:, 0]) > hw * 0.4), 1]
    axles = []
    if len(lowv):
        ys = np.sort(lowv)
        start = 0
        for i in range(1, len(ys) + 1):
            if i == len(ys) or ys[i] - ys[i - 1] > 0.45:
                if i - start >= 3:
                    axles.append(float(np.median(ys[start:i])))
                start = i
    if len(axles) < 2 or axles[0] > -L * 0.15 or axles[-1] < L * 0.1:
        axles = [-L * 0.31, L * 0.31]
wr = row.get("wheel_r", 0.5 if L > 6.5 else (0.38 if H > 1.62 else 0.33))
print("REPORT axles %s r %.2f" % (" ".join("%.2f" % a for a in axles), wr))
wheel_objs = []
for ai, ay in enumerate(axles):
    for side in (-1, 1):
        me = ob.data
        fc = np.empty(len(me.polygons) * 3, np.float32)
        me.polygons.foreach_get("center", fc)
        fc = fc.reshape(-1, 3)
        x, y, z = fc[:, 0], fc[:, 1], fc[:, 2]
        sel = (np.sign(x) == side) & (np.abs(x) > hw * 0.45) & ((y - ay) ** 2 + (z - wr) ** 2 < (wr * 1.04) ** 2)
        if sel.sum() < 4:
            continue
        nm = ("WheelF" if ai == 0 else "WheelR") + ("L" if side < 0 else "R") + ("" if ai < 2 else str(ai))
        for o in bpy.data.objects:
            o.select_set(False)
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        vsel = np.zeros(len(me.vertices), bool)
        lv = np.empty(len(me.loops), np.int32)
        me.loops.foreach_get("vertex_index", lv)
        pls = np.empty(len(me.polygons), np.int32)
        me.polygons.foreach_get("loop_start", pls)
        plt = np.empty(len(me.polygons), np.int32)
        me.polygons.foreach_get("loop_total", plt)
        for f in np.nonzero(sel)[0]:
            vsel[lv[pls[f]:pls[f] + plt[f]]] = True
        me.vertices.foreach_set("select", vsel)
        me.edges.foreach_set("select", np.zeros(len(me.edges), bool))
        me.polygons.foreach_set("select", sel)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.separate(type="SELECTED")
        bpy.ops.object.mode_set(mode="OBJECT")
        new = [o for o in bpy.context.selected_objects if o != ob][0]
        new.name = nm
        new.data.name = nm
        wheel_objs.append(new)
print("REPORT wheels", " ".join(o.name for o in wheel_objs))
for im in list(bpy.data.images):
    if im != img:
        bpy.data.images.remove(im)

os.makedirs(os.path.dirname(out), exist_ok=True)
for o in bpy.data.objects:
    o.select_set(o == ob or o in wheel_objs)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_image_format="JPEG",
                          export_image_quality=row["jpeg"], export_materials="EXPORT", export_yup=True,
                          export_apply=True, export_extras=False, export_cameras=False, export_lights=False)
print("REPORT out %s bytes %d" % (out, os.path.getsize(out)))

if preview:
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "FLAT"
    sc.display.shading.color_type = "TEXTURE"
    sc.render.resolution_x, sc.render.resolution_y = 640, 400
    sc.world = bpy.data.worlds.new("w")
    sc.world.color = (0.55, 0.6, 0.65)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    sc.collection.objects.link(cam)
    sc.camera = cam
    c = Vector((0, 0, H / 2))
    R = L * 3
    # front is -Y
    views = {"front": ((0, -R, 0), max(W, H) * 1.7), "back": ((0, R, 0), max(W, H) * 1.7),
             "left": ((-R, 0, 0), L * 1.1), "right": ((R, 0, 0), L * 1.1),
             "top": ((0, 0.001, R), L * 1.1), "quarter": ((R * 0.6, -R * 0.6, R * 0.4), L * 1.25)}
    paths = []
    for k, (d, ortho) in views.items():
        cam.data.ortho_scale = ortho
        cam.location = c + Vector(d)
        cam.rotation_euler = (c - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = preview + "_" + k + ".png"
        bpy.ops.render.render(write_still=True)
        paths.append(sc.render.filepath)
    print("REPORT preview", " ".join(paths))

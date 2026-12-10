# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Clean per-face material splits for the Meshy pipelines (meshy_build.py, traffic_build.py). numpy only.

The old splits judged each decimated triangle by the AVERAGE colour of its corners. Decimation leaves
long slivers that straddle a window edge or a lamp edge, so the split came out as a sawtooth: glass
"teeth" reaching onto the paint (rendered black in game) and lamp lenses that took half a bumper.
Here a face joins a region only when (nearly) every sample across it agrees (corners, edge middles,
centre, pulled a little inward so a UV-island border does not leak in), and then whole connected
regions smaller than a minimum area are dropped, so stray specks never light up or go dark.
"""
import numpy as np

# Barycentric sample points: 3 corners, 3 edge middles, centre (rows sum to 1).
_BARY = np.array([[1, 0, 0], [0, 1, 0], [0, 0, 1], [.5, .5, 0], [0, .5, .5], [.5, 0, .5], [1 / 3, 1 / 3, 1 / 3]],
                 np.float32)


def samples(tex, uv, ls, inset=0.15):
    """Texture colour at 7 points of every triangle: (n, 7, 3). tex is (H, W, 3) with row 0 at v = 0;
    uv is the per-loop UV array, ls the triangles' loop starts (first three loops are used)."""
    h, w = tex.shape[:2]
    a, b, c = uv[ls], uv[ls + 1], uv[ls + 2]
    cen = (a + b + c) / 3.0
    out = np.empty((len(ls), len(_BARY), 3), np.float32)
    for k, (wa, wb, wc) in enumerate(_BARY):
        p = a * wa + b * wb + c * wc
        p = cen + (p - cen) * (1.0 - inset)
        out[:, k] = tex[np.clip((p[:, 1] * h).astype(int), 0, h - 1), np.clip((p[:, 0] * w).astype(int), 0, w - 1)]
    return out


def stats(col):
    """(mx, sat) of colours of any shape (..., 3)."""
    mx = col.max(-1)
    sat = (mx - col.min(-1)) / np.maximum(mx, 1e-4)
    return mx, sat


def agree(pred, smp, share=0.85):
    """Faces where `pred(col, sat, mx)` holds for at least `share` of the samples. `pred` takes flat
    (m, 3) / (m,) / (m,) arrays (the specs' is_glass / is_head / is_tail shape)."""
    n, k = smp.shape[:2]
    flat = smp.reshape(-1, 3)
    mx, sat = stats(flat)
    ok = np.asarray(pred(flat, sat, mx), bool).reshape(n, k)
    return ok.mean(1) >= share - 1e-6


def face_pairs(me):
    """(f0, f1) arrays of faces sharing an edge (Blender mesh, welded vertices)."""
    n = len(me.polygons)
    ls = np.empty(n, np.int64)
    lt = np.empty(n, np.int64)
    me.polygons.foreach_get("loop_start", ls)
    me.polygons.foreach_get("loop_total", lt)
    lv = np.empty(len(me.loops), np.int64)
    me.loops.foreach_get("vertex_index", lv)
    face_of_loop = np.repeat(np.arange(n), lt)
    nxt = np.arange(len(lv)) + 1
    ends = ls + lt - 1
    nxt[ends] = ls        # each polygon's last loop wraps to its first
    a, b = lv, lv[nxt]
    key = np.minimum(a, b) * (len(me.vertices) + 1) + np.maximum(a, b)
    order = np.argsort(key, kind="stable")
    k, f = key[order], face_of_loop[order]
    same = k[1:] == k[:-1]
    return f[:-1][same], f[1:][same]


def components(mask, pairs):
    """Connected-region label per face (faces outside `mask` keep their own index)."""
    f0, f1 = pairs
    m = mask[f0] & mask[f1]
    a, b = f0[m], f1[m]
    lab = np.arange(len(mask))
    while True:
        new = lab.copy()
        np.minimum.at(new, a, lab[b])
        np.minimum.at(new, b, lab[a])
        new = new[new]
        if np.array_equal(new, lab):
            return lab
        lab = new


def keep_regions(mask, pairs, area, min_area):
    """`mask` without connected regions whose total area is under `min_area` (m^2)."""
    if not mask.any():
        return mask
    lab = components(mask, pairs)
    tot = np.bincount(lab[mask], weights=area[mask], minlength=len(mask))
    return mask & (tot[lab] >= min_area)


def dilate(mask, pairs, allowed, steps=1):
    """Grow `mask` by `steps` face rings, only into `allowed` faces."""
    f0, f1 = pairs
    for _ in range(steps):
        grow = np.zeros_like(mask)
        grow[f1[mask[f0]]] = True
        grow[f0[mask[f1]]] = True
        mask = mask | (grow & allowed)
    return mask

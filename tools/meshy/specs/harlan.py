# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""HARLAN HC: widebody modern muscle coupe. Huge shove, heavy nose.
Source: Meshy community model (CC0), post 01a22841-b35e-771e-a4dc-5dc408439a98, task 95f7304c-5e9a-40b0-9577-aedd14345c88, author loreen26091993. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/g2_60). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/harlan/harlan.glb"
IMAGE = "harlan_paint"
BODY = "HarlanBody"
PAINT_MAT, TRIM_MAT = "Paint Harlan", "Trim Harlan"
RIM = ("Rim Black", (0.03, 0.03, 0.033), 0.6, 0.3)
SPOKES, CALIPER = 10, ("Caliper Red", (0.75, 0.05, 0.04))
HEIGHT = 1.47

LENGTH = 5.00
WIDTH_SCALE = 1.10              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.529, 1.320
WHEEL_R = 0.456
WHEEL_W = 0.26
WHEEL_X = {AXLE_F: 0.929, AXLE_R: 0.929}
CUT_R = 0.49
CUT_X = (0.69, 1.18)

HEAD = {"y_max": -2.05, "z": (0.44, 1.03), "ax": (0.35, 1.15)}
TAIL = {"y_min": 2.05, "z": (0.44, 1.14), "ax": (0.25, 1.15)}
GLASS = {"z_min": 0.91, "y": (-1.0, 1.70), "ax_max": 0.95, "max_up": 0.97}

# Lamp boxes (car space, front -Y): quad round headlights in the grille, quad round tail lamps.
HEAD_BOXES = [(-0.94, -0.51, -2.6, -2.0, 0.6, 0.82), (0.5, 0.94, -2.6, -2.0, 0.6, 0.82)]
HEAD_PRED = lambda col, sat, mx: ~is_paint(col, sat, mx) & (mx > 0.45)  # noqa: E731
TAIL_BOXES = [(-0.93, -0.3, 2.0, 2.6, 0.75, 0.95), (0.3, 0.93, 2.0, 2.6, 0.75, 0.95)]
TAIL_PRED = lambda col, sat, mx: (col[:, 0] > 0.35) & (col[:, 0] > col[:, 1] * 2.0) & (col[:, 0] > col[:, 2] * 1.4)  # noqa: E731

REGIONS = [   # boxes: (a0, a1, z0, z1), a = x on the front/rear faces, y on the sides (pixel-picked)
    {"name": "tail_script", "face": "+y", "box": (-0.19, 0.21, 0.76, 0.92), "mode": "all"},
    {"name": "rear_plate", "face": "+y", "box": (-0.36, 0.36, 0.37, 0.61), "mode": "all"},
]
DECAL = None


def is_paint(col, sat, mx):
    ref = np.array([0.360, 0.060, 0.440], np.float32)
    n = col / np.maximum(np.linalg.norm(col, axis=1, keepdims=True), 1e-4)
    return ((n @ (ref / np.linalg.norm(ref))) > 0.96) & (mx > 0.154)


def is_head(col, sat, mx):
    return (mx > 0.6) & (sat < 0.12) & ~is_paint(col, sat, mx)


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0) & ~is_paint(col, sat, mx)

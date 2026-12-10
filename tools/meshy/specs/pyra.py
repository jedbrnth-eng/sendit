# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Pyra SS: fictional late-60s muscle coupe, sunset orange.
Source: Meshy community model (CC0), post 01a24c11-d9f5-73cc-8542-de30527b4d31, task 01a24030-c830-7195-af68-bcdb20d3156c, author ashenknoll246. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/g2_20). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/pyra/pyra.glb"
IMAGE = "pyra_paint"
BODY = "PyraBody"
PAINT_MAT, TRIM_MAT = "Paint Pyra", "Trim Pyra"
RIM = ("Rim Silver", (0.62, 0.63, 0.66), 0.95, 0.22)
SPOKES, CALIPER = 10, ("Caliper Red", (0.75, 0.05, 0.04))
HEIGHT = 1.39

LENGTH = 4.90
WIDTH_SCALE = 1.18              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.461, 1.362
WHEEL_R = 0.373
WHEEL_W = 0.25
WHEEL_X = {AXLE_F: 0.903, AXLE_R: 0.903}
CUT_R = 0.40
CUT_X = (0.68, 1.15)

HEAD = {"y_max": -2.00, "z": (0.42, 0.98), "ax": (0.35, 1.15)}
TAIL = {"y_min": 2.00, "z": (0.42, 1.09), "ax": (0.25, 1.15)}
GLASS = {"z_min": 0.86, "y": (-1.0, 1.65), "ax_max": 0.95, "max_up": 0.97}

# Lamp boxes (car space, front -Y): quad headlights beside the split grille; the tail lamps sit in the
# bumper and do not read in the texture, so CarModel lays its slim strips on the tail.
HEAD_BOXES = [(-1.02, -0.58, -2.5, -2.0, 0.6, 0.8), (0.58, 1.02, -2.5, -2.0, 0.6, 0.8)]
HEAD_PRED = lambda col, sat, mx: ~is_paint(col, sat, mx) & (mx > 0.3)  # noqa: E731

REGIONS = [   # boxes: (a0, a1, z0, z1), a = x on the front/rear faces, y on the sides
    {"name": "grille_script_left", "face": "-y", "box": (-0.55, -0.08, 0.6, 0.78), "mode": "all"},
    {"name": "grille_script_right", "face": "-y", "box": (0.08, 0.55, 0.6, 0.78), "mode": "all"},
    {"name": "rear_plate", "face": "+y", "box": (-0.2, 0.2, 0.74, 0.88), "mode": "all"},
    {"name": "left_fender_scripts_rear", "face": "-x", "box": (1.75, 2.2, 0.6, 0.82), "mode": "all"},
    {"name": "left_fender_scripts_front", "face": "-x", "box": (-2.2, -1.75, 0.6, 0.82), "mode": "all"},
    {"name": "right_fender_scripts_rear", "face": "+x", "box": (1.75, 2.2, 0.6, 0.82), "mode": "all"},
    {"name": "right_fender_scripts_front", "face": "+x", "box": (-2.2, -1.75, 0.6, 0.82), "mode": "all"},
]
DECAL = None


def is_paint(col, sat, mx):
    ref = np.array([0.860, 0.550, 0.140], np.float32)
    n = col / np.maximum(np.linalg.norm(col, axis=1, keepdims=True), 1e-4)
    return ((n @ (ref / np.linalg.norm(ref))) > 0.96) & (mx > 0.301)


def is_head(col, sat, mx):
    return (mx > 0.6) & (sat < 0.12) & ~is_paint(col, sat, mx)


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0) & ~is_paint(col, sat, mx)

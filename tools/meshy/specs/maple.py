# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Maple 76: fictional 1970s fastback coupe, butter yellow.
Source: Meshy community model (CC0), post 01a24b08-583d-714e-9196-f9bc113322ac, task 01a23f53-be94-702b-a947-60d05f29769a, author Iris Gale. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/g2_31). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/maple/maple.glb"
IMAGE = "maple_paint"
BODY = "MapleBody"
PAINT_MAT, TRIM_MAT = "Paint Maple", "Trim Maple"
RIM = ("Rim Silver", (0.62, 0.63, 0.66), 0.95, 0.22)
SPOKES, CALIPER = 10, ("Caliper Red", (0.75, 0.05, 0.04))
HEIGHT = 1.41

LENGTH = 4.35
WIDTH_SCALE = 1.31              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.408, 1.114
WHEEL_R = 0.332
WHEEL_W = 0.22
WHEEL_X = {AXLE_F: 0.851, AXLE_R: 0.851}
CUT_R = 0.36
CUT_X = (0.66, 1.08)

HEAD = {"y_max": -1.72, "z": (0.42, 0.99), "ax": (0.35, 1.15)}
TAIL = {"y_min": 1.72, "z": (0.42, 1.10), "ax": (0.25, 1.15)}
GLASS = {"z_min": 0.88, "y": (-1.0, 1.37), "ax_max": 0.95, "max_up": 0.97}

# Lamp boxes (car space, front -Y): round headlights in the grille, tall tail lamps either side of the plate.
HEAD_BOXES = [(-0.87, -0.55, -2.3, -1.85, 0.57, 0.83), (0.55, 0.87, -2.3, -1.85, 0.57, 0.83)]
HEAD_PRED = lambda col, sat, mx: ~is_paint(col, sat, mx) & (mx > 0.3)  # noqa: E731
TAIL_BOXES = [(-0.96, -0.71, 1.75, 2.3, 0.57, 0.9), (0.71, 0.96, 1.75, 2.3, 0.57, 0.9)]
TAIL_PRED = lambda col, sat, mx: ~is_paint(col, sat, mx) & (mx > 0.25)  # noqa: E731

REGIONS = [   # boxes: (a0, a1, z0, z1), a = x on the front/rear faces, y on the sides (pixel-picked, tools: scrub --debug)
    {"name": "grille_badge", "face": "-y", "box": (-0.13, 0.14, 0.64, 0.77), "mode": "all"},
    {"name": "grille_script", "face": "-y", "box": (0.42, 0.65, 0.64, 0.78), "mode": "all"},
    {"name": "rear_plate", "face": "+y", "box": (-0.28, 0.30, 0.57, 0.78), "mode": "all"},
    {"name": "tail_badge", "face": "+y", "box": (-0.14, 0.16, 0.74, 0.87), "mode": "all"},
    {"name": "left_wordmark", "face": "-x", "box": (0.35, 0.77, 0.48, 0.65), "mode": "all"},
    {"name": "right_wordmark", "face": "+x", "box": (0.35, 0.77, 0.48, 0.65), "mode": "all"},
]
DECAL = None


def is_paint(col, sat, mx):
    ref = np.array([0.740, 0.750, 0.260], np.float32)
    n = col / np.maximum(np.linalg.norm(col, axis=1, keepdims=True), 1e-4)
    return ((n @ (ref / np.linalg.norm(ref))) > 0.96) & (mx > 0.262)


def is_head(col, sat, mx):
    return (mx > 0.6) & (sat < 0.12) & ~is_paint(col, sat, mx)


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0) & ~is_paint(col, sat, mx)

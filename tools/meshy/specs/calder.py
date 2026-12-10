# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""CALDER 73: seventies fastback coupe. Light, eager and honest.
Source: Meshy community model (CC0), post 01a1fe90-f6ba-77d6-ad60-55918941abbf, task 2ac9b42c-1160-47cf-ac0b-3fb05948e664, author atlasalpagun. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/g2_90). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/calder/calder.glb"
IMAGE = "calder_paint"
BODY = "CalderBody"
PAINT_MAT, TRIM_MAT = "Paint Calder", "Trim Calder"
RIM = ("Rim Silver", (0.62, 0.63, 0.66), 0.95, 0.22)
SPOKES, CALIPER = 10, ("Caliper Red", (0.75, 0.05, 0.04))
HEIGHT = 1.38

LENGTH = 4.40
WIDTH_SCALE = 1.34              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.421, 1.193
WHEEL_R = 0.296
WHEEL_W = 0.25
WHEEL_X = {AXLE_F: 0.959, AXLE_R: 0.959}
CUT_R = 0.33
CUT_X = (0.73, 1.2)

HEAD = {"y_max": -1.75, "z": (0.41, 0.96), "ax": (0.35, 1.15)}
TAIL = {"y_min": 1.75, "z": (0.41, 1.07), "ax": (0.25, 1.15)}
GLASS = {"z_min": 0.85, "y": (-1.0, 1.40), "ax_max": 0.95, "max_up": 0.97}

# Lamp boxes (car space, front -Y): round headlights, red/amber tail cluster pairs.
HEAD_BOXES = [(-1.02, -0.7, -2.4, -1.75, 0.54, 0.78), (0.7, 1.02, -2.4, -1.75, 0.54, 0.78)]
HEAD_PRED = lambda col, sat, mx: ~is_paint(col, sat, mx) & (mx > 0.4)  # noqa: E731
TAIL_BOXES = [(-0.93, -0.4, 1.75, 2.4, 0.67, 0.86), (0.4, 0.93, 1.75, 2.4, 0.67, 0.86)]
TAIL_PRED = lambda col, sat, mx: (col[:, 0] > 0.3) & (col[:, 0] > col[:, 2] * 2.0) & ~is_paint(col, sat, mx)  # noqa: E731

REGIONS = [   # boxes: (a0, a1, z0, z1), a = x on the front/rear faces, y on the sides (pixel-picked)
    {"name": "grille_badge", "face": "-y", "box": (-0.11, 0.11, 0.59, 0.73), "mode": "all"},
    {"name": "rear_plate", "face": "+y", "box": (-0.41, 0.41, 0.43, 0.65), "mode": "all"},
    {"name": "tail_badge", "face": "+y", "box": (-0.10, 0.10, 0.66, 0.93), "mode": "all"},
    {"name": "tail_script_left", "face": "+y", "box": (-0.86, -0.51, 0.79, 0.93), "mode": "all"},
    {"name": "tail_script_right", "face": "+y", "box": (0.51, 0.96, 0.79, 0.99), "mode": "all"},
]
DECAL = None


def is_paint(col, sat, mx):
    ref = np.array([0.860, 0.710, 0.050], np.float32)
    n = col / np.maximum(np.linalg.norm(col, axis=1, keepdims=True), 1e-4)
    return ((n @ (ref / np.linalg.norm(ref))) > 0.96) & (mx > 0.301)


def is_head(col, sat, mx):
    return (mx > 0.6) & (sat < 0.12) & ~is_paint(col, sat, mx)


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0) & ~is_paint(col, sat, mx)

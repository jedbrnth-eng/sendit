# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""FERRO 72: long-nosed seventies fastback. Smooth, quick and a little wild.
Source: Meshy community model (CC0), post 0196880e-0b69-73c0-92c5-d7f17286bbf3, task 0196880b-ae90-7d94-b5ed-ca1fb886eba7, author WildRaptor. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/g2_265). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/ferro/ferro.glb"
IMAGE = "ferro_paint"
BODY = "FerroBody"
PAINT_MAT, TRIM_MAT = "Paint Ferro", "Trim Ferro"
RIM = ("Rim Silver", (0.62, 0.63, 0.66), 0.95, 0.22)
SPOKES, CALIPER = 10, ("Caliper Red", (0.75, 0.05, 0.04))
HEIGHT = 1.24

LENGTH = 4.50
WIDTH_SCALE = 1.25              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 0

AXLE_F, AXLE_R = -1.273, 1.198
WHEEL_R = 0.352
WHEEL_W = 0.30
WHEEL_X = {AXLE_F: 0.901, AXLE_R: 0.901}
CUT_R = 0.38
CUT_X = (0.65, 1.17)

HEAD = {"y_max": -1.80, "z": (0.37, 0.87), "ax": (0.35, 1.15)}
TAIL = {"y_min": 1.80, "z": (0.37, 0.97), "ax": (0.25, 1.15)}
GLASS = {"z_min": 0.77, "y": (-1.0, 1.45), "ax_max": 0.95, "max_up": 0.97}

# Lamp boxes (car space, front -Y): hidden-lamp slots either side of the nose, full-width tail panel.
HEAD_BOXES = [(-0.9, -0.1, -2.4, -1.8, 0.51, 0.69), (0.1, 0.88, -2.4, -1.8, 0.51, 0.69)]
HEAD_PRED = lambda col, sat, mx: ~is_paint(col, sat, mx) & (mx > 0.3)  # noqa: E731
TAIL_BOXES = [(-0.86, -0.05, 1.75, 2.4, 0.59, 0.83), (0.05, 0.9, 1.75, 2.4, 0.59, 0.83)]
TAIL_PRED = lambda col, sat, mx: ~is_paint(col, sat, mx) & (mx < 0.35)  # noqa: E731  the dark recessed tail panel

REGIONS = [   # boxes: (a0, a1, z0, z1), a = x on the front/rear faces, y on the sides (pixel-picked)
    {"name": "front_plate", "face": "-y", "box": (-0.27, 0.27, 0.32, 0.46), "mode": "all"},
    {"name": "bumper_text_left", "face": "-y", "box": (-0.96, -0.57, 0.32, 0.46), "mode": "all"},
    {"name": "bumper_text_right", "face": "-y", "box": (0.54, 0.93, 0.32, 0.46), "mode": "all"},
    {"name": "deck_wordmark", "face": "+y", "box": (-0.43, 0.4, 0.91, 1.03), "mode": "all"},
    {"name": "rear_plate", "face": "+y", "box": (-0.27, 0.24, 0.32, 0.47), "mode": "all"},
]
DECAL = None


def is_paint(col, sat, mx):
    ref = np.array([0.840, 0.150, 0.130], np.float32)
    n = col / np.maximum(np.linalg.norm(col, axis=1, keepdims=True), 1e-4)
    return ((n @ (ref / np.linalg.norm(ref))) > 0.96) & (mx > 0.294)


def is_head(col, sat, mx):
    return (mx > 0.6) & (sat < 0.12) & ~is_paint(col, sat, mx)


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0) & ~is_paint(col, sat, mx)

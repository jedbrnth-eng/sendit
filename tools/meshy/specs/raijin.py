# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Raijin: fictional 90s twin-turbo sports coupe in a blue and yellow livery.
Source: Meshy community model (CC0), post 01a24be8-a4c7-7777-a4a5-c39731aa74c4, task 01a2400e-fa05-76af-9a3e-666a7a8a4d00, author Colton Vance. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/g2_26). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/raijin/raijin.glb"
IMAGE = "raijin_paint"
BODY = "RaijinBody"
PAINT_MAT, TRIM_MAT = "Paint Raijin", "Trim Raijin"
RIM = ("Rim Bronze", (0.55, 0.42, 0.2), 0.9, 0.3)
SPOKES, CALIPER = 10, ("Caliper Red", (0.75, 0.05, 0.04))
HEIGHT = 1.36

LENGTH = 4.55
WIDTH_SCALE = 1.19              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.346, 1.266
WHEEL_R = 0.333
WHEEL_W = 0.24
WHEEL_X = {AXLE_F: 0.907, AXLE_R: 0.907}
CUT_R = 0.36
CUT_X = (0.69, 1.15)

HEAD = {"y_max": -1.82, "z": (0.41, 0.95), "ax": (0.35, 1.15)}
TAIL = {"y_min": 1.82, "z": (0.41, 1.06), "ax": (0.25, 1.15)}
GLASS = {"z_min": 0.84, "y": (-1.0, 1.47), "ax_max": 0.95, "max_up": 0.97}

# Lamp boxes (car space, front -Y): clear headlight + amber indicator strips and the round quad tail lamps.
HEAD_BOXES = [(-1.0, -0.38, -2.35, -1.8, 0.66, 0.76), (0.38, 1.0, -2.35, -1.8, 0.66, 0.76)]
HEAD_PRED = lambda col, sat, mx: (mx > 0.45)  # noqa: E731
TAIL_BOXES = [(-1.0, -0.5, 1.8, 2.35, 0.74, 0.88), (0.5, 1.0, 1.8, 2.35, 0.74, 0.88)]
TAIL_PRED = lambda col, sat, mx: (col[:, 0] > 0.3) & (col[:, 0] > col[:, 2] * 1.6)  # noqa: E731

REGIONS = [   # boxes: (a0, a1, z0, z1), a = x on the front/rear faces, y on the sides
    {"name": "tail_centre_badge", "face": "+y", "box": (-0.12, 0.12, 0.76, 0.86), "mode": "all"},
]
DECAL = None


def is_paint(col, sat, mx):
    # The whole blue livery, light and navy (the old cosine-to-one-blue test caught 14 % of it and left
    # the rest as baked trim, so custom paint missed most of the body). The yellow stripe stays trim
    # (it takes light-trim paint).
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (b > 0.12) & (b > r * 1.5) & (b >= g * 1.05)


def is_head(col, sat, mx):
    return (mx > 0.6) & (sat < 0.12) & ~is_paint(col, sat, mx)


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0) & ~is_paint(col, sat, mx)

# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Brawn SR: fictional modern muscle coupe, mint green with a black bonnet stripe.
Source: Meshy community model (CC0), post 01a24d92-3554-7287-badf-5d8e9f6b660a, task 01a243fe-f5ac-73c7-b9d4-c00cea661e11, author hyperotter914. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/g2_12). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/brawn/brawn.glb"
IMAGE = "brawn_paint"
BODY = "BrawnBody"
PAINT_MAT, TRIM_MAT = "Paint Brawn", "Trim Brawn"
RIM = ("Rim Black", (0.03, 0.03, 0.033), 0.6, 0.3)
SPOKES, CALIPER = 5, ("Caliper Red", (0.75, 0.05, 0.04))
HEIGHT = 1.51

LENGTH = 4.95
WIDTH_SCALE = 1.03              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.539, 1.358
WHEEL_R = 0.395
WHEEL_W = 0.28
WHEEL_X = {AXLE_F: 0.895, AXLE_R: 0.895}
CUT_R = 0.42
CUT_X = (0.68, 1.12)

HEAD = {"y_max": -1.75, "z": (0.5, 0.85), "ax": (0.4, 1.1)}
TAIL = {"y_min": 1.95, "z": (0.5, 1.0), "ax": (0.2, 1.1)}
GLASS = {"z_min": 0.95, "y": (-0.9, 1.4), "ax_max": 0.95, "max_up": 0.97}

# Lamp boxes (car space, front -Y): quad round headlights and quad round tail lamps.
HEAD_BOXES = [(-0.9, -0.45, -2.5, -2.0, 0.78, 0.94), (0.45, 0.9, -2.5, -2.0, 0.78, 0.94)]
HEAD_PRED = lambda col, sat, mx: ~is_paint(col, sat, mx) & (mx > 0.3)  # noqa: E731
TAIL_BOXES = [(-0.9, -0.45, 2.0, 2.5, 0.9, 1.06), (0.45, 0.9, 2.0, 2.5, 0.9, 1.06)]
TAIL_PRED = lambda col, sat, mx: ~is_paint(col, sat, mx) & (mx > 0.3)  # noqa: E731

REGIONS = [   # boxes: (a0, a1, z0, z1), a = x on the front/rear faces, y on the sides
    {"name": "grille_badge", "face": "-y", "box": (0.08, 0.5, 0.8, 0.95), "mode": "all"},
    {"name": "tail_badge", "face": "+y", "box": (-0.52, 0.02, 0.9, 1.06), "mode": "all"},
    {"name": "left_fender_badge", "face": "-x", "box": (-1.0, -0.72, 0.64, 0.82), "mode": "all"},
    {"name": "right_fender_badge", "face": "+x", "box": (-1.0, -0.72, 0.64, 0.82), "mode": "all"},
]
DECAL = None


def is_paint(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (mx > 0.4) & (g >= r) & (g > b * 1.02)


def is_head(col, sat, mx):
    return (mx > 0.6) & (sat < 0.08)


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0)

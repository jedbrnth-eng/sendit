# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""ORRIN GT: long-nosed grand tourer in gunmetal. Fast and planted.
Source: Meshy community model (CC0), post 01a22061-692d-73fb-bb5c-b6415009029e, task 01a2201b-519c-7376-ad72-0fdddddf4ac6, author hollow.nimbus778. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/g2_64). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/orrin/orrin.glb"
IMAGE = "orrin_paint"
BODY = "OrrinBody"
PAINT_MAT, TRIM_MAT = "Paint Orrin", "Trim Orrin"
RIM = ("Rim Black", (0.03, 0.03, 0.033), 0.6, 0.3)
SPOKES, CALIPER = 10, ("Caliper Red", (0.75, 0.05, 0.04))
HEIGHT = 1.21

LENGTH = 4.70
WIDTH_SCALE = 1.18              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.392, 1.310
WHEEL_R = 0.377
WHEEL_W = 0.32
WHEEL_X = {AXLE_F: 0.939, AXLE_R: 0.939}
CUT_R = 0.41
CUT_X = (0.67, 1.22)

HEAD = {"y_max": -1.90, "z": (0.36, 0.85), "ax": (0.35, 1.15)}
TAIL = {"y_min": 1.90, "z": (0.36, 0.94), "ax": (0.25, 1.15)}
GLASS = {"z_min": 0.75, "y": (-1.0, 1.55), "ax_max": 0.95, "max_up": 0.97}

# Lamp boxes (car space, front -Y): swept headlights with LED blades, full-width red tail bar.
HEAD_BOXES = [(-1.05, -0.64, -2.5, -1.9, 0.45, 0.78), (0.64, 1.05, -2.5, -1.9, 0.45, 0.78)]
HEAD_PRED = lambda col, sat, mx: ~is_paint(col, sat, mx) & (mx > 0.45)  # noqa: E731
TAIL_BOXES = [(-0.97, -0.05, 1.9, 2.5, 0.62, 0.8), (0.05, 0.97, 1.9, 2.5, 0.62, 0.8)]
TAIL_PRED = lambda col, sat, mx: (col[:, 0] > 0.3) & (col[:, 0] > col[:, 1] * 1.8)  # noqa: E731

REGIONS = [   # boxes: (a0, a1, z0, z1), a = x on the front/rear faces, y on the sides (pixel-picked)
    {"name": "nose_badge", "face": "-y", "box": (-0.14, 0.14, 0.53, 0.63), "mode": "all"},
]
DECAL = None


def is_paint(col, sat, mx):
    return (mx > 0.102) & (mx < 0.464) & (sat < 0.18)


def is_head(col, sat, mx):
    return (mx > 0.6) & (sat < 0.12) & ~is_paint(col, sat, mx)


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0) & ~is_paint(col, sat, mx)

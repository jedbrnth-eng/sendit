# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Solano GT: fictional front-engine grand tourer, silver.
Source: Meshy community model (CC0), post 01a232fb-2834-7409-90b3-164a38920fce, task 01a22f77-c243-7189-9dcf-b365fec190e7, author Rhys Poe. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/g2_45). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/solano/solano.glb"
IMAGE = "solano_paint"
BODY = "SolanoBody"
PAINT_MAT, TRIM_MAT = "Paint Solano", "Trim Solano"
RIM = ("Rim Black", (0.03, 0.03, 0.033), 0.6, 0.3)
SPOKES, CALIPER = 10, ("Caliper Red", (0.75, 0.05, 0.04))
HEIGHT = 1.33

LENGTH = 4.65
WIDTH_SCALE = 1.08              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.389, 1.415
WHEEL_R = 0.370
WHEEL_W = 0.28
WHEEL_X = {AXLE_F: 0.916, AXLE_R: 0.916}
CUT_R = 0.40
CUT_X = (0.68, 1.18)

HEAD = {"y_max": -1.88, "z": (0.40, 0.93), "ax": (0.35, 1.15)}
TAIL = {"y_min": 1.88, "z": (0.40, 1.04), "ax": (0.25, 1.15)}
GLASS = {"z_min": 0.83, "y": (-1.0, 1.53), "ax_max": 0.95, "max_up": 0.97}

# Lamp boxes (car space, front -Y): slim LED headlight blades and the full-width red tail bar.
HEAD_BOXES = [(-1.0, -0.5, -2.4, -1.8, 0.64, 0.79), (0.5, 1.0, -2.4, -1.8, 0.64, 0.79)]
HEAD_PRED = lambda col, sat, mx: ~is_paint(col, sat, mx)  # noqa: E731

REGIONS = [   # boxes: (a0, a1, z0, z1), a = x on the front/rear faces, y on the sides
    {"name": "tail_badge", "face": "+y", "box": (-0.08, 0.08, 0.8, 0.93), "mode": "all"},
    {"name": "deck_lip_script", "face": "+y", "box": (-0.80, 0.93, 0.87, 1.11), "mode": "all"},
    {"name": "left_fender_shield", "face": "-x", "box": (-0.99, -0.77, 0.55, 0.78), "mode": "all"},
    {"name": "right_fender_shield", "face": "+x", "box": (-1.0, -0.78, 0.55, 0.78), "mode": "all"},
]
DECAL = None


def is_paint(col, sat, mx):
    return (mx > 0.45) & (sat < 0.15)


def is_head(col, sat, mx):
    return (mx > 0.6) & (sat < 0.12) & ~is_paint(col, sat, mx)


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0) & ~is_paint(col, sat, mx)

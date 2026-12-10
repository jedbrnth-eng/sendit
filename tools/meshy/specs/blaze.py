# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Blaze SS: fictional widebody muscle coupe on a tall wing, orange.
Source: Meshy community model (CC0), post 01a2317c-3ef5-7283-87b9-b1428675810d, task 01a2267d-61ed-7372-977f-3c0241fcf55e, author hollowthicket227. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/g2_49). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/blaze/blaze.glb"
IMAGE = "blaze_paint"
BODY = "BlazeBody"
PAINT_MAT, TRIM_MAT = "Paint Blaze", "Trim Blaze"
RIM = ("Rim Black", (0.03, 0.03, 0.033), 0.6, 0.3)
SPOKES, CALIPER = 10, ("Caliper Red", (0.75, 0.05, 0.04))
HEIGHT = 1.43

LENGTH = 4.85
WIDTH_SCALE = 1.10              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.450, 1.309
WHEEL_R = 0.404
WHEEL_W = 0.32
WHEEL_X = {AXLE_F: 0.885, AXLE_R: 0.885}
CUT_R = 0.43
CUT_X = (0.62, 1.17)

HEAD = {"y_max": -1.97, "z": (0.43, 1.00), "ax": (0.35, 1.15)}
TAIL = {"y_min": 1.97, "z": (0.43, 1.12), "ax": (0.25, 1.15)}
GLASS = {"z_min": 0.89, "y": (-1.0, 1.62), "ax_max": 0.95, "max_up": 0.97}

# Lamp boxes (car space, front -Y): projector headlights and quad round tail lamps.
HEAD_BOXES = [(-1.0, -0.46, -2.5, -1.9, 0.6, 0.78), (0.46, 1.0, -2.5, -1.9, 0.6, 0.78)]
HEAD_PRED = lambda col, sat, mx: ~is_paint(col, sat, mx) & (mx > 0.25)  # noqa: E731
TAIL_BOXES = [(-0.98, -0.48, 1.9, 2.5, 0.72, 0.9), (0.48, 0.98, 1.9, 2.5, 0.72, 0.9)]
TAIL_PRED = lambda col, sat, mx: ~is_paint(col, sat, mx) & (mx > 0.25)  # noqa: E731

REGIONS = [   # boxes: (a0, a1, z0, z1), a = x on the front/rear faces, y on the sides
    {"name": "nose_badge", "face": "-y", "box": (-0.14, 0.05, 0.62, 0.76), "mode": "all"},
    {"name": "front_plate", "face": "-y", "box": (-0.3, 0.15, 0.4, 0.57), "mode": "all"},
    {"name": "tail_badge", "face": "+y", "box": (-0.08, 0.1, 0.62, 0.74), "mode": "all"},
    {"name": "rear_plate", "face": "+y", "box": (-0.35, 0.36, 0.47, 0.75), "mode": "all"},
]
DECAL = None


def is_paint(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.4) & (r > b * 2.0) & (g > b * 1.2)


def is_head(col, sat, mx):
    return (mx > 0.6) & (sat < 0.12) & ~is_paint(col, sat, mx)


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0) & ~is_paint(col, sat, mx)

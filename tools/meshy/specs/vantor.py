# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Vantor GT: fictional modern 2+2 sports coupe, liquid silver.
Source: Meshy community model (CC0), post 01a24c2b-60ba-7531-b2e6-7783fc3507d3, task 01a24046-55cd-7626-b73a-3663f4b9390f, author JadePylon48. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/g2_18). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/vantor/vantor.glb"
IMAGE = "vantor_paint"
BODY = "VantorBody"
PAINT_MAT, TRIM_MAT = "Paint Vantor", "Trim Vantor"
RIM = ("Rim Silver", (0.62, 0.63, 0.66), 0.95, 0.22)
SPOKES, CALIPER = 10, ("Caliper Red", (0.75, 0.05, 0.04))
HEIGHT = 1.37

LENGTH = 4.75
WIDTH_SCALE = 1.07              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.427, 1.316
WHEEL_R = 0.400
WHEEL_W = 0.26
WHEEL_X = {AXLE_F: 0.908, AXLE_R: 0.908}
CUT_R = 0.42
CUT_X = (0.70, 1.12)

HEAD = {"y_max": -1.75, "z": (0.5, 0.85), "ax": (0.4, 1.1)}
TAIL = {"y_min": 1.95, "z": (0.5, 1.0), "ax": (0.2, 1.1)}
GLASS = {"z_min": 0.85, "y": (-1.0, 1.3), "ax_max": 0.95, "max_up": 0.97}

# Lamp boxes (car space, front -Y): slim headlights; the tail light bar is found by colour.
HEAD_BOXES = [(-1.0, -0.5, -2.4, -1.85, 0.62, 0.75), (0.5, 1.0, -2.4, -1.85, 0.62, 0.75)]
HEAD_PRED = lambda col, sat, mx: (mx > 0.25) & (sat < 0.3)  # noqa: E731

REGIONS = [   # boxes: (a0, a1, z0, z1), a = x on the front/rear faces, y on the sides
    {"name": "nose_badge", "face": "-y", "box": (-0.09, 0.09, 0.59, 0.73), "mode": "all"},
    {"name": "bonnet_badge", "face": "-y", "box": (-0.06, 0.06, 0.77, 0.87), "mode": "all"},
]
DECAL = None


def is_paint(col, sat, mx):
    return (mx > 0.12) & (sat < 0.12)


def is_head(col, sat, mx):
    return (mx > 0.6) & (sat < 0.08)


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0)

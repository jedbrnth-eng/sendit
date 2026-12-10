# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Argent 55: fictional 1950s grand touring coupe, ivory.
Source: Meshy community model (CC0), post 01a230a1-abbb-7072-834c-1bbd9f4d744c, task 01a225c6-39e0-7648-9001-854dfba3cb2b, author umber.moss469. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/g2_53). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/argent/argent.glb"
IMAGE = "argent_paint"
BODY = "ArgentBody"
PAINT_MAT, TRIM_MAT = "Paint Argent", "Trim Argent"
RIM = ("Rim Silver", (0.62, 0.63, 0.66), 0.95, 0.22)
SPOKES, CALIPER = 10, ("Caliper Red", (0.75, 0.05, 0.04))
HEIGHT = 1.42

LENGTH = 4.50
WIDTH_SCALE = 1.33              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.444, 1.148
WHEEL_R = 0.350
WHEEL_W = 0.22
WHEEL_X = {AXLE_F: 0.946, AXLE_R: 0.946}
CUT_R = 0.38
CUT_X = (0.74, 1.18)

HEAD = {"y_max": -1.80, "z": (0.42, 0.99), "ax": (0.35, 1.15)}
TAIL = {"y_min": 1.80, "z": (0.42, 1.10), "ax": (0.25, 1.15)}
GLASS = {"z_min": 0.88, "y": (-1.0, 1.45), "ax_max": 0.95, "max_up": 0.97}

# Lamp boxes (car space, front -Y): round chrome-ringed headlights and small round red tail lamps.
HEAD_BOXES = [(-1.05, -0.72, -2.4, -1.8, 0.64, 0.92), (0.72, 1.05, -2.4, -1.8, 0.64, 0.92)]
HEAD_PRED = None
TAIL_BOXES = [(-0.92, -0.68, 1.75, 2.4, 0.6, 0.78), (0.68, 0.92, 1.75, 2.4, 0.6, 0.78)]
TAIL_PRED = lambda col, sat, mx: (col[:, 0] > 0.35) & (col[:, 0] > col[:, 1] * 1.8)  # noqa: E731  red lens only

REGIONS = [   # boxes: (a0, a1, z0, z1), a = x on the front/rear faces, y on the sides
    {"name": "front_plate", "face": "-y", "box": (-0.34, 0.34, 0.36, 0.48), "mode": "all"},
    {"name": "bonnet_badge", "face": "-y", "box": (-0.08, 0.08, 0.95, 1.05), "mode": "all"},
    {"name": "boot_badge", "face": "+y", "box": (-0.12, 0.12, 0.68, 0.78), "mode": "all"},
]
DECAL = None


def is_paint(col, sat, mx):
    return (mx > 0.322) & (mx < 1.010) & (sat < 0.18)


def is_head(col, sat, mx):
    return (mx > 0.6) & (sat < 0.12) & ~is_paint(col, sat, mx)


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0) & ~is_paint(col, sat, mx)

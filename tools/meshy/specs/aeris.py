# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Aeris GT: fictional long-nose grand tourer concept, pearl white.
Source: Meshy community model (CC0), post 01a24fd0-f249-70e7-982b-323a03d5b5de, task 01a244e6-b1c3-776c-ac9f-a95cb4b0dbf2, author UmberFern. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/g2_8). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/aeris/aeris.glb"
IMAGE = "aeris_paint"
BODY = "AerisBody"
PAINT_MAT, TRIM_MAT = "Paint Aeris", "Trim Aeris"
RIM = ("Rim Black", (0.03, 0.03, 0.033), 0.6, 0.3)
SPOKES, CALIPER = 10, ("Caliper Blue", (0.1, 0.3, 0.8))
HEIGHT = 1.23

LENGTH = 4.70
WIDTH_SCALE = 1.17              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.365, 1.487
WHEEL_R = 0.380
WHEEL_W = 0.31
WHEEL_X = {AXLE_F: 0.995, AXLE_R: 0.995}
CUT_R = 0.41
CUT_X = (0.78, 1.25)

HEAD = {"y_max": -1.75, "z": (0.5, 0.85), "ax": (0.4, 1.1)}
TAIL = {"y_min": 1.95, "z": (0.5, 1.0), "ax": (0.2, 1.1)}
GLASS = {"z_min": 0.8, "y": (-1.0, 1.4), "ax_max": 0.95, "max_up": 0.97}

# Lamp boxes (car space, front -Y): slim headlight blades and dark tail bars set into the white paint.
HEAD_BOXES = [(-1.05, -0.62, -2.4, -1.8, 0.51, 0.59), (0.62, 1.05, -2.4, -1.8, 0.51, 0.59)]
HEAD_PRED = None   # the blades are thin white-on-white lines: light the whole slim band
TAIL_BOXES = [(-0.92, -0.26, 1.8, 2.4, 0.7, 0.84), (0.26, 0.92, 1.8, 2.4, 0.7, 0.84)]
TAIL_PRED = lambda col, sat, mx: ~is_paint(col, sat, mx)  # noqa: E731

REGIONS = [   # boxes: (a0, a1, z0, z1), a = x on the front/rear faces, y on the sides
    {"name": "tail_badge", "face": "+y", "box": (-0.09, 0.09, 0.73, 0.86), "mode": "all"},
]
DECAL = None


def is_paint(col, sat, mx):
    return (mx > 0.55) & (sat < 0.15)


def is_head(col, sat, mx):
    return (mx > 0.6) & (sat < 0.08)


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0)

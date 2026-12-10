# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Soren GT: fictional five-door fastback grand tourer, signal red.
Source: Meshy community model (CC0), post 01a1f6ef-a3b1-734a-9ffe-a278d30e4636, task 25dd1fd3-dbf6-4d53-8620-14b2320ab82e, author cristofer.montaluisa. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/hero_135). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/soren/soren.glb"
IMAGE = "soren_paint"
BODY = "SorenBody"
PAINT_MAT, TRIM_MAT = "Paint Soren", "Trim Soren"
RIM = ("Rim Silver", (0.62, 0.63, 0.66), 0.95, 0.22)
SPOKES, CALIPER = 10, ("Caliper Red", (0.75, 0.05, 0.04))
HEIGHT = 1.48

LENGTH = 4.85
WIDTH_SCALE = 1.10              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.550, 1.350
WHEEL_R = 0.355
WHEEL_W = 0.26
WHEEL_X = {AXLE_F: 0.885, AXLE_R: 0.885}
CUT_R = 0.38
CUT_X = (0.68, 1.12)

HEAD = {"y_max": -1.75, "z": (0.5, 0.85), "ax": (0.4, 1.1)}
TAIL = {"y_min": 1.95, "z": (0.5, 1.0), "ax": (0.2, 1.1)}
GLASS = {"z_min": 0.85, "y": (-1.0, 1.6), "ax_max": 0.95, "max_up": 0.97}

# Lamp boxes (car space, front -Y): slim grey-white headlights; the tail lamps are a thin smoked strip
# across the tail, taken as the non-paint faces inside each box.
HEAD_BOXES = [(-1.0, -0.5, -2.45, -1.9, 0.76, 0.94), (0.5, 1.0, -2.45, -1.9, 0.76, 0.94)]
HEAD_PRED = lambda col, sat, mx: (mx > 0.35) & (sat < 0.4)  # noqa: E731
TAIL_BOXES = [(-1.08, -0.32, 1.9, 2.45, 0.97, 1.08), (0.32, 1.08, 1.9, 2.45, 0.97, 1.08)]
TAIL_PRED = None

REGIONS = [   # boxes: (a0, a1, z0, z1), a = x on the front/rear faces, y on the sides
    {"name": "nose_emblem", "face": "-y", "box": (-0.11, 0.11, 0.77, 0.89), "mode": "all"},
    {"name": "front_plate", "face": "-y", "box": (-0.35, 0.33, 0.47, 0.63), "mode": "all"},
    {"name": "tail_emblem", "face": "+y", "box": (-0.13, 0.13, 0.96, 1.09), "mode": "all"},
    {"name": "tail_wordmark", "face": "+y", "box": (-0.36, 0.36, 0.43, 0.55), "mode": "all"},
]
DECAL = None


def is_paint(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.15) & (r > g * 1.8) & (r > b * 1.8)

def is_head(col, sat, mx):
    return (mx > 0.6) & (sat < 0.08)


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0)

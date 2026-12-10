# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Korra R4: fictional widebody rally-bred hot hatch with a tall wing, candy red.
Source: Meshy community model (CC0), post 019dcb90-5106-782a-82fe-e127cafd1adc, task 019dcb8d-6144-76d9-88a6-dda1f10a3c36, author Zerone. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/hero_890). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/korra/korra.glb"
IMAGE = "korra_paint"
BODY = "KorraBody"
PAINT_MAT, TRIM_MAT = "Paint Korra", "Trim Korra"
RIM = ("Rim Bronze", (0.55, 0.42, 0.2), 0.9, 0.3)
SPOKES, CALIPER = 6, ("Caliper Red", (0.75, 0.05, 0.04))
HEIGHT = 1.69

LENGTH = 4.10
WIDTH_SCALE = 1.12              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.045, 1.262
WHEEL_R = 0.455
WHEEL_W = 0.28
WHEEL_X = {AXLE_F: 1.0, AXLE_R: 1.0}
CUT_R = 0.48
CUT_X = (0.75, 1.24)

HEAD = {"y_max": -1.75, "z": (0.5, 0.85), "ax": (0.4, 1.1)}
TAIL = {"y_min": 1.95, "z": (0.5, 1.0), "ax": (0.2, 1.1)}
GLASS = {"z_min": 0.95, "y": (-1.0, 1.4), "ax_max": 0.95, "max_up": 0.97}

# Lamp boxes (car space, front -Y): white headlight lenses; the tail lenses are dark red bars in red
# paint, so the whole bar inside its box.
HEAD_BOXES = [(-0.92, -0.48, -2.1, -1.6, 0.84, 1.05), (0.48, 0.92, -2.1, -1.6, 0.84, 1.05)]
HEAD_PRED = lambda col, sat, mx: (mx > 0.45) & (sat < 0.35)  # noqa: E731
TAIL_BOXES = [(-0.95, -0.52, 1.6, 2.1, 1.07, 1.26), (0.52, 0.95, 1.6, 2.1, 1.07, 1.26)]
TAIL_PRED = None

REGIONS = [   # boxes: (a0, a1, z0, z1), a = x on the front/rear faces, y on the sides
    {"name": "nose_emblem", "face": "-y", "box": (-0.1, 0.1, 0.83, 0.99), "mode": "all"},
    {"name": "tail_emblem", "face": "+y", "box": (-0.09, 0.09, 1.05, 1.19), "mode": "all"},
]
DECAL = None


def is_paint(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.2) & (r > g * 3.0) & (r > b * 3.0)

def is_head(col, sat, mx):
    return (mx > 0.6) & (sat < 0.08)


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0)

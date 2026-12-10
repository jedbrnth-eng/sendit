# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Okari GT: fictional long-nose fastback coupe, pale jade with gold wheels.
Source: Meshy community model (CC0), post 01a23073-e5cb-7374-8760-65d82161f130, task 01a22570-eb4a-7362-b424-634edfdafdfc, author vividmarten. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/hero_92). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/okari/okari.glb"
IMAGE = "okari_paint"
BODY = "OkariBody"
PAINT_MAT, TRIM_MAT = "Paint Okari", "Trim Okari"
RIM = ("Rim Gold", (0.72, 0.6, 0.25), 0.9, 0.3)
SPOKES, CALIPER = 6, ("Caliper Dark", (0.12, 0.12, 0.13))
HEIGHT = 1.33

LENGTH = 4.6
WIDTH_SCALE = 1.18              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.24, 1.25
WHEEL_R = 0.34
WHEEL_W = 0.27
WHEEL_X = {AXLE_F: 0.880, AXLE_R: 0.880}
CUT_R = 0.37
CUT_X = (0.62, 1.18)

HEAD = {"y_max": -1.85, "z": (0.5, 0.85), "ax": (0.4, 1.1)}
TAIL = {"y_min": 1.95, "z": (0.5, 1.0), "ax": (0.2, 1.1)}
GLASS = {"z_min": 0.85, "y": (-1.0, 1.45), "ax_max": 0.95, "max_up": 0.97}   # the fastback rear window runs to y 1.7

REGIONS = []
DECAL = None


def is_paint(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (g > 0.35) & (g >= r) & (g > b * 1.1) & (sat > 0.12)


def is_head(col, sat, mx):
    return (mx > 0.6) & (sat < 0.08)     # white lamp glass only: the pale jade paint is low-saturation too


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0)

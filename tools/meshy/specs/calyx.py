# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Calyx GT: fictional mid-engine concept coupe with a swept ducktail, pale sage paint.
Source: Meshy community model (CC0), post 01a23449-5590-7197-9963-f64822eb6ba0, task 01a230c6-749a-73c3-91da-9a6db350c331, author holominnow823. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/hero_83). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/calyx/calyx.glb"
IMAGE = "calyx_paint"
BODY = "CalyxBody"
PAINT_MAT, TRIM_MAT = "Paint Calyx", "Trim Calyx"
RIM = ("Rim Silver", (0.62, 0.63, 0.66), 0.95, 0.22)
SPOKES, CALIPER = 10, ("Caliper Red", (0.75, 0.05, 0.04))
HEIGHT = 1.39

LENGTH = 4.7
WIDTH_SCALE = 1.17              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.28, 1.255
WHEEL_R = 0.35
WHEEL_W = 0.29
WHEEL_X = {AXLE_F: 0.905, AXLE_R: 0.915}
CUT_R = 0.38
CUT_X = (0.68, 1.12)

HEAD = {"y_max": -1.75, "z": (0.5, 0.85), "ax": (0.4, 1.1)}
TAIL = {"y_min": 1.95, "z": (0.5, 1.0), "ax": (0.2, 1.1)}
GLASS = {"z_min": 0.85, "y": (-1.0, 1.2), "ax_max": 0.95, "max_up": 0.97}

# The slim headlights are dark grey lenses in the pale paint: take the non-paint faces in each box.
# The tail has no lamps in the texture (a plain panel), so CarModel lays its slim strips on the body.
HEAD_BOXES = [(-1.0, -0.42, -2.35, -1.7, 0.55, 0.8), (0.42, 1.0, -2.35, -1.7, 0.55, 0.8)]
HEAD_PRED = lambda col, sat, mx: ~is_paint(col, sat, mx) & (mx > 0.12)  # noqa: E731

REGIONS = []
DECAL = None


def is_paint(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (g > 0.3) & (g >= r * 0.98) & (g > b * 1.2)


def is_head(col, sat, mx):
    return (mx > 0.6) & (sat < 0.08)


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0)

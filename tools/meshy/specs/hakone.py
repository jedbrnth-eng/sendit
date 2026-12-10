# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""HAKONE GT: early-seventies four-seat coupe in black. Raw, light and loud.
Source: Meshy community model (CC0), post 01a1fac4-45a5-76f6-8f9f-f886016294cc, task 01a1e26f-a2c1-77f4-a1bf-22361875b7ec, author crimson.lynx814. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/g2_111). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/hakone/hakone.glb"
IMAGE = "hakone_paint"
BODY = "HakoneBody"
PAINT_MAT, TRIM_MAT = "Paint Hakone", "Trim Hakone"
RIM = ("Rim Silver", (0.62, 0.63, 0.66), 0.95, 0.22)
SPOKES, CALIPER = 10, ("Caliper Red", (0.75, 0.05, 0.04))
HEIGHT = 1.30

LENGTH = 4.40
WIDTH_SCALE = 1.36              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.382, 1.159
WHEEL_R = 0.294
WHEEL_W = 0.32
WHEEL_X = {AXLE_F: 0.960, AXLE_R: 0.960}
CUT_R = 0.32
CUT_X = (0.68, 1.24)

HEAD = {"y_max": -1.75, "z": (0.39, 0.91), "ax": (0.35, 1.15)}
TAIL = {"y_min": 1.75, "z": (0.39, 1.01), "ax": (0.25, 1.15)}
GLASS = {"z_min": 0.81, "y": (-1.0, 1.40), "ax_max": 0.95, "max_up": 0.97}

# Lamp boxes (car space, front -Y): round twin headlights, slim amber/red tail lamps.
HEAD_BOXES = [(-1.0, -0.59, -2.5, -1.75, 0.44, 0.74), (0.59, 1.01, -2.5, -1.75, 0.44, 0.74)]
HEAD_PRED = lambda col, sat, mx: (mx > 0.5) & (sat < 0.25)  # noqa: E731
TAIL_BOXES = [(-0.99, -0.6, 1.75, 2.5, 0.57, 0.77), (0.6, 0.99, 1.75, 2.5, 0.57, 0.77)]
TAIL_PRED = None

REGIONS = [   # boxes: (a0, a1, z0, z1), a = x on the front/rear faces, y on the sides (pixel-picked)
    {"name": "grille_badge", "face": "-y", "box": (-0.11, 0.11, 0.43, 0.65), "mode": "all"},
    {"name": "bumper_text_left", "face": "-y", "box": (-0.96, -0.6, 0.3, 0.46), "mode": "all"},
    {"name": "bumper_text_right", "face": "-y", "box": (0.6, 0.97, 0.3, 0.46), "mode": "all"},
    {"name": "left_fender_badge", "face": "-x", "box": (-0.96, -0.67, 0.41, 0.55), "mode": "all"},
    {"name": "right_fender_badge", "face": "+x", "box": (-0.96, -0.67, 0.41, 0.55), "mode": "all"},
    {"name": "left_quarter_badge", "face": "-x", "box": (1.89, 2.1, 0.6, 0.73), "mode": "all"},
    {"name": "right_quarter_badge", "face": "+x", "box": (1.89, 2.1, 0.6, 0.73), "mode": "all"},
]
DECAL = None


DARK_PAINT = True   # near-black paint (texels ~0.03): keep it repaintable
LIFT_KEEP_PCT = 90   # let the top 10 % of baked highlights clip so custom paint reads (factory checked by eye)


def is_paint(col, sat, mx):
    return (mx > 0.012) & (mx < 0.30) & (sat < 0.22)


def is_head(col, sat, mx):
    return (mx > 0.6) & (sat < 0.12) & ~is_paint(col, sat, mx)


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0) & ~is_paint(col, sat, mx)

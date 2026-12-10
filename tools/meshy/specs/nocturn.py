# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Nocturn: fictional late-60s muscle coupe, gloss black.
Source: Meshy community model (CC0), post 01a23086-338c-71a3-af53-c3a2330d9a83, task 01a22549-c5f6-7480-aa71-219a3da84773, author Silas Gale. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/g2_54). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/nocturn/nocturn.glb"
IMAGE = "nocturn_paint"
BODY = "NocturnBody"
PAINT_MAT, TRIM_MAT = "Paint Nocturn", "Trim Nocturn"
RIM = ("Rim Silver", (0.62, 0.63, 0.66), 0.95, 0.22)
SPOKES, CALIPER = 10, ("Caliper Red", (0.75, 0.05, 0.04))
HEIGHT = 1.36

LENGTH = 5.20
WIDTH_SCALE = 1.10              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.536, 1.385
WHEEL_R = 0.410
WHEEL_W = 0.24
WHEEL_X = {AXLE_F: 0.931, AXLE_R: 0.931}
CUT_R = 0.44
CUT_X = (0.71, 1.17)

HEAD = {"y_max": -2.15, "z": (0.41, 0.95), "ax": (0.35, 1.15)}
TAIL = {"y_min": 2.15, "z": (0.41, 1.06), "ax": (0.25, 1.15)}
GLASS = {"z_min": 0.84, "y": (-1.0, 1.80), "ax_max": 0.95, "max_up": 0.97}

# Lamp boxes (car space, front -Y): hidden headlights behind the full-width grille (taken as the light
# grille faces at the outer ends) and the long red tail light pair.
HEAD_BOXES = [(-1.0, -0.55, -2.7, -2.1, 0.62, 0.78), (0.55, 1.0, -2.7, -2.1, 0.62, 0.78)]
HEAD_PRED = lambda col, sat, mx: (mx > 0.3) & (sat < 0.3)  # noqa: E731
TAIL_BOXES = [(-0.98, -0.32, 2.1, 2.7, 0.68, 0.8), (0.32, 0.98, 2.1, 2.7, 0.68, 0.8)]
TAIL_PRED = None

REGIONS = [   # boxes: (a0, a1, z0, z1), a = x on the front/rear faces, y on the sides
    {"name": "grille_script", "face": "-y", "box": (0.38, 0.88, 0.62, 0.76), "mode": "all"},
    {"name": "tail_script", "face": "+y", "box": (-0.22, 0.22, 0.79, 0.88), "mode": "all"},
    {"name": "bumper_script_left", "face": "+y", "box": (0.6, 1.11, 0.44, 0.66), "mode": "all"},
    {"name": "bumper_script_right", "face": "+y", "box": (-1.08, -0.6, 0.44, 0.66), "mode": "all"},
    {"name": "tail_badge_left", "face": "+y", "box": (0.59, 0.85, 0.77, 0.92), "mode": "all"},
    {"name": "tail_badge_right", "face": "+y", "box": (-0.83, -0.58, 0.77, 0.92), "mode": "all"},
    {"name": "rear_plate", "face": "+y", "box": (-0.24, 0.2, 0.47, 0.62), "mode": "all"},
]
DECAL = None


DARK_PAINT = True   # near-black paint: keep it repaintable (see meshy_build PAINT_LIFT)
LIFT_KEEP_PCT = 90   # let the top 10 % of baked highlights clip so custom paint reads (factory checked by eye)


def is_paint(col, sat, mx):
    ref = np.array([0.070, 0.080, 0.090], np.float32)
    n = col / np.maximum(np.linalg.norm(col, axis=1, keepdims=True), 1e-4)
    return ((n @ (ref / np.linalg.norm(ref))) > 0.96) & (mx > 0.02) & (mx < 0.3)   # not the chrome


def is_head(col, sat, mx):
    return (mx > 0.6) & (sat < 0.12) & ~is_paint(col, sat, mx)


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0) & ~is_paint(col, sat, mx)

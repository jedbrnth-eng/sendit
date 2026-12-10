# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Tama RR: fictional widebody three-door street hatch with a swan-neck wing, sky blue.
Source: Meshy community model (CC0), post 01a23581-846d-7468-a7da-71b1cfffcc07, task 01a2355c-b16d-771a-ab68-760f05c18c70, author RustyFern. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/hero_1007). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/tama/tama.glb"
IMAGE = "tama_paint"
BODY = "TamaBody"
PAINT_MAT, TRIM_MAT = "Paint Tama", "Trim Tama"
RIM = ("Rim Silver", (0.62, 0.63, 0.66), 0.95, 0.22)
SPOKES, CALIPER = 6, ("Caliper Gold", (0.8, 0.62, 0.1))
HEIGHT = 1.60

LENGTH = 4.20
WIDTH_SCALE = 1.14              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.207, 1.348
WHEEL_R = 0.315
WHEEL_W = 0.30
WHEEL_X = {AXLE_F: 0.980, AXLE_R: 0.980}
CUT_R = 0.34
CUT_X = (0.78, 1.20)

HEAD = {"y_max": -1.75, "z": (0.5, 0.85), "ax": (0.4, 1.1)}
TAIL = {"y_min": 1.95, "z": (0.5, 1.0), "ax": (0.2, 1.1)}
GLASS = {"z_min": 0.9, "y": (-0.8, 1.7), "ax_max": 0.95, "max_up": 0.97}

# Lamp boxes (car space, front -Y): clear + amber headlight clusters and amber-red tail clusters,
# every non-paint face inside each box.
HEAD_BOXES = [(-0.92, -0.38, -2.15, -1.75, 0.55, 0.68), (0.38, 0.92, -2.15, -1.75, 0.55, 0.68)]
HEAD_PRED = lambda col, sat, mx: ~is_paint(col, sat, mx) & (mx > 0.25)  # noqa: E731
TAIL_BOXES = [(-0.94, -0.45, 1.75, 2.15, 0.64, 0.81), (0.45, 0.94, 1.75, 2.15, 0.64, 0.81)]
TAIL_PRED = lambda col, sat, mx: ~is_paint(col, sat, mx) & (mx > 0.25)  # noqa: E731

REGIONS = []
DECAL = None


def is_paint(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (b > 0.25) & (b > r * 1.8)

def is_head(col, sat, mx):
    return (mx > 0.6) & (sat < 0.08)


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0)

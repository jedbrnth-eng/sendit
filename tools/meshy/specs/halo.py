# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Halo S: fictional rear-engine sports coupe, white with black trim.
Source: Meshy community model (CC0), post 01a20c8d-8d9f-752c-91fe-85f990d4a15f, task 01a1ed26-be44-7092-af85-7d4afe462fda, author Wren Lowry. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/hero_112). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/halo/halo.glb"
IMAGE = "halo_paint"
BODY = "HaloBody"
PAINT_MAT, TRIM_MAT = "Paint Halo", "Trim Halo"
RIM = ("Rim Black", (0.03, 0.03, 0.033), 0.6, 0.3)
SPOKES, CALIPER = 10, ("Caliper Yellow", (0.95, 0.7, 0.05))
HEIGHT = 1.27

LENGTH = 4.5
WIDTH_SCALE = 1.14              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.24, 1.36
WHEEL_R = 0.35
WHEEL_W = 0.28
WHEEL_X = {AXLE_F: 0.895, AXLE_R: 0.895}
CUT_R = 0.38
CUT_X = (0.64, 1.24)

HEAD = {"y_max": -1.75, "z": (0.52, 0.74), "ax": (0.48, 0.86)}
TAIL = {"y_min": 1.95, "z": (0.55, 0.95), "ax": (0.2, 1.1)}
GLASS = {"z_min": 0.85, "y": (-0.9, 1.0), "ax_max": 0.95, "max_up": 0.97}

# Lamp boxes (car space, front -Y): the round headlights are dark lenses in white paint and the
# tail lights are dark ovals (no red in the texture), so take the non-white faces in each box.
HEAD_BOXES = [(-0.92, -0.45, -2.3, -1.6, 0.5, 0.8), (0.45, 0.92, -2.3, -1.6, 0.5, 0.8)]
HEAD_PRED = lambda col, sat, mx: ~is_paint(col, sat, mx)  # noqa: E731
TAIL_BOXES = [(-1.05, -0.5, 1.85, 2.3, 0.62, 0.92), (0.5, 1.05, 1.85, 2.3, 0.62, 0.92)]
TAIL_PRED = lambda col, sat, mx: mx < 0.45  # noqa: E731

REGIONS = [   # boxes: (a0, a1, z0, z1), a = x on the front/rear faces, y on the sides
    {"name": "nose_crest", "face": "-y", "box": (-0.1, 0.1, 0.5, 0.69), "mode": "all"},
    {"name": "front_plate", "face": "-y", "box": (-0.32, 0.32, 0.26, 0.42), "mode": "all"},
    {"name": "tail_crest", "face": "+y", "box": (-0.13, 0.13, 0.68, 0.95), "mode": "all", "min_dot": -0.1},
    {"name": "rear_plate_wordmark", "face": "+y", "box": (-0.3, 0.3, 0.38, 0.54), "mode": "all"},
]
DECAL = None


def is_paint(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (mx > 0.6) & (sat < 0.15)


def is_head(col, sat, mx):
    return (mx > 0.15) & (mx < 0.6) & (sat < 0.3)   # grey lamp glass, not the white paint around it


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0)

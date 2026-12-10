# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Zenko R3: fictional three-door hot hatch, racing green with a carbon bonnet and roof wing.
Source: Meshy community model (CC0), post 01a25f39-c0b8-74fd-9a39-c20d8f071a78, task cd50ff53-3944-475b-a070-0bc13bbe063d, author cari3d. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/hero_2). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/zenko/zenko.glb"
IMAGE = "zenko_paint"
BODY = "ZenkoBody"
PAINT_MAT, TRIM_MAT = "Paint Zenko", "Trim Zenko"
RIM = ("Rim Silver", (0.62, 0.63, 0.66), 0.95, 0.22)
SPOKES, CALIPER = 12, ("Caliper Gold", (0.8, 0.62, 0.1))
HEIGHT = 1.5

LENGTH = 4.2
WIDTH_SCALE = 1.18              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.2, 1.39
WHEEL_R = 0.37
WHEEL_W = 0.24
WHEEL_X = {AXLE_F: 0.930, AXLE_R: 0.930}
CUT_R = 0.4
CUT_X = (0.63, 1.22)

HEAD = {"y_max": -1.7, "z": (0.55, 0.95), "ax": (0.4, 1.1)}
TAIL = {"y_min": 1.8, "z": (0.7, 1.15), "ax": (0.4, 1.1)}
GLASS = {"z_min": 1.0, "y": (-0.9, 1.8), "ax_max": 1.0, "max_up": 0.97}

# Lamp boxes (car space, front -Y): the round projector headlights are grey/chrome rings, so the
# white-glass finder only caught 5 faces; take the grey (unsaturated, not black) faces in the box.
HEAD_BOXES = [(-0.95, -0.5, -2.2, -1.6, 0.68, 0.92), (0.5, 0.95, -2.2, -1.6, 0.68, 0.92)]
HEAD_PRED = lambda col, sat, mx: (sat < 0.22) & (mx > 0.22)  # noqa: E731

REGIONS = [   # boxes: (a0, a1, z0, z1), a = x on the front/rear faces, y on the sides
    {"name": "left_fender_badge", "face": "-x", "box": (-1.02, -0.66, 0.81, 1.0), "mode": "all"},
    {"name": "left_sill_badge", "face": "-x", "box": (0.82, 1.04, 0.22, 0.39), "mode": "all"},
    {"name": "right_fender_badge", "face": "+x", "box": (-1.02, -0.66, 0.81, 1.0), "mode": "all"},
    {"name": "right_sill_badge", "face": "+x", "box": (0.8, 1.02, 0.22, 0.39), "mode": "all"},
    {"name": "nose_badge", "face": "-y", "box": (-0.1, 0.1, 0.63, 0.84), "mode": "all"},
    {"name": "wing_script", "face": "+y", "box": (-0.14, 0.14, 1.53, 1.72), "mode": "all"},
    {"name": "tailgate_badge", "face": "+y", "box": (-0.1, 0.1, 1.0, 1.19), "mode": "all"},
    {"name": "tailgate_script", "face": "+y", "box": (-0.62, -0.3, 0.84, 0.99), "mode": "all"},
    {"name": "window_sticker", "face": "+y", "box": (-0.14, 0.14, 1.18, 1.37), "mode": "all"},
]
DECAL = None


def is_paint(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (g > 0.15) & (g > r * 1.4) & (sat > 0.3)


def is_head(col, sat, mx):
    return (mx > 0.45) & (sat < 0.3)


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0)

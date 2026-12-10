# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Rucker 70: fictional 1970s two-door muscle coupe, signal red.
Source: Meshy community model (CC0), post 01a25a9b-bea9-7233-8d93-661d1252310b, task 01a2455e-6481-723f-be83-01fd8b930d94, author Studio Fable. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/g2_0). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/rucker/rucker.glb"
IMAGE = "rucker_paint"
BODY = "RuckerBody"
PAINT_MAT, TRIM_MAT = "Paint Rucker", "Trim Rucker"
RIM = ("Rim Black", (0.03, 0.03, 0.033), 0.6, 0.3)
SPOKES, CALIPER = 5, ("Caliper Dark", (0.12, 0.12, 0.13))
HEIGHT = 1.44

LENGTH = 4.75
WIDTH_SCALE = 1.10              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.383, 1.270
WHEEL_R = 0.360
WHEEL_W = 0.27
WHEEL_X = {AXLE_F: 0.905, AXLE_R: 0.905}
CUT_R = 0.39
CUT_X = (0.70, 1.12)

HEAD = {"y_max": -1.75, "z": (0.5, 0.85), "ax": (0.4, 1.1)}
TAIL = {"y_min": 1.95, "z": (0.5, 1.0), "ax": (0.2, 1.1)}
GLASS = {"z_min": 0.9, "y": (-0.9, 1.3), "ax_max": 0.95, "max_up": 0.97}

# Lamp boxes (car space, front -Y): square white headlights; amber tail lenses (no red in the texture).
HEAD_BOXES = [(-0.95, -0.5, -2.45, -1.9, 0.64, 0.86), (0.5, 0.95, -2.45, -1.9, 0.64, 0.86)]
HEAD_PRED = lambda col, sat, mx: ~is_paint(col, sat, mx) & (mx > 0.3)  # noqa: E731
TAIL_BOXES = [(-0.92, -0.46, 1.9, 2.45, 0.66, 0.84), (0.46, 0.92, 1.9, 2.45, 0.66, 0.84)]
TAIL_PRED = lambda col, sat, mx: ~is_paint(col, sat, mx) & (mx > 0.3)  # noqa: E731

REGIONS = []
DECAL = None


def is_paint(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.18) & (r > g * 3.0) & (r > b * 3.0)


def is_head(col, sat, mx):
    return (mx > 0.6) & (sat < 0.08)


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.35) & (r > g * 2.0) & (r > b * 2.0)

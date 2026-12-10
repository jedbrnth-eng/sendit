# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Vesper R: fictional mid-engine hypercar, red with black roof and big rear wing.
Source: Meshy community model (CC0), post 01a22532-a183-71ad-9308-29224603ff2d, task b22ca17e-2b98-4d74-bb02-17c74197d9db, author h19930211. Raw download stays outside the repo
(~/Projects/sendit-asset-inbox/raw/hero_93). Frame and conventions as in specs/naga_xr.py; axles and
wheel size measured with tools/meshy/meshy_measure.py (contact patches + ortho grid renders).
"""
import numpy as np

OUT = "assets/cars/vesper/vesper.glb"
IMAGE = "vesper_paint"
BODY = "VesperBody"
PAINT_MAT, TRIM_MAT = "Paint Vesper", "Trim Vesper"
RIM = ("Rim Gunmetal", (0.16, 0.16, 0.17), 0.8, 0.3)
SPOKES, CALIPER = 10, ("Caliper Red", (0.75, 0.04, 0.03))
HEIGHT = 1.19

LENGTH = 4.6
WIDTH_SCALE = 1.10              # body + mirrors >= 2.32 m: the hero-width hitbox (1.18) must not overhang the car
TARGET_TRIS = 40000           # + ~10k procedural wheels
TEX = 1024                    # phones too (iOS port): every shipped texture <= 1024 px
KEEP_UV = True               # Meshy UVs + colour texture kept (meshy_bake.py), no rebake smears
YAW = 90

AXLE_F, AXLE_R = -1.255, 1.419
WHEEL_R = 0.38
WHEEL_W = 0.32
WHEEL_X = {AXLE_F: 0.935, AXLE_R: 0.935}
CUT_R = 0.41
CUT_X = (0.64, 1.25)

HEAD = {"y_max": -1.9, "z": (0.45, 0.8), "ax": (0.45, 1.15)}
TAIL = {"y_min": 2.05, "z": (0.64, 0.95), "ax": (0.2, 1.15)}   # the slim upper light strips, not the red bumper below
GLASS = {"z_min": 0.85, "y": (-1.2, 0.6), "ax_max": 0.95, "max_up": 0.97}

# The headlights are dark slanted slits (no white glass in the texture): dark faces in the zone.
HEAD_PRED = lambda col, sat, mx: mx < 0.14  # noqa: E731

REGIONS = []
DECAL = None


def is_paint(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (sat > 0.45) & (r > 0.2) & (r > g * 2.0) & (r > b * 2.0)


def is_head(col, sat, mx):
    return (mx > 0.45) & (sat < 0.3)


def is_tail(col, sat, mx):
    r, g, b = col[:, 0], col[:, 1], col[:, 2]
    return (r > 0.45) & (r > g * 2.5) & (r > b * 2.5) & (mx > 0.6)

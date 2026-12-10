#!/usr/bin/env python3
# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Print the TrafficManager.MODELS / PoliceFleet.MODELS rows for the built Meshy community cars.

python3 tools/meshy/traffic_rows.py   -> paste into scripts/traffic/traffic_manager.gd (traffic rows)
and scripts/vehicle/police_fleet.gd (police rows). Only cars whose GLB exists are listed. Per-row
gameplay numbers (collision width, weight, speed factor, lane bias, heat) live in traffic_cars.py.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import traffic_cars as T  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
for name, row in T.CARS.items():
    if row.get("drop") or not os.path.exists(os.path.join(ROOT, T.out_path(name))):
        continue
    g = T.gameplay(name)
    if row.get("police"):
        print('\t[M + "%s.glb", %.2f, %.2f, %d],   # %s' % (name, row["length"], g["width"], g["heat"], row["desc"]))
    else:
        print('\t[M + "%s.glb", %.2f, %.2f, %d, %.2f, %d, false],   # %s' % (
            name, row["length"], g["width"], g["weight"], g["speed"], g["lane"], row["desc"]))

#!/usr/bin/env python3
# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Before/after contact sheets from two tools/fx_proof.py runs (same seed, same frames).
usage: tools/fx_sheet.py <before_dir> <after_dir> <scenario> <out.png> [frames,comma,separated]
Rows = capture frames, columns = before | after, each 800 px wide (left = before, right = after).
"""
import glob, os, subprocess, sys

before, after, name, out = sys.argv[1:5]
frames = sys.argv[5].split(",") if len(sys.argv) > 5 else None
fa = sorted(glob.glob(os.path.join(after, name, "frame_*.png")))
if frames:
    fa = [f for f in fa if os.path.basename(f)[6:11].lstrip("0") in frames]
inputs, rows = [], []
for f in fa:
    b = os.path.join(before, name, os.path.basename(f))
    inputs += ["-i", b if os.path.exists(b) else f, "-i", f]
n = len(fa)
graph = ""
for i in range(n):
    lab = os.path.basename(fa[i])[6:11]
    graph += (f"[{2*i}]scale=800:-1[b{i}];"
              f"[{2*i+1}]scale=800:-1[a{i}];"
              f"[b{i}][a{i}]hstack[r{i}];")
graph += "".join(f"[r{i}]" for i in range(n)) + (f"vstack=inputs={n}[o]" if n > 1 else "copy[o]")
subprocess.run(["ffmpeg", "-y", "-v", "error", *inputs, "-filter_complex", graph, "-map", "[o]", out], check=True)
print(out)

#!/usr/bin/env python3
# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Contact sheets from tools/meshy/closeup.gd renders: one row per car (front, rear, side, nose).

python3 tools/meshy/closeup_sheet.py <render dir> <out prefix> [--per=6] [--after <dir2>]
Writes <out prefix>_<n>.jpg with up to --per cars each. With --after, each car gets two rows
(BEFORE from <render dir>, AFTER from <dir2>) for side-by-side review. Pillow only.
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

VIEWS = ["front", "rear", "side", "nose"]
W, H = 480, 300


def cars(d):
    return sorted({f.rsplit("_", 1)[0] for f in os.listdir(d) if f.endswith(".png") and f.rsplit("_", 1)[1][:-4] in VIEWS})


def row(d, car, label):
    im = Image.new("RGB", (W * len(VIEWS) + 180, H), (12, 10, 20))
    dr = ImageDraw.Draw(im)
    dr.text((8, 8), car, fill=(255, 255, 255))
    dr.text((8, 26), label, fill=(255, 120, 200))
    for i, v in enumerate(VIEWS):
        p = os.path.join(d, "%s_%s.png" % (car, v))
        if os.path.exists(p):
            im.paste(Image.open(p).convert("RGB").resize((W, H)), (180 + i * W, 0))
    return im


def main():
    a = sys.argv[1:]
    src, prefix = a[0], a[1]
    per = int(next((x.split("=")[1] for x in a if x.startswith("--per=")), 6))
    after = a[a.index("--after") + 1] if "--after" in a else None
    names = cars(after or src)
    rows = []
    for c in names:
        if after:
            rows.append(row(src, c, "BEFORE"))
            rows.append(row(after, c, "AFTER"))
        else:
            rows.append(row(src, c, ""))
    step = per * (2 if after else 1)
    out = []
    for k in range(0, len(rows), step):
        chunk = rows[k:k + step]
        sheet = Image.new("RGB", (chunk[0].width, H * len(chunk)), (0, 0, 0))
        for i, r in enumerate(chunk):
            sheet.paste(r, (0, i * H))
        p = "%s_%d.jpg" % (prefix, k // step + 1)
        sheet.save(p, quality=86)
        out.append(p)
    print("\n".join(out))


if __name__ == "__main__":
    main()

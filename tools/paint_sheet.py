#!/usr/bin/env python3
# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit
"""Stitch tools/paint_sheet.gd tiles (<car>__<look>.png) into one contact sheet: a row per car,
a column per look, each tile cropped to the turntable (right of the garage UI) and labelled.
usage: python3 tools/paint_sheet.py <tile_dir> <out.png> [--full]
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw

LOOKS = ["factory", "black", "pink", "white_wrap"]


def main() -> None:
    src, out = Path(sys.argv[1]), Path(sys.argv[2])
    full = "--full" in sys.argv
    cars = []
    for p in sorted(src.glob("*__factory.png")):
        cars.append(p.name.split("__")[0])
    first = Image.open(src / f"{cars[0]}__factory.png")
    w, h = first.size
    # The car sits right of centre with the UI on the left: keep the right ~62 %, middle band.
    box = (0, 0, w, h) if full else (int(w * 0.44), int(h * 0.24), int(w * 0.99), int(h * 0.82))
    tw, th = box[2] - box[0], box[3] - box[1]
    scale = 420 / tw
    tw2, th2 = int(tw * scale), int(th * scale)
    lab = 26
    sheet = Image.new("RGB", (tw2 * len(LOOKS), (th2 + lab) * len(cars) + lab), (12, 10, 20))
    d = ImageDraw.Draw(sheet)
    for j, look in enumerate(LOOKS):
        d.text((j * tw2 + 8, 6), look.upper(), fill=(230, 230, 230))
    for i, car in enumerate(cars):
        y = lab + i * (th2 + lab)
        d.text((8, y + 6), car.upper(), fill=(160, 255, 80))
        for j, look in enumerate(LOOKS):
            p = src / f"{car}__{look}.png"
            if not p.exists():
                continue
            tile = Image.open(p).convert("RGB").crop(box).resize((tw2, th2))
            sheet.paste(tile, (j * tw2, y + lab))
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print("SHEET", out, sheet.size, len(cars), "cars")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""Game-feel proof: real renderer, --write-movie clip (MP4) + PNG stills per scenario, same seed.
usage: tools/fx_proof.py <out_dir> [scenario ...]   (default: every scenario below)
env:   FX_POS="x,y" window position (default: none), FX_RES=1280x720, FX_EXTRA="--fx=off" extra args.
Each scenario writes <out>/<name>.mp4, <out>/<name>/frame_NNNNN.png and <out>/<name>/run.log, and prints
CAPTURE / RUN_STATS / ERROR lines. Physics runs at 120 Hz and the movie at 60 fps: 2 physics frames per
video frame, so capture frame F sits at t = F / 120 s in the clip.
"""
import os, subprocess, sys

SCENARIOS = {
    # name: (game args, capture physics frames, quit-after physics frame)
    "drive": (["--autodrive", "--fx-gap-at=1000,1600", "--fx-slowmo-at=1300", "--fx-smoke-at=1650"],
              "600,900,1003,1012,1030,1200,1303,1312,1330,1360,1603,1700,1760,1800", 1830),
    "crash": (["--autodrive", "--wreck-at=900"], "880,906,918,935,960,1010", 1040),
    "pursuit": (["--autodrive", "--pursuit=120"], "900,1300,1700", 1730),
    "title": (["--screen=title"], "8,30,252,756,1260,1764", 1800),
    "results": (["--screen=results", "--run-seconds=10"], "1212,1236,1260,1290,1330,1500", 1530),
}


def run(out, name):
    args, frames, quit_after = SCENARIOS[name]
    d = os.path.join(out, name)
    os.makedirs(d, exist_ok=True)
    avi = os.path.join(out, name + ".avi")
    res = os.environ.get("FX_RES", "1280x720")
    cmd = ["godot", "--path", ".", "--resolution", res, "--fixed-fps", "60", "--write-movie", avi]
    if os.environ.get("FX_POS"):
        cmd += ["--position", os.environ["FX_POS"]]
    cmd += ["--", "--windowed", "--seed=7", f"--capture={os.path.abspath(d)}", f"--capture-frames={frames}",
            f"--quit-after={quit_after}", "--no-focus-pause",
            f"--settings-file={os.path.abspath(d)}/settings.cfg", f"--profile-file={os.path.abspath(d)}/profile.cfg",
            f"--garage-file={os.path.abspath(d)}/garage.cfg", f"--best-file={os.path.abspath(d)}/best.cfg", *args]
    cmd += os.environ.get("FX_EXTRA", "").split()
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=600)
        log, code = r.stdout + r.stderr, r.returncode
    except subprocess.TimeoutExpired as e:
        log, code = str(e.stdout or ""), 124
    open(os.path.join(d, "run.log"), "w").write(log)
    for line in log.splitlines():
        if line.startswith(("CAPTURE", "RUN_STATS", "FX")) or "ERROR" in line:
            print(f"[{name}]", line)
    if os.path.exists(avi):
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", avi, "-c:v", "libx264", "-pix_fmt", "yuv420p",
                        "-crf", "23", "-c:a", "aac", "-b:a", "160k", os.path.join(out, name + ".mp4")])
        os.remove(avi)
    print(f"[{name}] EXIT {code} clip={os.path.join(out, name + '.mp4')}")
    return code


if __name__ == "__main__":
    os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
    out = os.path.abspath(sys.argv[1])
    names = sys.argv[2:] or list(SCENARIOS)
    sys.exit(max(run(out, n) for n in names))

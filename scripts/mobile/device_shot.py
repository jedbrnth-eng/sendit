#!/usr/bin/env python3
# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit
"""Launch the installed SendIt on a phone with game args, take real screen captures, stop it.

  scripts/mobile/device_shot.py --udid <UDID> --out <dir> --at 8,14 [--label x] -- <game args>

Uses `xcrun devicectl device capture screenshot` (the phone's real screen, notch area included),
so it shows exactly what the player sees: black bars, safe-area insets, overlays.
"""
import argparse, os, subprocess, time

ENV = dict(os.environ, DEVELOPER_DIR=os.environ.get("DEVELOPER_DIR", "/Applications/Xcode.app/Contents/Developer"))
BUNDLE = "com.jedbrown.sendit"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--udid", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--at", default="10")
    ap.add_argument("--label", default="shot")
    ap.add_argument("game_args", nargs="*")
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    cmd = ["xcrun", "devicectl", "device", "process", "launch", "--device", a.udid, "--terminate-existing",
           BUNDLE, "--", "--"] + a.game_args
    subprocess.run(cmd, capture_output=True, text=True, env=ENV, timeout=60)
    t0 = time.time()
    for s in [float(x) for x in a.at.split(",")]:
        time.sleep(max(0.0, t0 + s - time.time()))
        dest = os.path.join(a.out, f"{a.label}_{int(s)}s.png")
        r = subprocess.run(["xcrun", "devicectl", "device", "capture", "screenshot", "--device", a.udid,
                            "--destination", dest], capture_output=True, text=True, env=ENV, timeout=60)
        print("SHOT", dest if r.returncode == 0 else ("FAILED " + r.stderr[-300:]))
    procs = subprocess.run(["xcrun", "devicectl", "device", "info", "processes", "--device", a.udid],
                           capture_output=True, text=True, env=ENV).stdout
    for line in procs.splitlines():
        if "SendIt.app" in line:
            subprocess.run(["xcrun", "devicectl", "device", "process", "terminate", "--device", a.udid,
                            "--pid", line.split()[0]], capture_output=True, env=ENV)
            print("TERMINATED", line.split()[0])


if __name__ == "__main__":
    main()

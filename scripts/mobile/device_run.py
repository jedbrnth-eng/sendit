#!/usr/bin/env python3
# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit
"""Build, install and run SendIt on a real iPhone, then pull and summarise the perf log.

  scripts/mobile/device_run.py --udid <UDID> --team-file <file> [--no-build] [--seconds 70]
                               [--label before] [--out <dir>] [-- <extra game args>]

Steps: scripts/export_ios.sh -> xcodebuild (Debug, automatic signing) -> devicectl install ->
devicectl launch with game args (default: an autopilot run with the perf log on) -> wait ->
copy Documents/perf_log.csv off the phone -> terminate the app -> print PERF_DEVICE summary.
The team ID is read from --team-file (or IOS_TEAM_ID) and scrubbed from everything printed.
Summary only: python3 scripts/mobile/device_run.py --summarise <perf_log.csv> [--skip 10]
"""
import argparse, csv, json, os, re, statistics, subprocess, sys, time

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BUNDLE = "com.jedbrown.sendit"
DEFAULT_ARGS = ["--autodrive", "--perf-log", "--perf-overlay", "--run-seconds=300"]
ENV = dict(os.environ, DEVELOPER_DIR=os.environ.get("DEVELOPER_DIR", "/Applications/Xcode.app/Contents/Developer"))


def scrub(text, team):
    return text.replace(team, "<TEAM>") if team else text


def run(cmd, team, timeout=900, quiet=False, **kw):
    r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout, env=ENV, **kw)
    out = scrub(r.stdout + r.stderr, team)
    if r.returncode != 0 or not quiet:
        print(out[-3000:])
    if r.returncode != 0:
        raise SystemExit(f"FAILED ({r.returncode}): {scrub(' '.join(cmd), team)}")
    return out


def summarise(path, skip=10, screen="drive"):
    rows = []
    with open(path) as f:
        for r in csv.DictReader(f):
            rows.append(r)
    drive = [r for r in rows if r["screen"] == screen] or rows
    drive = drive[skip:] if len(drive) > skip + 5 else drive
    fps = [float(r["fps"]) for r in drive]
    p99 = [float(r["p99_ms"]) for r in drive]
    mx = [float(r["max_ms"]) for r in drive]
    draws = [int(r["draws"]) for r in drive]
    prims = [int(r["prims"]) for r in drive]
    gpu = [float(r["gpu_ms"]) for r in drive]
    out = {
        "seconds": len(drive), "fps_mean": round(statistics.mean(fps), 1), "fps_min_1s": round(min(fps), 1),
        "fps_p10_1s": round(sorted(fps)[max(0, len(fps) // 10 - 1)], 1),
        "p99_ms_median": round(statistics.median(p99), 2), "max_ms": round(max(mx), 1),
        "secs_under_58fps": sum(1 for v in fps if v < 58.0),
        "draws_mean": int(statistics.mean(draws)), "prims_mean": int(statistics.mean(prims)),
        "gpu_ms_mean": round(statistics.mean(gpu), 2), "scale": drive[-1]["scale"],
        "quality": drive[-1]["quality"], "refresh_hz": drive[-1]["refresh_hz"],
    }
    if "uneven" in drive[-1]:
        out["max_fps"] = drive[-1]["max_fps"]
        out["uneven_frames_pct"] = round(100.0 * statistics.mean(float(r["uneven"]) for r in drive), 1)
    print("PERF_DEVICE " + " ".join(f"{k}={v}" for k, v in out.items()))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--udid")
    ap.add_argument("--team-file", default="")
    ap.add_argument("--no-build", action="store_true")
    ap.add_argument("--release", action="store_true", help="release engine template + Release config (what ships)")
    ap.add_argument("--seconds", type=int, default=70)
    ap.add_argument("--label", default="run")
    ap.add_argument("--out", default=os.path.join(ROOT, "export", "ios", "perf"))
    ap.add_argument("--summarise", default="")
    ap.add_argument("--skip", type=int, default=10)
    ap.add_argument("game_args", nargs="*")
    a = ap.parse_args()
    if a.summarise:
        summarise(a.summarise, a.skip)
        return
    team = os.environ.get("IOS_TEAM_ID", "")
    if a.team_file:
        team = open(os.path.expanduser(a.team_file)).read().strip()
    if not team or not a.udid:
        raise SystemExit("need --udid and a team (--team-file or IOS_TEAM_ID)")
    exp = os.path.join(ROOT, "export", "ios")
    dd = os.path.join(exp, "dd-dev")
    conf = "Release" if a.release else "Debug"
    app = os.path.join(dd, "Build", "Products", f"{conf}-iphoneos", "SendIt.app")
    if not a.no_build:
        t = time.time()
        r = subprocess.run(["scripts/export_ios.sh", exp], cwd=ROOT, capture_output=True, text=True, timeout=900,
                           env=dict(ENV, IOS_TEAM_ID=team, IOS_EXPORT_MODE="release" if a.release else "debug"))
        print(scrub((r.stdout + r.stderr)[-800:], team))
        if r.returncode != 0:
            raise SystemExit("export failed")
        run(["xcodebuild", "-project", os.path.join(exp, "SendIt.xcodeproj"), "-scheme", "SendIt",
             "-configuration", conf, "-destination", f"id={a.udid}", "-derivedDataPath", dd,
             f"DEVELOPMENT_TEAM={team}", "CODE_SIGN_STYLE=Automatic", "CODE_SIGN_IDENTITY=Apple Development",
             "-allowProvisioningUpdates", "-allowProvisioningDeviceRegistration", "build", "-quiet"], team, quiet=True)
        print(f"BUILD {conf} ok in {time.time() - t:.0f}s")
        run(["xcrun", "devicectl", "device", "install", "app", "--device", a.udid, app], team, quiet=True)
        print("INSTALL ok")
    game = a.game_args or DEFAULT_ARGS
    os.makedirs(a.out, exist_ok=True)
    log = os.path.join(a.out, f"{a.label}_console.log")
    # devicectl eats the first "--"; Godot needs its own "--" before user args.
    cmd = ["xcrun", "devicectl", "device", "process", "launch", "--device", a.udid, "--terminate-existing",
           "--console", BUNDLE, "--", "--"] + game
    print("LAUNCH", " ".join(game))
    with open(log, "w") as f:
        p = subprocess.Popen(cmd, stdout=f, stderr=subprocess.STDOUT, env=ENV)
        try:
            p.wait(timeout=a.seconds)
        except subprocess.TimeoutExpired:
            p.terminate()
            try:
                p.wait(timeout=10)
            except subprocess.TimeoutExpired:
                p.kill()
    dest = os.path.join(a.out, f"{a.label}_perf_log.csv")
    run(["xcrun", "devicectl", "device", "copy", "from", "--device", a.udid, "--domain-type", "appDataContainer",
         "--domain-identifier", BUNDLE, "--source", "Documents/perf_log.csv", "--destination", dest], team, quiet=True)
    # Stop the game so it doesn't keep running on Jed's phone.
    procs = subprocess.run(["xcrun", "devicectl", "device", "info", "processes", "--device", a.udid],
                           capture_output=True, text=True, env=ENV).stdout
    for line in procs.splitlines():
        if "SendIt.app" in line:
            pid = line.split()[0]
            subprocess.run(["xcrun", "devicectl", "device", "process", "terminate", "--device", a.udid, "--pid", pid],
                           capture_output=True, env=ENV)
            print("TERMINATED pid", pid)
    with open(log) as f:
        con = scrub(f.read(), team)
    open(log, "w").write(con)
    for line in con.splitlines():
        if re.match(r"^(TOUCH_CONTROLS|PERF_LOG|ROUND_SEED|SCRIPT ERROR|ERROR|APP_PAUSED|USER ERROR)", line.strip()):
            print("  ", line.strip()[:200])
    print("PERF_CSV", dest)
    summarise(dest, a.skip)


if __name__ == "__main__":
    main()

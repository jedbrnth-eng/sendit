#!/usr/bin/env bash
# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

# Headless multiplayer proof: real Godot processes over ENet on 127.0.0.1, every one driven by the
# autopilot (--autodrive), each with its own throwaway save files.
#   duel      3 peers, a 2-round SCORE DUEL series (short clock); one client sprays the host with
#             junk packets first (--mp-fuzz). Every peer must print the same MP_RESULTS for both
#             rounds and the same MP_SERIES standings.
#   knockout  3 peers, cuts every 8 s: every peer must see the same 2 cuts (MP_ELIM) and the same
#             MP_RESULTS, with a lone WIN on top.
#   drag      2 peers, a 700 m DRAG RUN: same MP_RESULTS, at least one FIN.
#   hostleft  2 peers; the host quits 6 s into the round: the client must say MP_HOST_LEFT, still
#             print its own MP_RESULTS and exit cleanly.
#   version   a client with another game version is turned away with a clear reason (MP_ENDED).
#   nohost    joining a port nobody hosts on ends with "No answer" after 10 s.
# Every process must exit 0 with no SCRIPT ERROR / ERROR / Parse Error line.
# Prints NET_SMOKE: PASS|FAIL. usage: tools/net_smoke.sh [phase ...]   (the gate runs all of them)
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
LOGS="${NET_LOG_DIR:-$(mktemp -d)}"; mkdir -p "$LOGS"
export GODOT LOGS
python3 - "$@" <<'PY'
import os, re, socket, subprocess, sys, time
godot, logs = os.environ["GODOT"], os.environ["LOGS"]
phases = sys.argv[1:] or ["duel", "knockout", "drag", "hostleft", "version", "nohost"]

def free_port():
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    s.bind(("0.0.0.0", 0))
    p = s.getsockname()[1]
    s.close()
    return p

def peer_args(tag, name):
    base = os.path.join(logs, f"{tag}_{name}")
    return ["--autodrive", "--no-focus-pause", f"--mp-name={name}", f"--profile-file={base}_profile.cfg",
            f"--mp-file={base}_mp.cfg", f"--settings-file={base}_settings.cfg", f"--garage-file={base}_garage.cfg",
            f"--best-file={base}_best.cfg"]

def run(tag, peers, timeout=240):
    """peers: list of (name, args). The first is started first (the host)."""
    procs = []
    for i, (name, args) in enumerate(peers):
        cmd = [godot, "--headless", "--max-fps", "60", "--path", ".", "--"] + peer_args(tag, name) + args
        procs.append((name, subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)))
        time.sleep(1.5 if i == 0 else 0.3)
    out = {}
    t0 = time.time()
    for name, p in procs:
        try:
            log, _ = p.communicate(timeout=max(5, timeout - (time.time() - t0)))
        except subprocess.TimeoutExpired:
            p.kill(); log, _ = p.communicate(); log += "\nTIMEOUT"
        out[name] = (p.returncode, log)
        open(os.path.join(logs, f"{tag}_{name}.log"), "w").write(log)
    return out

def bad(log):
    return [l for l in log.splitlines() if "SCRIPT ERROR" in l or l.startswith("ERROR") or "Parse Error" in l or l == "TIMEOUT"]

def lines(log, prefix):
    return [l for l in log.splitlines() if l.startswith(prefix)]

def clean_exit(tag, out):
    ok = True
    for name, (code, log) in out.items():
        b = bad(log)
        if code != 0 or b:
            ok = False
            print(f"  {tag} {name}: exit={code} errors={len(b)}")
            for l in b[:6]:
                print("     ", l)
    return ok

def same(tag, out, prefix, want=None):
    got = {name: lines(log, prefix) for name, (code, log) in out.items()}
    vals = list(got.values())
    first = vals[0]
    ok = all(v == first for v in vals) and len(first) > 0 and (want is None or len(first) == want)
    for name, v in got.items():
        for l in v:
            print(f"  {tag} {name}: {l}")
    print(f"NET_SMOKE {tag} {prefix}: {len(first)} line(s), identical on {len(vals)} peers: {'ok' if ok else 'FAIL'}")
    return ok

ok = True
for ph in phases:
    port = free_port()
    host = [f"--mp-host={port}", "--mp-autoready"]
    join = [f"--mp-join=127.0.0.1:{port}", "--mp-autoready"]
    if ph == "duel":
        o = run(ph, [("JED", host + ["--mp-type=duel", "--mp-rounds=3", "--mp-round-s=12", "--mp-expect=3", "--mp-exit-after=2"]),
                     ("SNIPZ", join + ["--mp-exit-after=2", "--mp-fuzz"]),
                     ("RATSKN", join + ["--mp-exit-after=2"])])
        good = clean_exit(ph, o) and same(ph, o, "MP_RESULTS", 2) and same(ph, o, "MP_SERIES", 2)
        good = good and bool(lines(o["SNIPZ"][1], "MP_FUZZ"))
        print("  duel host:", (lines(o["JED"][1], "MP_START") or ["no MP_START"])[-1], "| fuzz:", (lines(o["SNIPZ"][1], "MP_FUZZ") or ["none"])[0])
    elif ph == "knockout":
        o = run(ph, [("JED", host + ["--mp-type=knockout", "--mp-ko-s=8", "--mp-expect=3", "--mp-exit-after=1"]),
                     ("SNIPZ", join + ["--mp-exit-after=1"]), ("RATSKN", join + ["--mp-exit-after=1"])])
        good = clean_exit(ph, o) and same(ph, o, "MP_ELIM", 2) and same(ph, o, "MP_RESULTS", 1)
        res = lines(o["JED"][1], "MP_RESULTS")
        good = good and bool(res) and re.search(r"rows=1\.[^:]+:\d+:WIN:", res[0]) is not None
    elif ph == "drag":
        o = run(ph, [("JED", host + ["--mp-type=drag", "--mp-drag-m=700", "--mp-expect=2", "--mp-exit-after=1"]),
                     ("SNIPZ", join + ["--mp-exit-after=1"])])
        good = clean_exit(ph, o) and same(ph, o, "MP_RESULTS", 1)
        res = lines(o["JED"][1], "MP_RESULTS")
        good = good and bool(res) and ":FIN:" in res[0]
    elif ph == "hostleft":
        o = run(ph, [("JED", host + ["--mp-type=duel", "--mp-round-s=30", "--mp-expect=2", "--mp-host-quit-at=6"]),
                     ("SNIPZ", join + ["--mp-exit-after=1"])])
        c = o["SNIPZ"][1]
        for l in lines(c, "MP_HOST_LEFT") + lines(c, "MP_RESULTS"):
            print("  hostleft SNIPZ:", l)
        good = clean_exit(ph, o) and bool(lines(c, "MP_HOST_LEFT")) and bool(lines(c, "MP_RESULTS"))
    elif ph == "version":
        o = run(ph, [("JED", host + ["--mp-expect=9", "--quit-after=1800"]),
                     ("OLDIE", join + ["--mp-fake-version=0.0.1-old"])], timeout=120)
        e = lines(o["OLDIE"][1], "MP_ENDED")
        print("  version OLDIE:", e[0] if e else "no MP_ENDED")
        good = clean_exit(ph, o) and bool(e) and "Update both" in e[0]
    elif ph == "nohost":
        o = run(ph, [("LOST", [f"--mp-join=127.0.0.1:{port}"])], timeout=90)
        e = lines(o["LOST"][1], "MP_ENDED")
        print("  nohost LOST:", e[0] if e else "no MP_ENDED")
        good = clean_exit(ph, o) and bool(e) and "No answer" in e[0]
    else:
        print("unknown phase", ph); good = False
    print(f"NET_SMOKE phase {ph}: {'ok' if good else 'FAIL'}")
    ok = ok and good
print("NET_SMOKE:", "PASS" if ok else "FAIL", f"(logs in {logs})")
sys.exit(0 if ok else 1)
PY

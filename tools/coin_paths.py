"""Build assets/levels/coin_paths.json: for every level, the line the bike really rides.

The QA pro bot (full gas, leans, brakes for blade jumps, waits at crusher gates: since
round 5 holding gas alone no longer finishes a level) rides each level on the starter bike
(Dusty) and on a fast bike (Thunder). Each run records the bike centre every ~12 px of
forward progress (crashes and respawns are skipped). The two lines are averaged onto a
20 px grid. Props._coins puts every coin a little above this line, so every coin sits
where a bike actually goes, and the coin magnet covers the gap between slower and faster
bikes.

Rerun whenever levels, loops or bike handling change:
    python tools/coin_paths.py
then check:  godot --headless --path . --fixed-fps 60 -- --qa=W-L --pro-only --controls=classic   (coins=got/total)
"""
import json
import os
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

GODOT = os.environ.get("GODOT", r"D:/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe")
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "levels", "coin_paths.json")
BIKES = ["dusty", "thunder"]
STEP = 20.0


sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_levels import LEVEL_COUNTS  # noqa: E402

LEVELS = ["%d-%d" % (w + 1, l + 1) for w, n in enumerate(LEVEL_COUNTS) for l in range(n)]


def run(key, bike):
    # one process per level: world 1 alone is 40 levels, far too long for one process
    cmd = [GODOT, "--headless", "--path", ROOT, "--fixed-fps", "60", "--",
           "--qa=" + key, "--pro-only", "--controls=classic", "--bike=" + bike, "--rec-path"]
    try:
        out = subprocess.run(cmd, capture_output=True, text=True, timeout=1500).stdout
    except subprocess.TimeoutExpired:
        out = ""
    log = os.environ.get("COINPATH_LOG")
    if log:
        # keep each run's output: it doubles as the pro bot's QA run (crashes, times) for make_stars
        os.makedirs(log, exist_ok=True)
        with open(os.path.join(log, "%s_%s.txt" % (bike, key)), "w", encoding="utf-8") as f:
            f.write(out)
    paths = {}
    for line in out.splitlines():
        m = re.match(r"COINPATH (\d+-\d+) (\[.*\])", line)
        if m:
            paths[m.group(1)] = json.loads(m.group(2))
    ok = re.findall(r"QA (\d+-\d+) (OK|FAIL)", out)
    return bike, key, paths, dict(ok)


def resample(flat, x0, n):
    xs, ys = flat[0::2], flat[1::2]
    out = []
    j = 0
    for i in range(n):
        x = x0 + i * STEP
        if x < xs[0] or x > xs[-1]:
            out.append(None)
            continue
        while j < len(xs) - 2 and xs[j + 1] < x:
            j += 1
        a, b = xs[j], xs[j + 1]
        t = 0.0 if b == a else (x - a) / (b - a)
        out.append(ys[j] + (ys[j + 1] - ys[j]) * t)
    return out


def main():
    # args: nothing = every level; "1" = world 1; "1-5 2-7 ..." = just those levels (the rest is kept)
    only = sys.argv[1:]
    keys = [k for k in LEVELS if not only or k.split("-")[0] in only or k in only]
    jobs = [(k, b) for k in keys for b in BIKES]
    got = {}
    fails = []
    with ThreadPoolExecutor(max_workers=int(os.environ.get("COINPATH_JOBS", "10"))) as ex:
        for bike, key, paths, ok in ex.map(lambda a: run(*a), jobs):
            for k, v in paths.items():
                got.setdefault(k, {})[bike] = v
            fails += ["%s/%s" % (k, bike) for k, st in ok.items() if st != "OK"]
    print("%d paths recorded%s" % (sum(len(v) for v in got.values()), ("; FAIL " + " ".join(fails)) if fails else ""))
    result = {}
    if only and os.path.exists(OUT):
        result = {k: v for k, v in json.load(open(OUT)).items() if k.split("-")[0] != only}
    for key, per_bike in sorted(got.items()):
        lines = list(per_bike.values())
        x0 = min(l[0] for l in lines)
        x1 = max(l[-2] for l in lines)
        n = int((x1 - x0) / STEP) + 1
        samples = [resample(l, x0, n) for l in lines]
        ys = []
        for i in range(n):
            vals = [s[i] for s in samples if s[i] is not None]
            ys.append(round(sum(vals) / len(vals)) if vals else None)
        # fill the rare holes by carrying the last value
        last = next(v for v in ys if v is not None)
        for i, v in enumerate(ys):
            if v is None:
                ys[i] = last
            last = ys[i]
        result[key] = {"x0": round(x0), "step": STEP, "bikes": sorted(per_bike), "y": ys}
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w") as f:
        json.dump(result, f, separators=(",", ":"))
    missing = [k for k in LEVELS if k not in result]
    print("wrote %s: %d levels, %d KB%s" % (OUT, len(result), os.path.getsize(OUT) // 1024,
                                            ("; missing " + " ".join(missing)) if missing else ""))


if __name__ == "__main__":
    sys.exit(main())

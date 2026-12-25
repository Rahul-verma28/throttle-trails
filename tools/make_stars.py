"""Write tools/stars.json from QA bot results, then run gen_levels.py to apply them.

usage: python tools/make_stars.py RESULT_FILE [RESULT_FILE ...]
RESULT_FILE: QA output (lines like "QA 1-2 OK time=15.67 raw=15.97 flips=0 crashes=0 coins=19/29").

Round 4 (hard mode, at the user's request): the 3-star time is 3% under the best CLEAN bot run
(no crashes). A crash costs the bot a respawn and a re-ride of up to a whole checkpoint section,
so a run with crashes says little about the level's real pace. Levels without a clean run get
their length at the slow-quarter clean pace of the other levels (hazard-heavy levels ride slower). The bots never use nitro, flips
or the stunt bonus, so a skilled player beats these times. 2 stars = 1.35x the 3-star time.
Levels with no finished run at all keep their current entry.
"""
import sys, re, json, os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import gen_levels as G  # noqa: E402

runs = {}
for fn in sys.argv[1:]:
    for line in open(fn, errors="ignore"):
        m = re.match(r"QA (\d+)-(\d+) OK time=([\d.]+) raw=[\d.]+ flips=\d+ crashes=(\d+)", line)
        if m:
            key = "%s-%s" % (m.group(1), m.group(2))
            runs.setdefault(key, []).append((float(m.group(3)), int(m.group(4))))

length = {}
for key in runs:
    w, l = (int(x) - 1 for x in key.split("-"))
    length[key] = G.length(G.compose(w, l)[1])

clean = {k: min(t for t, c in v if c == 0) for k, v in runs.items() if any(c == 0 for t, c in v)}
paces = sorted(clean[k] / length[k] for k in clean)
# levels without a clean run are the hazard-heavy ones, which ride slower: use the slow quarter
pace = paces[(len(paces) * 3) // 4] if paces else 1.0 / 900.0

sp = os.path.join(ROOT, "tools", "stars.json")
stars = json.load(open(sp)) if os.path.exists(sp) else {}
from_len = []
for key in runs:
    if key in clean:
        t3 = clean[key] * 0.97
    else:
        t3 = length[key] * pace
        from_len.append(key)
    t3 = max(10.0, round(t3 * 2) / 2.0)
    stars[key] = [t3, round(t3 * 1.35, 1)]
json.dump(dict(sorted(stars.items(), key=lambda kv: [int(x) for x in kv[0].split("-")])), open(sp, "w"), indent=1)
print("stars for %d levels written to %s (slow-quarter clean pace %.0f px/s; from length: %s)"
      % (len(runs), sp, 1.0 / pace, " ".join(from_len) or "none"))

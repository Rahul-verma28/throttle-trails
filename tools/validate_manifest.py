"""Validates assets/art/manifest.json. Exit code 1 on any problem.

Checks:
  * every asset's atlas file exists and its sha256 matches
  * every PNG under assets/art/ is listed in the manifest (no stray files)
  * every asset names a source, and the source licence is on the allow-list
  * CC-BY sources carry attribution text AND are credited in CREDITS.md
  * each asset kind has its required parts, and rects fit inside the atlas
  * bikes/wheels/riders in the manifest exist in assets/art/rig.json (from db.gd)

    python tools/validate_manifest.py
"""
import hashlib
import json
import os
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
ART = os.path.join(ROOT, "assets", "art")
ALLOWED = {"original", "CC0-1.0", "CC-BY-3.0", "CC-BY-4.0", "OFL-1.1"}
REQUIRED = {
    "bike": {"frame", "swingarm", "fork_upper", "fork_lower"},
    "wheel": {"wheel", "wheel_blur"},
    "rider": {"torso", "thigh", "shin", "boot", "upper_arm", "forearm", "glove", "head"},
}


def main():
    errs = []
    man = json.load(open(os.path.join(ART, "manifest.json")))
    rig = json.load(open(os.path.join(ART, "rig.json")))
    bike_ids = {b["id"] for b in rig["bikes"]}
    rider_ids = {r["id"] for r in rig["riders"]}
    credits = open(os.path.join(ROOT, "CREDITS.md"), encoding="utf-8").read()
    for sid, s in man.get("sources", {}).items():
        lic = s.get("license", "")
        if lic not in ALLOWED:
            errs.append("source %s: licence %r not allowed" % (sid, lic))
        if lic.startswith("CC-BY"):
            if not s.get("attribution"):
                errs.append("source %s: CC-BY needs attribution text" % sid)
            elif s["attribution"] not in credits:
                errs.append("source %s: attribution missing from CREDITS.md" % sid)
        if lic != "original" and not s.get("url"):
            errs.append("source %s: third-party source needs a url" % sid)
    listed = set()
    try:
        from PIL import Image
    except ImportError:
        Image = None
    for aid, a in man.get("assets", {}).items():
        kind, _, ident = aid.partition(".")
        if a.get("source") not in man.get("sources", {}):
            errs.append("%s: unknown source %r" % (aid, a.get("source")))
        if kind in ("bike", "wheel") and ident not in bike_ids:
            errs.append("%s: no bike %r in db.gd" % (aid, ident))
        if kind == "rider" and ident not in rider_ids:
            errs.append("%s: no rider %r in db.gd" % (aid, ident))
        rel = a["atlas"].replace("res://", "")
        path = os.path.join(ROOT, rel)
        listed.add(os.path.normcase(os.path.normpath(path)))
        if not os.path.exists(path):
            errs.append("%s: atlas missing %s" % (aid, rel))
            continue
        sha = hashlib.sha256(open(path, "rb").read()).hexdigest()
        if sha != a.get("sha256"):
            errs.append("%s: sha256 mismatch (re-run pack_atlas.py)" % aid)
        missing = REQUIRED.get(kind, set()) - set(a["parts"])
        if missing:
            errs.append("%s: missing parts %s" % (aid, sorted(missing)))
        if Image:
            W, H = Image.open(path).size
            for pn, p in a["parts"].items():
                x, y, w, h = p["rect"]
                if x < 0 or y < 0 or x + w > W or y + h > H:
                    errs.append("%s/%s: rect outside atlas" % (aid, pn))
    for dp, _, fns in os.walk(ART):
        for f in fns:
            if f.lower().endswith(".png"):
                p = os.path.normcase(os.path.normpath(os.path.join(dp, f)))
                if p not in listed:
                    errs.append("unlisted image %s" % os.path.relpath(p, ROOT))
    for e in errs:
        print("FAIL", e)
    print("manifest: %d assets, %d sources, %d problems" % (len(man.get("assets", {})), len(man.get("sources", {})), len(errs)))
    return 1 if errs else 0


if __name__ == "__main__":
    sys.exit(main())

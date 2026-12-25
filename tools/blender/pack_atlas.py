"""Crops the Blender part renders, packs one atlas per asset and writes
assets/art/manifest.json.  Run with normal Python 3 + Pillow:

    python tools/blender/pack_atlas.py            # every folder in art_src/renders
    python tools/blender/pack_atlas.py bike.dusty  # just some

Each part records `origin`: the game-space position (rest pose, game units) of
the part image's top-left corner. Because renders use a fixed region and
pixels-per-unit, origin + rect fully places the part; the game rotates parts
about the rig joints from assets/art/rig.json.
"""
import hashlib
import json
import math
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
REN = os.path.join(ROOT, "art_src", "renders")
ART = os.path.join(ROOT, "assets", "art")
MANIFEST = os.path.join(ART, "manifest.json")
PAD = 3

SOURCE = {
    "title": "Throttle Trails original art",
    "author": "Throttle Trails team",
    "license": "original",
    "notes": "Modelled procedurally in Blender by tools/blender/*.py from the game's own rig "
             "(assets/art/rig.json) and colours. No third-party meshes, textures or animations.",
}

IMPORT_TEMPLATE = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=0
compress/high_quality=false
compress/lossy_quality=0.7
mipmaps/generate=true
mipmaps/limit=-1
process/fix_alpha_border=true
process/premult_alpha=false
detect_3d/compress_to=0
"""


def crop(im):
    bb = im.getchannel("A").point(lambda a: 255 if a > 2 else 0).getbbox()
    if not bb:
        return None, (0, 0)
    l, t, r, b = bb
    l, t = max(0, l - PAD), max(0, t - PAD)
    r, b = min(im.width, r + PAD), min(im.height, b + PAD)
    return im.crop((l, t, r, b)), (l, t)


def radial_blur(im, cx, cy, deg=14.0, n=13):
    """Spin blur for wheels: average of copies rotated about the hub."""
    acc = None
    for i in range(n):
        a = -deg / 2 + deg * i / (n - 1)
        r = im.rotate(a, resample=Image.BICUBIC, center=(cx, cy))
        # premultiply so transparent edges don't darken
        r = r.convert("RGBa")
        acc = r if acc is None else Image.blend(acc, r, 1.0 / (i + 1))
    return acc.convert("RGBA")


def shelf_pack(items, max_w=2048):
    """items: list of (name, image). Returns (W, H, {name: (x, y)})."""
    items = sorted(items, key=lambda it: -it[1].height)
    x = y = shelf_h = 0
    W = 0
    pos = {}
    for name, im in items:
        if x + im.width > max_w:
            x = 0
            y += shelf_h + 2
            shelf_h = 0
        pos[name] = (x, y)
        x += im.width + 2
        W = max(W, x)
        shelf_h = max(shelf_h, im.height)
    return W, y + shelf_h, pos


def pack(folder):
    d = os.path.join(REN, folder)
    reg = json.load(open(os.path.join(d, "region.json")))
    kind, aid = folder.split(".", 1)
    items, meta = [], {}
    for p in reg["parts"]:
        if "part_regions" in reg:
            (x0, y0, x1, y1), ppu = reg["part_regions"][p]
        else:
            x0, y0, x1, y1 = reg["region"]
            ppu = reg["ppu"]
        im = Image.open(os.path.join(d, p + ".png")).convert("RGBA")
        variants = [(p, im)]
        if kind == "wheel":
            variants.append((p + "_blur", radial_blur(im, (0 - x0) * ppu, (0 - y0) * ppu)))
        for name, v in variants:
            c, (l, t) = crop(v)
            if c is None:
                continue
            items.append((name, c))
            meta[name] = {"origin": [round(x0 + l / ppu, 4), round(y0 + t / ppu, 4)], "size": [c.width, c.height], "ppu": ppu}
    W, H, pos = shelf_pack(items)
    atlas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for name, im in items:
        atlas.paste(im, pos[name])
        meta[name]["rect"] = [pos[name][0], pos[name][1], im.width, im.height]
    sub = {"bike": "bikes", "wheel": "wheels", "rider": "riders", "props": "props"}[kind]
    os.makedirs(os.path.join(ART, sub), exist_ok=True)
    rel = "%s/%s.png" % (sub, aid)
    path = os.path.join(ART, sub, aid + ".png")
    atlas.save(path, optimize=True)
    if not os.path.exists(path + ".import"):
        with open(path + ".import", "w", newline="\n") as f:
            f.write(IMPORT_TEMPLATE)
    sha = hashlib.sha256(open(path, "rb").read()).hexdigest()
    entry = {"kind": kind, "source": "throttle-trails", "atlas": "res://assets/art/" + rel, "sha256": sha,
             "blend_script": "tools/blender/render_parts.py %s:%s" % (kind, aid), "px_per_unit": reg.get("ppu", 4), "parts": {}}
    for name in sorted(meta):
        entry["parts"][name] = {"rect": meta[name]["rect"], "origin": meta[name]["origin"]}
        if "part_regions" in reg:
            entry["parts"][name]["ppu"] = meta[name]["ppu"]
    print("packed %-16s %4dx%-4d %d parts" % (folder, W, H, len(meta)))
    return folder, entry


def pack_singles(folder, kind="fx", sub="fx", prefix=""):
    """Each part becomes its own image (particle textures, backdrop strips). Asset id <kind>.<prefix><part>.
    Images are NOT cropped: their region is the exact render region (backdrop strips must tile)."""
    d = os.path.join(REN, folder)
    reg = json.load(open(os.path.join(d, "region.json")))
    out = []
    os.makedirs(os.path.join(ART, sub), exist_ok=True)
    for p0 in reg["parts"]:
        (x0, y0, x1, y1), ppu = reg["part_regions"][p0]
        p = prefix + p0
        im = Image.open(os.path.join(d, p0 + ".png")).convert("RGBA")
        path = os.path.join(ART, sub, p + ".png")
        im.save(path, optimize=True)
        if not os.path.exists(path + ".import"):
            with open(path + ".import", "w", newline="\n") as f:
                f.write(IMPORT_TEMPLATE)
        sha = hashlib.sha256(open(path, "rb").read()).hexdigest()
        out.append((kind + "." + p, {"kind": kind, "source": "throttle-trails", "atlas": "res://assets/art/%s/%s.png" % (sub, p),
                                "sha256": sha, "blend_script": "tools/blender/render_parts.py " + folder.replace(".", ":"), "px_per_unit": ppu,
                                "parts": {p: {"rect": [0, 0, im.width, im.height], "origin": [x0, y0], "ppu": ppu}}}))
        print("packed %s.%-13s %dx%d" % (kind, p, im.width, im.height))
    return out


def pack_flip(folder):
    """Flipbook frames <name>_<i>.png -> one horizontal strip per effect, asset flip.<name>."""
    d = os.path.join(REN, folder)
    reg = json.load(open(os.path.join(d, "region.json")))
    names = []
    for p in reg["parts"]:
        n = p.rsplit("_", 1)[0]
        if n not in names:
            names.append(n)
    out = []
    os.makedirs(os.path.join(ART, "fx"), exist_ok=True)
    for n in names:
        frames = sorted([p for p in reg["parts"] if p.rsplit("_", 1)[0] == n], key=lambda p: int(p.rsplit("_", 1)[1]))
        (x0, y0, x1, y1), ppu = reg["part_regions"][frames[0]]
        ims = [Image.open(os.path.join(d, f + ".png")).convert("RGBA") for f in frames]
        fw, fh = ims[0].size
        strip = Image.new("RGBA", (fw * len(ims), fh))
        for i, im in enumerate(ims):
            strip.paste(im, (i * fw, 0))
        path = os.path.join(ART, "fx", "flip_" + n + ".png")
        strip.save(path, optimize=True)
        if not os.path.exists(path + ".import"):
            with open(path + ".import", "w", newline="\n") as f:
                f.write(IMPORT_TEMPLATE)
        sha = hashlib.sha256(open(path, "rb").read()).hexdigest()
        out.append(("flip." + n, {"kind": "flip", "source": "throttle-trails", "atlas": "res://assets/art/fx/flip_%s.png" % n,
                                  "sha256": sha, "blend_script": "tools/blender/render_parts.py props:flip", "px_per_unit": ppu,
                                  "parts": {n: {"rect": [0, 0, strip.width, strip.height], "origin": [x0, y0], "ppu": ppu, "frames": len(ims)}}}))
        print("packed flip.%-10s %d frames %dx%d" % (n, len(ims), fw, fh))
    return out


def main(args):
    man = {"format": 1, "sources": {}, "assets": {}}
    if os.path.exists(MANIFEST):
        man = json.load(open(MANIFEST))
    man["format"] = 1
    man["sources"]["throttle-trails"] = SOURCE
    folders = args or sorted(f for f in os.listdir(REN) if os.path.isdir(os.path.join(REN, f)))
    for f in folders:
        if f == "props.flip":
            for k, e in pack_flip(f):
                man["assets"][k] = e
            continue
        if f == "props.fx":
            for k, e in pack_singles(f):
                man["assets"][k] = e
            continue
        if f.startswith("ground."):
            wid = f.split(".", 1)[1]
            for k, e in pack_singles(f, "ground", "ground", wid + "_"):
                man["assets"]["ground." + wid] = e
            continue
        if f.startswith("backdrop."):
            wid = f.split(".", 1)[1]
            for k, e in pack_singles(f, "backdrop", "backdrop", wid + "_"):
                man["assets"][k] = e
            continue
        k, e = pack(f)
        man["assets"][k] = e
    man["assets"] = dict(sorted(man["assets"].items()))
    with open(MANIFEST, "w", newline="\n") as fh:
        json.dump(man, fh, indent=1)
    print("manifest:", len(man["assets"]), "assets")


if __name__ == "__main__":
    main(sys.argv[1:])

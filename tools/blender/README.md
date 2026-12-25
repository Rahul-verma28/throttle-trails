# Rendered-art pipeline (Blender → atlases → Godot)

Every rendered sprite in the game is **original**: it is modelled procedurally by the Python scripts in this
folder, so nothing is downloaded and every image can be rebuilt from source. Nothing in `tools/` or `art_src/` ships
in an export (`exclude_filter="art_src/*, tools/*"`, plus a `.gdignore` in each folder).

Needs: Godot 4.7.2, Blender 5.x (headless, EEVEE), Python 3 with Pillow.

## Rebuild everything

Run from the project root. `G` is the Godot console exe and `B` is blender.exe.

```sh
# 1. Godot writes the rig contract: rest joints, anchors per bike style, colours from db.gd
$G --headless --path . -s res://scripts/tools/dump_rig.gd            # -> assets/art/rig.json

# 2. Blender renders each part separately at a fixed region and pixels-per-unit
$B -b --factory-startup -P tools/blender/render_parts.py -- all       # -> art_src/renders/<kind>.<id>/*.png
#    or just one group: bike:dusty  wheel:dusty  rider:max  bikes  wheels  riders
#                       props  props:core  props:big  props:deco  props:fx  props:flip
#                       backdrop:canyon  backdrops  ground:canyon  grounds   (world ids: canyon bay frost spooky neon moon)

# 3. Pack into atlases and update the manifest
python tools/blender/pack_atlas.py                                    # every folder in art_src/renders
python tools/blender/pack_atlas.py props.deco                         # or named folders only

# 4. Check the manifest (files, hashes, licences, required parts, ids)
python tools/validate_manifest.py                                     # must print "0 problems"

# 5. ALWAYS re-import, or the new PNGs won't load at runtime
$G --headless --path . --import
```

## What lives where

| File | Job |
|---|---|
| `tt_common.py` | game→Blender coordinates (`G(x, y, depth)`), cel-shaded toon materials, inverted-hull outlines, shape helpers, `render_parts()` |
| `tt_bikes.py` | the 8 bikes by style (dirt, snow, scooter/pizza, chopper, racer, electric, lunar) and their wheels |
| `tt_riders.py`, `tt_heads.py`, `tt_shell.py` | rider limbs; the 8 helmets and 8 costume heads; the moulded, painted shells they are built from |
| `tt_props.py` | obstacles and level props → `props.core` (ppu 3–4) and `props.big` (ppu 2) |
| `tt_deco.py` | the 20 scenery items planted by `deco.gd` → `props.deco` (ppu 3) |
| `tt_fx.py` | white particle textures tinted by `fx.gd` → `assets/art/fx/<name>.png` (one file each) |
| `tt_flip.py` | flipbook effects (`boom` explosion, `dustring` landing wave, `burst` finish) → one strip each, `assets/art/fx/flip_<name>.png`, played by `Fx.flip()` |
| `tt_backdrop.py` | 4 parallax layers per world, seamless 2600-unit strips in the world palette → `assets/art/backdrop/<world>_L0..3.png`, drawn by `backdrop.gd` |
| `tt_ground.py` | one seamless 640-unit ground detail tile per world (rocks, shells, ice, bones, bolts, crystals) → `assets/art/ground/<world>_tile.png`, laid over the pattern by `shaders/ground.gdshader` |
| `render_parts.py` | command-line entry; picks the region and ppu per kind |
| `pack_atlas.py` | crops (3 px padding), shelf-packs, adds the wheel blur variant, writes `assets/art/manifest.json` |

A part's `origin` in the manifest is the rest-space top-left in game units, so Godot can place it exactly.
In game: `ArtFactory` (bikes, wheels, riders), `SpriteLimb` (parts that follow two joints), `PropArt` (props and
scenery), `ArtFactory.texture()` (particles). Every rendered class subclasses the classic one and only replaces
drawing. Collision shapes and physics are never touched. Settings → Bike art → CLASSIC brings back the
procedural art.

## Rules

- Never hand-edit the atlases or the manifest; rebuild them.
- Keep a part's region and ppu stable. If they change, the origin changes; re-pack, then check with `--hitbox`.
- Rocks and some props render light and neutral because the game tints them per world.
- Check new art with a review sheet and in game with `--level=W-L --hitbox --shots=DIR --quit-after=8`.
- Backdrop strips and ground tiles are NOT cropped: they must tile. Anything crossing an edge is built again one
  tile over (`_wrap` / `_wraps`). World palettes come from `rig.json` "worlds" (written by `dump_rig.gd` from `db.gd`),
  so re-run step 1 after changing a world's colours.

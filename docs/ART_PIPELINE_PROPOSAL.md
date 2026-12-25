# Throttle Trails — 2.5D Art Pipeline Upgrade: Audit and Proposal

Status: **BUILT (2026-12-15).** Stages 0–8 done, including the phone test; see "Implementation log" at the end.
Date: 2026-12-15 · Engine: Godot 4.7.2 (stays) · Renderer: GL Compatibility (stays)

---

## 0. Summary

**Recommendation:** model the bikes and riders in Blender, then render them side-on as **separate parts**
(frame, swing arm, fork, wheel, torso, upper arm, forearm, thigh, shin, boot, helmet…) to transparent PNG atlases.
In Godot, put the parts back together with the **same pose math the game uses today**.

Full-frame sprite sheets were considered and rejected. The bike and rider are posed by values that change every frame:
- suspension travel per wheel
- wheel spin
- rider lean and accelerate/brake lean
- landing crouch
- three trick poses that blend in and out

A full-frame sprite sheet would need a frame for every combination × 8 bikes × 16 riders. Rendered parts keep every
pose smooth and keep the crash hitboxes exactly where they are now.

Delivery is in **8 small stages** (§7). Each stage sits behind an art switch and only ships after the QA gate passes.
The first stage is a code-only refactor that changes nothing on screen: it moves the crash-hitbox pose math out of the
drawing code, so later art can never move a hitbox by accident.

---

## 1. Audit: documentation checked against the source

| Claim in the docs | What the source actually says | Action |
|---|---|---|
| HANDOVER.md: "16 bikes" | `scripts/autoload/db.gd` defines **8 bikes**: dusty, zippy, pizza, thunder, frosty, bolt, comet, lunar. Styles: dirt, scooter, pizza, chopper, snow, electric, racer, lunar | Correct HANDOVER.md (done together with this proposal) |
| 16 riders | Correct: max, luna, pip, rocco, kiko, nova, bruno, zed + 8 costume riders (bones, jack, zorp, robo, kage, jolly, clucky, lance), each with a `head` and a `trail` | — |
| "Crash hitboxes don't change when visuals change" | **Partly true, and fragile.** `bike.gd:389-390` copies `rider.head_pos()` and `rider.torso_mid()` from **RiderArt (the drawing class)** into `head_shape` / `torso_shape` every physics tick. They use the smoothed *input* lean and the landing crouch. The visual-only `drive` lean and the trick poses are kept out. The hitbox geometry therefore lives inside the art class. | Stage 0 moves it to a pure pose class (§5) |
| Ragdoll is independent | `ragdoll.gd:12-30` reads RiderArt internals: `_shoulder()`, `hip`, `peg`, `grip`, `RiderArt.ik()` | Ragdoll must read the pose class and get a sprite variant |
| All art is procedural | True. `bike_art.gd` (8 styles), `wheel_art.gd`, `rider_art.gd` (8 costume heads), `backdrop.gd`, `deco.gd`, `props.gd`, `fx.gd`, plus `shaders/crust.gdshader` and `shaders/ground.gdshader`. `assets/` has only fonts, sfx, music and branding (≈2.9 MB) | — |
| Web build possible | Only the `"Android Debug"` preset exists in `export_presets.cfg` (Gradle build on). There is no Web preset | See §9 |

### Where the bike and rider art is created (every call site)

Every one of these must switch to the new art without breaking:

| File | What it builds |
|---|---|
| `scripts/game/bike.gd:127-140, 182` | the live bike: BikeArt + RiderArt as children of the chassis, WheelArt per wheel |
| `scripts/game/ghost.gd:16-24` | best-run ghost (BikeArt + 2 WheelArt) |
| `scripts/game/ragdoll.gd:12-30` | crash ragdoll built from the RiderArt pose |
| `scripts/game/hud.gd:393-397` | Mystery Bike card on the results screen |
| `scripts/ui/garage.gd:219-230` | Bikes and Riders shop tiles |
| `scripts/ui/level_select.gd:187-194` | rider marker on the road map |
| `scripts/ui/menu_bg.gd:46-56` | home screen hero bike |
| `scripts/tools/icon_maker.gd:23-31` | app icon generator |
| `scripts/tools/rider_sheet.gd:17-26` | rider contact-sheet tool |

### Physics facts the art must respect (from `bike.gd`)

| Fact | Value / location |
|---|---|
| Wheel radius | `WHEEL_R = 21` |
| Wheel rest positions | rear `(-46, 18)`, front `(46, 18)` |
| Suspension travel | `TRAVEL = 24` px. Rear axis is vertical; front axis tilted `(-0.28, 1)` |
| Chassis frame hull | `(-36,-14) (30,-20) (40,-4) (14,8) (-24,6)` |
| Torso hitbox | capsule r 9, height 34, rotated 0.4 rad |
| Head hitbox | circle r 12 |
| Grip points by style | `(22,-32)` default; scooter/pizza `(22,-34)`; chopper `(8,-42)`; racer `(24,-26)` |
| Rider skeleton | hip `(-14,-18)`, peg `(2,8)`, thigh 20 / shin 21, upper arm 17 / forearm 18; small riders scaled ×0.88 |
| Hub positions | every tick, `art.rear_hub` / `art.front_hub` = `hub_local(wheel)` |
| Rider pose inputs | `rider.lean`, `.drive`, `.crouch`, `.trick`, `.trick_k`, `.cheer` |

None of the physics bodies, joints, shapes, layers or bike stats change in this proposal.

---

## 2. Approaches considered

| Option | How it works | Pros | Cons | Verdict |
|---|---|---|---|---|
| A. Full-frame sprite sheets | Render whole bike + rider per frame | Simplest Godot side | Combinatorial explosion (8 bikes × 16 riders × lean × suspension × tricks). Poses snap between frames. Hitbox/visual mismatch. APK size | ✗ |
| **B. Rendered cut-out parts** (recommended) | Render each rigid part separately from Blender; assemble in Godot with the existing pose and IK math | Smooth continuous poses; hitboxes unchanged; one rider body set recoloured per rider; small atlases; works on low-end Android and web | Needs a strict "rig contract" between Blender and Godot; limb joints need care so they don't show seams | ✓ |
| C. Real-time 3D in a SubViewport | 3D bike/rider meshes driven by the 2D bodies, rendered into a texture | Highest fidelity, true lighting | Skinned meshes on GL Compatibility mobile = performance risk; mixes 3D lighting with 2D world; heavier web build; larger change to menus and ghost | Later option for menus/garage only |
| D. Keep procedural, polish further | Current approach | Zero risk | Doesn't reach the "premium" look | Kept as **fallback art mode** |

---

## 3. Asset sources and licences (verified on 2026-12-15)

Rules:
- Only licences that allow commercial use and inclusion in a game: **CC0**, **CC-BY** (attribution in CREDITS.md and in-game credits), **OFL** for fonts.
- **No CC-BY-SA, NC or ND** assets in shipped files.
- Every file must have a manifest entry (§4) **before** it is committed.
- Nothing below is downloaded yet. Each "to verify" row needs its listing and files opened and checked before use.

| Need | Candidate | Licence (as listed) | Status | Notes |
|---|---|---|---|---|
| Rider base mesh + humanoid rig | [Quaternius — Universal Base Characters](https://quaternius.com/packs/universalbasecharacters.html) ([itch.io](https://quaternius.itch.io/universal-base-characters)) | CC0 1.0 | Listing verified; files to check | Free tier covers 60–70% of the pack; rigged `.blend` "Source" files are paid. Retarget-friendly humanoid rig |
| Base animations (idle, cheer, fall) for menus/ragdoll reference | [Quaternius — Universal Animation Library](https://quaternius.com/packs/universalanimationlibrary.html) | CC0 1.0 | Listing verified | 120+ clips on one rig. **No motorbike riding poses are claimed**, so riding/trick poses are authored by us (§6) |
| Alternative simple characters | [Kenney — Animated Characters 3](https://kenney-assets.itch.io/animated-characters-3), [Animated Characters 1](https://kenney.nl/assets/animated-characters-1) | CC0 1.0 | Listing verified | Only idle/jump/run clips; one user reported import problems with `.dae`. Use FBX/glTF |
| Motorcycle mesh (stylised) | [Kenney — Starter Kit Racing (Godot store)](https://store.godotengine.org/asset/kenney/starter-kit-racing/) | Listed as MIT code + CC0 models | **To verify** | Listing mentions `vehicle-motorcycle.tscn`; mesh style and detail unknown until opened |
| Motorcycle mesh (low-poly) | [Duhgless — PSX Style Low-poly Bike](https://duhgless.itch.io/psx-style-low-poly-bike) | CC0 1.0 (listed) | **To verify** | Cruiser style, not a dirt bike; a commenter reports a broken half-wheel. Same author's sibling packs don't state a licence: do not use them unless confirmed |
| Props, crates, barrels, cars for backgrounds | [Kenney — Car Kit](https://kenney.nl/assets/car-kit), [Racing Kit](https://www.kenney.nl/assets/racing-kit) | CC0 | Listing verified | No motorcycle confirmed in either kit; useful for world dressing |
| Paid fallback | CGTrader / Unity Asset Store / Superhive motorcycle packs | Royalty-free commercial EULAs (vary) | Not recommended by default | Each EULA must allow rendered output in an app; usually no redistribution of source meshes. Needs your approval and budget |
| Animations from Adobe Mixamo | Mixamo | Adobe terms: royalty-free in games; raw files must not be redistributed | **Avoid for now** | Official terms page could not be confirmed; sprite-sheet use is a grey area in community answers. Revisit only with Adobe's current terms in hand |

**Practical conclusion:** I found no verified CC0 *cartoon dirt bike* that matches our style. The reliable path for our
**8 bikes** is to model them ourselves in Blender (low-poly, stylised; they share a common chassis layout). Optionally
we start from a verified CC0 mesh. Riders use the CC0 Quaternius base mesh, with our own helmet, gear and costume-head
meshes and our own riding poses. That also keeps the game's look original.

Tools: [Blender](https://www.blender.org) (GPL; renders you make are yours). Existing open-source sprite render scripts
to learn from rather than depend on:
- [blender-sprite-render](https://github.com/coreway-labs/blender-sprite-render): headless, orthographic, RGBA
- [Sprite Sheet Generator add-on](https://extensions.blender.org/add-ons/sprite-sheet-generator/)

We write our own small script (§6) so the output matches our manifest exactly.

---

## 4. Asset manifest format

One file, `assets/art/manifest.json`, validated by `tools/validate_manifest.py`. The validator **fails the build** if:
- a listed file is missing, or a file on disk is unlisted
- a hash doesn't match
- a licence is not on the allow-list (`CC0-1.0`, `CC-BY-4.0`, `CC-BY-3.0`, `OFL-1.1`, `original`)
- a CC-BY entry has no attribution text
- any pivot or anchor is missing for its kind

```jsonc
{
  "format": 1,
  "units": { "px_per_game_unit": 4 },          // atlases rendered at 4 px per game unit (bike ≈ 100 units long)
  "sources": {
    "quaternius-ubc": {
      "title": "Universal Base Characters",
      "author": "Quaternius",
      "url": "https://quaternius.com/packs/universalbasecharacters.html",
      "license": "CC0-1.0",
      "license_url": "https://creativecommons.org/publicdomain/zero/1.0/",
      "attribution": "",                          // required when license is CC-BY-*
      "retrieved": "YYYY-MM-DD",
      "original_files": ["<exact filenames as downloaded>"],
      "notes": "Base mesh only; helmet, gear and poses are ours."
    },
    "throttle-trails": { "title": "Original work", "license": "original", "author": "Throttle Trails team" }
  },
  "assets": [
    {
      "id": "bike.dusty",                         // matches db.gd bike id
      "kind": "bike_parts",
      "source": "throttle-trails",
      "blend": "art_src/bikes/dusty.blend",       // source file, kept out of the export (see §8)
      "atlas": "assets/art/bikes/dusty.png",
      "sha256": "<filled by the render script>",
      "parts": {
        "frame":     { "rect": [0, 0, 420, 180], "pivot": [210, 120], "z": 0 },
        "swingarm":  { "rect": [...], "pivot": [...], "attach": "frame:swingarm_pivot", "follows": "rear_hub", "z": -1 },
        "fork_upper":{ "rect": [...], "pivot": [...], "attach": "frame:steering_head", "z": 1 },
        "fork_lower":{ "rect": [...], "pivot": [...], "follows": "front_hub", "z": 1 },
        "shock":     { "rect": [...], "stretch_between": ["frame:shock_top", "swingarm:shock_bottom"], "z": -1 }
      },
      "anchors": {                                // in game units, chassis space, must match bike.gd
        "rear_hub_rest": [-46, 18], "front_hub_rest": [46, 18],
        "grip": [22, -32], "peg": [2, 8], "seat": [-14, -18],
        "exhaust": [-56, -4], "swingarm_pivot": [-8, 6], "steering_head": [30, -20]
      },
      "recolor": { "mask": "assets/art/bikes/dusty_mask.png", "channels": { "r": "c1", "g": "c2", "b": "c3" } }
    },
    {
      "id": "wheel.knobby",
      "kind": "wheel",
      "atlas": "assets/art/wheels/knobby.png",
      "frames": { "sharp": [0, 0, 176, 176], "blur": [176, 0, 176, 176] },  // blur used above a spin speed
      "radius_units": 21
    },
    {
      "id": "rider.base",
      "kind": "rider_parts",
      "parts": ["torso", "pelvis", "upper_arm", "forearm", "glove", "thigh", "shin", "boot", "neck"],
      "joints": { "hip": [-14, -18], "thigh_len": 20, "shin_len": 21, "upper_arm_len": 17, "forearm_len": 18 },
      "recolor": { "channels": { "r": "suit", "g": "suit2", "b": "skin" } }
    },
    { "id": "head.helmet_mx", "kind": "rider_head", "anchor_neck": [0, 0], "hit_center": [6, -17], "recolor": { "channels": { "r": "helmet", "g": "helm2", "b": "visor" } } },
    { "id": "head.skull", "kind": "rider_head", "for_riders": ["bones"] }
  ]
}
```

`db.gd` gains one optional field per bike and rider, `"art": "<manifest id>"`. A bike or rider with no `art` entry
(or with Classic art selected in Settings) keeps the current procedural drawing. Nothing ever disappears half-way.

---

## 5. Preserving physics: the "rig contract"

1. **Pose math moves out of the art class (Stage 0).** New `scripts/game/rider_pose.gd` (`class_name RiderPose`,
   RefCounted) holds `lean`, `crouch`, `drive`, `trick`, `trick_k`, `cheer`, `grip`, `hip`, `peg`, `scale`, and
   `head_pos()`, `torso_mid()`, `shoulder()`, `ik()`. It is the same code, moved, with the same numbers.
   - `bike.gd` sets the hitbox shapes from `RiderPose`.
   - `RiderArt` (procedural) and the new `SpriteRiderArt` both **read** the pose. Neither one can write a hitbox.
2. **Golden QA baseline.** Before Stage 0, record `--qa=1..6` and `--qa=1..6 --gas-only` output.
   - Gas-only runs repeat exactly today: 1-1 = 10.88 s on several runs.
   - Stage 0 must reproduce the baseline **exactly**. Any difference means the refactor changed behaviour and is rejected.
3. **Visual nodes stay children of the chassis and wheel bodies**, exactly where BikeArt/WheelArt sit today, so they
   follow physics interpolation for free. Suspension parts (`swingarm`, `fork_lower`, `shock`) read
   `rear_hub` / `front_hub`, which bike.gd already updates every tick.
4. **Blender rig dimensions are taken from §1** (hip, peg, grip per style, limb lengths, head centre). The render script
   writes pivots and anchors into the manifest, and the validator compares them with the Godot constants. Even if a
   mismatch slipped through, it would only look wrong: the art never touches a hitbox.
5. **Debug overlay** (`--hitbox` flag) draws the head/torso shapes and the chassis hull over the art. Used for every new
   bike and rider, with screenshots attached to the stage report.
6. Flip detection, the air assist, crash reasons, checkpoints and respawn live in `bike.gd` / `game.gd` and are **not
   touched**. Stats in `db.gd` (speed, accel, mass, grip, susp, flip) are **not touched**.

---

## 6. Blender production pipeline

**Source files** live in `art_src/` (new, excluded from export, §8):
- one `.blend` per bike
- `rider_base.blend`
- `heads.blend` (helmet variants + 8 costume heads)

**Rig contract in Blender:**
- Scene units = game units. The bike is placed so the chassis origin sits at world (0,0).
- Empties mark every anchor, named exactly like the manifest keys (`grip`, `peg`, `rear_hub_rest`…).

**Camera:**
- Orthographic, side-on (looking along +Y), fixed scale (`px_per_game_unit = 4`).
- Transparent film, RGBA PNG.
- One light rig shared by every asset: warm key from the upper-left, matching the golden-hour sky; cool fill; rim light.
  This keeps all 6 worlds consistent; a per-world tint is added later by a shader.

**Look:**
- Toon / cel shading: 2–3 band ramp, plus Freestyle or inverted-hull outline at ≈2.5–3 px.
- This matches the HUD's chunky style and keeps kids' readability.

**Parts render:** `tools/blender/render_parts.py`, run headless (`blender -b file.blend -P render_parts.py`):
1. Hide everything except one part collection, render, crop to alpha bounds, record the pivot.
2. Repeat for each part.
3. Pack into one atlas per bike / rider set.
4. Write `atlas.png` + `mask.png` (recolour channels) + the manifest fragment with rects, pivots, anchors and sha256.

Each part is rendered with joint overlap (rounded ends) so rotating limbs don't show gaps.

**Wheels:**
- Render one sharp frame plus one motion-blur frame (radial blur baked in Blender).
- Godot rotates the sprite by the wheel body's angle and cross-fades to the blur frame above a spin threshold.
- No per-frame wheel animation is needed.

**Suspension:**
- The fork is split into upper (fixed) and lower (follows the hub).
- The swing arm rotates about its pivot towards the rear hub.
- The shock sprite stretches between two anchors.
- This reproduces today's procedural behaviour with rendered parts.

**Rider poses:**
- Not baked. The parts are rotated by the existing IK at runtime.
- Trick poses (superman, heel clicker, no-hands) and cheer use the same blend values as today.
- Optional later: render 3 baked "hero" poses per costume for menus.

**Colour variants:**
- One rider body atlas, recoloured by `shaders/recolor.gdshader` (mask channels → suit / suit2 / skin / helmet colours from db.gd).
- 16 riders cost one body set + 1 helmet set + 8 costume heads, not 16 full sets.

**Budgets:**
- Bike atlas ≤ 1024×512.
- Rider body ≤ 1024×512.
- Heads atlas ≤ 1024×1024.
- Mipmaps on, ETC2/ASTC compression already enabled in `project.godot`.
- Target: total new art under 12 MB in the APK.

---

## 7. Staged plan with QA gates

Every stage:
- starts from a passing build
- changes **either** physics **or** visuals, never both
- ends with the QA gate and screenshots
- waits for your approval before the next stage

| Stage | Scope | Touches physics? | Gate |
|---|---|---|---|
| **0. Pose refactor** | Create `RiderPose`; bike.gd hitboxes and ragdoll read it; RiderArt reads it. No visual change | Moves code, same numbers | QA output **identical** to the golden baseline (both bots, 48 levels) + `--rider-sheet` image identical |
| **1. Pipeline + 1 bike/1 rider** | `render_parts.py`, manifest, validator, recolour shader, `SpriteBikeArt`/`SpriteWheelArt`/`SpriteRiderArt`, `ArtFactory`, Settings → Art: Classic/Rendered. Dusty + Max only | No | Golden QA unchanged; `--hitbox` screenshots; phone FPS check; APK size delta |
| 2. All 8 bikes | 7 more bike atlases; garage, ghost, mystery card, menu, road map use ArtFactory | No | Same as Stage 1 for each bike |
| 3. All 16 riders | Helmet variants + 8 costume heads; ragdoll sprite parts | No | Same; rider sheet for review |
| 4. Obstacles | TNT, crates, barrels, saw, wrecking ball, spikes, springs, boost pads, checkpoint/finish gates, torches, stone wheel, bridge planks, boulder, loop ring art → rendered sprites; collision shapes in props.gd unchanged | No | Golden QA unchanged |
| 5. Environment | Parallax layers rendered from simple 3D set-dressing per world (rocks, palms, pines, graves, buildings, moon base) with the shared light rig; crust/ground shaders kept, textures added | No | Visual review per world, FPS check |
| 6. FX | Flipbook textures for explosion, dust, landing burst, finish fireworks and trails; existing Fx API kept | No | FPS check on phone with 2× particles |
| 7. Gameplay additions (§10) | One feature per sub-stage | Yes | New golden baseline only after your approval; both bots 48/48 |
| 8. Web export (§9) | Web preset, single-threaded | No | Desktop Chrome/Firefox + Android Chrome smoke test |

---

## 8. Exact files to modify or create

### Stage 0 (refactor; visuals and behaviour identical)
| File | Change |
|---|---|
| **new** `scripts/game/rider_pose.gd` | Pose state + `head_pos()`, `torso_mid()`, `shoulder()`, `ik()` moved from rider_art.gd |
| `scripts/game/rider_art.gd` | Read pose values from a `RiderPose`; remove the duplicated pose maths |
| `scripts/game/bike.gd` | Own a `RiderPose`; set `head_shape`/`torso_shape` from it (lines 385-390); pass it to the art |
| `scripts/game/ragdoll.gd` | `spawn()` takes the pose instead of reading RiderArt internals |
| `scripts/game/game.gd` | Pass the pose to `Ragdoll.spawn` (one line, around line 417); add the `--hitbox` debug flag |

### Stages 1–3 (bike, wheel, rider art)
| File | Change |
|---|---|
| **new** `tools/blender/render_parts.py` | Headless part renderer, atlas packer, manifest writer |
| **new** `tools/blender/README.md` | How to set up and run the Blender side |
| **new** `tools/validate_manifest.py` | Licence, hash, pivot and anchor checks |
| **new** `assets/art/manifest.json` | Asset manifest (§4) |
| **new** `assets/art/…` | Atlases and masks, added only as they are produced |
| **new** `art_src/…` | `.blend` sources |
| **new** `shaders/recolor.gdshader` | Mask-channel recolouring |
| **new** `scripts/game/art_factory.gd` | `make_bike(def)`, `make_wheel(def)`, `make_rider(def, pose)`; picks procedural or rendered |
| **new** `scripts/game/sprite_bike_art.gd` | Same public fields as BikeArt (`throttle`, `rear_hub`, `front_hub`, `setup`) |
| **new** `scripts/game/sprite_wheel_art.gd` | Sharp/blur wheel |
| **new** `scripts/game/sprite_rider_art.gd` | Same public fields as RiderArt, reads RiderPose |
| `scripts/game/bike.gd` | Lines 127-140 and 182: create art through ArtFactory |
| `scripts/game/ghost.gd` | Lines 16-24: ArtFactory |
| `scripts/game/ragdoll.gd` | Sprite parts when the rendered art is active |
| `scripts/game/hud.gd` | MysteryCard (around line 393): ArtFactory |
| `scripts/ui/garage.gd` | Lines 219-230: ArtFactory |
| `scripts/ui/level_select.gd` | Lines 187-194: ArtFactory |
| `scripts/ui/menu_bg.gd` | Lines 46-56: ArtFactory |
| `scripts/tools/icon_maker.gd` and `scripts/tools/rider_sheet.gd` | ArtFactory, so contact sheets show both modes |
| `scripts/autoload/db.gd` | Optional `"art"` id per bike/rider (no stat changes) |
| `scripts/autoload/save.gd` | Setting `"art": "rendered"` with `"classic"` fallback |
| `scripts/ui/settings.gd` | Art toggle |
| `export_presets.cfg` | `exclude_filter` for `art_src/*`, `tools/*` |
| `CREDITS.md` | Every third-party source from the manifest |
| `HANDOVER.md`, `docs/PROGRESS.md` | Updated per stage |

### Stages 4–6 (world art)
| File | Change |
|---|---|
| `scripts/game/props.gd` | Draw code of each obstacle swapped for sprites; **collision shapes untouched** |
| `scripts/game/events.gd` | Boulder and rock art |
| `scripts/game/backdrop.gd`, `scripts/game/deco.gd` | Rendered parallax layers and set-dressing |
| `scripts/game/terrain.gd`, `shaders/crust.gdshader`, `shaders/ground.gdshader` | Texture inputs per world; geometry and collision untouched |
| `scripts/game/fx.gd` | Flipbook textures behind the same function names |
| `scripts/autoload/db.gd` | Per-world art ids and tint |

---

## 9. Web export plan

1. **Preset.** Add a `"Web"` preset in `export_presets.cfg`:
   - GL Compatibility is already the renderer.
   - Thread support **off**. This has been possible since Godot 4.3 and avoids the COOP/COEP header requirement
     ([Godot web export docs](https://docs.godotengine.org/en/latest/tutorials/export/exporting_for_web.html),
     [4.3 progress report](https://godotengine.org/article/progress-report-web-export-in-4-3/)).
2. **Audio risk.** The engine sound is synthesised live in `sfx.gd` (AudioStreamGenerator). Single-threaded web builds
   have had reports of crackling audio at low FPS. Test first; if needed, add a looped-sample engine for web
   (`OS.has_feature("web")`).
3. **Input.**
   - Mouse emulates touch (already on in `project.godot`).
   - Keyboard controls already exist (WASD / arrows).
   - Tilt off by default on web, because motion sensors may need a browser permission.
   - Vibration only works on some browsers; keep the calls harmless.
4. **Saves.** `user://` maps to IndexedDB. Add a note that clearing site data wipes progress.
5. **Size and loading.** Measure the `.wasm` and `.pck` sizes, serve with gzip/brotli, and keep the default loading screen.
6. **QA.** The `--qa` flags don't apply to web builds. The headless desktop QA stays the gate. Web gets a manual smoke
   test: load, play 1-1, finish, save persists after reload, on desktop Chrome/Firefox and Android Chrome.
7. **Files touched:**
   - `export_presets.cfg` (new preset)
   - `scripts/autoload/sfx.gd` (web fallback, only if needed)
   - `scripts/autoload/save.gd` (tilt default on web)
   - `HANDOVER.md` (build command)

---

## 10. Gameplay opportunities (for Stage 7, each needs approval)

Checked against what already exists:
- flips: front/back, multiples
- trick poses: superman, heel clicker, no-hands
- wheelie popup
- perfect landing + speed burst
- loops, seesaws, springs, boost pads, conveyor belts, moving/falling platforms, collapsing bridge, stone wheel
- water, TNT chains, saws, wrecking ball, spikes, icicles, snowballs, ghosts, pumpkins, break walls, caves
- boulder chase, rockfall, slow-mo gates, background blasts

| Idea | Why it's new (not a duplicate) | Touches |
|---|---|---|
| **Stunt combo score**: chained flips + tricks + wheelie + perfect landing multiply into a combo, shown as a meter, banked on landing, lost on crash | Today each stunt only gives a fixed time bonus; there's no reason to chain | game.gd, hud.gd |
| **Grind rails / pipes** to ride along the top of | No surface you ride *on top of a thin object* exists | level_builder.gd, props.gd |
| **Wall-ride panels**: short vertical surfaces with magnet assist, like the loop assist | Loops are the only non-floor riding | props.gd |
| **Ramps that launch you into the background lane and back** (2.5D lane switch, cosmetic depth + timing) | Uses the new 2.5D art; no current depth play | props.gd, camera zone |
| **Interactive objects that react**: pushable crate stacks used as ramps, swinging logs you can hit to open paths, buttons that open gates, cannons that fire you across a gap | Today's interactions are mostly "hit = crash" or "touch = boost" | props.gd, events.gd |
| **Bike abilities** (one per bike, small and honest): double-jump hop (Lunar), short nitro on a cooldown (Comet), snow grip (Frosty), shock absorber that forgives one bad landing (Thunder) | Bikes currently differ only in stats | bike.gd (physics stage, isolated), db.gd, hud.gd |
| **Better crashes**: ragdoll with joint limits, bike parts that bounce off, a 1-second slow-mo replay of the crash, funny rider voice blips | Crash is a ragdoll + popup today | ragdoll.gd, game.gd |
| **New locations** (World 7+): Jungle Temple (vines, swinging logs), Volcano (lava geysers, rising lava chase), Junkyard (car-crusher press, magnets), Ice Factory (conveyor freezers). Each world gets 1–2 signature mechanics from the list above | Six worlds exist; new ones reuse the chunk generator | db.gd, tools/gen_levels.py, props.gd |
| **Daily challenge level** from the generator with a seeded mix of chunks | Replay value; no new art needed | gen_levels.py / main.gd |

---

## 11. Risks

| Risk | Mitigation |
|---|---|
| Rendered art looks good but doesn't match the hitboxes | Rig contract + `--hitbox` overlay + validator compares anchors |
| Limb seams on rotated parts | Overlapping rounded joints, render with padding, test the extreme trick poses |
| Performance on low-end phones | Atlases, no skinned 3D at runtime, FPS checks each stage, Classic art fallback |
| Licence mistakes | Manifest validator blocks unknown licences; no files without a verified listing |
| Scope creep | 8 stages, each approved separately; physics changes isolated to Stage 7 |

---

## 12. Decisions needed from you

1. **Approach B (rendered cut-out parts)** as the main path, with Classic procedural art kept as a fallback setting?
2. **Bike meshes:** model our own 8 bikes in Blender (recommended for an original look), or budget for a paid pack?
3. **Visual style:** toon / cel-shaded with outlines (matches the current HUD and stays kid-friendly), or a more
   realistic PBR look?
4. Approve **Stage 0** (the no-visible-change pose refactor) as the first implementation step?

Sources used for this proposal are linked inline in §3 and §9.


---

## Implementation log (2026-12-15)

| Stage | Result |
|---|---|
| 0 Pose refactor | `RiderPose` extracted. Over 20,000 random poses it matched the old maths exactly; the rider sheet is pixel-identical; QA 48/48 for both bots |
| 1 Pipeline | rig.json contract → Blender parts → atlases → manifest → validator; `ArtFactory`, `SpriteLimb`, Settings toggle |
| 2 Bikes | 8 bikes + 8 wheels (with motion-blur variant) |
| 3 Riders | 16 riders incl. 8 costume heads; ragdoll uses the same rendered limbs |
| 4 Obstacles | 20 prop parts (TNT, crates, saws, wrecker, spikes, springs, boost, checkpoint, finish, stone wheel, boulders…). Live overlays (flags, text, flames) still drawn on top |
| 5 Scenery | 20 set-dressing items for all six worlds (`props.deco`). Backdrop layers stay procedural |
| 6 FX | 6 particle textures (puff, spark, chunk, paper, drop, star) behind the same `Fx` API |
| 7 Gameplay | stunt combo meter (coins only), daily race, better crash feedback. Bike abilities, grind rails and wall rides are not built: they change physics or level design and need their own QA baseline |
| 8 Release | Web preset exported and played in a browser; Android debug APK installed on the test phone: 59 fps, 0 dropped frames while riding level 1-4 with 3D art |

Physics check after all stages: original build and new build, same bike (Thunder), all 48 levels: gas bot 48/48
in both, lean bot 47/48 in both (both fail 1-7). Totals are within run-to-run noise.

### Round 2 (2026-12-15): the parts left open above

| Area | Result |
|---|---|
| Parallax backgrounds | rendered: 4 layers × 6 worlds (`tt_backdrop.py`), the drawn silhouettes stay as the classic fallback |
| Environment / ground | rendered detail tile per world over the procedural ground pattern (`tt_ground.py`) |
| Explosions, landings, finish | rendered flipbooks (`tt_flip.py`): fireball → smoke, landing dust wave, finish star burst |
| Bike feel | more drive, 12 % more top speed, stronger and quicker lean/air control; loops 1.5× bigger with the camera zoomed out to fit. Air spin is now carried by the bike itself, which removed a hidden nose-down drift (see HANDOVER "Rules") |
| Coins | coins sit on the line a real bike rides (recorded paths, `tools/coin_paths.py`) and a 160 px magnet pulls near misses in. QA reports coins per level |
| New bike ability | nitro: stunts and coins fill a 3-charge tank, a button (or Space/Shift) fires a 1.4 s burst |
| New tricks | can-can, nothing, rock solid (now 6 in total) |
| New interactive objects | cannon launcher, floor switch + gate, nitro can; added to levels 2, 3, 5 and 6 of every world |

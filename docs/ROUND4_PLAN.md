# Round 4 — audit and plan (2026-12-19)

The user played the build and asked for: much harder levels with many more obstacles and
bigger gaps; longer levels; more levels in every world; a consistent, better-looking icon and
button set (reference: the Whisker Grid cat puzzle in `D:\Rahul\_archive\whisker-grid-old`);
and senior-level optimisation (no hangs, no leaks, clean-up). "Whatever I have not mentioned,
look into it too."

## Audit

### Levels (what the player sees as "only 100 metres")
- 6 worlds × 8 levels = 48. Gold times 16–40 s; a level is 4–6 chunks between two flats.
- World 1 is hand-written (`scripts/levels/w1.gd`); worlds 2–6 come from `tools/gen_levels.py`
  chunks (`jump`, `big_jump`, `saw_gate`, …), each chunk bot-verified on its own.
- Hazards appear one per chunk, with long flats between them: a gas-only bot finishes every
  level, and holding gas got 3 stars on 1-2 with 8 s to spare (3-star 23.5 s, run 15.8 s).
- Gaps: 200–300 units on normal jumps, 460 once (1-1 finale, with slow motion).
- `Db.LEVELS_PER_WORLD` is used everywhere (save, HUD, achievements, map), but the level map
  has exactly 8 hand-placed stops, and world unlocks (10/25/42/60/80 stars) assume 24 per world.

### UI
- `UI.button`: hard 4 px black outline and a black lip; the reference uses a darker shade of the
  face colour for the lip, a gloss strip, a coloured text outline and a springy press.
- `UI.Icon`: 25 glyphs drawn three different ways (filled polygons with black outlines, black-
  outlined arcs, plain circles), different stroke weights, some with hard-coded colours.
  This is the "inconsistent icons" complaint.
- Counters are dark slabs with white text; the reference uses light pills with ink numbers.

### Performance and robustness (to measure, not guess)
- No measurement of node/object counts across levels: a leak would only show after many rides.
- `LevelBuilder.ground_y` scans every point of every chain (O(points)) and is called per prop
  and per coin at build time; longer levels make level start-up slower.
- Every prop runs `_process`/`_physics_process` all level long, even far off screen.
- Terrain fill is one Polygon2D per chain (fine), collision is one quad per 14-unit step.

## Plan (stages, each checked before the next)

1. **Levels** — all 6 worlds generated (world 1 included, tutorial hints kept on 1-1/1-2),
   **12 levels per world (72)**, each 2–3× longer (gold ~40–80 s, 2–3 checkpoints), harder chunk
   variants (wider gaps, hazard combos: saws over landings, TNT after jumps, spike pits, crate
   fields), difficulty rising through each world and across worlds. Level map gets 12 stops;
   unlocks rescaled (0/18/40/64/90/118 of 216). Save migration keeps stars and completion,
   drops old best times/ghosts/coin ids (they belong to the old layouts).
2. **UI** — candy buttons, one icon set (white, rounded, one stroke weight, soft shade),
   light counter pills, softer panels. Same API, so every screen picks it up.
3. **Performance** — a `--perf` probe that rides levels back to back and prints node, object,
   orphan and memory counts per level (leak check); fix what it finds; faster `ground_y`;
   off-screen props stop processing; build-time measurement for the longest level.
4. **QA** — gas and lean bots on all 72 levels (Thunder), plus the starter bike on world 1;
   star times from bot times (3-star ≈ 1.1× bot), coin paths regenerated.
5. **Ship** — APK, phone install and check, docs, source zip.

Rules kept: no engine change, no deleted systems, physics untouched (levels and UI only, the
bike's handling is unchanged), small checked stages, existing docs preserved.

## Update (same day): 25–40 levels per world, world 1 first
The user then asked for 25–40 levels per world, all different and harder each time, starting with world 1.
World 1 became 40 levels (curriculum in `gen_levels.W1_PLAN`), the level map pages 10 stops at a time, and
unlocks moved to 0/30/54/76/98/120. Worlds 2–6 keep 12 levels for now; the same approach expands them next.
Result: see `docs/PROGRESS.md` round 8.


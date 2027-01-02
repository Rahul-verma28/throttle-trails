# Throttle Trails — progress (2026-12-14)

## Done
- **Core feel:** chassis plus two wheels with spring suspension, arcade drive along the ground, air control, flips counted on landing, "PERFECT" two-wheel landings, ragdoll crashes, checkpoints and quick respawn.
- **48 levels** across 6 worlds:
  - World 1 (Sunrise Canyon) is hand-built.
  - Worlds 2–6 come from `tools/gen_levels.py`, which assembles them from jump, hazard and loop chunks that passed the QA bot.
- **World hazards:**
  - Palm Bay: water, boosts, springs.
  - Frostbite Peaks: ice, icicles, snowballs that burst into powder.
  - Spooky Hollow: ghosts, pumpkins that splat, saws, break walls.
  - Neon Rooftops: belts, moving and falling platforms.
  - Moon Base: low gravity.
- **Menus:**
  - Home: living backdrop, a bike on a treadmill, PLAY, BIKES, RIDERS, a 7-day daily gift and achievements.
  - World select: cards with star locks.
  - Level select: a winding road map with 8 stops; the next level pulses and your bike hops on it; the finale is bigger.
  - Garage: 8 bikes with stat bars and 16 riders, buy and select.
  - Settings: sound, music, vibration, ghost, graphics, Classic or Easy Ride controls, left-handed layout, tilt, button size, credits and reset.
- **Round 2 (after playing the reference game on the phone, see `docs/BENCHMARK.md`):**
  - Closer, speed-aware camera that zooms out on big air.
  - Air tricks: release lean mid-air and the rider does a Superman, Heel Clicker or No Hands. A clean landing gives "-0.3s".
  - 8 character riders with costume heads and bike trails: Bones (flaming skull, fire), Jack O'Speed (pumpkin, embers), Zorp (alien, sparkle), Robo-7 (sparks), Kage (ninja, smoke), Jolly Nick (snow), Clucky (feathers), Sir Lance (knight, rainbow).
  - Mystery bike: each finish fills a garage-door meter on the results screen (+25% for a first clear, +6% for a replay). At 100% the cheapest locked bike unlocks free.
  - Set pieces:
    - `bridge` collapses plank by plank behind you while boulders fall.
    - `wheelgap` is a giant turning stone wheel.
    - `cave` is a rock tunnel with stalactites.
    - `torch` is a flickering wall torch.
    - They appear in levels 1-2, 1-6, 2-6, 3-6, 4-6, 4-7, 4-8, 5-7 and 6-3.
  - `--rider=id --bike=id` overrides for testing; `--rider-sheet=png` renders every rider and trick pose.
- **Round 3: visual overhaul and feel fixes (2026-12-14)**
  - **Air spin fix.** Before this, the springs pushed the wheels against the end of their travel in mid-air, and the physics solver turned that into nose-down spin. Holding only gas crashed on almost every jump. In the air the springs now hold the wheels at 80% travel. With no lean input, the bike also lines up gently with its flight path, and takeoff spin is capped. Holding only gas now clears all of World 1 (`--gas-only` bot mode).
  - **Sky.** Three-stop golden-hour gradient, a big sun disc with radial bloom and slow light rays.
  - **Backdrop.** Four parallax layers with atmospheric haze and warm rim light on the ridges, plus hoodoo rock spires on the near canyon layer.
  - **Terrain.**
    - `shaders/crust.gdshader` draws a bevelled crust with sand grain and pebbles.
    - An ambient-occlusion band sits under the crust.
    - The strata shader has uneven layers and diagonal cracks.
    - Grass tufts and stones sit on the surface.
  - **Rider.** Tapered outlined limbs with cel shading (base, shadow side, rim light). Knee guards, boots, gloves, jersey stripe and number panel. Motocross peak and goggles. The torso leans forward under acceleration and back on brake or wheelie; this is visual only, so hitboxes are unchanged.
  - **Bike and tyres.**
    - Telescopic forks that compress with the suspension.
    - Coil-over rear shock, finned engine, muffler.
    - Knobby tyres with laced spokes and brake discs.
  - **Juice.**
    - Metallic sawblades with rusty teeth and motion-blur arcs.
    - A drop shadow under the bike.
    - A dirt rooster tail off the rear tyre, and exhaust smoke.
    - Sparks on metal crashes.
    - Fireworks at the finish.
    - Landing shake that scales with air time.
- **Audio:** Kenney CC0 sound effects, a synthesized engine, and 7 original chiptune loops (`tools/make_music.py`).
- **Android:** Gradle template installed, `export_presets.cfg` uses `com.throttletrails.game`, launcher icons are rendered from the game art (`--make-icons=dir`).

## QA tooling
- `--qa=<world|all>`: the bot drives every level and prints `QA w-l OK/FAIL time crashes stuck_x`.
- `--level=w-l --autoplay --trace --dump`: logs the bike state, contacts when stuck, and the props and chains.
- `--preview=w-l --out=dir`: zoomed-out level shots.
- `--screen=home|worlds|levels|garage|riders|settings --shots=dir`: menu shots.

## Level-design rules learned from QA
- Ramps cost a lot of speed: about 890 px/s going in becomes about 500 at the lip. Use short gaps followed by long landing downslopes, so a short jump still lands safely.
- Every checkpoint needs at least 600 px of flat before the next jump, or a respawned bike reaches the lip too slowly.
- Never place a vertical step taller than a wheel radius (21 px). Stairs have sloped risers, and belts and seesaws have bevelled ends.
- Loose props (crates, pumpkins, snowballs) must break on contact. Otherwise the bike bulldozes them into the next obstacle and jams.
- TNT goes on the downslope after a lip, not on a flat plateau.

## Still to do
- Install and test on the phone. adb has not seen the device yet: set USB mode to File transfer, enable USB debugging, and accept the RSA prompt.
- Tune star times from real play (the current ones are placeholders near bot time).
- A first-run tutorial overlay for the youngest players (hint signs exist in world 1).

## Round 4 — camera, set-pieces, feedback (2026-12-15)
- Smart camera (game.gd `_update_camera`): speed look-ahead with ground in lower third; jump framing
  predicts the landing (ray-cast ballistic arc) and zooms to fit takeoff + landing; "camzone" group lets
  props claim the shot (loops frame the whole ring, sized by radius; chase frames rider + boulder;
  `cam` piece for designers); finish zoom-in; respawn cuts straight to the checkpoint; zoom kick on boosts/springs.
- Scripted events (scripts/game/events.gd): `chase` boulder (rubber-banded, never overtakes, only catches
  riders who stop/crash), `rockfall`, `slowmo` gate over big gaps, `blast` background TNT row, `cam` zone.
  Placed in 1-1, 1-4, 1-5, 1-6 (cave chase), 1-7, 1-8 (finale chase + boost) and via gen_levels chunks
  chase()/rockfall()/blast(); every generated finale jump has slow-mo.
- Feedback: coins fly into the HUD counter with rising pitch combos (x3+), progress bar with checkpoint
  pips and rider helmet, speed lines at top speed/boost, "GO!" on start, perfect landings give a speed burst.
- QA: 48/48 with leaning bot and gas-only bot. Stars loosened for 3-7, 4-7, 6-7 (levels got longer).
- Phone test (2026-12-15): 1-3 finished 3★ (loops framed, coins fly to counter), 1-4 finished 3★ 0 crashes (blast row fired).
  Found + fixed: Android Back quit the app from anywhere -> now pauses/resumes in a level, leaves results to the map,
  steps back through menus, closes home popups, quits only from a bare home screen (main.gd `_on_back`).
  Tilt steering had no neutral -> a phone resting at an angle leaned the bike all the time; now calibrates to how
  the phone is held before the run starts (game.gd `_tilt_zero`).


## Round 5 — rendered 2.5D art + gameplay additions (2026-12-15)
- Stages 0–8 of `docs/ART_PIPELINE_PROPOSAL.md` built: rider pose refactor; Blender pipeline; all bikes, wheels,
  riders, ragdoll limbs, obstacles, scenery and particle textures rendered from original procedural models.
  Classic art is still a setting.
- Stunt combo meter (pays coins, not time), daily race, better crash feedback.
- Fixed: the old "Lambda capture … was freed" warning on rockfall levels; the web engine-sound warning.
- Web export preset added and played in a browser; Android debug APK rebuilt.
- QA: run with `--bike=thunder` (results depend on the saved bike). Original and new builds are identical in
  pass/fail: gas 48/48, lean 47/48 (1-7).
- Phone test (I2207): 3D art holds 59 fps with 0 dropped frames while riding 1-4; the save carried over.
- Daily race pick is now stored per day (it used to change as you finished more levels).

## Round 6 — finishing the spec, bike feel, coins, nitro (2026-12-15)
- Bike: more drive and lean torque, 12 % more top speed, quicker air control; loops 1.5× bigger with the camera
  zoomed out to fit them.
- Fixed two old physics bugs found while tuning: a squashed suspension spring kept tipping the nose down in the air
  (air spin is now carried by the bike), and a wheel clipping an edge mid-jump skipped the takeoff spin cap.
- Fixed: props of a new level found the previous level's game node (coins counted on the old level; later levels
  in multi-level runs failed).
- Coins follow the recorded riding line (`tools/coin_paths.py`) and a 160 px magnet pulls near misses in.
- Rendered parallax backdrops (6 worlds × 4 layers), ground detail tiles, flipbook explosion / landing dust / finish
  burst.
- Nitro ability, three new tricks, cannon / switch gate / nitro can set-pieces in 24 levels.
- QA (Thunder): gas bot 48/48, lean bot 47/48 (1-7, same as the original build).

## Round 7 — play-test fixes (2026-12-17)
- Tilt fixed to steering-wheel (left/right) with gradual lean and a sensitivity setting.
- Pause menu: Home, Settings (over the level), Checkpoint; 3-2-1 on resume; auto-pause when the app loses focus.
- Stuck bike (on its back / hanging) returns to the checkpoint after 1.5 s.
- Garage upgrades (speed, power, grip, flip; 4 levels each).
- First-ride button names, results Home + Levels buttons, gift popup tap fix, quit confirmation, 3D world cards.
- Then: rider tiles, cave mouths, popups, upgrade layout, timed hazards shift on respawn (no endless crash loop),
  lean bot fixed. QA: gas 48/48, lean 48/48 (first time for the lean bot).
- Phone test 2026-12-18: menus, garage, ride, results OK at 55 fps. Fixed the GAS hint label side and the ghost BEST tag.
- Phone test 2: pause/settings/countdown/checkpoint/home OK. Fixed checkpoint camera during countdown; gift popup once per launch.

## Round 8 — hard mode, 40-level world 1, UI restyle, stability (2026-12-19)
- User asked for much harder, longer levels with many more obstacles, 25–40 levels per world, consistent icons in
  the Whisker Grid style, and optimisation. World 1 first.
- **World 1 = 40 levels** (`tools/gen_levels.py` `W1_PLAN`): each level has a signature obstacle — one new one per
  level up to 26, then combinations, then a finale with every obstacle. Difficulty, length (20 s → ~80 s) and
  hazard share rise every level; a warning sign stands before each new obstacle. Worlds 2–6: 12 longer, harder
  levels each (to be expanded to 25–40 next). Level map pages 10 stops at a time (arrows, swipe, dots; BOSS every
  10th). World unlocks 0/30/54/76/98/120. Save layout 3 keeps stars and "finished", resets best times and coins.
- UI: candy buttons (darker lip, gloss, springy press), one white icon set with a soft shade, cream counter pills.
- Generator rules learned from QA: run-up after slow-exit obstacles before ones that need speed or a clean landing;
  saws in a row move as a wave; timed hazards shift by a golden-ratio fraction on each respawn (every timing gets
  tried, not just two); no saw rows / saw pits on the Moon (1.5 s+ airtime makes them unfair).
- Stability: delayed effects are tweens on their own node (no "Lambda capture freed" errors), popups drop their
  resize hook, off-screen props stop processing, levels leave the tree in one step before being freed, sound stops
  before quit (Godot crashed on ~1 in 5 quits before). Leak probe (`--perf`, 12 levels in one process): nodes back
  to 21 after every level, 0 orphans, memory flat at ~107 MB.
- Coin paths re-recorded for all 100 levels (worlds 2–6 still had round-3 data). Star times from clean bot runs
  (`tools/make_stars.py`, 3-star = 3 % under the best clean run).
- QA (Thunder, gas / lean): W1 40/40 & 40/40, W2 12/12 & 12/12, W3 12/12 & 12/12, W4 12/12 & 11/12,
  W5 12/12 & 12/12, W6 12/12 & 8/12 — every level finished by at least one bot.


## Round 9 (2026-12-19/20): real skill, 200 levels, one difficulty curve

User: "most levels look very similar and easy — just hold the throttle and it completes. Make it real, hard",
expand worlds 2–6 with difficulty continuing from world 1 and rising level by level; shop UI like their reference.

- **Holding gas no longer wins.** New skill chunks in `tools/gen_levels.py`: `crusher` / `crusher2`
  (fixed-timing saw gates: stop, watch, go) and `saw_jump` (a blade hung over the arc a full-speed jump
  flies: ease off before the kicker). Every saw on the ground (`saw_gate`, `saw_row`, `saw_pit`) and
  every ghost is now a fixed-timing gate with room to stop in front of it. Calibrated on the obstacle
  bench (`gen_levels.py --test` → `wtest.gd`, `--test-levels`, `--log-air`).
- **Classic controls: no mid-air auto-levelling** (`Bike.AIR_ASSIST_CLASSIC = 0`); Easy keeps it and got
  a small brake button (crushers need a stop).
- **200 levels**: `LEVEL_COUNTS = [40, 35, 35, 30, 30, 30]`. `difficulty()` / `progress()` run one curve over
  the whole game (world N+1 starts where N ended); chunk count grows 11→25 within a world plus 4 per world;
  skill chunks grow 1→15; every 10th level and the last are bosses (+4 chunks, +2 skill). World names
  past the 11th come from per-world word lists. Moon bans airborne chunks that low gravity breaks.
  Unlocks 0/40/80/125/165/205 stars. `Save.LAYOUT = 4`.
- **QA**: the pro bot (`--pro-only`: lean bot + brakes to `botzone` speeds + waits at gates) is the bar —
  399/400 runs pass (200 levels × Dusty + Thunder; 6-22 fails only on Thunder, Dusty clears it clean).
  Gas-only fails world 1 from 1-6 on. `--controls=classic|easy` overrides the save for a run.
  `coin_paths.py` rides the pro bot and takes level keys; sample coin check 100 % on 7 levels.
  Stars from the newest pro runs (`make_stars.py`): 15 s (1-1) … ~171 s (6-30).
- **Shop** (`scripts/ui/garage.gd`): tab strip BIKES / UPGRADE / RIDERS, list cards with picture, name,
  description and a price/SELECT/IN USE button, stats of the previewed bike top-left.

## Round 10 (2026-12-20/23): icons, home screen, real engine sound, one connected map, new helmets

User: icons on every button, a livelier home page, dearer bikes/riders, lists that didn't scroll, a real bike sound,
one connected map to scroll through, better helmets.

- **Buttons**: `UI.icon_text_button`. **Home**: "Next ride" card, achievement count, wiggling gift. **Prices**: bikes x5, riders x4.
- **Scrolling**: `UI.drag_scroll` lets a drag start on any card or button (with a fling); `UI.cancel_press` keeps it from
  counting as a tap.
- **Map** (`level_select.gd`): all six worlds on one road, dragged freely; gates between worlds; only what is near the screen
  exists. Road pieces and gates are Node2D: a zero-size Control is culled by its origin, so pieces vanished.
- **Engine sound**: `tools/make_engine_sounds.py` models each engine (firing pulses -> pipe reflections -> muffler) and writes
  5 rev loops per engine to `assets/sfx/engine/`. `Sfx` adds gears, clutch slip, free revving in the air, overrun muffling and
  pops. Engines: single (dirt, snow), two-stroke (scooter, pizza), V-twin (chopper), inline four (racer), electric.
  Replaces the script synth that filled an audio buffer sample by sample every frame. After a pause every bike used to
  come back with the petrol engine; fixed.
- **Riders**: all 16 heads remodelled (`tools/blender/tt_heads.py` on the moulded shells of `tt_shell.py`), suits detailed.
  Render all riders in ONE Blender run: shader compiling takes ~30 s per process, so parallel runs are far slower.
- **6-22**: Thunder reached one jump too slowly after a crusher (not too fast, as noted in round 9). `LEAD` in
  `gen_levels.py` adds run-up for it; coin line and stars re-recorded.
- **Finger test**: `scripts/tools/ui_test.tscn` drags and taps through the map, worlds, shop, settings and achievements:
  `godot --path . --resolution 1600x720 res://scripts/tools/ui_test.tscn -- --no-gift [--shots-dir=DIR]`.
  `scripts/tools/engine_demo.tscn` plays every engine through the same ride for recording.

## Round 11 (2027-01-02): AdMob ads and Play Store preparation
- **Ads**: everything goes through `scripts/autoload/ads.gd`. Rewarded "AD: x2 COINS" on the results screen, and an
  interstitial after NEXT (from 1-7, at most every 3rd finished level, 4 minutes apart, never 3 minutes after a video).
  Never at launch or in a ride. Every player is treated as a child: child-directed, G-rated, no advertising-ID permissions
  (`addons/tt_android` removes them). Debug builds use Google's test ads; only release builds use the real units.
  `--fake-ads` tries the coin button on a PC.
- **Add-on**: Poing Godot AdMob 5.1.0 (MIT) in `addons/admob`, iOS files left out and their auto-download switched off.
- **Release**: export preset "Android Release" makes `build/ThrottleTrails-release.aab`. Keystore fields stay empty in the repo.
- **Store**: listing text, icon, banner and eight 16:9 screenshots in `store/` (Play refuses 1600x720, wider than 2:1).
- **Privacy**: `website/privacy.html` describes the ads and must be live BEFORE the ads version is released.

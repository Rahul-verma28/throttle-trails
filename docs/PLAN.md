# Throttle Trails — Game & Product Plan

Working title: **Throttle Trails** (an original 2D physics stunt-bike game).
Genre reference: time-trial physics bike games such as Moto X3M. We take the *genre* (ride, flip, beat the clock) and build our own name, worlds, bikes, riders, art, levels and sound. Nothing is copied.

Engine: Godot 4.7.2 (GDScript, 2D, GL Compatibility renderer, so the same build also runs on the web). Platform: Android first, landscape.

---

## 1. Research summary

**What the genre gets right (keep):**
- One-thumb-per-side controls: gas and brake on one side, lean back and lean forward on the other.
- Short levels (30–90 s) with a clock, 3 stars for time, instant restart, checkpoints that respawn you on a crash.
- Flips give a time bonus (around 0.5 s each), so skilled players gamble on stunts.
- Physics traps and props that react: explosive crates, saws, falling platforms, loops, seesaws.
- Plays offline, works for young kids and adults.

**What players complain about (fix):**
- Ads every 30 seconds, and paid "remove ads" that doesn't work. → **No ads in v1.** Any later monetisation must be kid-safe (Play Families policy) and never interrupt a run.
- Finish line sometimes doesn't trigger; checkpoint timer glitches. → Finish and checkpoints use wide trigger areas, and the timer is saved at each checkpoint and tested by a bot.
- Few levels (about 22). → 6 worlds × 8 levels at launch, built from a reusable piece library so new worlds are cheap.
- Bikes are cosmetic only. → Bikes have real, small, honest differences (speed, grip, flip speed, weight) shown as bars.

**What a 6-year-old needs:** big buttons, no reading required, an *Easy Ride* mode (auto-gas, only two lean buttons), funny crashes (cartoon ragdoll, stars around the head, no blood), lots of colour and unlockables.
**What a 40-year-old needs:** a fair clock, tight physics, a ghost of their best run to race, hard 3-star times, flips that matter.

## 2. Pillars
1. **Feel first.** The bike must be instantly readable: lean rotates fast in the air, landings are forgiving if wheels touch first, crashes only happen when the rider's head or body hits.
2. **One more try.** Restart is one tap and under 0.3 s. Checkpoints are frequent. Every run teaches something.
3. **Show-off moments.** Flips, loops, near misses, explosions behind you, slow-motion on big landings.
4. **Fair for everyone.** Easy Ride for kids, 3-star times and ghosts for experts.

## 3. Core loop
Pick level → ride (gas, brake, lean, flip) → collect coins → finish → stars by time (minus flip bonus) → coins unlock bikes and riders, stars unlock worlds → next level or retry for 3 stars.

## 4. Controls
| Input | Mobile (Classic) | Mobile (Easy Ride) | Keyboard |
|---|---|---|---|
| Gas | right-side big button | automatic | ↑ / W |
| Brake / reverse | right-side button | — | ↓ / S |
| Lean back | left-side button | left button | ← / A |
| Lean forward | left-side button | right button | → / D |
| Restart | HUD button | HUD button | R |

Options: swap sides (left-handed), button size, tilt-to-lean, vibration.

## 5. Physics feel targets
- Chassis + two wheels as Godot rigid bodies, joined by pin joints with a motor on the rear wheel; 120 Hz physics.
- Air control: leaning sets a target spin rate (not raw torque), so flips are consistent: one backflip in ~0.9 s on the default bike.
- Ground control: leaning back while on gas lifts a wheelie; leaning forward helps climb.
- Crash only if the rider's head/torso hits solid ground or a hazard.
- Flip detection: count full 360° rotations while airborne; award on clean landing.
- Perfect landing: both wheels down within 0.15 s at a small angle → popup and small boost.

## 6. Content at launch
### Worlds (locations), 8 levels each
| # | World | Twist | Unlock |
|---|---|---|---|
| 1 | Sunrise Canyon (desert mesas) | tutorial ramps, first loop | free |
| 2 | Palm Bay (beach, piers, sea) | water = splash crash, bouncy boats, boost pads | 10 ★ |
| 3 | Frostbite Peaks (snow) | slippery ice, rolling snowballs, falling icicles | 25 ★ |
| 4 | Spooky Hollow (night, pumpkins) | swinging lanterns, crumbling graves, ghosts | 42 ★ |
| 5 | Neon Rooftops (city night) | rooftop gaps, conveyors, jump pads | 60 ★ |
| 6 | Moon Base (space) | low gravity, giant flips | 80 ★ |
Next updates: Lava Works, Candy Kingdom, Jungle Ruins (piece library already supports them).

### Hazards and props (piece library)
Ramps, kickers, hills, bumps, stairs, gaps, loops, half-pipes, boost pads, jump pads, TNT crates (chain explosions), spinning saws, falling platforms, seesaws, smashable crates and barrels, breakable wooden walls, swinging wrecking balls, moving platforms, water, ice, conveyors, coins, checkpoints, finish gate.

### Bikes (8)
Dusty (starter dirt bike), Zippy (light scooter: quick, flips fast, slow top speed), Thunder (heavy chopper: fast, stable, slow flips), Comet (racer: top speed), Bolt (electric, silent hum, great grip), Pizza Rocket (delivery scooter, kid favourite), Frosty (snow bike with studded tyres: ice grip), Lunar Hopper (space bike: floaty, best flips). Stats: Speed, Acceleration, Grip, Flip.

### Riders (8)
Max, Luna, Rocco, Pip (kid), Nova, Bruno, Kiko, Captain Zed (astronaut). Cosmetic: suit colour, helmet design, visor. Unlock with coins or achievements.

## 7. Progression and economy
- Stars: 1 for finishing, 2 and 3 for beating time targets (set by bot runs + margin).
- Coins: pickups in levels (first collection only counts once per coin per level, so no grinding exploit), +bonus per new star.
- Bikes 0–6,000 coins; riders 0–3,000 coins; a few unlocked by achievements (e.g. "Do 100 flips").
- Daily gift box (coins), 20 achievements.
- No ads, no purchases in v1.

## 8. Things you didn't mention that a real game needs
- Easy Ride mode for young kids; left-handed layout; button size; tilt option.
- Ghost of your best run, personal bests, total flips and crashes stats.
- Pause menu, settings (sound, music, vibration, controls, quality), credits.
- Tutorial hints in level 1-1 (icons, no reading).
- Save system with backup; offline play.
- App icon, splash, privacy policy (no data collected), Play Families policy compliance if we target kids.
- Performance: 60 fps on low-end phones; particle quality setting.
- Accessibility: colour-blind safe hazard colours (hazards always have black/yellow stripes, not just red), no flashing lights.
- Haptics on landing, crash, coin.
- Level QA bot: an autopilot rides every level to prove it can be finished, and gives par times.

## 9. Art and audio direction
- Clean vector cartoon style drawn by code (crisp at any screen size, tiny download): gradient skies, 3–4 parallax layers per world, thick outlined bikes and riders.
- Ground: filled polygon with a coloured top band (sand, grass, snow, neon edge) and patterned body.
- Effects: dust and snow puffs, sparks, splash, explosion with smoke, confetti at finish, speed lines, slow-motion on big landings.
- Sound: synthesised engine that follows RPM and throttle, Kenney CC0 impacts and UI sounds, upbeat music tracks (CC0/CC-BY, credited).
- Font: Fredoka (OFL).

## 10. Technical architecture
- `scripts/autoload/` — `Save` (progress, settings, atomic file + backup), `Sfx` (pooled players, engine synth), `Db` (bikes, riders, worlds).
- `scripts/levels/` — one file per world with level definitions as lists of pieces. `level_builder.gd` turns pieces into terrain, collision, props.
- `scripts/game/` — `bike.gd`, `rider.gd` (draw + ragdoll), `hud.gd`, `cam.gd`, props.
- `scripts/ui/` — home, world map, level select, garage, riders, results, settings.
- Everything procedural: no hand-made scene files needed beyond the entry scene.
- QA: `--autoplay` bot rides levels headless and prints results; `--shots` saves screenshots.

## 11. Milestones
1. **Core feel**: bike, terrain, camera, controls, crash/respawn, finish, timer, flips. Bot drives a test level.
2. **Level system**: piece library, world 1 levels, checkpoints, coins, stars.
3. **Menus**: home, world and level select, results, pause, settings.
4. **Content**: 6 worlds, 48 levels, 8 bikes, 8 riders, garage.
5. **Juice**: sound, music, particles, slow-mo, popups, haptics, ghost.
6. **Ship-ready**: Android export, phone test, icon, splash, privacy, performance pass.

## 12. Success metrics (once on Play)
D1 retention > 40%, average session > 8 min, level 1-3 completion > 90% (tutorial works), crash rate < 0.5%, rating > 4.5.

## 13. Risks
- Physics jitter on cheap phones → fixed 120 Hz step, tuned masses, CCD on wheels, bot regression runs.
- Level difficulty spikes → bot par times + star margins, Easy Ride mode.
- Scope → piece library first, worlds second; ship 6 worlds, add more in updates.

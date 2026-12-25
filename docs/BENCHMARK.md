# Benchmark: playing the genre leader on the phone (2026-12-14)

I played the reference stunt-bike game (the Moto X3M app on the test phone) as a new player: home screen, level map, a full level, results and the bike shop. This is the product review that drives the next build. We copy ideas, not assets.

## What the leader does well (keep or adopt)
| # | Observation | Why it works | Our status | Action |
|---|---|---|---|---|
| 1 | Camera is close: the bike fills about 1/8 of the screen width | Readable and punchy; kids see the rider clearly | Ours sits too far out | **Zoom in about 30%**, zoom out only on big air or high speed |
| 2 | Winding level map: numbered nodes on a road, chained locks, special nodes | A sense of journey, so you "travel" through a world | 4×2 grid | **Road-map level select** with an animated path |
| 3 | Mystery bike behind a garage door fills with each finished level (27% → …) | An always-visible next goal, a strong reason for "one more level" | None | **Mystery bike meter** on the results screen, reveal animation at 100% |
| 4 | About 30 themed characters (skeleton with flaming skull, ninja, alien, pumpkin, Santa, robot, chicken, Frankenstein, elf…) | Kids collect characters and the themes are funny | 8 riders, all helmet-style | **16 riders with costume heads** plus **bike trails** (fire, sparkle, rainbow, bubbles) |
| 5 | Dense set pieces: giant stone wheels, collapsing bridge that dumps boulders, torches, checkpoint lamps, water | Something new every few seconds | Good hazard list; fewer dramatic moments | **Rolling stone wheel**, **collapsing bridge with boulders**, **animated torches**, **checkpoint lamp** turns green |
| 6 | Enclosed spaces: cave ceilings and rock framing above the track | Depth and drama, never empty sky | Open sky only | **Cave/ceiling sections** drawn above the track |
| 7 | Hero rider pose "superman" on the home screen | Says "stunts!" at a glance | Static rider | **Trick poses in the air** (superman, no-hands, heel-clicker) for bonus time; hero pose in menus |
| 8 | Results show the 3 star times explicitly | Clear goal | Already done | keep |

## Pain points in the leader (our opportunities)
- **Full-screen video ad in the middle of a level**, plus a permanent banner covering the bottom fifth of the screen. Our game has **no ads**.
- 0 stars for a slow but complete run with no encouragement. Ours awards coins on every finish and gives Easy Ride to young players.
- Shop currency is stars; without them you watch ads. Ours uses coins you earn by riding.
- Small text and cluttered corners. Ours uses big chunky buttons.

## Build order (PM priority = player impact ÷ effort)
1. Close camera with speed and air zoom-out (high impact, small effort)
2. Trick poses and bike trails (high, medium)
3. Riders 8 → 16 with costume heads (high, medium)
4. Mystery bike meter on the results screen (high, small)
5. Road-map level select (medium, medium)
6. Set pieces: rolling stone wheel, collapsing bridge with boulders, torches, checkpoint lamp (medium, medium)
7. Cave ceiling sections (medium, small)

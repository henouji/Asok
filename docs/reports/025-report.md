# Report 025: four towers unlocked by milestones

Rules: "Corners" and "Unlocks" in `docs/GAME_DESIGN.md`. Shots: `docs/shots/025/` (real renders, `scripts/shot_milestones.gd`).

## Bot, seeds 1..1600

| | win rate | turns per fight |
|---|---|---|
| nothing unlocked | 75.2% | 6.01 |
| **all four unlocked** | **74.8%** | 6.20 |

Monster HP is unchanged: the new towers add choice, not power.

After joining the Witch's build (seeds 1..1200): the Knight wins 75.6% with all four unlocked. The Witch wins 76.6% with them and 76.5%
without.

## Each new tower alone

Every Tower card is this one, 600 to 800 seeds each. No Tower cards at all: 56.2%. Dragon Roost 69.2% and Shrine 75.3% by the same
method.

| Tower | first idea | now |
|---|---|---|
| Frost Tower | 52.5% (nothing on a pass, 1 turn) | 68.3% (4 damage on a pass, 2 turns) |
| Storm Spire | 65.5% (1 / 4 per trap) | 69.8% (2 / 5 per trap) |
| Catapult | 69.5% (no damage) | 75.5% (2 damage per trap) |
| Portal | 64.7% (a bot that put it anywhere) | 78.1% (a bot that puts it across from Start) |

## Milestones, share of 1,600 runs with nothing unlocked that met each one

| Tower | runs |
|---|---|
| Frost Tower | 80% |
| Storm Spire | 67% |
| Portal | 46% |
| Catapult | 15% (this bot mostly walks around Elites) |

## Checks
- 219 tests pass, 17 of them new. One compares the forecast with the real move in 1,500 random set-ups.
- `smoke_ui`: 6 of 6 runs, 169 move previews, 0 wrong. `smoke_playback`: 0 errors in all 6 parts.
- Not played by hand.

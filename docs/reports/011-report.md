# Report 011: Battery and Banner towers

Rules: "Corners" in `docs/GAME_DESIGN.md`. Shots: `docs/shots/011/` (CPU previews; one frame was also
checked with the real renderer, in software).

## Bot, seeds 1..2000

| | enemy HP per fight won | win rate | turns per fight |
|---|---|---|---|
| before (Shrine and Forge) | +55% | 75.7% | 9.12 |
| four towers | +55% | 68.2% | 8.32 |
| four towers | +50% | 72.8% | 8.05 |
| **four towers (chosen)** | **+45%** | **76.6%** | 7.71 |

The win rate drops at the same enemy HP because a level-up now offers the Shrine half as often.

## Each tower alone (+45%)

Every Tower card is this one, as long as a corner can still take it.

| Tower cards | win rate | turns per fight |
|---|---|---|
| none | 44.7% | 7.92 |
| Banner | 53.0% | 7.71 |
| Forge | 58.2% | 7.54 |
| Battery | 80.0% | 6.38 |
| Shrine | 89.3% | 9.33 |
| Forge, Battery and Banner (no Shrine) | 66.2% | 7.11 |

- **The Shrine is still the strongest.** It was left unchanged. The Battery is a real second choice, so
  skipping Shrines costs less than before: 66.2% against 76.6% here, 37.1% against 75.7% in report 010
  (the bot and the enemy HP differ between the two, so compare them loosely).
- **The Banner looks weakest.** The bot aims for it simply, so a player who plans the next landing should
  get more out of it.

## Banner and sets (+50%)

| | win rate | sets per run | set landings per fight |
|---|---|---|---|
| sets of two next to a Banner | 72.8% | 3.18 | 2.49 |
| always sets of three | 72.5% | 2.61 | 2.37 |

More sets, no real change in wins, so the rule stays.

## Doubled shots at the boss

In 1692 boss fights the second shot of a Banner ended 15, and none of those was a Cannon. The bot rarely
builds Cannons, so this says little about a player who saves 3 Charge for a doubled one (60 damage).

## Checks
- 144 tests pass; `tests/test_towers.gd` is new.
- `smoke_ui`: 6 of 6 runs, 132 ghost previews checked, 0 wrong. `smoke_playback`: 0 errors in all 6 parts.
- New options: `check_full_run.gd -- --towers battery,banner` and `--worth shrine=0`; `shot_towers.gd`.
- Not played by hand.

# Report 009: sets, three of a kind on one side

Rules: "Sets: three of a kind on one side" in `docs/GAME_DESIGN.md`. Shots: `docs/shots/009/` (CPU
previews; not checked in a browser).

## Bot, seeds 1..2000

| | win rate | turns per fight |
|---|---|---|
| before, enemy HP +30% per fight won | 69.7% | 8.01 |
| new bot, bonuses set to 0, +30% | 66.0% | 8.18 |
| sets, +30% | 79.3% | 6.88 |
| sets, +35% | 73.8% | 7.21 |
| **sets, +40% (chosen)** | **71.0%** | 7.55 |
| sets, +45% | 66.5% | 7.87 |
| sets, +50% | 61.0% | 8.18 |
| sets, +55% | 57.6% | 8.42 |

- The usual 200 seeds give 67.0% before and 73.5% after; 2,000 seeds are the steadier measure.
- The bot now places spaces to complete sets. That alone, with no bonus, costs it 3.7 points, so
  the bonus is worth about 13 points at +30%.
- **Sets are easy to get.** 98% of runs end with one, and every won run does. A run ends with about
  3 Attack sets, 0.3 Defend sets and 0.2 Charge sets, and lands on a set 2.8 times per fight.
- The bot rates Attack highest, so the family split says little about what a person would build.
- To make sets rarer or weaker, change `SET_SIZE` or the three bonuses in `core/balance.gd`.

## Checks
- 109 tests pass, 11 of them new (`tests/test_sets.gd`).
- `smoke_ui`: 6 of 6 runs, 117 ghost previews checked, 0 wrong. `smoke_playback`: 0 errors; its
  set-up fights now start with an Attack set so the bonus is played too.
- Not played by hand.

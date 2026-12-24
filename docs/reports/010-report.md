# Report 010: level-ups shape the ring

Rules: "Level up" in `docs/GAME_DESIGN.md`. Shots: `docs/shots/010/` (CPU previews; not checked in a
browser).

## Bot, seeds 1..2000

| | enemy HP per fight won | win rate | turns per fight |
|---|---|---|---|
| before, the bot as it was | +40% | 71.0% | 7.55 |
| before, bot takes towers first | +40% | 78.5% | 7.61 |
| new cards, bot takes towers first | +40% | 84.5% | 8.00 |
| new cards | +50% | 78.0% | 8.79 |
| **new cards (chosen)** | **+55%** | **75.7%** | 9.12 |
| new cards | +60% | 72.5% | 9.48 |
| new cards | +65% | 69.3% | 9.75 |

- **Why +55%.** It is within 5 points of the old bot's 71.0%, and within 3 of the 78.5% that the same
  tower-first play got from the old rules. The old bot took fills and upgrades before towers; with a
  tower on every offer, towers first is the better play, so the bot now does that.
- **Towers decide runs, the Shrine most of all.** At +40% the bot wins 84.5% with towers first and
  57.2% when it rates upgrades and sets level with a Forge and leaves Shrines alone. At +55% that
  second bot wins 37.1%. A player who skips Shrines will find the game much harder than before.
- Fights are longer: 9.1 turns instead of 7.6.

## Cards taken

| Card | Offered | Taken |
|---|---|---|
| Upgrade | 8160 | 2371 (29%) |
| Swap | 4051 | 435 (11%) |
| Demolish | 2057 | 0 |
| Expand | 2052 | 0 |
| Shrine | 4047 | 2752 (68%) |
| Forge | 4113 | 2602 (63%) |

- The bot never takes Demolish or Expand because it rates them low. Made to like them, it wins about
  the same (75.9% and 74.9%), so they are neither traps nor strong.

## With and without swaps (+55%)

| | win rate | sets per run | set landings per fight |
|---|---|---|---|
| with | 75.7% | 2.68 | 2.87 |
| the bot never takes a Swap | 75.8% | 2.52 | 2.71 |

- Swaps add a few sets but no wins, so Swap stays at 50% and the set bonuses are unchanged.

## Checks
- 117 tests pass; `tests/test_level_up.gd` is rewritten for the new rules.
- `smoke_ui`: 6 of 6 runs, 128 ghost previews checked, 0 wrong, 4 swaps each with an undo first.
  `smoke_playback`: 0 errors in all 6 parts.
- New options: `check_full_run.gd -- --no-swaps`, `shot_level_up.gd`.
- Not played by hand.

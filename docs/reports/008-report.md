# Report 008: a new space after every win

Rules: "A new space after every win" in `docs/GAME_DESIGN.md`. Shots: `docs/shots/008/` (CPU
previews, as in earlier reports; not checked in a browser).

## Bot, seeds 1..200

| | before | after |
|---|---|---|
| win rate | 63.0% | **67.0%** |
| filled spaces at the end of a run | 16.4 | **17.6** |
| plots left | 3.6 | 2.4 |
| turns per fight | 7.66 | 8.08 |
| damage taken per fight | 9.96 | 10.14 |
| Warden share of deaths | 47% | 39% |

New spaces: 750 taken (186 upgraded, 205 replaced a space), 0 skipped. By kind: Attack 530,
Buff 181, Charge 22, Defend 17.

- **Filled spaces used to be undercounted.** The bot counted only Attack, Defend and Charge, so it
  printed 14.7 where the ring really ended at 16.4. It now counts buffs too.
- **Enemy HP per fight won is 30%, not the planned 15%.** The picks make the ring much stronger.
  Over 2,000 seeds: 15% gives 82.8% wins, 20% 78.2%, 25% 73.4%, **30% 69.7%**, 35% 61.9%, 40% 57.9%
  (before the change: 61.0%).
- **Skipping every pick now wins only 33%** (200 seeds), so a weak ring falls behind fast.
- The bot likes Attack best and never skips, because a ring always has something weaker to replace.
  Its picks say little about which cards are fun; that needs a person playing.

## Checks
- 95 tests pass, 10 of them new (`tests/test_win_pick.gd`).
- `smoke_ui`: 6 of 6 runs, 12 picks offered (taken and skipped). `smoke_playback`: 0 errors.
- New options: `check_full_run.gd -- --runs N --skip-picks`, `smoke_playback.gd -- --part 0..5`.

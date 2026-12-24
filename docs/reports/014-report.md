# Report 014: map stakes

The second step of the design audit. Until now the route hardly mattered: a random one won 74.1% of bot runs
and a planned one 75.0%. Shots: `docs/shots/014/` (CPU previews, `scripts/shot_elites.gd`).

- **Monsters are shown on the map**, all different within a row, no Brute in row 1. Point at one for its HP.
- **HP grows by map row**, +20% each, not by fights won. Resting no longer weakens the monsters after it.
- **Elites**: +25% HP and a trap already built. Beating one also gives a choice of two towers, or skip.
  At least one per map, from row 3 on, and always a route around them.

## Does the route matter now?

Seeds 1..2000 each, without Swaps. The bot fights the same way in every row; only the route differs.

| Route | win rate | Elites fought per run |
|---|---|---|
| **planned: looks ahead, takes Elites when healthy** | **70.8%** | 0.47 |
| planned, never an Elite | 70.2% | 0 |
| any Fight over a Rest | 67.0% | 0.58 |
| any Elite in reach | 65.6% | 0.90 |
| any Rest over a Fight | 64.4% | 0.43 |
| random | 63.6% | 0.52 |

- Planning is worth about 7 points over a random route; it was under 1.
- 0.6 points between "when healthy" and "never" is too small to call: Elites are a fair gamble, not a must.
- Before this change the bot won 72.6%. The Warden causes 42% of the losses (it was 40%).

## Elite strength

Seeds 1..800, planned / never / always an Elite:

| Elite | planned | never | always |
|---|---|---|---|
| +50% HP, a trap | 67.0% | 69.4% | 61.5% |
| **+25% HP, a trap** | 70.9% | 69.8% | 64.8% |
| +35% HP, no trap | 72.6% | 69.8% | 71.7% |
| +25% HP, no trap | 72.7% | 69.8% | 72.9% |

Without the trap, always taking them is as good as choosing, so there is no decision. (In the first row the
bot took Elites from 60% HP, in the others from 70%.)

## Checks
- 162 tests pass; 4 are new.
- `smoke_ui`: 6 of 6 runs, 133 ghost previews checked, 0 wrong. `smoke_playback`: 0 errors in all 6 parts.
- New bot option: `check_full_run.gd -- --map plan|safe|fight|elite|rest|random`.
- Not played by hand.

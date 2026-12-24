# Report 013: reroll tokens

Rules: step 2 of "A fight turn" in `docs/GAME_DESIGN.md`, decided 2026-12-22. Until now the code still gave
a free reroll every turn. Shots: `docs/shots/013/` (CPU previews).

- Start a run with 2 tokens, hold at most 3. Passing Start gives 1, landing on it gives 2. They carry over
  between fights. A reroll costs 1, once per roll, and either die can then be used.
- A Double Step's second roll can be rerolled too, for another token.

## Monster HP

| | before | now |
|---|---|---|
| Slime / Brute / Hexer / Shover | 18 / 26 / 20 / 22 | 14 / 20 / 16 / 18 |
| Warden | 40 | 48 |
| growth per fight won | +40% | +20% |
| Warden after five fights won | 120 | 96 |

Turning down only the growth also got the win rate back (+10%: 71.2%), but then the Warden caused just 13%
of the losses. Weaker early monsters and a tougher Warden keep it the main threat.

## Bot

| | win rate | turns per fight | rerolls per fight | losses to the Warden |
|---|---|---|---|---|
| before (report 012) | 74.2% | 7.30 | 6.4 | 39% |
| tokens, old monster HP | about 46% | 8.0 | 1.7 | not measured |
| **tokens, new monster HP** | **72.6%** | 6.28 | 1.4 | 40% |

"Before" and the last row are seeds 1..2000 (its last two columns: seeds 1..1000); the middle row is seeds 1..500.

## Is a reroll a decision now?

Same new HP, seeds 1..1000, without Swaps:

| The bot | win rate |
|---|---|
| spends a token whenever a reroll helps at all | 53.7% |
| almost never rerolls | 46.7% |

The bot that saves its last tokens for turns where a reroll helps a lot wins 72.6%, so when to spend matters.

## Checks
- 158 tests pass; 3 are new. Six older tests assumed the old monster HP and now read it from the game.
- `smoke_ui`: 6 of 6 runs, 171 ghost previews checked (tokens too), 0 wrong. `smoke_playback`: 0 errors in all 6 parts.
- New options: `check_full_run.gd -- --reroll 8,5,2` (how much a reroll must help, by tokens held) and `--from N`.
- Not played by hand.

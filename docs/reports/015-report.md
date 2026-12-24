# Report 015: Block, sets, skipping and towers

Step 4 of the design audit. Shots: `docs/shots/015/` (CPU previews, `scripts/shot_block.gd`).

- **Half your Block stays** after each landing. It used to vanish, and 70% of it never stopped any damage.
- **Defend set:** while it stands, damage your Block stops hits the monster. **Charge set:** you can hold 4 Charge.
- **Skipping** a new space gives a reroll token.
- **Towers:** Shrine heals 1 / 15% (was 2 / 25%), Battery lands for 4 a gun (was 5), the Wizard Tower does
  3 / 7 per hit (was 2 / 6), and landing on a Forge also gives 1 Charge.
- The Block badge now shows what you will have after the move, not only what the traps take.

## Bot, without Swaps

| | before | now |
|---|---|---|
| Win rate (2,000 runs) | 70.8% | **75.0%** |
| Losses to the Warden | 42% | 46% |
| Random route on the map (1,000 runs) | 63.6% (2,000 runs) | 70.9% |

Monster HP is unchanged: the next step makes monsters harder and is balanced as a whole.

## Do builds hold up?

1,000 runs each, always taking that kind of space when it is offered:

| Build | win rate |
|---|---|
| Buff spaces first | 76.3% |
| Charge first | 74.7% |
| Attack first | 74.0% |
| Defend first | 73.4% (55% in the audit, which used free rerolls and other monster HP) |

## Towers

800 runs each, with only that tower on offer:

| Tower | audit | now |
|---|---|---|
| Battery | 80% | 81.9% |
| Shrine | 89% | 79.4% |
| Forge | 58% | 76.4% |
| Banner | 53% | 71.9% |
| Wizard Tower | 55% | 71.6% |
| Oil Cauldron | 55% | 70.9% |
| Dragon Roost | 71% | 70.6% |

The gap between best and worst went from 36 points to 11. The audit's column was measured on older rules, so
compare the order and the gap, not single numbers.

## Not solved

Skipping every new space wins 17.5% of runs. The token makes one skip worth thinking about; it doesn't make a
small ring a plan.

## Checks
- 165 tests pass, 3 of them new; two older ones now expect the new rules.
- `smoke_ui`: 6 of 6 runs, 141 move previews checked (now Block too), 0 wrong. `smoke_playback`: 0 errors in all 6 parts.
- New bot option: `check_full_run.gd -- --likes D=20` (how much it likes a kind of space).
- Not played by hand.

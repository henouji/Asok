# Report 012: Wizard Tower, Oil Cauldron, Dragon Roost and Ballista

Rules: "Corners" and "More buff spaces" in `docs/GAME_DESIGN.md`. Shots: `docs/shots/012/` (CPU previews).

## Bot, seeds 1..2000

| | enemy HP per fight won | win rate | turns per fight |
|---|---|---|---|
| before (four towers, report 011) | +45% | 76.6% | 7.71 |
| with the four new pieces | +45% | 70.2% | 7.61 |
| **with the four new pieces (chosen)** | **+40%** | **74.2%** | 7.30 |

The likely reason for the drop at +45%: with seven towers, a level-up offers the Shrine and the Battery,
the two strongest, less often.

## Each new tower alone (+45%, Ballista included)

Every Tower card is this one, as long as a corner can still take it.

| Tower cards | win rate | turns per fight |
|---|---|---|
| none | 43.2% | 7.87 |
| Wizard Tower | 54.5% | 7.72 |
| Oil Cauldron | 55.1% | 7.71 |
| Dragon Roost | 70.9% | 6.81 |
| Battery | 80.0% | 6.37 |

Report 011 has the Banner (53.0%), Forge (58.2%) and Shrine (89.3%), measured without the Ballista.

## The Wizard Tower's rule changed

| Wizard Tower alone (+45%) | win rate |
|---|---|
| 2 / 6 per Charge, nothing without Charge (the first idea) | 34.6% |
| the same, with a bot that saves Charge for it | 36.2% |
| 4 / 12 per Charge, with that bot | 40.5% |
| 3 / 8, and the same again per Charge | 59.8% |
| **2 / 6, and the same again per Charge (chosen)** | **54.5%** |

The bot rarely holds Charge when it gets there, and a tower also costs it an upgrade. A player who plans
for the tower should get more out of it.

## Not measured
- What the Ballista is worth by itself.

## Checks
- 155 tests pass; 11 of them are new, in `tests/test_towers.gd`.
- `smoke_ui`: 6 of 6 runs, 141 ghost previews checked, 0 wrong. `smoke_playback`: 0 errors in all 6 parts.
  Both now build the new pieces.
- Not played by hand.

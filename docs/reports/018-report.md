# Report 018: upgraded buff spaces and the Recruit card

Rules: "Level up" and "Upgraded buff spaces" in `docs/GAME_DESIGN.md`. Shots: `docs/shots/018/` (CPU previews).

## Bot, seeds 1..2000

| | win rate | turns per fight |
|---|---|---|
| before (report 017's build) | 75.8% | |
| upgrades only, no Recruit card | 75.2% | 6.02 |
| **upgrades and Recruit (chosen)** | **75.8%** | 6.02 |
| a bot that takes nearly every Archer it can | 74.5% | 6.07 |
| a bot that takes nearly every Cannon it can | 69.3% | 6.37 |

- Monster HP is unchanged, since the win rate is.
- The last two bots also take that space after wins when it is offered, so they show a whole Archer or Cannon
  ring, not the Recruit card alone.
- **Cannons suit a player who saves Charge.** This bot spends Charge as it goes and rates Cannons low, so left
  to itself it never takes a Recruit: Cannon (0 of 1315 offered) and rarely a Recruit: Archer (33 of 1372).

## Also fixed
- The floating damage of a Cannon shot split into the wrong parts ("10 + 10" for 20 damage from 2 Charge).

## Checks
- 182 tests pass, 9 of them new.
- `smoke_ui`: 6 of 6 runs, 121 move previews and 33 quit-and-continues, 0 wrong. `smoke_playback`: 0 errors in
  all 6 parts.
- Not played by hand.

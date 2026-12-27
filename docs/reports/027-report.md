# Report 027: a quieter fight screen

The user, 2026-12-27: "The screen is too cluttered". Real screenshots: `docs/shots/027/` (`scripts/shot_declutter.gd`).

- **Labels.** A roll used to put up to eight bubbles round the wall. Now the board shows a number at each space the dice land on.
  Nudges, traps, kegs and locks speak when you point at them. A tap can't point, so the first tap on a blue space shows its price.
- **The roll's results are buttons** (`scenes/choice_button.gd`) where the Roll button was: number, gain, price. The mouse on one lights
  up only its space, and the mouse on a space lights up its button. The dice and the spaces can still be clicked. The damage is
  the move's total from `Combat.forecast`, so guns passed on the way count. Reroll moved to the left of them.
- A click in the first quarter second is ignored, so clicking to speed up the roll can't take a move.
- **Top bar:** level, "+damage" and the turn, wins and seed line are gone; reroll tokens are bigger. The counters are in the pause menu.
- **The headline over the cards** ("LEVEL UP!") is above the ring, not on it.
- **The Knight's portrait** goes down to the belt.

## Checks
- `smoke_ui` checks that each result has one button leading to the space the board lights, and plays some moves with it.
- `smoke_tutorial` now and then failed at "goal: a click goes on", because one slow frame could use up its wait. It now waits for the bubble.
- Not played by hand; the touch behaviour is not tried on a real touch screen.

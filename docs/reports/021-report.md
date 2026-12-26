# Report 021: the tutorial

A new run now teaches itself. The knight says one short thing at a time in a bubble, with an arrow at what it is about.
Real screenshots: `docs/shots/021/`.

- **`scenes/tutorial.gd`** lies over the run screens. `LESSONS` is the order, `_is_due` says when each one fits,
  `_say_now` has the words. A lesson either waits for a click or goes once you did what it asks.
- **The first dice are set** by `RunState.begin_tutorial` (numbers in `core/balance.gd`), so everyone meets a Charge, a reroll and
  a big shot in two turns. A run with a typed seed keeps its own dice.
- **Newcomers only:** off for good once a first fight is over (won or lost) or with "Skip tutorial". Someone who has
  settings or a saved run from before the tutorial never gets it. A switch in Options brings it back.
  Bots and scripts play without it, and no longer write to the player's settings file.

## Checks
- `scripts/smoke_tutorial.gd` (new) plays the first fights with simulated clicks and does what each bubble asks: 0 wrong. It also
  closes the game in the middle, skips, and uses the switch.
- 190 unit tests (4 new), `smoke_ui`, `smoke_menu` and `smoke_playback` pass.
- Not played by hand, and not tried in the web build.

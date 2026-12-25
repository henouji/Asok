# Report 017: saving a run, and the defeat screen

Two of the smaller findings of the design audit. Shots: `docs/shots/017/` (CPU previews, `scripts/shot_defeat.gd`).

- **The run is saved after every action.** The start screen offers Continue and New run. A fight goes on at the same
  spot with the same dice to come, so closing the game can't undo a bad roll.
- **The defeat screen** shows the trap that did it, the monster's HP left and the ring you built. New run starts at once.
- How it is stored: `core/save_file.gd` writes every variable of the run, board, map and fight. Raise its `VERSION` when a
  rules change makes older runs unplayable; they are then dropped.

## Checks
- 173 tests pass, 4 of them new. One saves and reads back three whole runs after every step and compares them with the same
  runs played without saving.
- `smoke_ui` now quits and continues every eleventh step: 35 times, 0 wrong. 136 move previews, 0 wrong.
- `smoke_playback`: 0 errors in all 6 parts.
- Started as the game itself, it wrote the run and continued it on the next start.
- Scripts and tests never write to the player's file.
- Not played by hand, and not tried in the web build.

## Still open from the audit
- Sound, and more content: Cannon and Archer upgrades, more towers, a second act.

# Report 020: sound effects

The game had no sound at all. It now has 50 sounds in 58 files, all made from code.

- **Fights:** dice, steps, each gun and tower, hits, Block, kegs, tokens, levels, sets, every kind of trap, each thing a
  monster does, the win and the fall. They follow the playback, also when it is sped up.
- **Dice:** six different rolls, never the same one twice in a row (David, 2026-12-26: the first one sounded monotonous).
- **Around fights:** steps on the map, buttons, picking and placing cards, the rest, victory and defeat screens.
- **Volume:** a Sound row in Options (main menu and pause menu), saved with the other options.
- **How it works:** `scripts/make_sfx.py` (numpy) writes `art/sfx/*.wav`; `Sfx.play("name")` in `scenes/sfx.gd` plays one.
  Pitch varies a little on sounds that repeat, from the global random numbers, so a seed plays the same as before.

## Checks
- 186 tests pass, 4 of them new: each sound the screens name has its file and no file goes unused; the volume; silence in tools.
- `smoke_ui`, `smoke_menu` and all 6 parts of `smoke_playback`: 0 wrong.
- Web build in Chromium: button, step and dice sounds start after the first click, at the level they should have.
- A recorded fight peaks at -4.8 dB, so nothing clips.
- Claude can't listen to them. They were checked by level and spectrum only, so how they feel is open.

## Not built
- Music.

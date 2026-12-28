# Report 031: sound effects from recordings

All 58 effect files are made anew. They were built from plain tones and noise; David chose to have them redone with
real recordings, like the music (2026-12-28).

- **What you hear now:** real dice thrown on a table, boots on stone, shots and thumps for the cannons, wood, stone and
  metal for the wall and the traps, fire, pouring and bubbling for the cauldron, animals and voices for the monsters.
  Tunes (a level, a set, a win, the end screens) are played by the orchestra of the music.
- **What stayed:** names, takes, when each one plays, and about how loud each one is. A die still lands when it
  touches the ground on screen.
- **Where they come from:** 100 recordings in `scripts/sfx_sources/`, all CC0 according to the package they come from
  (`SOURCES.md` there). They are not part of the exported game.
- **How it works:** `scripts/make_sfx.py` cuts, layers and filters them into `art/sfx/*.wav`.

## Checks
- 248 tests pass. `smoke_menu`: 0 wrong.
- A recorded run from menu to boss peaks at -3.5 dB with music and effects, so nothing clips.
- Claude can't listen to them. They were checked by level, length and timing.

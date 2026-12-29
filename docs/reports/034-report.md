# Report 034: music for the Frozen Keep

The Frozen Keep has music of its own (David, 2026-12-29); it shared the Rampart's until now. Same orchestra of recorded
instruments as report 029, with colder ones in front: celesta, glockenspiel, high strings and choir over low brass.

- **Map** (2:06): slow, for celesta, harp and flute, with a very quiet stretch for glockenspiel and choir.
- **Fights** (1:37 and 1:31): a fast chase with calling horns, and a heavy stomp in three with tuba and trombones. They take
  turns, whichever monster you meet.
- **Frost Dragon** (1:52): brass and choir in a limping five beats. In the middle everything freezes and the map's theme comes back.
- **A theme that mirrors the Rampart's:** there it leaps up, here it falls.
- **How it works:** `music` in `core/worlds.gd` is what a world's track names start with; `Music.for_run` puts it in front.
  A new world needs its `_map`, `_fight_1`, `_fight_2` and `_boss` files, or `""` for the Rampart's.
- The main menu keeps its fanfare. The tunes for a win and a defeat are still the same in both worlds.

## Checks
- 251 tests pass, 1 of them new; `smoke_menu`: 0 wrong.
- Web version in Chromium: all four tracks load and play, and the map track goes on where it was after each fight.
- Claude can't listen to it. Checked instead: no melody note clashes with its chord, the finished tracks sound the written
  chords in 215 of 216 bars, no click where a loop starts again, loudness like the Rampart's tracks.

## Good to know
- The four tracks add 6 MB to the web version's download (14 MB `index.pck` now, next to the engine's 10 MB).
- Not tried on a phone or in Safari.

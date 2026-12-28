# Report 029: music

The game now has music: five tracks for a small orchestra. The instruments are recordings of real ones, from the free
MuseScore_General sound font (MIT licence, `art/music/LICENSE.txt`). A first version built from plain tones sounded
8-bit and didn't fit the theme (David, 2026-12-28).

- **Main menu** (1:40): a fanfare for horns, trumpets and strings, in a major key and with a tune of its own, so that it
  sounds nothing like the map (David, 2026-12-28).
- **Map** (2:00): a calm walk for harp, flute, oboe and strings. Also at rest spaces and while you pick cards after a win.
  After a fight it goes on where it was.
- **Fights** (1:43 and 1:36): a march, and a gallop in six. They take turns, so two fights in a row never sound the same.
- **Boss** (1:47): a grinding low line, brass, choir, timpani and big drums.
- **One tune in three of them:** the leap from A up to D opens the map track, the march uses it too, and it comes back
  slow and dark in the middle of the boss track.
- **Changing over:** the old track fades out, then the new one fades in. A win, a defeat and the end screens keep their
  short tunes, with the music out of the way.
- **Volume:** a Music row in Options, next to Sound. Each is on its own bus now (`default_bus_layout.tres`).
- **Another window or tab:** the music stops and goes on when you are back.
- **How it works:** `scripts/make_music.py` (numpy, fluidsynth, ffmpeg) writes `art/music/*.ogg`; `Music.play("map")` in
  `scenes/music.gd` plays one. In the web version `scenes/music_web.gd` gives the tracks to the browser, because the
  engine's own way there stopped the game while it decoded, left a gap in the loop and played on in a hidden tab.

## Checks
- 248 tests pass, 5 of them new. `smoke_menu`: 0 wrong.
- Web version in Chromium: starts after the first click, stops when the page reports it is hidden (simulated), loops, changes track.
- Claude can't listen to it. Notes were checked against their chords, instruments by level, pitch and timing.

## Not checked
- A real phone, and Safari: versions without Ogg support stay without music.

## Not built
- Music of its own for the Frozen Keep.

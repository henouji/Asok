# Report 029: music

The game now has music: four tracks, all made from code. The band suits a wooden toy castle: lute, recorder, fiddle,
horn, low strings, choir and hand drums.

- **Map** (1:50): a calm walk in three. Also on the main menu, at rest spaces and while you pick cards after a win.
  After a fight it goes on where it was.
- **Fights** (1:39 and 1:31): a march and a jig. They take turns, so two fights in a row never sound the same.
- **Boss** (1:37): low strings, war drums and a choir.
- **One tune in three of them:** the leap from A up to D opens the map track, the march uses it too, and it comes back
  slow and dark in the middle of the boss track.
- **Changing over:** the old track fades out, then the new one fades in. A win, a defeat and the end screens keep their
  short tunes, with the music out of the way.
- **Volume:** a Music row in Options, next to Sound. Each is on its own bus now (`default_bus_layout.tres`).
- **Another window or tab:** the music stops and goes on when you are back.
- **How it works:** `scripts/make_music.py` (numpy, ffmpeg) writes `art/music/*.ogg`; `Music.play("map")` in
  `scenes/music.gd` plays one. In the web version `scenes/music_web.gd` gives the tracks to the browser, because the
  engine's own way there stopped the game while it decoded, left a gap in the loop and played on in a hidden tab.

## Checks
- 247 tests pass, 5 of them new. `smoke_menu`: 0 wrong.
- Web version in Chromium: starts after the first click, stops when the page reports it is hidden (simulated), loops, changes to the fight track.
- A recorded run from menu to boss peaks at -2.2 dB with all sounds, so nothing clips.
- Claude can't listen to it. Notes were checked against their chords, instruments by level and pitch.

## Not checked
- A real phone, and Safari: versions without Ogg support stay without music.

## Not built
- Music of its own for the Frozen Keep.

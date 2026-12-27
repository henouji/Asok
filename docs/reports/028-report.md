# Report 028: fights and the map are easier to read

The user, 2026-12-27: "Do all 5", to a list of things to polish. This is the first three. Real screenshots:
`docs/shots/028/` (`scripts/shot_readable.gd`).

- **The buttons are off the wall.** Roll, the results, Reroll and Throw are in the bottom right corner, beside the ring.
  At the bottom middle they hid part of the wall in 145 of 368 views tried (every place on three rings, one and two dice).
- **The whole ring always shows.** The camera no longer leans in on the knight, which pushed the near corner off the screen.
  The 24-space ring is about as big as before on average (50 pixels a unit, was 51). A long, lopsided ring is about 6% smaller, so
  that its corner stays clear of the buttons. The zoom, pan and turn are as they were.
- **The bubble over the monster has one thing**: the move and the worst it can cost you, for example spikes and -10 HP. It is bigger. The
  damage that cancels a Brute's Big Spikes is a smaller second line. Point at it or tap it for the whole rule in words.
- **Map rewards are on a badge** on the front edge of each space, drawn over the monsters. An Elite's badge has the tower too.
- The practice game's bubbles moved to the left, away from the buttons, and two of its texts follow the new places.

## Checks
- 243 unit tests, `smoke_menu`, `smoke_ui`, `smoke_tutorial` and all 11 parts of `smoke_playback` pass.
- `smoke_ui` now also checks that no space of the wall lies under a button: 453 views, none covered.
- The tap on the bubble was tried with a simulated touch, not on a real touch screen. Not played by hand, not tried in the web build.

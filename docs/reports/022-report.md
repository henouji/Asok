# Report 022: the tutorial is a practice game

Replaces report 021, where tips came up during the first real run. Real screenshots: `docs/shots/022/`.

- **`core/training.gd`**: the ring, the map (Slime, Shover, campfire, Brute) and the set dice of the practice run. It is a normal
  `RunState` with `training` on: the knight can't fall and nothing is saved.
- **`scenes/tutorial.gd`**: the lessons. They now show in the practice game only.
- **`scenes/trained_screen.gd`**: the end, with what a real run adds, and a button that starts one.
- The Options switch is gone. "How to play" on the main menu has a "Practice game" button instead.

## Checks
- `scripts/smoke_tutorial.gd` plays the whole practice game with simulated clicks, then skips it as a newcomer and as someone
  with a saved run: 0 wrong.
- 189 unit tests, `smoke_ui`, `smoke_menu` and `smoke_playback` pass.
- Not played by hand, and not tried in the web build.

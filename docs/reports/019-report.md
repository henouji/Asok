# Report 019: the main menu, and pausing

The start screen was a form: a paragraph of rules, a seed field and two loose options. There was no way back to it
during a run. Real screenshots: `docs/shots/019/` (`scripts/shot_menu.gd`, needs a display or xvfb).

- **Main menu** (`scenes/start_screen.gd`): Continue with the saved run's HP, level and fights won, New run, How to play,
  Options, Quit. Behind it a siege plays: the knight walks the wall, the cannons fire, a new monster comes when one falls.
- **New run asks first** when it would end a saved run.
- **Pause menu** (`scenes/pause_menu.gd`): Esc, or the button beside the "?", on the map, in a fight and at a rest.
  It stops a fight in the middle of its playback.
- **Panels** share `scenes/overlay.gd`. A new option is one `row()` in `scenes/options_panel.gd`.
- The seed field is at the bottom right, and is empty again after each run. It used to keep the last seed, so pressing
  Start twice played the same run.

## Checks
- `scripts/smoke_menu.gd` (new) goes through both menus with real key presses and clicks: 0 wrong.
- The unit tests, `smoke_ui` and `smoke_playback` pass.
- Not played by hand, and not tried in the web build.

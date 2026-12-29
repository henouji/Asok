# Report 032: touch and the web version

The user, 2026-12-27: "Do all 5", to a list of things to polish. This is the fifth: touch and the web version needed a proper check. Built on report 028.

## What was wrong, and now works
- **The seed could not be typed on a phone.** The web export's keyboard support was off, so tapping the field opened nothing. It is on, with the number keys.
- **A tap on the map marched at once.** With a mouse you see a monster's HP and prize by pointing. At a fork the first tap now shows them, the second goes.
- **No zoom or pan without a mouse.** Two fingers pinch to zoom in, then one drags. Pinching out puts the view back.
- **A move was made when the finger touched down**, so a pinch would have started one. Taps now count when the finger comes up.
- **Help said "click", "wheel" and "point at".** It says "tap" and "pinch" once a finger was used.
- **Held upright, the game is a thin strip.** The page now asks to turn the phone.

`scenes/touch.gd` tells a finger from a mouse. Godot also sends each tap as a mouse click. In a browser a finger that slides a little
also sends real mouse moves, which would have paid for a nudge on the first tap. So after a touch, mouse moves count again only after a real click.

## What already worked
- Buttons, cards, sliders, menus and the monster's bubble answer to taps.
- A run, unlocks and settings survive closing the page; a lost run is gone after a reload.
- The Frozen Keep runs in the web version.

## Checks
- In the exported web version, in headless Chromium the size of a phone, with taps only: the whole practice game, and a whole Frozen Keep run up to the beaten boss
  (the knight had 400 HP, so that the run would reach the end).
- New: `scripts/smoke_touch.gd` (real touch events on the map and in a fight) and `tests/test_touch.gd`. 250 unit tests, `smoke_ui`, `smoke_menu`, `smoke_tutorial` and
  all 11 parts of `smoke_playback` pass.
- **Not tried on a real phone:** how the phone's keyboard looks over the game, how pinching feels, whether spaces are big enough for a thumb, and how fast it runs.
- iPhones were not tried at all.

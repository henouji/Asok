# Report 004: the hero plate

**Play it:** https://homeserver.tail1b4894.ts.net/asok/  (tailnet only; try `?seed=123`)
**Built from commit:** `c80f2ad` (branch `sleepytoken/hero-plate`). Only this report's update came after it.
**Not checked: the live link.** As in 003, the fresh build is in `build/web`, the folder the link serves. There is no browser here, and the 3D view is still unseen. Every shot is a CPU preview.
**Godot:** 4.8. The `godot` wrapper on the PATH points its data folder at the read-only `/opt/godot-data`, so I ran `/opt/godot/godot` with a scratch data folder that links to the installed templates. Nothing was downloaded.

## Changed during the work (asked for while I built)
- **The hero plate is at the top, not the bottom.** The Roll button stays at the bottom, in the middle. The log strip sits just under the plate, with its tail pointing up at the face. The hint moved to the bottom left.
- **The board is a diamond.** The camera now turns 45° round the board (it was 25°) and still looks 55° down. The ring's square now reads as a diamond, with Start at the top corner.
- **You can move the camera:**
  - right-drag (or middle-drag) or the arrow keys / WASD to pan;
  - the mouse wheel or + / − to zoom;
  - R to go back to the automatic view.
  - It works during playback too. A small line at the bottom right says how.
  - Your pan and zoom sit on top of the automatic view, so the camera still follows the knight. Zoom is held between 0.5× and 1.6×, and the pan stays within about half a ring's width.

## Changed after the first report (asked for in review)
- **Space tags only where you can land.** "7 dmg", "+6 Block" and "+1 Charge" now show only on the spaces your dice can land on, plus the space under the mouse. Before the roll, the board has no tags.
- **A rounded voxel island** replaces the flat green square:
  - big grass cubes (4 model cubes each) with a wobbly round edge and a few yellow flowers;
  - grass, then dirt, then stone underneath, tapering to a point, so the keep floats in the sky;
  - trees and rocks on the grass, kept well outside the moat so they can't hide the walls from any side;
  - five puffy clouds drifting slowly around and below it.
  - It is seeded by the board's size, so the same board always gets the same island. The moat, bank and courtyard are unchanged.
- **Made in another session and committed together with this work** (I didn't write these):
  - an enemy plate at the top right (HP bar, name, BOSS badge); the hero plate is narrower to make room, and the pill over the enemy's head is gone;
  - the camera turns in quarter turns to stay behind the knight, and the CPU painter was changed to match.
  - Tests, bot and smoke scripts were run with these in.

## What was built
- **Hero plate** (a full-width strip at the top):
  - the knight's face, a small voxel portrait painted from the same knight model;
  - a gold star on the face with the number of levels banked (hidden at 0);
  - "Lv N" under the bar;
  - a big HP bar with "24/30".
- **Block** is a blue armour plate on the HP bar, with a small shield and "+6". It grows in when gained and shrinks away when used. Hits take the blue first, then the red.
- **Charge is 3 gunpowder kegs** (`Balance.CHARGE_CAP`): lit kegs have a sparking fuse; empty slots are pale.
  - "next shot +N" shows next to them (hidden at 0).
  - Gaining Charge: a keg drops into its slot with a small bounce.
  - Spending Charge on a nudge, or losing it to Rot: the kegs puff away.
  - **When a cannon fires:** the lit kegs puff and roll along an arc into the cannon on the board. The cannon then fires with a bigger recoil, more smoke, a powder flash and a bigger ball for each keg. The damage number reads as its parts ("7 + 10").
  - A primed Attack's kept keg stays lit, with a gold ring and "kept!".
- **Ghost preview:** when you hover a die or a target space:
  - the HP you'd lose flashes, and so does the Block that would soak hits;
  - the number becomes "24 → 19";
  - kegs you'd spend blink, and kegs you'd gain blink in;
  - "next shot" shows the new number in purple;
  - the "-N HP" board labels are unchanged.
- **Log:** a slim speech bubble under the plate, as wide as its text. Rolls were never written to the log, so nothing needed removing. The fight's opening "Roll the dice." is hidden because the hint already says it.
- **The right panel is gone.**
  - Event cards slide in from the right edge, flip up, then after about 3 s tuck away into a small gold tab with the card count. Hovering the tab slides them back out.
  - Reward cards appear on the right as before.
  - Turn, fights won and seed are a thin line at the top right, under the plate.
- **The board's open area** (`Board3D.FIT_RECT`) is now the full width, from under the log strip down to the top of the Roll button. The 90% rule uses it.

## Choices made alone (and why)
- **Where the Block plate sits:** it starts at the end of the red. If HP + Block would pass the end of the bar, it slides left over the red. This is the simplest way to keep it always visible and "on the end of the bar" without changing how long the red is.
- **While reward cards show,** the board's open area leaves out the right column, so the cards don't cover the ring. This is the only time the open area is narrower.
- **What the ghost preview predicts:** it follows the same steps as a real move. That covers:
  - Block from Defend+ passes and Block soaked by hazards;
  - Charge from Charge+ and Forge passes, the nudge cost, Rot, a Charge landing, and an Attack landing (primed or not);
  - heals from Start and Shrine.
  - It does not predict event cards (unknown until drawn).
  - Kegs show the net change: if you pass a Charge+ and then fire, you see only the kegs that end up gone.
- **The empty Roll slot:** when there is no button (while picking or during playback), a pale slot with two dim dice keeps the bottom row in shape.
- **The portrait** is painted once on the CPU, from a lower, front-on angle. The CPU painter's sprite cache now includes the camera angle, so the portrait can't mix up its cubes with the board's.
- **Web export:** `build/*` is now excluded. A fresh import had pulled old camera-study images from `build/camera/` into the pack (569 KB). Without them it is 282 KB again.
- **Removed** the old crystal pips, the shield badge and the right-hand "YOU" panel code. Nothing else used them.

## Tests
Re-run at `c80f2ad` (everything above included): same results as below.
- `godot --headless --path . --script res://tests/run_tests.gd`: **70 tests, 0 failed.**
- **Bot, 200 seeds:** output **identical** to 003, line for line:
  - win 56.0%, 7.92 turns/fight, 1.13 levels/fight;
  - 10.98 damage/fight (9.07 passing, 1.90 landing);
  - 88 deaths, 52% of them to the boss.
- `scripts/smoke_ui.gd`: 6/6 runs reach an end screen. **New:** before every move it takes the ghost preview, then checks it against what really happened: HP, max HP and Charge, on moves without an event card. Result: **132 moves checked, 0 wrong.**
- `scripts/smoke_playback.gd`: 228 actions with animated playback, 0 mismatches, no script errors. 30 kinds of event were played (keg drops, puffs and the roll into the cannon included).
- Rules and numbers: nothing in `core/` or `balance.gd` changed.

## Shots (docs/shots/004/, all looked at; CPU preview)
- 01 a fight: Block plate "+6", 1 keg, a level star;
- 02 dice with a target hovered: "24 → 19", the lost chunk and the Block flashing, a spent keg blinking;
- 03 a die hovered: the kegs it would spend;
- 04 event cards sliding in;
- 05 the cards tucked into the tab;
- 06 a Wall in a boss fight;
- 07 a won fight with the "Rewards (3)" button;
- 08 the reward cards;
- 09 placing a reward;
- 10 a grown board with 3 kegs ("next shot +15").

What I fixed after looking:
- the tucked cards showed bits of text through the tab (now a separate small tab);
- the slide shot had already finished sliding (it is now held mid-way).

## What goes wrong / what is left
- **Still unseen in real 3D:** the new 45° view, camera dragging, the keg flight lining up with the cannon, the cannon's bigger blasts.
- **Only the camera itself changed for the diamond.** The fit and the 90% rule work the same as before. Labels at the bottom tip of the ring can sit close to the Roll button.
- The enemy's floating name pill can overlap the board tags at the back corner (as in 003).

- **The island is unseen in real 3D,** like the rest. In particular, the clouds and the underside depend on the lighting.

## Questions for you (simple words)
- Do you like the island's size, or should there be less grass around the moat?
- Do you want more trees, or fewer?
- Is the HP bar big enough at the top, or should the plate be shorter?
- Is the Block plate easy to read as "armour", or would you like it in front of the red instead?
- Should the event cards tuck away faster or slower (now about 3 seconds)?
- For the camera, is pan and zoom enough, or do you also want to turn the board?
- Should right-drag be the pan button, or would you prefer left-drag on empty ground?
- Is the bottom-left hint in a good place now that the plate is at the top?

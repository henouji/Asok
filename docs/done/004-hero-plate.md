# 004: the hero plate (your HP, Block and Charge)

## Task
Replace the fight screen's "YOU" panel with a **hero plate** along the bottom of the screen, and
let the 3D board use the freed space. Charge becomes **gunpowder kegs** that load the cannons.
Work in `/home/henouji/projects/Asok`, on a new branch `sleepytoken/hero-plate` made from
`sleepytoken/voxel-look`.

Read these first:
- `docs/reports/003-report.md`, including "After the report" (camera, cannons, space tags);
- `scenes/fight_screen.gd` and `scenes/ui.gd` (today's HUD).

**This brief changes how the game looks, never how it plays.** No rule or number in `core/` or
`balance.gd` changes. The tests and the bot must give the same results as at the end of 003.

Everything below was decided with the user. Where something small is still open:
- pick the simplest option that fits;
- write the choice and the reason in `docs/reports/004-report.md`.

## Layout: one wide strip at the bottom
```
|                                                            |
|                (3D board, full width)                      |
|                                                            |
|  ( log: Attack: 7 damage. Hexer builds Rot. )              |
| +--------------------------------------------+ +--------+  |
| |[face]  HP ##############====---   24/30    | |  ROLL  |  |
| | Lv 2*  [keg][keg][   ]   next shot +10     | |        |  |
| +--------------------------------------------+ +--------+  |
```
- **Hero plate**, bottom-left, as wide as the screen allows next to the Roll button:
  - the knight's face (a small voxel portrait);
  - the level, with a **gold star badge** on the face showing "Levels banked" (hidden at 0);
  - a big chunky HP bar with "24/30";
  - the gunpowder kegs (see below).
- **Roll button**: at the right end of the bottom row, the same height as the plate.
- **Log**: a slim speech-bubble strip just above the plate.
  - **No log lines for rolls.** The dice show the roll, so the log never says what was rolled.
- **The right panel goes away.** The right side stays clear for the board:
  - **event cards** slide in from the right edge when drawn, then tuck away;
  - **reward cards** appear on the right after a win (the same cards as today);
  - turn, fights won and seed go in a thin line at the top right.
- The **enemy's** name, HP and plan stay floating above its head (unchanged).
- The camera's open area (`Board3D.FIT_RECT`) grows to the new free space: the full width,
  down to the top of the log strip. The 90% rule (at least 90% of the board's spaces on screen)
  uses the new area.

## Block: an armour layer on the HP bar
- Block shows as a **blue layer over the end of the HP bar**, with a small shield and "+6".
- Hits eat the blue first, then the red, so it is plain that Block soaks damage before HP.
- When Block is gone the layer shrinks away; when gained it grows in.

## Charge: gunpowder kegs
- Charge shows as **3 keg slots** (`Balance.CHARGE_CAP`): filled kegs are lit, empty slots are dim.
- Next to them: **"next shot +N"**, where N is the extra damage the kegs add to the next cannon shot
  (`ATTACK_PER_CHARGE` × kegs). Hidden at 0 kegs.
- **When a cannon fires:** the lit kegs empty with a puff and roll into the cannon. The blast and
  the cannonball get bigger with each keg. The damage number reads as its parts ("7 + 10").
- A primed Attack that keeps a keg shows that keg staying lit.
- Gaining Charge (Charge spaces, Charge+ pass, cards): a keg drops into its slot.

## Ghost preview on hover
When you hover a die or a target space:
- the HP bar shows the damage you'd take as a **flashing chunk** (blue armour first, then red),
  with "24 → 19";
- the kegs show what you'd **gain** (a keg blinks in) or **spend** (lit kegs blink).
The "-N HP" labels on the board stay as they are.

## Not in this brief
- Any change to rules or numbers.
- The enemy's floating HUD, the map, rest, start and end screens.

## Rules
- Work only in `/home/henouji/projects/Asok`, on `sleepytoken/hero-plate`. Commit in small
  checkpoints; each message ends "prompt 004; checkpoint". Never push, never touch `main` or any
  other folder.
- No custom shaders; the Compatibility renderer, as before.
- Don't change `docs/GAME_DESIGN.md`; put design problems and suggestions in the report instead.
- Write questions for the user in the report in simple words, one thing each.

## Done means
- All tests pass headless; the bot's 200-seed numbers match 003.
- `scripts/smoke_ui.gd` and `scripts/smoke_playback.gd` pass.
- The shots in `docs/shots/004/` have been looked at: a fight, dice with a hovered target
  (ghost preview), an event card sliding in, rewards, a won fight.
- The web build is exported from the final commit, and the link and commit are at the top of
  `docs/reports/004-report.md`.
- This brief is moved to `docs/done/`.

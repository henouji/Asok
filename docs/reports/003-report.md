# Report 003: the voxel look

**Play it:** https://homeserver.tail1b4894.ts.net/asok/  (tailnet only; try `?seed=123`)
**Built from commit:** `79c2d6d` (branch `sleepytoken/voxel-look`), with the new camera, space tags and cannons. Only this line of the report came after it.
**Real 3D was never seen.** This machine has no GPU and no X server. I tried a software renderer: I fetched Xvfb and Mesa packages into `build/` (inside the repo, nothing system-wide), but this session's safety check blocked running them. I stopped there, removed the folder, and used the CPU previews (Part 6) for every shot. The 3D code runs headless without errors, and the 3D camera uses the same maths as the CPU preview. But lighting, shadows, materials and every animation are **unseen**. Your browser play test is the first real look.
**Godot:** the `godot` on the PATH is **4.8**. As in 002, I ran it with `XDG_DATA_HOME` pointed at a scratch folder that links to the installed 4.8 templates, because `/opt/godot-data` is read-only. Nothing was downloaded for the export.
**Not checked: the live link.** `~/www/asok` and port 8094 don't exist for the user I run as. The fresh build is in `build/web`, the folder the link serves. A temporary local server on that folder returned 200 for `index.html`, `index.wasm`, `index.pck` and `index.js`. There is no browser here.

## After the report: camera (asked for in play test)
- **Angle:** 25° round and 55° down (was the classic 45° / 35° isometric view, whose near walls hid their spaces). You picked it from five painted angles.
- **Zoom and follow:** the camera is closer, but never so close that less than **90% of the board's spaces** are on screen (outside the side panel and the bottom bar). It checks this every frame and zooms out as needed; at most it zooms to 55% of the whole-ring view. It follows the knight while it marches, leaning a little toward the courtyard. When you pick a die, it widens just enough to show every target. When you place a reward, it shows the whole ring. It never shows empty sky past the ring's edge.
- The enemy's name and plan stay on screen even when the enemy is out of view.
- Board badges (hazard numbers, locks, target labels) now slide apart instead of overlapping, by at most 60 px so each stays near its space. Effect tags sit just under their icon.
- **What a space does is now shown** (asked for in play test):
  - each Attack, Defend and Charge space has a small tag on its front edge: "7 dmg", "+6 Block" or "+1 Charge";
  - "+" spaces have a gold tag that adds the pass bonus ("10 dmg  pass 2");
  - the Attack number includes your current Charge, so it is what landing there would deal now.
- **Attack spaces are cannons** (asked for in play test): an iron cannon on a wooden carriage, aimed at the monster. Attack+ is a brass cannon on a red carriage. When you land on Attack, it recoils, puffs smoke and lobs a cannonball at the monster; the hit lands when the ball arrives. Passing an Attack+ fires a smaller shot. The icons now sit on the inner half of each space (the cannon pokes over the courtyard edge) and the knight stands on the outer half, so it no longer hides the icon.
- **The other icons stand up and are bigger:** an upright sword, shield and crystal, each two cubes deep. They always face the camera side, whichever side of the ring the space is on. The "+" versions are gold (gold-cored sword, gold-rimmed shield, a crystal cluster on a gold band).

## What was built
All seven parts of the brief. Rules and numbers are unchanged.
- **Part 1, the event log:** `Combat` now fills `combat.events`, an ordered list of small dictionaries, on every player and enemy action. The rules still resolve instantly; the events only describe what happened. They cover:
  - roll, each step and back-step, pass and land, teleport;
  - hits both ways, Block, Charge, heal, banked levels;
  - Wall stop and Wall break, Rot, Ooze;
  - enemy moves and windups, shove, build and strengthen, locks;
  - the event space moving, intent, cards, win and death.
- **Part 2, models:** 31 voxel models as text-layer data in `art/models/` (board, hazards, markers, actors).
  - `art/voxel_mesh.gd` builds one `ArrayMesh` per model and caches it. It skips hidden faces, uses vertex colours, and adds a soft dark edge on side faces through a tiny edge texture. Glow parts go in a second, unshaded surface.
  - 1 board space = 8×8 cubes.
- **Part 3, the 3D fight board:** `scenes/board3d.gd` in a `SubViewport` behind the 2D HUD.
  - A fixed isometric orthographic camera, framed to fit the ring, in daylight: a sky colour, one sun with shadows, and a grass island with a moat.
  - The ring runs along four sides, with towers at the corners: a gatehouse with a flag at Start, plus stump, Shrine and Forge.
  - The enemy stands in the courtyard with its name pill, HP and intent floating above its head. A dashed line and a purple frame mark the plot it will build on.
  - The dice land in front of the enemy.
  - Everything 002's flat board showed is still shown: hazard numbers, locks, the "?" space, primed marks, targets with "-N HP", "safe" and "Wall: stop".
- **Part 4, motion:** the fight screen plays `combat.events` one by one (see "Animations" below). A click or Space makes the rest run 4× faster. When playback ends, the screen state is set from `combat`, so it always matches.
- **Part 5, the toy UI:**
  - Fredoka (OFL) is in `art/fonts/`, with one shared theme built in code (`art/toy_theme.gd`). Buttons squash when pressed.
  - HP shows as pills, Charge as three crystal pips, Block as a shield badge. The log is a speech bubble and rewards are cards.
  - Every screen has the sky background. A spinning voxel knight is on the start screen, next to a **Reduce shake** toggle.
- **Part 6, previews:** `art/vox_paint.gd` paints the same models and the same board layout on the CPU as isometric cubes. The model sheet and 11 shots are in `docs/shots/003/`.
- **Part 7, web build:** same preset, script and link. See "Web build".

## Choices made alone (and why)
- **Mid-move win or death:** 002 ends the fight at once, and leaves you on the space where the move started. The win and death events now carry your real position, so the replay puts the knight where the game says you are.
- **The ring is a grid.** Each side of the board becomes one side of a square. Shorter sides are padded with plain filler blocks so the four corners line up. Start is the top corner of the diamond, nearest the camera's back.
- **Picking dice and spaces** works by distance on screen to the projected point, not by 3D physics picking. It is simpler and works the same in the shot script.
- **Building animations are simplified.**
  - Spikes, Big Spikes and Locks drop in whole from above with a bounce, not cube by cube. One mesh per model is cheaper and easier to keep in step.
  - Rot and Ooze spread out from the middle, and a Wall rises.
  - A strengthened hazard swells and settles bigger.
  - Small cubes fly from the enemy to the plot first.
- **Dice motion is tweened.** The spin comes from the rolled values and the turn number, so a seed always looks the same. The flying debris cubes use plain random numbers. They are only looks and never touch the game's seeded RNG.
- **"+" spaces** show a bigger icon with a gold rim.
- **The font** was downloaded from the Google Fonts GitHub repo into `art/fonts/`, together with its OFL licence.
- **CPU preview limits:**
  - flat face shading only, no lighting or shadows;
  - figures are snapped to the nearest quarter turn;
  - buttons in the shots are drawn as plain rounded boxes.
- **Enemy colours:** one placeholder figure, tinted per enemy (Slime green, Brute orange, Hexer purple, Shover gold, Warden slate).

## Animations (Part 4): built, but never seen moving
Watch for anything that looks wrong or drags.

| Moment | Built? | What to watch for |
|---|---|---|
| Knight marching, one hop per space (0.25 s) with dust | yes | hops should land on each space; facing should turn at the corners |
| Pass effects while marching (spike jab, red number, blue Block flash, purple Charge) | yes | numbers in step with the hop, not late |
| Shove: the knight slides back | yes | slides along the ring, not through the courtyard |
| Teleport / card moves | yes (poof out, poof in) | — |
| Skip: click or Space makes playback 4× faster | yes | input is never blocked once playback ends |
| Dice thrown into the courtyard, tumble, settle on the rolled faces | yes (tweened) | the top face must show the number the game rolled |
| Hit on the enemy: 60 ms freeze, shake, cube burst, big number | yes | shake strength; too much? |
| Hit on you: same on the knight, plus a red flash at the screen edge | yes | — |
| Landing hits harder than passing (more shake, more cubes) | yes | can you feel the difference? |
| Reduce shake toggle (start screen) | yes | turns off both the shake and the freezes |
| Hazard build: drop, spread, rise; strengthen grows | yes (simplified, see above) | the drop should look solid, not floaty |
| Passing Start: flag waves, "+1 level" pops | yes | — |
| Event space hops to its new spot | yes | — |
| Card draw flips up in the HUD | yes | — |
| Fight won: the enemy breaks into falling cubes | yes | — |
| Death: the knight topples | yes | — |
| Enemy windup before it acts | yes (a small crouch) | — |

## Tests
- `godot --headless --path . --script res://tests/run_tests.gd`: **70 tests, 0 failed.** The 61 tests from 002 all pass, plus 9 new ones in `test_event_log`:
  - replaying the step events ends on your real space;
  - the HP in the events adds up, Block included;
  - Wall stop, shove back-steps and card moves (Go Back, Advance to Start, Teleport);
  - a win mid-move ends the list with win and clear;
  - enemy turn events;
  - 40 seeded whole fights with a consistency check after every action.
- **Bot, 200 seeds** (`scripts/check_full_run.gd`): **output identical to 002's final run**:
  - win 56.0%, 7.92 turns/fight, 1.13 levels/fight;
  - 10.98 damage/fight (9.07 passing, 1.90 landing);
  - 88 deaths, 52% of them to the boss.
- `scripts/smoke_ui.gd`: 6 runs through the real screen handlers reach an end screen.
- `scripts/smoke_playback.gd` (new): 6 fights played with the **animated** playback, at 4× game speed. 228 actions, 0 mismatches between the screen and `combat`.
  - 30 kinds of event were played back.
  - Not met in those runs: forge pick, upgrade, failed build, lock fizzle and rot. Their playback code exists but didn't run there.
- Export log: no ERROR lines. The `.pck` holds only `art/`, `core/` and `scenes/` (no `tests/`, `docs/` or `scripts/`).

## Web build
- `index.pck` **286 KB** (the models are text data, and there are no textures besides the font).
- `index.wasm` **32 MB** (9.5 MB gzipped). This is the stock Godot 4.8 engine, the same as before.
- **Kept light:**
  - one mesh per model, shared by every space that uses it, with no node per cube;
  - one shadow-casting light, MSAA 2× in the 3D view, no post-processing;
  - the Compatibility renderer, with no custom shaders.
- I couldn't measure the frame rate or draw calls without a GPU.

## Shots (docs/shots/003/, all looked at; CPU preview + painted HUD)
- 00 the model sheet (all 31 models);
- 01 start screen;
- 02 fight with hazards, the intent line and frame, the "?" space;
- 03 dice settled with targets and damage labels;
- 04 an event card;
- 05 a Wall cutting a move short, in a boss fight;
- 06 a won fight before rewards;
- 07 placing a reward;
- 08 a grown board;
- 09 the map;
- 10 victory;
- 11 defeat.

What I fixed after looking:
- the grass hid the sky (it is now an island);
- the enemy's floating info was too tall (now a compact pill);
- the target labels piled up (one line each, pushed outward);
- the hint text overflowed;
- the third event card stayed face-down;
- the dashed intent line crossed its badge;
- the enemy looked squashed in the preview;
- small models were tiny on the model sheet.

## What goes wrong / what is left
- **The 3D has never been seen.** Lighting, shadow quality, the edge darkening and every animation may need tuning after your first look.
- **The game-design problems from 002 are still there** (no rule changes in this brief): a board with every plot filled leaves most enemies harmless, and level-ups don't heal.
- **Not built (outside this brief):** real enemy models and the Warden, map art, sound, touch controls.
- `GAME_DESIGN.md` is unchanged.

## Questions for your play test (simple words)
- Does the link load and run smoothly on your laptop?
- Can you read the board? Can you tell Attack, Defend and Charge spaces apart at a glance?
- Is the camera angle good, or is any part of the ring hidden?
- Does the knight's marching feel the right speed?
- Do the dice land showing the right numbers?
- Do hits feel punchy? Is the shake too strong or too weak?
- Is the text big enough and easy to read?
- Is the enemy's name, HP and plan above its head clear?
- Does clicking a die or a space work every time?
- Does anything look broken: floating, sunk into the ground, or the wrong colour?

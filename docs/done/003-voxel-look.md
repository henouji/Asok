# 003: the voxel look (Rampart patrol, first art pass)

## Task
Give the Asok demo its look. The fight board becomes a **real 3D voxel rampart**, seen from a
classic isometric angle in bright daylight. Moves, dice and hits get motion, and every screen
gets a chunky toy UI. The work is in `/home/henouji/projects/Asok`, on a new branch
`sleepytoken/voxel-look` made from `sleepytoken/hazard-board`.

Read these first:
- `docs/GAME_DESIGN.md`, all of it, especially "Theme and look";
- `docs/reports/002-report.md`;
- the mockup: option A on the canvas "Asok: blocky rampart look options"
  (https://claude.ai/artifact/BoaTcti4TYnzvG6V5ed35F). It shows the style, not the exact layout.

**This brief changes how the game looks, never how it plays.** No rule or number in `core/` or
`balance.gd` changes, except to add the event log in Part 1. The tests and the bot must give the
same results as at the end of 002.

Nobody can be asked. Where a choice is open:
- pick the simplest option that fits;
- write the choice and the reason in `docs/reports/003-report.md`.

**Work in this order:**
1. Part 1: the event log (core/), and its tests.
2. Part 2: the voxel models and the mesh builder.
3. Part 3: the 3D fight board.
4. Part 4: motion and feel.
5. Part 5: the toy UI on every screen.
6. Part 6: previews and shots.
7. Part 7: the web build.

If time runs out:
- finish what you started;
- make sure the web build works;
- write the report and list what is left.

**The user play tests the web build before any more work is planned.** Don't go beyond this
brief. Enemies and the map screen get their own art later (see "Not in this brief").

## The big risk: nobody can see the 3D here
This machine has no GPU and no display, so the 3D view can't be rendered here.
- First, spend at most 15 minutes checking whether a software renderer can run Godot here
  (for example Mesa llvmpipe with any virtual display). Don't install anything system-wide, and
  don't download anything outside the repo.
  - If it works, use it for real 3D shots and say so at the top of the report.
  - If it doesn't, say so at the top of the report and rely on Part 6's CPU previews.
- Keep the 3D code plain and safe: standard nodes, the Compatibility renderer (already set in
  `project.godot`), no custom shaders unless they are tiny.
- The user's browser play test is the real check of the look. The report must say exactly what
  was and wasn't seen.

## Part 1: the event log (core/)
Today a move is worked out all at once. To animate it, the screens need to know what happened,
step by step.
- Each player action and each enemy action in `Combat` adds an ordered list of **events** to
  `combat.events`. Each event is a small Dictionary, for example:
  - `{"t": "step", "to": 7}`: the player stepped onto space 7 (one per space moved, forwards or
    backwards);
  - `{"t": "pass", "at": 7, "what": "spikes", "dmg": 2}`, plus pass effects for `+` spaces,
    corners and Start;
  - `{"t": "land", "at": 9, ...}`, `{"t": "block", "n": 6}`, `{"t": "charge", "n": 1}`;
  - `{"t": "hit_enemy", "dmg": 7}`, `{"t": "hit_player", "dmg": 8, "blocked": 2}`;
  - `{"t": "build", "at": 12, "hazard": "spikes"}`, `strengthen`, `shove`, `lock`, `rot`;
  - `{"t": "event_move", "to": 15}`, `{"t": "card", "name": "Teleport"}`;
  - `{"t": "level_banked"}`, `{"t": "win"}`, `{"t": "death"}`.
- The rules stay instant. The state is final the moment the action returns; the events only
  describe it, in order.
- The screens empty the list as they play it back.
- **Tests:**
  - replaying the steps of a move ends on the player's final space;
  - the HP lost in the events equals the HP lost in the state;
  - a Wall stop, a shove and a card move each give the right steps;
  - a win partway through a move ends the event list there;
  - all old tests still pass. The bot's numbers for 200 seeds match 002's final run exactly.

## Part 2: voxel models and the mesh builder
**Models are data, not files from an editor.** Each model is a GDScript resource or dictionary
in `art/models/` (new folder): a palette of named colours and a list of layers from the bottom
up, each layer a grid of characters (`.` = empty). The mockup's `gen.py` worked the same way.

- `art/voxel_mesh.gd` builds one `ArrayMesh` per model. It skips hidden faces, uses vertex
  colours (no textures) and puts a soft darker edge on the side faces so cubes read as cubes.
- Cache meshes by model name. The board must cost a few draw calls, not one per cube.
- **One unit = one small cube.** A board space is about 8×8 units.

**Models for this pass:**

| Model | Look |
|---|---|
| Walkway block | Light stone, with darker stones mixed in at random (seeded per space) |
| Parapet | A crenellated wall on the outer edge of the walkway, all the way round |
| Attack / Defend / Charge space | The walkway block with a coloured inlay on top (red, blue, purple: keep the current game colours) and a small raised voxel icon (sword, shield, crystal) |
| `+` tier | The same with a gold rim and a bigger icon |
| Primed Attack | A small glowing purple cube on the icon |
| Empty plot | Broken wall: missing stones, rubble, a darker gap |
| Spikes / Big Spikes | Steel spikes rising out of the plot; Big has more and taller ones |
| Rot | Green-brown moss and mushrooms |
| Ooze | A purple puddle in a few layers |
| Wall | A rough barricade of planks and stones, taller than the knight |
| Locked space | Chains and a padlock on top |
| Start corner | A gatehouse tower with a big flag |
| Empty corner slot | A short, plain tower stump |
| Shrine / Forge corner | A tower with a glowing altar / an anvil and fire on top |
| Event space | A banner on a pole with a "?" in voxels |
| Knight (player) | Like the mockup: helmet with a red plume, blue tabard, sword; about 6×4×10 units |
| Enemy (placeholder) | One simple blocky figure for every enemy, tinted with each enemy's colour. Real enemy art comes later |
| Die | A rounded voxel cube with pips; one model, two copies |

## Part 3: the 3D fight board
- The fight screen holds a `SubViewport` (or a 3D scene behind a 2D HUD) with:
  - an **orthographic camera at the classic isometric angle** (about 35° down, 45° round), so
    the ring shows as a diamond;
  - the whole ring in view at 1280×720 with room for the HUD; the camera zooms out when the
    board grows (Expand);
  - **daylight:** one warm directional sun with soft shadows, a light blue-white sky, and a soft
    ambient fill so the shadow sides are never black;
  - a ground under the keep: grass, a moat or a courtyard floor. Keep it simple.
- **The ring:** spaces laid along the four sides in board order, with towers at the corners.
  Sides can have different lengths; the corners stay at the four points of the diamond.
- **The enemy stands at the middle of the board,** at the centre of the courtyard inside the
  ring. It is the focal point of the screen:
  - it is bigger than the knight (about 1.5×) and always faces the knight as the knight moves;
  - it reacts in place: it winds up before it builds (cubes fly from it to the target plot), and
    it flinches and loses cubes when hit;
  - nothing else may stand in the centre. The dice tumble in the courtyard **in front of** the
    enemy (towards the camera) and must never hide it.
- **Above the enemy's head** float its **name, HP bar and intent**. They are drawn in the 2D HUD
  at the projected point over its head, and they follow it as it moves:
  - the HP bar is a chunky pill in the enemy's colour, with "HP 24 / 24" on it;
  - the intent is an icon plus short words under the bar, e.g. a spikes icon and "Spikes 4/10";
  - the intent badge is joined to the pulsing frame on the target plot (same colour, and a dashed
    line or a short arrow from badge to plot), so you see where it will build at a glance;
  - when it builds, the badge pulses and the cubes fly from the enemy to the plot;
  - a hit shakes the bar and drains it with a short white "lost HP" trail;
  - it stays readable over the dice: the dice tumble below it and never cover it.
- **Clicking:** you can click spaces (for reward placement and Upgrade/Demolish targets) and
  dice by casting a ray from the camera. Hovering lifts a space slightly.
- **What the 2D board shows today must still be shown** (see 002's Part 4), now in 3D:
  - the dice targets: the target space glows, and a floating label shows "-7 HP", "safe" or
    "Wall: stop"; a "−1 Charge" nudge target is shown differently from a plain one;
  - the enemy's next build target: a pulsing frame in the enemy's colour over the plot;
  - hazard numbers (`2/8`) on a small floating tag over each hazard;
  - the event space marker;
  - corner names on hover.
- Text over the 3D view (labels, numbers) is drawn in the 2D HUD at the projected position, so
  it stays sharp and readable.

## Part 4: motion and feel
- **Marching.** The knight stomps one step per space: a short hop with a bob and a little dust.
  About 0.25 s a step. Pass effects go off as it crosses each space (a spike jab and a red
  number, a blue flash for Defend+ Block, and so on). A shove slides it backwards.
- **Skip:** a click or the space bar during playback makes the rest of it run 4× faster. The game
  must never wait on an animation to accept the next input once playback is over.
- **Dice:** the roll comes from the seeded RNG first, as now. Then two voxel dice are thrown into
  the courtyard in front of the enemy. They tumble and settle on the faces already rolled. **Use keyframed or tweened
  motion, not physics,** so a seed always looks the same. Then you click a die (or its target
  space) to choose.
- **Hits are punchy:**
  - a hit on the enemy: a short freeze (about 60 ms), a camera shake, cubes bursting off the
    enemy, and a big damage number that pops and falls;
  - a hit on you: the same on the knight, with a red flash at the screen edge;
  - landing on a hazard hits harder than passing it (more shake, more cubes);
  - a **"Reduce shake"** toggle on the start screen turns off shake and freezes.
- **Building:** a new hazard drops in cube by cube from above; a strengthened one grows. Rot
  spreads over the space. A Wall rises.
- **Other moments:**
  - passing Start: the gatehouse flag waves, and "+1 level" pops up;
  - the event space hops to its new spot;
  - a card draw: the card flips up in the HUD;
  - fight won: the enemy breaks into falling cubes;
  - death: the knight topples over.
- Play events from `combat.events` in order (Part 1). Every new state on screen must match
  `combat` once playback ends.

## Part 5: the chunky toy UI
- **Font:** a bold, rounded font with an open licence (for example Fredoka or Baloo 2, under the
  OFL). Put the font and its licence in `art/fonts/`. If it can't be fetched, use Godot's default
  font in bold and say so.
- **Style:** thick rounded panels with a darker outline and a slight drop shadow, bright fills,
  and big buttons that squash a little when pressed. Make it one shared Godot `Theme` in
  `art/toy_theme.tres` (or built in code in one place) so every screen uses it.
- **Fight HUD:** HP bars as chunky pills; Charge as three crystal pips; Block as a shield badge;
  "Levels banked: N"; the Roll button; the log as a short speech-bubble strip. The enemy's
  name, HP and intent are **not** in a side panel: they float above its head (Part 3). The
  right-hand panel holds only your own stats. Nothing in the HUD may cover the ring.
- **Reward picks:** chunky cards, one per reward. Then you click the space on the 3D board.
- **Start, map, rest and end screens:** the same theme, a daylight sky colour behind, and a
  small spinning voxel knight on the start screen. The map keeps its layout (its art comes
  later).
- **Colours:** keep Attack red, Defend blue, Charge purple. Spaces you must tell apart also
  differ in lightness, not only in hue. Text is at least 4.5:1 against its panel.

## Part 6: previews and shots
- **CPU voxel preview.** Extend `scenes/paint.gd` (or add a sibling) so the shot script can paint
  the board's voxel models on the CPU as isometric cubes with flat face shading, the way the
  mockup did it. It reads the same model data and the same board layout as the 3D view. It is
  for checking the models and the layout, not the lighting.
- **Model sheet:** `docs/shots/003/00-models.png` shows every model from Part 2 in a grid, with
  its name.
- **Shots** go in `docs/shots/003/` (real 3D if a software renderer worked; otherwise the CPU
  preview with the HUD painted on top):
  - the start screen;
  - a fight with several hazards, the intent frame and the event space;
  - the dice settled, with targets and damage labels;
  - rewards after a fight, with a space being placed;
  - the map;
  - victory and defeat.

  Look at every shot by eye. Fix anything that overlaps, is cut off or can't be read.
- **Motion can't be shot here.** List in the report each animation from Part 4, whether it was
  built, and what the user should watch for.

## Part 7: the web build (required)
- Same preset, script and link as before: https://homeserver.tail1b4894.ts.net/asok/
- Use the Godot on the PATH. If its export templates are missing, don't download anything; say so
  at the top of the report and leave the old build in place.
- Make the same checks as 002 (HTTP 200 for the page, `.wasm` and `.pck`; no ERROR lines in the
  export log).
- Keep the 3D light enough for a laptop browser: merged meshes, one shadow-casting light, no
  post-processing besides what the Compatibility renderer does cheaply. Say in the report how
  big the `.pck` and `.wasm` are.
- The **very last thing** of the run: export the web build from the final commit. Put the link
  and that commit at the top of the report.

## Not in this brief
- Real enemy models (one placeholder figure for now), the Warden, and art for the map board.
- Sound and music.
- Any change to rules or numbers.

## Rules
- Work only in `/home/henouji/projects/Asok`, on `sleepytoken/voxel-look`. Commit in small
  checkpoints; each message ends "prompt 003; checkpoint". Never push, never touch `main` or any
  other folder.
- After adding a `class_name`, run `godot --headless --path . --import` once.
- Don't change `docs/GAME_DESIGN.md`; put design problems and suggestions in the report instead.
- Write questions for the user in the report in simple words, one thing each.

## Done means
- All tests pass headless, including the new event-log tests.
- The bot's 200-seed numbers match 002's final run.
- The model sheet and shots have been looked at.
- The web build is live, or the report says plainly why not.
- `docs/reports/003-report.md` is written in the same shape as report 002. At the top it says
  whether real 3D was ever seen on this machine. It ends with simple questions for the user's
  play test (for example: is the board easy to read? is marching too slow? is the shake too
  much?).
- This brief is moved to `docs/done/`.

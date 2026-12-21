# 001: the core-loop demo (a night run)

## Task
Build the first playable demo of Asok in **Godot 4.7** (`godot` on the PATH is 4.7.2), in
`/home/henouji/projects/Asok`. Read `docs/GAME_DESIGN.md` whole first: it is the source of truth
for the rules. This note says what part of it to build now and how to check it.

The project folder holds only docs so far: no `project.godot` yet. Create the Godot project in
the repo root.

Nobody can be asked: where this note or the design doc leaves a choice open, pick the simplest
option that fits, and write the choice and why in `docs/reports/001-report.md`. If something in
the design doesn't work once it's built, keep it as written, and say what goes wrong and what you
would change in the report.

Work in this order: Part 1, its tests, Part 2, the shots, the bot check, **Part 4 (the web
build)**, and Part 3 only if there is time (then export the web build again). If time runs out,
finish what you started, make sure the web build works, write the report, and list what is left.

**The user play tests the web build before any more work is planned.** Don't go beyond this
brief.

## Part 1: the rules, with no Nodes
GDScript only, no addons, nothing downloaded. Put the rules in `core/` as `RefCounted` scripts with
a `class_name`, so they run headless and in tests without any scene:

- `balance.gd`: every number from the design doc, in one place.
- `board.gd`: the fight board.
  - It is a ring: 4 corners, and a list of spaces for each side.
  - Moving forward wraps around and reports which corners were passed and where you landed.
  - Nudges, inserting, removing and upgrading spaces.
  - A corner's pass and land effects are **data** (a corner piece = name + pass effect + land
    effect), so new corner pieces only need a new entry.
- `enemies.gd`: the five enemies and their repeating moves (intents).
- `combat.gd`: one fight, step by step: roll 2d6 → choose a die (plus an optional nudge) →
  corners passed → level up if Start was passed → the landed space happens → the enemy's move
  → the next intent, or the fight ends.
- `map_board.gd`: the map mini-board. Moves count only uncleared spaces, and the boss arrives
  after K clears.
- `level_up.gd`: offers 3 different rewards and applies the one picked.
- `run_state.gd`: the whole run: map → encounter → map → … → boss → victory or defeat.
- All randomness comes from one seeded `RandomNumberGenerator`. The same seed and the same
  choices give the same run.

**Rules to keep exactly** (these close gaps in the design):
- A move is always at least 1 space. A die of 1 nudged by −1 is not allowed.
- Nudge: costs 1 Charge, at most once per turn, ±1 space.
- Moving backwards (Shove) never triggers corners and stops at Start.
- Passing Start = level up. Landing exactly on Start = level up + heal 20% of max HP. If a level
  up comes from passing Start, it is chosen before the landed space happens.
- Landing on an empty corner does nothing (the enemy still acts).
- Adding or removing a space keeps the player on the same space. The space the player is on can't
  be removed, and neither can corners. At least 8 non-corner spaces must stay. A new space goes
  right after the space the player clicks.
- Upgrades have one "+" tier. A space that is already upgraded can't be picked for an upgrade, and
  a reward that can't be used is not offered.
- Rot and Lock last for the current fight only. Rot never lands on the player's own space.
- Charge and Block reset to 0 at the end of each fight. HP and board position carry over.
- Enemy HP is +10% per fight already cleared (round down). Normal fights draw from Slime, Brute,
  Hexer and Shover without repeats until all four have been seen.

**Demo content and numbers:** as in the design doc's "Demo" notes:
- Fight board: 16 spaces (5 Attack / 4 Defend / 3 Charge). Start is the only working corner; the
  other three are empty slots.
- Map: 8 spaces (6 Fight, 2 Rest) in a seeded random order, boss after **5** clears.
- Level-up rewards: Add Attack, Add Defend, Add Charge, Upgrade, Remove.
- Player: 40 HP; +5 max HP per level (and heal 5).

## Part 2: the screens
- Window 1280×720 (stretch mode `canvas_items`). Plain shapes and colours drawn with `_draw()`
  and the default font. Make it clear and readable; it doesn't need to be pretty.
- **Map screen:** the ring of encounter spaces, the player token, cleared spaces greyed out, and
  "Boss in N clears". A Roll button, then the two dice, and click a highlighted space to go.
- **Fight screen:**
  - **The board:** a rectangle whose sides can have different lengths. Each side's spaces are
    evenly spaced along it; corners sit at the corners. Show the player token, and mark
    upgraded spaces and Rot/Lock spaces.
  - **The turn:** Roll button → two dice shown → both landing spaces highlighted. With at least
    1 Charge, the ±1 spaces next to them are highlighted too, marked "−1 Charge". Click a
    highlighted space to move there.
  - **Status:** your HP, Block and Charge (3 pips) and level. The enemy's name, HP, Block and
    next intent, in words and numbers.
  - **Feedback:** a short line saying what just happened (e.g. "Attack: 15 damage (2 Charge)",
    "Brute attacks for 14, 6 blocked").
- **Level-up panel:** three cards to pick from. For Add / Upgrade / Remove, then click a space on
  the board; only spaces you're allowed to pick are highlighted.
- **Rest:** a short screen that says how much you healed.
- **Victory and defeat screens:** fights won, level reached, turns taken, and a Restart button.
- **Seed:**
  - shown on screen;
  - settable on a simple start screen (a number field plus Start), or from the command line:
    `godot --path . -- --seed 123`;
  - a blank field means a random seed.

## Part 3: only if there is time
Corner pieces **Shrine** and **Forge** (see the design doc's corner table). They are offered as a
level-up reward ("Corner piece: install in an empty slot"). Forge's land effect asks you to click
a space to upgrade.

## Part 4: the web build (required: the user play tests this)
- Add a **Web** preset to `export_presets.cfg`:
  - **no thread support** (`variant/thread_support=false`), so it runs without special server
    headers;
  - export path `build/web/index.html`;
  - leave `tests/*`, `docs/*` and `scripts/*` out of the export.
- `scripts/export_web.sh`: import, then
  `godot --headless --path . --export-release Web build/web/index.html`, then make `.gz` copies
  of the `.wasm`, `.pck` and `.js` files (`gzip -k -9 -f`). The export templates for 4.7.2 are
  already installed.
- **Where it is served.** `build/` is git-ignored. `~/www/asok` is a link to
  `/home/henouji/projects/Asok/build/web`, so a fresh export is live at once at
  **https://homeserver.tail1b4894.ts.net/asok/**, tailnet only, the same way Infinite Worlds is
  served. Don't touch anything outside the repo for this.
- On the web, the seed also comes from the page address: `…/asok/?seed=123`. Read it with
  `JavaScriptBridge`; it must still work on desktop.
- **Check it:**
  - `curl -s -o /dev/null -w "%{http_code}" http://127.0.0.1:8094/asok/` gives 200, and so do
    the `.wasm` and `.pck` files;
  - the export log has no errors;
  - the game works with mouse only at the browser's window size (stretch keeps the 1280×720
    layout readable).
- The **very last thing** of the run: export the web build from the final commit, so the link
  plays the latest version. Put the link and the commit it was built from at the top of the
  report.

## Checks
- `tests/run_tests.gd`: a headless runner (`extends SceneTree`). A test passes only if it
  reaches `return true` with no failed check, so a script error can't look like a pass.
  - Suites: `test_board.gd`, `test_map.gd`, `test_combat.gd`, `test_level_up.gd`,
    `test_seed.gd`.
  - Cover at least:
    - wrap-around;
    - passing Start vs landing exactly on it;
    - nudge limits, and Charge being used up by an Attack;
    - Block soaking up damage;
    - the Shove stopping at Start;
    - map moves skipping cleared spaces, and the boss arriving on the 5th clear;
    - insert/remove/upgrade keeping corners and the player in place, and the 8-space minimum;
    - Rot/Lock clearing after a fight;
    - one seed giving the same run twice.
  - Run: `godot --headless --path . --script res://tests/run_tests.gd`.
- `scripts/check_full_run.gd`: a simple greedy bot plays **200 seeds** headless through the rules
  in `core/` (no screens). Make it sensible, not clever: defend before big hits, save Charge for
  a strong attack, nudge onto Start when it can. Print:
  - win rate;
  - average turns per fight;
  - average levels gained per fight;
  - average board size at the end;
  - how often it lands on an empty corner;
  - where runs die (which enemy, which fight).

  These numbers go in the report; **do not tune the numbers** to change them (the user decides),
  but say what you'd change.
- `scripts/shot_screens.gd`: screenshots, run with
  `xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 --script res://scripts/shot_screens.gd`.
  - Save to `docs/shots/001/`:
    - the start screen;
    - the map;
    - a fight with the dice rolled and targets highlighted (including the "−1 Charge" ones);
    - the level-up panel;
    - choosing where to place a space;
    - a fight with Rot and Lock on the board;
    - the victory screen;
    - the defeat screen.
  - Look at every shot by eye. Fix anything that overlaps, is cut off or can't be read, then
    shoot again.

## Rules
- Work only in `/home/henouji/projects/Asok`, on branch `sleepytoken/core-loop` (check it's
  checked out before the first commit). Commit in small checkpoints; each message ends
  "prompt 001; checkpoint". Never push, never touch `main` or any other folder.
- After adding a `class_name`, run `godot --headless --path . --import` once.
- Don't change `docs/GAME_DESIGN.md`; put design problems and suggestions in the report instead.
- Write questions for the user eli5-style in the report (simple words, one thing each).

## Report
`docs/reports/001-report.md`:
- at the top: the play test link (https://homeserver.tail1b4894.ts.net/asok/) and the commit it
  was built from;
- what was built, and how to play it: the link, or `godot --path /home/henouji/projects/Asok`,
  plus a seed worth trying;
- every choice made alone, and why;
- the test results;
- the bot's numbers and what they say about the design (is a lap about one level per fight? are
  empty corners a trap? is the boss fair?);
- the shots;
- what is left, and questions for the user.

When everything here is done, move this file to `docs/done/`. Otherwise leave it in
`docs/pending/` with a short status note at the top.

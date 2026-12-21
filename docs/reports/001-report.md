# Report 001: the core-loop demo

**Play it:** https://homeserver.tail1b4894.ts.net/asok/  (tailnet only; try `?seed=123`)
**Built from commit:** `cf355d0` (branch `sleepytoken/core-loop`). Only this report, the DONE/brief move and shot `.import` files came after it.
**Not tested:** real browser play. This machine has no browser, so mouse input at the browser's size and `?seed=` via `JavaScriptBridge` are unproven. The server returns 200 for `/asok/`, `.wasm`, `.pck` (also with gzip). Your play test is the check.

## What was built
Playable core loop: start screen (seed) → map ring (roll, click target, Fight/Rest, boss after 5 clears) → fight board (roll 2d6, pick die, nudge, enemy intents) → level-up cards with placing on the board → victory/defeat with Restart. All of Parts 1, 2, 4 and the stretch Part 3 (Shrine and Forge as a level-up reward).
Desktop: `godot --path /home/henouji/projects/Asok -- --seed 123`. A CLI/URL seed pre-fills the start field.

## Choices made alone (and why)
- Rules are `RefCounted` in `core/`; screens built in code with `_draw()`, only `main.tscn` is hand-made.
- Board = ring of 16 entries (Start + 3 corners + 12 spaces); each entry has a stable id so edits keep the player in place. The token moves to the landing space at once, so a pending landing space is also "the player's space" and can't be removed.
- Nudge is paid before landing; the cheapest route wins if a space is reachable several ways.
- All damage (including Rot's 2) goes through Block. Player Block clears after the enemy move; enemy Block clears right before its next action.
- Lock: random ordinary free space, dead for the next 2 landings. Rot: random ordinary free space.
- Boss HP also scales with fights won (Rests don't count). Entrance counts as a map space and does nothing.
- Level up: +5 max HP and heal 5, then 20% of the new max on landing on Start.
- No cancel button when placing; you can switch card instead.
- Corner rewards ("Corner: Shrine/Forge") go into an empty slot and are only offered if one is free.
- Restart returns to the start screen with the last seed filled.

## Tests
- `godot --headless --path . --script res://tests/run_tests.gd`: **30 tests, 0 failed** (wrap-around, pass vs land Start, nudge limits, Attack uses Charge, Block, Shove stops at Start, map skipping, boss on 5th clear, insert/remove/upgrade, 8-space minimum, Rot/Lock, same seed same run, Shrine/Forge).
- `scripts/smoke_ui.gd`: 6 runs through the real screens' handlers reach an end screen.
- Godot loads `main.tscn` clean; export log has no ERROR; `.pck` holds no tests/docs/scripts.

## Bot (200 seeds, greedy, `scripts/check_full_run.gd`, nothing tuned)
| | Parts 1–2 only | With Shrine/Forge |
|---|---|---|
| win rate | 9.5% | 65.5% |
| turns per fight | 12.2 | 11.6 |
| levels per fight | 2.4 | 2.4 |
| final board (ordinary spaces) | 15.9 | 15.1 |
| empty-corner landings | 6.5% of landings (3.6/run) | 1.2% (0.7/run) |
| deaths | mostly Warden (fights 4–6) | Warden again |
Bot also hit the 200-turn cap 6 times with corner pieces (it can out-heal a slow fight).

What it says:
- **A lap is ~2.4 levels per fight, not 1.** 2d6 on a 16-ring laps fast and fights last ~12 turns. I would make fights shorter or the ring longer.
- **Empty corners hurt a little, not a trap** (6.5% of landings), but the lost turn is real.
- **The boss is hard without corner pieces** (Warden killed most runs; 9.5% wins) and the Shrine/Forge pieces swing the win rate to 65%. Corner pieces are very strong; maybe fewer offered.
- Players with 5 Charge-stacking will find Brute's 14 hit the first big danger.

## Shots (docs/shots/001/)
01 start, 02 map, 03 fight with dice and "-1 Charge" targets, 04 level-up cards, 05 placing a space, 06 Rot and Lock, 07 victory, 08 defeat, 09 corner piece placing. All looked at by eye; layout fixed until nothing overlapped. Small known nit: Rot X and Lock cover the space's letter.

## What is left / questions (simple words)
- Please try the link and tell me: does clicking work in your browser?
- Are fights too long? Should one lap give one level?
- Are Shrine and Forge too strong?
- Should the Rot X hide the letter of the space?
- Not built (out of scope): shop, gold, relics, elites, other corner pieces, sound, touch.

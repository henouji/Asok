# Report 002: the hazard board

**Play it:** https://homeserver.tail1b4894.ts.net/asok/  (tailnet only; try `?seed=123`)
**Built from commit:** `2cadcff` (branch `sleepytoken/hazard-board`). Only this report and the brief move to `docs/done/` came after it.
**Godot:** the `godot` on the PATH is **4.8** (not 4.7.2). The 4.8 web export templates are installed, so nothing was downloaded. `/opt/godot-data` is read-only, which makes Godot print `ERROR` lines about `user://`, so I ran Godot with `XDG_DATA_HOME` pointed at a scratch folder that links to the installed templates. With that the export log has no ERROR lines.
**Not checked: the live link.** On this machine nothing listens on port 8094 and `~/www/asok` does not exist for the user I run as, so I could not check `http://127.0.0.1:8094/asok/`. I didn't touch anything outside the repo. The fresh build is in `build/web`, the folder the link serves. A temporary local server on that folder returned 200 for `/asok/`, `index.wasm`, `index.pck` and `index.js`. There is no browser here, so real play in a browser is untested. Your play test is the check.

## What was built
All five parts of the brief.
- **Board:** 24 entries: 4 corners and `A.DC. | AD.A. | .CAD. | A.DCA`, so 6 Attack, 4 Defend, 3 Charge and 7 empty plots. Plots count toward the 8-space minimum.
- **Pass effects:** Attack+ deals 2 to the enemy, Defend+ gives +2 Block, Charge+ gives +1 Charge. **Primed Attack:** an Attack right after a Charge keeps 1 Charge. It gets a small triangle mark.
- **Hazards on plots, built by enemies** (enemies no longer attack or block): Spikes, Big Spikes, Rot, Ooze and Wall. The intent names the hazard and its plot, and that plot gets a purple frame. When every plot is taken, the enemy strengthens a hazard instead (+1 pass / +3 land). Block now lasts through your next move.
- **Event space:** a "?" marker. It jumps after every enemy move. The 10-card deck is drawn without repeats and its next card is hidden. The cards drawn this turn show in a gold panel and in the log.
- **Banked level-ups:** you get +max HP at once, and a "Levels banked: N" counter. There is no menu mid-fight. After a win you pick one reward per banked level (Fill a plot A/D/C, Upgrade, Expand, Demolish, Corner: Shrine/Forge), then you go back to the map.
- **Dice targets** show the HP that move would cost ("-7 HP", or "safe"). They also show "Wall: stop" when a Wall would cut the move short, and the frame moves to the Wall.

To run on desktop: `godot --path /home/henouji/projects/Asok -- --seed 123`.

## Choices made alone (and why)
- **Primed Attack with 0 Charge gives no Charge.** It keeps `min(Charge, 1)`, because "keeps 1" reads as not losing it, not as gaining it.
- **Where the enemy builds:** a random free plot first; a plot that already has a hazard (strengthen) only when no plot is free. Neither can be the player's plot. If the shown plot is under the player when the enemy acts, it picks again.
- **No plots at all:** the build does nothing ("nowhere to build"). This is a hole in the rule, see "What goes wrong".
- **Strengthening works on every hazard.** A strengthened Wall deals its land damage when it stops you. A strengthened Rot or Ooze also hurts.
- **Block** is lost right after the landing damage (it no longer clears after the enemy's move). Defend+ pass Block can soak later damage in the same move.
- **Mid-move win or death:** an Attack+ pass can kill the enemy, or a hazard can kill you, partway through a move. The fight ends at once.
- **Lock** only blocks landings. Passing a locked "+" space still gives its pass effect. A card still happens if the event space sits on a locked space.
- **Event space jumps:** it never stays put when another spot exists, so you always see it move. It is also placed at the start of each fight.
- **Cards:**
  - Double Step: you pick which die goes first. The second leg uses the other die, and the one nudge covers both legs. The enemy acts once, after both legs.
  - Draw Two: nesting is capped at 3, for safety.
  - Teleport: any ordinary space except your own, hazard plots included (their land damage happens).
  - Express: does nothing if there is no Attack. If the only Attack is under the event space, it laps back there without drawing again.
  - Frenzy: the extra move doesn't count as a turn, and the event space jumps after it too.
- **No reward picks after the Warden,** because the run is over.
- **The highlight goes where you would really stop.** If a Wall cuts a move short, the frame sits on the Wall. This makes the preview honest.
- **Shots are painted on the CPU.** This machine has no X server, no xvfb and no GPU, so the 001 method can't run. All screen drawing now goes through `scenes/paint.gd`. In the game it calls the normal `draw_*` functions; for shots it paints into an image, using Godot's own font glyphs. Shapes have no anti-aliasing, and buttons are drawn as plain boxes. Layout and text sizes match the game.

## Tests
- `godot --headless --path . --script res://tests/run_tests.gd`: **61 tests, 0 failed.** Two new suites: `test_hazards` and `test_events`. The old suites were updated to the new rules. Expected numbers are read from `Balance`, so tuning doesn't break the tests. They cover:
  - the board: the 24-space layout and counts, plots doing nothing, the 8-space minimum with plots;
  - hazards: each hazard's pass and land effect, the Wall stopping a move (and the preview knowing it), hazards only ever on plots, strengthening when all plots are full, the target plot shown before the enemy acts (and picked again if it's under you), shoves never triggering hazards;
  - Block and "+" spaces: Block lasting exactly one move, the three "+" pass effects, Primed Attack and losing it when the Charge before it is removed;
  - the event space: never on a corner, your space or a hazard; it appears and jumps;
  - cards: each of the 10 cards, forward card moves triggering passes, backward ones not, no second draw when a card move ends on the event space;
  - level-ups: no reward menu mid-fight, banked rewards after a win, lost on death;
  - fight end: hazards, locks and the event space gone;
  - seeds: the same seed gives the same run twice.
- `scripts/smoke_ui.gd`: 6 runs through the real screen handlers (including clicking reward targets) reach an end screen.
- Export log: no ERROR lines. The `.pck` holds no `tests/`, `docs/` or `scripts/`.

## Bot (200 seeds, `scripts/check_full_run.gd`)
The bot is sensible, not clever. It scores each move by the HP the preview says it costs (weighted more when HP is low). It takes the event space at 50% HP or more, values Attack by its damage (Charge included), and picks Fill rewards first.

**First run (numbers as written):** win 90.5%, 12.96 turns/fight, 1.92 levels/fight, damage 17.7/fight (14.1 passing, 3.6 landing), 1.19 cards/fight, 4.27 hazards at fight end, final board 3.0 plots + 17.0 spaces, 0 timeouts, deaths 19 (Warden 18 = 95%). The Warden fight alone took 29 turns.

| # | Change (one each) | Win | Turns/fight | Levels/fight | Boss share of deaths | Timeouts |
|---|---|---|---|---|---|---|
| 0 | as written | 90.5% | 12.96 | 1.92 | 95% (18/19) | 0 |
| 1 | Warden HP 70 → 50 | 98.5% | 11.22 | 1.67 | 67% (2/3) | 0 |
| 2 | Attack 5 → 7, Attack+ 8 → 10 | 99.5% | 8.85 | 1.32 | 100% (1/1) | 0 |
| 3 | Spikes 2/8 → 3/10 | 99.0% | 8.84 | 1.32 | 100% (2/2) | 0 |
| 4 | Spikes pass 3 → 4 (4/10); Big Spikes 3/12 → 5/14 | 94.5% | 8.97 | 1.32 | 100% (11/11) | 0 |
| 5 | Player HP 40 → 30 | 84.0% | 8.94 | 1.30 | 78% (25/32) | 0 |
| 6 | Warden HP 50 → 40 | 91.5% | 8.27 | 1.21 | 59% (10/17) | 0 |
| 7 | Level-up heal 5 → 0 (max HP still +5) | **56.0%** | **7.92** | **1.13** | **52%** (46/88) | **0** |
| 8 | tried: level-up heal 0 → 2 (**reverted**) | 75.5% | 8.20 | 1.19 | 55% | 0 |

**Final run (row 7) meets every target.** Damage taken is 11.0/fight (9.1 from passing, 1.9 from landing). 0.59 event cards are drawn per fight, 4.09 hazards are on the board at fight end, and the final board is 4.3 plots + 15.7 spaces. Deaths: Warden 46, Brute 15, Slime 12, Hexer 8, Shover 7, in fights 1 to 6. Turns per fight by enemy: Slime 5.6, Hexer 6.4, Shover 7.1, Brute 7.6, Warden 13.4.

What it says:
- **Fights are now about 8 turns, and about 1 lap per fight.** Most of the speed-up came from stronger Attacks, not from lower enemy HP.
- **Most damage comes from passing, not landing** (9 of 11). With the damage preview, landing on a hazard is easy to avoid. Paying to get through the board is the real cost.
- **The win rate swings hard on healing.** Level heal 0 gives 56%; heal 2 gives 75.5%. Small heal changes will move the difficulty a lot.
- **The Warden is still the longest fight** (13 turns, more hazards build up), but now it causes about half the deaths, not nearly all.
- **Strengthening hardly ever happens.** About 4 hazards are on the board at the end, with plots to spare.
- **Turns per fight (7.92) is close to the top of the 6–8 target.**

## What goes wrong (rules kept as written)
- **If you fill every plot, enemies can't hurt you.** Hazards only go on plots, so a board with no plots means Slime, Hexer and Brute do nothing at all; Shover and the Warden can still Shove and Lock. The bot never got there (it ends with about 4 plots), but a player who takes Fill and Demolish on purpose will. I'd let enemies also build on a random ordinary space when no plot is free, or keep a minimum number of plots.
- **Level-ups no longer heal** (tuning row 7). Max HP still goes up and landing on Start still heals 20%, but passing Start feels less rewarding. If that feels bad in play, a small heal plus a bit more hazard damage would also work.

## Shots (docs/shots/002/, all looked at)
- 01 start screen;
- 02 fight with several hazards (one strengthened, 5/13), the purple intent frame, primed marks, the "?" event space and "Levels banked: 1";
- 03 dice targets with damage previews and nudge costs;
- 04 Draw Two → Surge, Patch in the event card panel;
- 05 a Wall cutting a 6 short (frame and "Wall: stop" on the Wall), with Big Spikes and a Lock;
- 06 the won fight with the "Rewards (3)" button;
- 07 reward placing;
- 08 victory;
- 09 defeat.

What I fixed after looking:
- labels sitting on the highlight frames;
- the left-side labels being cut off at the screen edge;
- the Ooze text spilling out of its box;
- the start-screen text crowding the seed field;
- the target frame sitting past a Wall;
- Rot showing "land 4" where every other hazard shows "0/4";
- the Lock overlay letting the letter show through.

## What is left / questions (simple words)
- Please try the link. Does it load, and does clicking work? I couldn't reach the server from here.
- Do the red "-N HP" numbers on the dice targets help you choose?
- Do fights feel about the right length (about 8 turns)? Does about one level per fight feel good?
- Is the event space fun, or does it feel too random? Should you see which card comes next? (Right now you can't.)
- Do you miss the heal on level-up?
- Is it clear where the enemy will build next (the purple frame)?
- Not built (outside this brief): side sets, more upgrade branches, shop, gold, relics, elites, sound, touch.

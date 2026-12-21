# 002: the hazard board (core-loop rework)

## Task
Rework the fight in the Asok demo so that **enemies hurt you through the board** instead of by
attacking. The work is in `/home/henouji/projects/Asok`, on a new branch
`sleepytoken/hazard-board` made from `sleepytoken/core-loop`.

Read these first:
- `docs/GAME_DESIGN.md`, all of it, especially the section "Core loop polish (2026-12-21)";
- `docs/reports/001-report.md`.

This brief turns the decisions in the design doc into exact rules and numbers. Where this brief
and older parts of the design doc disagree, **this brief wins**.

Nobody can be asked. Where a choice is open:
- pick the simplest option that fits;
- write the choice and the reason in `docs/reports/002-report.md`.

If a rule doesn't work once it's built:
- keep it as written;
- say in the report what goes wrong and what you would change.

**Work in this order:**
1. Part 1: the rules, and their tests.
2. Part 2: the bot, and a first bot run with the numbers as written.
3. Part 3: tuning.
4. Part 4: the screens, then the shots.
5. Part 5: the web build.

If time runs out:
- finish what you started;
- make sure the web build works;
- write the report and list what is left.

**The user play tests the web build before any more work is planned.** Don't go beyond this
brief.

## Why (what the bot showed in 001)
| Problem | The number behind it |
|---|---|
| Fights drag | 11.6 turns per fight |
| Laps are cheap | 2.4 level-ups per fight; the board is only 16 spaces |
| Level-ups interrupt the fight | Each one opens a menu mid-fight |
| All the danger is in the boss | 60 of 69 deaths were to the Warden |

**The goals of this rework:**
- about 7 turns per fight;
- about 1 level-up per fight;
- danger spread across the run;
- the board is the battlefield: where you go and what you avoid is the skill.

## Part 1: the rules (core/, no Nodes)
Keep the 001 setup:
- the rules are `RefCounted` scripts in `core/`;
- every number lives in `balance.gd`;
- all randomness comes from the one seeded `RandomNumberGenerator`.

Keep every 001 rule that this part doesn't change. That includes: the move is at least 1 space;
one nudge per turn costing 1 Charge; Charge cap 3; moving backwards triggers nothing and stops
at Start; HP and board position carry over between fights.

### 1. The board: 24 spaces, with empty plots
- A new kind of ordinary entry: the **plot**, which is an empty building site.
  - Landing on a plot, or passing one, does nothing (unless a hazard sits on it, see 3).
  - Plots count as ordinary spaces for `MIN_SPACES`.
- The starting board is 4 corners plus 5 spaces per side, written per side with `.` = plot:
  `["A.DC.", "AD.A.", ".CAD.", "A.DCA"]`.
  That gives 6 Attack, 4 Defend, 3 Charge and 7 plots.
- `MIN_SPACES` stays 8 (plots included).

### 2. Pass effects and one adjacency rule
In the design doc, A means "the path matters". The demo gets the first, simple version of it.
Only **upgraded** spaces have a pass effect; plain spaces have none.

| Upgraded space | Land (as now) | Pass (new) |
|---|---|---|
| Attack+ | 8 + 5 per Charge | 2 damage to the enemy (doesn't use up Charge) |
| Defend+ | 10 Block | +2 Block |
| Charge+ | +2 Charge | +1 Charge |

- **"Pass"** means: spaces you move over, not counting the one you land on. This is the same as
  corners.
- **Adjacency: Primed Attack.** An Attack space that comes directly after a Charge space (in the
  direction you move) keeps 1 Charge after it hits. Normally an Attack uses up all Charge; a
  Primed Attack leaves you with 1.
  - The board shows a small mark on primed Attacks.
  - Primed status updates whenever the board changes.

### 3. Hazards: how the enemy deals damage
**Enemies no longer attack you directly.** Every move they make builds something on the board.

**Where hazards go**
- A hazard sits on a **plot** only. It never sits on a corner or on an A, D or C space.
- At most one hazard per plot.

**What a hazard does**
- Each hazard has a **pass** effect and a **land** effect, like corners do.
- Moving backwards (Shove, cards) never triggers hazards.

**Where the enemy builds is shown in advance**
- The enemy's intent names the hazard **and the plot it will go on**.
- The target plot is picked at random when the intent is shown, and highlighted on the board.
- The plot can't be the player's space. If that plot is the player's space by the time the enemy
  acts, pick again at random.

**When every plot is taken**
- The enemy **strengthens** the hazard on a random plot instead: +1 pass damage, +3 land damage
  each time.
- If the target plot already holds a hazard, that hazard is strengthened (same rule).

**Block and damage**
- All hazard damage goes through Block.
- Block lasts until the end of your **next move**:
  - all pass and land damage of that move is soaked by the Block you had when the move started;
  - after the landing is resolved, leftover Block is lost;
  - then the landed space's own effect happens. Landing on Defend gives fresh Block for the move
    after.
- Pass effects that give Block (Defend+) add it straight away. It can soak hazards later in the
  same move.

**End of fight:** all hazards and the event space are removed.

| Hazard | Pass | Land |
|---|---|---|
| Spikes | 2 damage | 8 damage |
| Big Spikes | 3 damage | 12 damage |
| Rot | nothing | 4 damage, and lose all Charge |
| Ooze | nothing | you can't nudge on your next turn |
| Wall | **your move stops here.** You land on the Wall; it deals 0 damage and breaks | — |

**Lock (Warden only)** is not a hazard on a plot. As in 001:
- it picks a random A, D or C space that isn't the player's;
- that space does nothing for the next 2 landings.

### 4. Enemies
Moves repeat in order, the same as now. Enemy Block and direct attacks are removed.

| Enemy | HP | Moves (repeating) |
|---|---|---|
| Slime | 18 | Spikes → Spikes → Ooze |
| Brute | 26 | Wind-up (builds nothing) → Big Spikes |
| Hexer | 20 | Spikes → Rot |
| Shover | 22 | Spikes → Shove (push the player back 2, as in 001) |
| Warden (boss) | 70 | Spikes → Wall → Big Spikes → Lock |

Enemy HP still goes up 10% for each fight already won.

### 5. The event space
**What it is**
- One marker that sits **on top of** an ordinary space: an A, D or C space, or a plot with no
  hazard.
- Landing there draws an event card. The card happens **instead of** the space's own effect.
- Passing it does nothing.

**Where it moves**
- It appears at the start of each fight.
- After every enemy move it jumps to a random allowed space. That space must be:
  - not the player's space;
  - not a corner;
  - not a plot that has a hazard on it.
- It is never shown in advance where it will jump next.

**The cards**
- One fixed deck of 10 cards, shuffled with the run's seed.
- Cards are drawn without repeats; the deck is reshuffled when it runs out.
- **The next card is never shown.**

**How cards move you**
- Moving **forward** because of a card triggers everything a normal move does on the way:
  - corner passes, including the Start level-up;
  - pass effects and hazards on the spaces passed;
  - the land effect where you stop.
- Moving **backward** because of a card triggers nothing.
- A card move that ends on the event space does **not** draw again.
- The enemy acts as usual after the card is resolved.

| Card | Effect |
|---|---|
| Advance to Start | Move forward to Start. Landing exactly on it counts, so it is a level-up and a heal. |
| Express | Move forward to the next Attack space and land on it. |
| Double Step | On your next turn, use both dice: move by one, land, then move by the other, land. You pick which die goes first. Only one nudge in total. |
| Sweep | Remove every hazard on your current side. |
| Surge | +2 Charge. |
| Patch | Heal 6. |
| Go Back 3 | Move back 3 spaces. Nothing triggers; you stop at Start. |
| Teleport | Move to a random ordinary space. Nothing is passed. Its land effect happens. |
| Draw Two | Draw 2 more cards and resolve both, in the order drawn. |
| Frenzy | The enemy makes its next move now, as an extra move. Its normal move after your turn still happens. |

### 6. Level-ups are banked
- **Passing or landing on Start mid-fight** does the following at once:
  - +5 max HP and heal 5;
  - +20% heal if you landed exactly on Start;
  - +1 to a counter of banked level-ups shown on screen.
- **No reward menu opens during a fight.** Delete the mid-fight `levelup` phase.
- **After a fight is won**, before returning to the map, you pick one reward per banked
  level-up. Each pick is 1 of 3, the same as in 001.
- **If the player dies,** banked rewards are lost.
- **The Forge's land effect** still asks you to choose a space to upgrade at once. It is a corner
  effect, not a level-up.

**The rewards**

| Reward | What it does |
|---|---|
| Fill a plot: Attack / Defend / Charge | Three separate cards. Turn a plot of your choice into that space type. |
| Upgrade | One "+" tier on an A, D or C space of your choice. |
| Expand | Insert a new empty plot after an entry of your choice. |
| Demolish | Remove an ordinary space or plot of your choice. The 8-space minimum still applies. |
| Corner: Shrine / Corner: Forge | As in 001. |

- Only offer a reward that can be used. For example, "Fill a plot" needs at least one plot.
- 001's "Add Attack/Defend/Charge" and "Remove" are replaced by Fill, Expand and Demolish.

### Tests (add to the runner; keep all old tests passing or update them to the new rules)
Cover at least:
- the 24-space starting layout and counts;
- plots doing nothing;
- each hazard's pass and land effect, including the Wall stopping a move;
- hazards only ever on plots;
- strengthening once all plots are full;
- the target plot being shown in the intent before the enemy acts;
- Block lasting through exactly one move;
- pass effects of the three "+" spaces;
- a Primed Attack keeping 1 Charge, and losing that status when the Charge space before it is
  removed;
- the event space never on a corner, the player's space or a hazard;
- each card;
- forward card moves triggering passes, and backward ones not;
- no mid-fight reward menu, and banked rewards offered after a win;
- hazards and the event space gone after a fight;
- one seed giving the same run twice.

## Part 2: the bot
Update `scripts/check_full_run.gd` for the new rules. Keep it sensible, not clever:
- avoid landing on hazards;
- prefer routes that pass few hazards;
- take the event space when HP is fine;
- use Charge for strong attacks;
- fill plots before anything else.

Run 200 seeds and print:
- win rate;
- average turns per fight;
- average level-ups per fight;
- average damage taken per fight, split into from passing and from landing;
- event cards drawn per fight;
- average number of hazards on the board when a fight ends;
- average final board size, split into plots and other spaces;
- deaths by enemy and fight number;
- turn-cap timeouts.

## Part 3: tuning
**Targets** (200 seeds):

| Measure | Target |
|---|---|
| Turns per fight | 6–8 |
| Level-ups per fight | 0.8–1.3 |
| Win rate | 40–70% |
| Boss deaths | no more than 60% of all deaths |
| Turn-cap timeouts | 0 |

**What you may change:** only numbers in `balance.gd`, and enemy HP and hazard numbers. Don't
change rules.

**Report:**
- the first run (numbers as written above);
- every change you made, one row each;
- the final run.

If a target can't be reached with numbers alone, stop tuning and say why in the report.

## Part 4: the screens
Keep the 001 screens and style. Change them so that:
- **Plots** look clearly empty (outline only).
- **Hazards:**
  - each one is drawn on its plot with its name or an icon;
  - its pass/land numbers are shown, e.g. `2/8`;
  - a strengthened hazard shows its new numbers.
- **The enemy intent** shows what it will build, e.g. "Spikes 2/8". The target plot is
  highlighted on the board in the enemy's colour.
- **The event space** is a clear marker with a "?" on top of its space.
- **When a card is drawn,** a short panel or log line shows the card's name and what it did.
- **Dice targets:**
  - the highlighted landing spaces also show the damage that move would take (pass + land);
  - this is the most important help for the player.
- **A primed Attack** has a small mark.
- **Level-ups:**
  - a "Levels banked: N" counter during the fight;
  - after a win, the reward cards for each banked level, one after another, then the map.
- **Shots** go in `docs/shots/002/`:
  - a fight with several hazards and the intent highlight;
  - the dice targets with damage previews;
  - the event card;
  - a Wall;
  - the rewards after a fight;
  - victory and defeat.

  Look at every shot by eye and fix anything that overlaps.

## Part 5: the web build (required)
- Same preset, script and link as 001: https://homeserver.tail1b4894.ts.net/asok/
- Check which Godot is on the PATH (`godot --version`; it may now be 4.8):
  - if the export templates for that version are missing, don't download anything;
  - say so at the top of the report, and leave the old build in place.
- Make the same checks as 001 (HTTP 200 for the page, `.wasm` and `.pck`; no errors in the
  export log).
- The **very last thing** of the run: export the web build from the final commit. Put the link
  and that commit at the top of the report.

## Done means
- All tests pass headless.
- The bot output has been run before and after tuning.
- The shots have been looked at.
- The web build is live, or the report says plainly why not.
- `docs/reports/002-report.md` is written, in the same shape as report 001, and ends with
  simple questions for the user's play test.
- This brief is moved to `docs/done/`.
- Commit as you go on `sleepytoken/hazard-board`.

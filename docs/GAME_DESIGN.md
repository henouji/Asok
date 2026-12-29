# Asok: game design

Working title: **Asok**. A roguelike played on a Monopoly-style ring board. Agreed with the user
on 2026-12-21. This doc is the source of truth for what the game is. Numbers are first guesses
and live in one place in code (`core/balance.gd`) so they can be tuned.

## Pitch: "your board is your deck"

In a deckbuilder you draw cards from your deck. Here you **move around your board**, and the
space you land on is what you do. Over a run you reshape the board (add, upgrade and remove
spaces), so the board plays the role of the deck.

**The core tension:** a bigger board gives more options, but a lap takes longer, and every lap
is a level up. A small board levels up fast but has less variety. Removing spaces is the board's
version of keeping a deck thin.

## The fight board

- A ring like a Monopoly board: **4 corners**, and a run of spaces along each side.
- Ordinary spaces are one of three kinds:

| Space | Effect when you land on it |
|---|---|
| **Attack** | Deal 5 damage, plus 5 per stored Charge. Uses up all Charge. |
| **Defend** | Gain 6 Block. Block soaks up damage and lasts through the enemy's next move, then it's gone. |
| **Charge** | Gain 1 Charge (most you can hold: 3). |

- Starting board: 16 spaces = 4 corners + 3 per side, made of 5 Attack, 4 Defend, 3 Charge.
  Sides may end up different lengths as spaces are added or removed.
- **Upgrades.** In the demo, each space has one "+" tier: Attack+ (8 + 5 per Charge),
  Defend+ (10 Block), Charge+ (+2 Charge). In the full game, upgrades branch:
  - Attack → Cleave / Twin Strike / Venom
  - Defend → Thorns / Parry / Bulwark (Block carries over)
  - Charge → Overcharge (+2) / Siphon (+1 Charge and heal)

## A fight turn

Fights are one-on-one duels. You always see what the enemy will do next (its **intent**).

1. **Roll one die.** Its landing space is highlighted.
2. **Keep or reroll** (decided 2026-12-22). Move that many spaces forward, or spend a token to roll
   a second die, then move by **either** die. The dice come one at a time, so nobody reads
   them as a sum (playtesters did with the old "roll 2d6, pick one" rule). One reroll per
   turn.
   **Reroll tokens** (decided 2026-12-22, built 2026-12-24): a reroll is no longer free. Each one spends a
   reroll token, and tokens are earned on the Start lap. Why: with free rerolls the bot
   rerolled on 6.65 of 7.83 turns, so it was not a choice.
   - Start the run with **2** tokens. Passing Start gives **+1**; landing on it exactly gives **+2**.
   - You can hold at most **3**. Still one reroll per turn.
   - Tokens **carry over between fights**, like HP, so saving them is part of the run.
   - The bot spends 1.4 a fight. With no token there is no Reroll button that turn.
3. **Nudge (optional):** spend 1 Charge to move 1 space more or 1 space less. Once per turn,
   and still allowed after a reroll.
   A move is always at least 1 space.
4. **Passing corners** triggers their pass effects on the way (passing Start = level up).
5. The space you **land on** happens (Attack, Defend, Charge, or a corner's land effect).
6. The **enemy** does what it announced, then shows its next intent.

So every Charge is a choice: **hit harder, or land exactly where you want.**

- Your spot on the fight board **carries over between fights**.
- **Half your Block stays** after each landing, rounded down (2026-12-24*; before, all of it was lost and 70% never
  stopped any damage). Traps on the move and on the landing are soaked first.
- Charge and Block reset to 0 when a fight ends. HP carries over (it's a roguelike).

## Corners

Every corner has two effects:

- a **pass** effect: small, and it happens every time you go past it;
- a **land** effect: big, and it only happens if you stop on it exactly.

Choosing when to reroll and nudging with Charge make aiming for an exact landing a skill.

### Start (fixed, always there)
- **Pass:** level up (see below), and +1 reroll token.
- **Land exactly:** level up, heal 20% of max HP, and +2 reroll tokens.

### The other 3 corners are slots
They start empty. During a run you find **corner pieces** and install them in a slot, which
makes the corners a second way to build your run. An empty corner does nothing when passed or
landed on. Ideas for corner pieces:

| Piece | Pass | Land exactly |
|---|---|---|
| **Shrine** | heal 1 | heal 15% of max HP |
| **Forge** | +1 Charge | +1 Charge, and upgrade a space of your choice |
| **Battery** | guns on the side before it hit for 2 each | guns on both sides hit for 4 each |
| **Banner** | +4 Block | the next space you land on works twice |
| **Wizard Tower** | 3 damage, +3 per Charge you hold | 7 damage, +7 per Charge you hold |
| **Oil Cauldron** | 2 damage | the enemy burns: 4 damage before each of its next 3 moves |
| **Dragon Roost** | — | 25 damage, once per fight |
| **Frost Tower** (unlocked) | 4 damage | the monster loses 2 turns |
| **Storm Spire** (unlocked) | 2 damage per trap on the ring | 5 damage per trap on the ring |
| **Catapult** (unlocked) | throws back the next trap on the side ahead, for 2 damage | throws back every trap on both sides next to it, 2 damage each |
| **Portal** (unlocked) | — | jump to the corner across the ring and use it, as if you had landed there |
| **Market** | +gold | open the shop |
| **Arena** | — | fight an elite right now for a rare reward (the risky corner, like Monopoly's Jail) |
| **Vault** | store 1 Charge above the cap | release all stored Charge |
| **Armory** | — | choose a new space and place it |

**Battery** (built 2026-12-24). Guns are Attack, Archer, Cannon and Ballista spaces. The whole side fires, even if
the knight started partway along it. Shots use no Charge, and upgrades and set bonuses don't change
them. Locked guns don't fire.

**Banner** (built 2026-12-24).
- Its Block covers the rest of that move, and half of what is left stays after the landing.
- "Twice" runs the space's own effect again. Attack and Cannon deal the same damage both times and
  spend their Charge once. A set bonus is added once.
- The effect waits for a space that does something. Corners, plots, hazards, Amplifiers, event cards,
  locked spaces and a Cannon with no Charge don't use it up. It doesn't stack, and it ends with the fight.
- On the two sides next to a Banner, **two** matching spaces make a set instead of three. Two Banners
  on one side still need two.

**Wizard Tower, Oil Cauldron, Dragon Roost** (chosen by the user and built 2026-12-24).
- The Wizard Tower spends no Charge. The first idea had no damage without Charge; the bot then won less
  often with it than with no tower at all, so it now always hits once.
- The fire burns at the start of the enemy's turn and can win the fight before it moves. Landing on a
  Cauldron again starts the 3 turns over; fires don't stack. A Frenzy card's extra move doesn't count as a turn.
- Two Dragon Roosts have a dragon each. The dragons are ready again in the next fight.

**Frost Tower, Storm Spire, Catapult, Portal** (built 2026-12-27; the user picked the four, the numbers and the rules
marked * are first guesses). They have to be unlocked, see Unlocks.
- **Frost:** the first lost turn is the one right after you land. The move the monster has shown waits, and comes when it
  thaws.* A wound-up Brute stays wound up, so there is more time to stagger it. Fire burns on. Freezing again starts the count over.
- **Storm Spire:** the traps stay. It rewards leaving them up, where the Catapult clears them.
- **Catapult:** a trap thrown on a pass is gone before you get to it, a Wall or the one you would land on too.
- **Portal:** it is a jump, so passing over Start earns nothing. Across from Start it lands on Start: a level, the heal and
  2 tokens.* Two Portals across from each other carry you over once.

## Level up (one per lap)

Chosen by the user 2026-12-23: **wins add new spaces, level-ups shape the ring you have.** (Built
2026-12-23. The numbers are starting values in `core/balance.gd`.)

Each time you pass (or land on) Start you get +5 max HP and bank one level-up, picked after the win.
A level-up offers **one card of each kind; take one**:

| Card | What it does |
|---|---|
| **Upgrade** | Any space but an Amplifier gets its + tier |
| or **Recruit** | An Attack becomes an Archer or a Cannon (the card says which) |
| **Rearrange** | One of: **Swap** two spaces or plots (50%), **Demolish** one (25%), **Expand** by an empty plot (25%) |
| **Tower** | Build a random tower on a corner: Shrine, Forge, Battery, Banner, Wizard Tower, Oil Cauldron, Dragon Roost or one you unlocked, equally likely |

- **Recruit** (chosen by the user 2026-12-24, built 2026-12-25) takes the Upgrade card's place half the
  time. It adds no space, so new spaces still come only from wins. An Attack+ becomes an Archer+ or
  Cannon+.* Attack, Archer and Cannon are one family, so sets stay whole. (* = not yet confirmed by the user.)
- **Swap** moves the whole space, upgrade included. Corners can't be swapped, and neither can two
  spaces that are the same, since nothing would change. The knight stays at the same place on the ring.
- **Demolish** keeps at least 8 ordinary spaces and two empty plots, and can't take the space you
  stand on.
- **Towers** go on an empty corner, and the same one can be built more than once. With no empty
  corner left, the card replaces a tower you pick. It never offers a tower that would change
  nothing, and Start can't be replaced.
- A card with nothing to do gives its place to a second, different Rearrange card.
- **On screen:** a Swap takes two clicks. After the first, places that make a set are gold and ones
  that break a set say so; click the first space again, or Undo pick, to take it back.
- Relics are for the full game.

**Reward screen (settled):** the board dims and the offered cards sit big in a centred row under the board
(not a side list; the board stays visible above so hovering can light it up). Each card is a big icon, a name and one line. Hovering a card highlights the spaces
it could affect on the board behind. Cards pop in; the picked one flies to the board and becomes the
placing step.

**New buff spaces (settled; numbers are first guesses for the bot to tune).** They were
level-up rewards at first; since 2026-12-23 they come only from wins:
- **Archer:** fills a plot. Pass: shoots 3 damage. Land: shoots 8.
- **Amplifier:** upgrades (+) both neighbouring spaces the moment it is placed, and stays active: a
  space placed next to it later is upgraded too. **Enemies can disable it** for a while.
- **Cannon:** pass: nothing. Land: spends all Charge for 10 damage per Charge.
- **Field Kitchen** (the healer, in theme): pass: heal 1. Land: heal 5.

**Upgraded buff spaces** (chosen by the user 2026-12-24, built 2026-12-25). The Upgrade card, the Forge and
Amplifiers work on them too. They never come upgraded from a win.

| Space | Pass | Land |
|---|---|---|
| **Cannon+** | — | 8 damage, +10 per Charge, so it fires without Charge too |
| **Archer+** | 5 damage | 12 damage |
| **Field Kitchen+** | heal 2 | heal 8 |
| **Ballista+*** | — | 3 damage per space moved |

**Jam:** a new enemy move that disables the Amplifier for 2 turns. While it is jammed its neighbours
do not keep their upgrade (they play as plain spaces); when the jam ends they are upgraded again.
An Amplifier is not itself upgradable, so Amplifiers next to each other do not chain.

**More buff spaces (settled 2026-12-22; numbers are first guesses for the bot to tune).** Buffs stay as spaces on the
board (no statuses on the knight, no relics for now). These join the cards offered after a win:
- **Ladder:** pass: nothing. Land: climb to the matching space on the **next side** (the next
  quadrant, going forward), for shorter laps and better aim.
  - "Matching" means the same position along the side; if that side is shorter, the last space.
  - The space you climb to does **not** take effect: the Ladder moves you, it is not a second landing.
  - Climbing is a jump: the corner in between does nothing, and climbing past Start does
    **not** count as passing it (no level up, no tokens). A Ladder on the last side costs you that lap.
- **Ballista** (built 2026-12-24): pass: nothing. Land: **2 damage per space moved** (2–14), so big rolls
  pay off. Only the move that lands on it counts, and a Teleport is no move. It is in the Attack family.
- **Barricade:** pass: +1 Block. Land: your Block lasts one more move.

Turned down: Sapper (clears hazards), Watchtower (you choose the enemy's next hazard plot),
Oil Cauldron (destroys the next hazard built beside it). Also not now: statuses on the knight, relics.

## A new space after every win

Decided 2026-12-23: the ring should grow into a deck the player built. (The numbers are starting
values, and two rules marked * are first guesses that the user has not weighed in on yet.)

- Winning a normal fight offers **three spaces: take one or skip**. The boss and Rests offer
  nothing. **Skipping gives a reroll token** (2026-12-24*; it used to give nothing).
- **Each Fight on the map shows a kind:** Attack 35%, Defend 25%, Charge 15%, Buff 25%. One of the
  three cards is always that kind; the other two are of two different other kinds. The monster
  is shown too (see the map section). On the map a Buff is a gold star, the others are their board icons.
- An Attack, Defend or Charge card has a 25% chance to come upgraded (+). Buff cards are Archer,
  Amplifier, Cannon, Field Kitchen and Ballista (Ladder and Barricade join once they are built).
- **Placing:** on any empty plot. **Two plots always stay empty,*** so enemies keep somewhere to
  build. With two plots left the new space replaces an ordinary space you pick, and its upgrade
  goes with it. Corners can't be replaced. The pick never changes the ring's length.
- The two-plot limit holds for level-ups too: with two plots left Demolish can't take a plot.
- The new space is picked first, then any banked level-ups.
- Enemy HP went from +10% to +30% per fight won to make up for the stronger ring (+40% with sets, +55% with the
  new level-ups, +45% with four towers, +40% with seven, +20% with reroll tokens;
  now by map row, see Enemies).

## Sets: three of a kind on one side

Chosen by the user 2026-12-23: where you place a space should matter as much as which one you take.
(Rules marked * are first guesses that the user has not weighed in on yet. The numbers are in
`core/balance.gd`.)

- The corners split the ring into four sides. **Three spaces of one family on the same side make a
  set.** They don't have to be neighbours. More than three still count as one set.*
- **Landing** on any space of a set gives its bonus, on top of what the space does. Passing gives
  nothing.

| Set | Bonus on landing | Spaces that count |
|---|---|---|
| Attack | 3 damage | Attack, Archer, Cannon, Ballista |
| Defend | +3 Block | Defend, Field Kitchen |
| Charge | +1 Charge | Charge |

- **A set also works while it stands** (2026-12-24*), so each family asks you to move differently:
  - **Defend:** damage your Block stops hits the monster too. Walk through traps on purpose.
  - **Charge:** you can hold 4 Charge instead of 3. Save up for one big shot. A set that breaks takes no Charge away.
  - Attack has only its landing bonus, since it was already the strongest.
- The **Amplifier** counts as every family. Landing on it gives the bonus of every set it is part
  of.* A jammed Amplifier doesn't count until the jam ends, and Amplifiers alone make no set.*
- A Cannon with no Charge still gives the set's 3 damage.* A locked space, or one with the event
  card on it, gives no bonus.*
- The starting ring has no set. One Attack on the second or fourth side completes one.
- **Look:** the wall behind a set gets a gold rail and cloth in the family's colour. While placing a
  space, plots where it completes a set are gold and say so, and spaces whose set would break say
  that too.
- Barricade joins the Defend family once it is built.
- Enemy HP went from +30% to +40% per fight won to make up for the bonus (+20% now, with reroll tokens).

## The map mini-board (run structure)

Each act has its own small **map board**, separate from the fight board.

**A branching path to the boss** (decided 2026-12-22; replaces the ring where the boss came
after K clears).

- The map runs from the Entrance to the **boss**, in rows. **Paths split and rejoin**: each space
  leads to one or two spaces in the next row, so there are many routes and they all meet at the boss.
- **One row per move, no dice on the map** (2026-12-22; replaces rolling to march). The spaces
  you can reach in the next row are lit; click one. At a fork you choose the way.
- Every row is a stop: a Fight takes you to the fight board, and a Rest heals 30% of max HP.
  After the last row, the next move is the boss.
- Demo map: **5 rows** between the Entrance and the boss (so 5 stops, then the Warden),
  2, 3, 2, 3, 2 spaces wide. Row 1 is all Fights; from row 2 on, each row has a 45% chance to
  hold one Rest. Some links are left out at random so that not every space forks. Shown as
  "N stops before the boss".
- **You see every monster before you pick a route** (2026-12-24*). The monsters in a row are all different,
  and the Brute never waits in row 1. Pointing at a space gives the monster's HP and what it pays.
- **Elites** (2026-12-24*): a tougher monster on a gold slab, with 50% more HP and one trap already built.
  From row 3 on, each row has a 45% chance of one, there is at least one per map, and there is always a
  route from the Entrance to the boss that avoids them all. Beating one gives the usual new space, then a
  choice of **one of two towers**, which you can skip, then any banked level-ups.
- Bot (2,000 runs): planning the route wins 75.8%, a random route 67.6% (docs/reports/016-report.md).
- Full game: more space types (Shop, Treasure, Event), and 3 acts, each with
  a new map and harder enemies.
- **Voxel look** (2026-12-22): the path is laid across a long floating island, Entrance on the
  left and boss on the right, with the fight board's camera and light. Spaces are stone slabs with
  a coloured top. A Fight shows its monster in its own colours (an Elite is bigger, on gold), a Rest
  a campfire, and the boss the Warden on a big purple slab. Links are stepping stones: they glow on
  the links you can take and turn gold along the way you walked. A badge below each Fight still ahead shows what
  it gives: the kind of space (a star is any buff space), and a tower too for an Elite. Spaces you passed turn to grey stone,
  and cleared ones get a little gold flag. The knight hops along the route to the space you click.

## Worlds

- **The Rampart** is the first world. Beating the Warden there unlocks the **Frozen Keep** (chosen by the user 2026-12-27). It is
  **its own run**: you pick the world at New run and start with a fresh ring.
- **Ice** (the user's choice: "fixed spots on the wall"). One icy spot on each side,* the same places for the whole run.
  Nobody can stop on ice: you slide on to the next space, so two different rolls reach the space after it.
  - The icy spot counts as passed: its pass effect works, and a trap there does its pass damage.*
  - Slides go on over more ice, and onto a corner, which you then land on. A Wall on the ice stops you.*
  - A shove slides back over ice in the same way.* The event space, Teleport and Express never leave you on it.*
  - The ice belongs to the place. A Swap changes what stands there, not the ice; Demolish takes both away.*
- The land is under snow. Monsters (the user picked four of six ideas, and the boss, 2026-12-27; the numbers and exact rules are first guesses*):

| Monster | HP | Moves (repeating) | The question it asks |
|---|---|---|---|
| Ice Spider | 16 | Spikes → Web → Web | Do you still dare to use the ice? |
| Frost Wolf | 16 | Spikes → Howl | Can you plan around a shifted roll? |
| Snowman | 16 | Spikes → Snow Wall → Spikes | Can you use a wall to stop where you want? |
| Mammoth | 22 | Crack → Big Spikes → rests | Can you hit hard before the ice breaks up? |
| **Boss: Frost Dragon** | 44 | Spikes → Breath → Big Spikes → Breath | Where will you be when a side freezes? |

  - **Frost Web:** goes where a slide ends, on a space or plot. Landing costs 7 HP, and the space there still works.
  - **Howl:** your next move goes 1 space further. The die shows it as "3+1".
  - **Snow Wall:** goes up a few spaces ahead of you, on a space or plot. It stops you, the space there works, and the wall breaks. It
    melts by itself after 4 turns.
  - **Cracked Ice:** on an icy spot. Walking over it is safe. Sliding over it costs 7 HP, and then the ice closes again.
  - **Breath:** a whole side is ice for 3 turns, so anyone who stops there slides on to the next corner. The side is shown a turn ahead.
  - Mammoths never wait in the first row.
- Bot (1,000 runs): 71.0% wins, against 75.7% on the Rampart. The witch wins 71.2% and 76.8%.

(Rules marked * the user has not weighed in on yet.)

## Enemies

Each enemy repeats its moves in order, and you always see the next one. Their special angle: **they mess
with your board.** They never attack the knight; they build traps, mostly on empty plots. (Table and rules as built
on 2026-12-24; those marked * the user has not weighed in on yet. The numbers are in `core/enemies.gd` and
`core/balance.gd`.)

| Enemy | HP | Moves (repeating) | The question it asks* |
|---|---|---|---|
| Slime | 16 | Spikes → Ooze → Ooze spreads | Can you keep your ring clean? |
| Brute | 20 | Wind-up → Big Spikes | Can you hit hard right now? |
| Hexer | 16 | Spikes → Rot → Jam → Curse | Do you rely on one space? |
| Shover | 16 | Spikes → Shove | Is the ground behind you safe? |
| **Boss: Warden** | 44 | Spikes → Wall → Big Spikes → Lock | |

| Trap | Pass | Land |
|---|---|---|
| Spikes | 4 | 10 |
| Big Spikes | 5 | 14 |
| Rot | — | 4, and lose all Charge |
| Ooze | — | no nudge next turn, and a space under it does nothing |
| Wall | stops you | — |

- **Landing on a trap breaks it**,* after it has done its work. The plot is free again, for you or the enemy.
- **Ooze spreads*** to a space or plot beside it, so it can cover your own spaces. Landing there once cleans it.
- **Stagger:*** after its wind-up, 12 damage (+2 per map row) before its next move cancels the Brute's Big Spikes.
  The damage still needed is the second line of the bubble over its head.
- **Curse:*** the space you end your move on does nothing for 8 landings, about a lap. Plots, corners and Start
  can't be cursed, so where you stop matters.
- **Shove:** pushes you back 2 spaces. Moving backwards never triggers corners, and a shove stops at Start, so you
  can't earn a level up twice from one crossing. **A trap you are shoved onto goes off.*** The price on a move's
  button counts that damage.
- **Lock:** a random space does nothing for 2 landings.
- **By map row** after the first, monsters get 15% more HP and traps 8% more damage (2026-12-24*). Late fights are sharper,
  not only longer.
- Full-game ideas: swap two of your spaces, steal Charge, add a curse space to your board for
  good (like a curse card in a deckbuilder).

## Saving and defeat

- The run is saved after every action, one run at a time (2026-12-24*). The main menu then offers **Continue** and
  **New run** (which asks first). Closing the game in a fight goes on at the same spot with the same dice, so quitting can't undo a roll.
  The save goes when the run ends. A rules change can make older saves unplayable; they are then dropped.
- The defeat screen shows the trap that ended the run, how much HP the monster had left and the ring you built, with
  a button that starts a new run at once.

## Unlocks

- Chosen by the user 2026-12-27, from five ideas: **the witch**, a second playable character (see Characters), on the first win; a second
  world, the **Frozen Keep**; and **new towers**, one per milestone. Unlocks add ways to play, not permanent power.
- They are kept between runs, apart from the saved run. The practice game unlocks nothing. The list and the
  conditions are in `core/unlocks.gd`.
- When a run unlocks something, a panel over the end screen says what it is.
- **Tower milestones*** (`core/milestones.gd`) are looked at when a fight is won and count at once, even if the run is lost
  later. The tower joins the cards from the **next** run on. The same seed gives other cards once more towers are unlocked.

| Tower | Milestone |
|---|---|
| Frost Tower | Win a fight without losing any HP |
| Storm Spire | Win a fight with 5 traps on the ring |
| Catapult | Beat an Elite |
| Portal | Beat a boss (the Warden or the Frost Dragon) with three towers built |

- **Unlocks** on the main menu lists everything that can be unlocked and how; an unlocked tower shows what it does.

## Characters

- New run asks who to play once there is more than the Knight. The list is in `core/heroes.gd`.
- **The Knight** (30 HP): his Attacks fire all the Charge he holds.
- **The Witch** (20 HP*), unlocked by the first win. The user's words for her: "She throws powder kegs onto spaces, which
  blow up when she passes them again. You plan a lap ahead instead of just reacting." The details below are not confirmed yet:
  - Her Attacks use no Charge and get nothing from it.* Nudges, Cannons and the Wizard Tower work as for the Knight.
  - She starts each fight with 1 Charge.*
  - Once a turn, before or after the roll, she can throw a keg for 1 Charge onto any space or plot but a corner, her own space or one that
    holds a keg.*
  - It blows up when she passes it, lands on it or is shoved onto it: 3 damage, 3 more for each turn it has waited, 12 at most.*
  - It takes a trap on that space along before the trap does anything.*
  - Kegs left over go when the fight ends.*

## Sound

- **Music:** an orchestra, one track at a time for the menu, map, fights and boss. The Rampart and the Frozen Keep each have
  their own map, fight and boss tracks (the user, 2026-12-29); the Keep's are colder.* Made by `scripts/make_music.py`.
- Sound effects (2026-12-26*) fit the wooden toy castle: wood, stone, powder and small bells,
  with a small brass horn for the big moments.
- Everything that happens in a fight has its own sound, so a turn can be followed by ear. The knight's biggest hit is the
  loudest: a Cannon or Attack you land on booms, a gun you pass only pops.
- **Sound** in Options sets the volume; all the way down is silent.
- The sounds are made by `scripts/make_sfx.py` (change one there and run it again); `scenes/sfx.gd` plays them.

## Main menu and pause

- The main menu (2026-12-25*) stands beside a siege that plays by itself. It has Continue, New run, How to play,
  Options and Quit (not in the web build). A seed for the next run can be typed at the bottom right.
- Esc, or the button beside the "?", pauses a run: Resume, How to play, Options, Main menu, and the run's
  level, fights won, turn and seed.

## Tutorial: the practice game

The user, 2026-12-26: "The tutorial should be a small game like this that teaches the player how to play", and "for new
comers only". (Rules marked * are first guesses that the user has not weighed in on yet.)

- **A short run by the usual rules*** on a set ring and a straight map: Slime, Shover, campfire, Brute. The knight says
  one short thing at a time, with an arrow at what it means.
  - **Slime:** rolling, moving, traps, Charge, a reroll and a big shot; then a new space that makes a set.
  - **Shover:** the monster's next move, nudges, a lap, Block; then a level-up.
  - **Brute:** no set dice and hardly any help. It is the test.
- The first dice of the first two fights are set, so that each lesson comes up. The knight can't fall. Nothing is saved, and
  a saved run is left alone.
- **For newcomers only:** their first New run starts it, and the real run follows. It is off for good once it is played,
  skipped, or a real fight is over, and never comes up by itself for someone with settings or a run from before.
  "How to play" on the main menu can start it again.* A typed seed goes straight to the real run.
- A real run has no bubbles.
- Ring, map and dice are in `core/training.gd`; the lessons and their conditions in `scenes/tutorial.gd`.

## Theme and look

**Setting: Rampart patrol** (decided 2026-12-21). You walk the walls of a besieged keep. The
ring board is the rampart walkway, plots are broken stretches of wall, enemies set traps on them,
and the corners are towers (Shrine, Forge, Market…). The Warden holds the gate.

- **Art style: voxel** (decided 2026-12-21). Everything, characters included, is built from
  small cubes and seen from an isometric angle. Mockup: option A on the "Asok: blocky rampart
  look options" canvas.
  - **Real 3D:** real cubes in Godot, with an orthographic camera at the classic isometric angle
    (the ring shows as a diamond) and real light and shadow. The web build uses the
    Compatibility renderer. The build machine has no GPU, so the look is checked in the browser.
  - **Mood: daylight toy.** A bright sky, soft shadows and saturated colours, like a toy on a table.
    `art/daylight.gd` holds the one light and sky for every 3D view. A model's colours show on screen as written.
- **Motion and feel** (decided 2026-12-21):
  - **The knight marches**, one stomping step per space, and pass effects go off as it steps over
    each space.
  - **The enemy is shown at the middle of the board,** in the courtyard inside the ring, facing
    the knight. Its name, HP bar and intent float above its head, not in a side panel.
  - **A voxel die tumbles** in the courtyard, in front of the enemy, and settles; then you
    keep it or reroll.
  - **Hits are punchy:** screen shake, cubes bursting off, big damage numbers, a short freeze on
    impact.
- **UI: chunky toy.** Rounded, thick panels, a bold rounded font and bright colours, laid over
  the 3D board.
- **Glyphs, not words, during play** (user, 2026-12-24: "why are there a lot of text? cant they just be
  glyphs?", above all the bubbles). Tags, floating messages, the enemy's next move, event cards and the
  map strip use small pictures and numbers. The words show when you point at something, and the "?" at
  the bottom left has the current step, the last turn's log and a key. Names, short headings and the
  descriptions on the cards you pick (new spaces and level-ups) stay as words. The set is in `scenes/glyph.gd`; write `{land}10` in any text to use it.
- **A quiet board** (user, 2026-12-27: "The screen is too cluttered"; the details are first guesses*). After a roll each
  result is a big button: the number, all the damage the move deals and what the space gives, and under it the HP it
  costs. The board shows only that number where it lands. A nudge (blue), a trap, a keg or any other space tells what
  it does when you point at it; on a touch screen the first tap on a blue space shows its price and the second
  goes. A trap also shows its numbers while it is built. The whole ring always shows, and the buttons are in the bottom
  right corner, off the wall. The bubble over the monster has one thing: what it does next and the worst it can cost you.
  Point at it or tap it for the whole rule (user, 2026-12-27: "Do all 5", to a list of readability fixes*). Level, turn, fights won and seed are in the pause menu.
- **On a touch screen*** (`scenes/touch.gd`): a tap counts when the finger comes up. Two fingers pinch to zoom in on a fight, then one
  drags the view; pinched back out, it is as it was. At a fork on the map the first tap shows what waits there and the second goes.
  Help texts say "tap" where they say "click" to a mouse. The web build opens the phone's keyboard for the seed and asks for the phone to be held sideways.
- **First art pass covers:** the board and its spaces, the UI theme, and motion and feel.
  Enemies and the map come later.
- **Castle siege set** (added 2026-12-23): each monster has its own model and portrait (Slime,
  Brute, Hexer, Shover, Warden), and Attack and Cannon buff spaces have bigger siege guns whose
  barrels reach over the courtyard. The models are in `art/models/siege.gd`.

- **Visual polish** (2026-12-26): shaded nooks, a paved courtyard, flowers and glints, a small arrow over the player's
  figure while it stands, and small 3D scenes for Rest and Victory (`scenes/diorama.gd`).

Build brief: `docs/pending/003-voxel-look.md`.

## Core loop polish (2026-12-21, in progress)

Bot baseline before changes (200 runs): 65.5% wins, 11.6 turns and 2.4 level-ups per fight,
60 of 69 deaths to the Warden, final board 15.1 ordinary spaces.

Decided:
- **Pass effects on spaces.** Upgraded ordinary spaces get a pass effect as well as a land
  effect, like corners do. Adjacency rules are part of this. The path you take matters, and so
  does where you place things.
- **Level-ups are banked.** Mid-fight you only see "+1 level"; the rewards are picked after
  the fight ends.

- **Bigger board with empty plots.** The starting board is longer and some spaces are empty
  plots that rewards fill. **Enemies hurt you through the board:** they put damage and
  debuffs onto plots, and the board they've changed is what decides how much damage you take.
  - Hazards follow the corner rule: **passing** one does a little damage, **landing** on it
    does the full amount (e.g. Spikes: pass 2, land 8).
  - All hazards are cleared when a fight ends.
- **Event space.** One special space that jumps to a random spot on every enemy turn. Landing
  on it draws a random event card that usually moves you. The next card is **not** shown.
- **Side sets.** Built 2026-12-23: see "Sets: three of a kind on one side".

Exact rules and first numbers for the next build: `docs/done/002-hazard-board.md` (report: `docs/reports/002-report.md`).

## Open questions

- Should taking unblocked damage drain your Charge? It would add risk to saving up.
- Should more than one nudge be allowed per turn?
- How should enemies get stronger from act to act?
- Gold and shop prices; what relics do.
- Is landing on an empty corner too punishing? The demo bot measures how often it happens.

## Demo (first build)

Core loop only, built in Godot 4.7. Brief: `docs/pending/001-core-loop-demo.md`.

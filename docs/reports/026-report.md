# Report 026: the Frozen Keep

A second world with its own run, unlocked by beating the Warden. The user chose, on cards and in chat on 2026-12-27: ice on fixed spots
of the wall, its own run with a fresh ring, the Ice Spider, Frost Wolf, Snowman and Mammoth, and the Frost Dragon as the boss.
The rules are under "Worlds" in docs/GAME_DESIGN.md; what the user hasn't weighed in on is marked * there.

## How it is built
- `core/worlds.gd`: the worlds. `RunState.world` says where a run is played; `Enemies.NORMAL` and `Enemies.BOSSES` are by world.
- `Board.ice` holds the fixed spots and `Board.frost` the dragon's ice. `Combat.path_of` does the sliding, so moves, previews and the
  forecast all agree. The spots slid over count as passed.
- Snow is the summer land with its greens and blues recoloured (`art/winter.gd`). Monsters and traps are in `art/models/frost.gd`.

## Balance
The test bot, 1,000 runs each, planned route:

| | Rampart | Frozen Keep |
|---|---|---|
| Knight | 75.7% | 71.0% |
| Witch | 76.8% | 71.2% |

With all four milestone towers unlocked (joined after pull request 20) the Knight wins 67.7% in the Keep, mostly because more runs end at
the Frost Dragon (17.0% of those fights); on the Rampart the towers left it about even (75.6%, report 025).

With a random route the Knight wins 60.8% in the Keep. Lost fights by monster: Ice Spider 7.0%, Frost Wolf 4.9%, Snowman 2.0%,
Mammoth 7.0%, Frost Dragon 12.6% (the Warden: 13.5%). The first numbers gave 62.5%; the Web went from 10 to 7 damage, the crack from 9 to 7,
and the dragon breathes twice in four moves instead of building a third trap.

## Checks
- Unit tests for the ice (`test_ice`) and the monsters (`test_frozen_monsters`); one plays whole fights and compares every move's HP
  with the forecast.
- `smoke_playback` plays all five through the real fight screen, and now also checks that no trap or ice is left on screen.
- Real shots: `scripts/shot_ice.gd` and `scripts/shot_frozen.gd`.
- Not played by hand, not tried in the web build. The Snowman is the easiest; the bot doesn't aim for its walls on purpose.
- 242 unit tests after joining the milestone towers, `smoke_menu`, `smoke_ui` and `smoke_playback` pass. `smoke_tutorial` fails now and then on "goal: a click goes on":
  1 run in 5 before joining, and also 1 in 5 on main without this work. So it is an older problem with that check, and it is not fixed here.
- The forecast is compared with the real move in up to 2,000 random set-ups of ice, traps, kegs and every tower.

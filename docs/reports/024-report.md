# Report 024: the Witch

A second playable character, unlocked by the first win. Rules: "Characters" in `docs/GAME_DESIGN.md`. Real screenshots: `docs/shots/024/`.

- **Kegs.** Once a turn she throws a keg onto a space for 1 Charge. It waits, grows each turn, and blows up when she walks over it.
  The rules are in `core/combat.gd`, the numbers in `core/balance.gd`.
- **On the board:** a button beside the die (or T) lights the places a keg can go. A badge at each keg shows its damage now. The move
  preview counts kegs, and a trap under one is not counted against you.
- **New run** opens a panel with the two characters (`scenes/new_run_panel.gd`), and warns if a saved run would be lost. With only the
  Knight and no saved run it starts at once, as before. The last character played is selected.
- **Unlocked!** (`scenes/unlock_panel.gd`) shows whatever is in `run.unlocked`, from the texts in `Unlocks.LIST`.
- She stands in for the Knight in fights, on the map, at the camp and on the podium. The practice game keeps the Knight.

## Balance
The test bot, 1,000 runs each:

| Who | Wins |
|---|---|
| Knight | 75.7% |
| Witch, kegs thrown where they grow | 76.8% |
| Witch, kegs thrown just ahead of her | 64.9% |
| Witch, no kegs | 56.2% |

So planning a lap ahead is what makes her work. She throws 1.3 kegs per fight. With 24 HP the bot won 82.8%.

## Checks
- 202 unit tests (8 for her), and `smoke_ui` plays three of its six runs as her, throwing kegs through the button and a click.
- A bug found on the way: loading a saved fight would have reset her Charge. Fixed, with a test.
- Not played by hand, not tried in the web build or on a real graphics card.

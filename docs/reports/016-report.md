# Report 016: monster rules and traps you can break

Step 5 of the design audit. Shots: `docs/shots/016/` (CPU previews, `scripts/shot_monsters.gd`).

- **Landing on any trap breaks it.** Only Walls did before.
- **Each monster has a rule of its own:** the Slime's Ooze spreads onto your spaces; 12 damage after a Brute's wind-up
  cancels its Big Spikes; the Hexer curses the space you stop on; a trap you are shoved onto goes off.
- **By map row:** traps +8% damage, monsters +15% HP (was +20%).
- HP: Slime 16 (was 14), Shover 16 (was 18), Warden 44 (was 48). Elites have +50% HP (was +25%).
- The preview of a move now covers the enemy's shove, and it lives in the rules (`Combat.forecast`).

## Bot, seeds 1..2000, without Swaps

| | step 4 (report 015) | now |
|---|---|---|
| Win rate | 75.0% | **75.8%** |
| Turns per fight | 6.29 | about 6.0 |
| Losses to the Warden | 46% | 53% |

Fights lost, by monster: Slime 1.7%, Hexer 2.4%, Shover 4.0%, Brute 4.1%, Warden 14.4%. In the audit the Brute
stood out with 6.4% against 2.4-3.5% for the others.

## Routes (1,000 runs each; planned: 2,000)

| Route | win rate |
|---|---|
| planned, Elites only from 90% HP | 75.8% |
| planned, never an Elite | 75.0% |
| any Elite in reach | 68.8% |
| random | 67.6% |

With Elites at +25% HP, a random route came within 3 points of planning, so they went to +50%. The three lower rows
were measured with the bot's Elite limit at 70% HP; that limit plays no part in the random and never rows.

## Builds and towers

Always taking one kind: buff spaces 77.4%, Attack 73.8%, Defend 73.0%, Charge 72.8% (1,000 runs each).
Only one tower on offer: Battery 81.1%, Forge 79.0%, Shrine 76.9%, Wizard Tower 72.4%, Banner 71.1%, Oil
Cauldron 70.2%, Dragon Roost 69.6% (800 runs each).

## Checks
- 169 tests pass, 4 of them new. Two older tests now expect the new rules: a shove sets off traps, and Ooze may leave the plots.
- `smoke_ui`: 6 of 6 runs, every move preview checked against the real result (now damage dealt and shoves too), 0 wrong.
- `smoke_playback`: 0 errors in all 6 parts. The Slime and Brute fights there are longer now, so their moves get played.
- New in the bot's report: fights lost by monster.
- Not played by hand.

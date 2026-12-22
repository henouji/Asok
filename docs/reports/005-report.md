# Report 005: keep or reroll

Branch `sleepytoken/keep-or-reroll`. Brief: `docs/done/005-keep-or-reroll.md`.

## What changed
- **Fights:** you roll one die. The Roll button becomes **Reroll** until you use the die or
  reroll once. The new die must be used. Nudge still works after a reroll (once per turn).
- **Map:** one die, with a Reroll button next to it, same rule.
- **Double Step:** "Next turn: move twice. Each move gets its own roll." The second move rolls
  a new die that has its own reroll; nudge is still once for the whole turn.
- Hints, the start screen blurb and the opening log line now say "die", not "dice".
- Tests: 72 pass (new: one die and one reroll, nudge after reroll, map reroll; Double Step
  rewritten). `smoke_ui` 6/6 runs, 0 ghost errors; `smoke_playback` 0 errors and now presses
  Reroll in fights and on the map.

## Bot, 200 seeds (it rerolls when the average of the six possible new dice beats its die)

| | before (2d6, pick one) | after (keep or reroll) |
|---|---|---|
| win rate | 56.0% | **32.0%** |
| turns per fight | 7.92 | 7.75 |
| level-ups per fight | 1.13 | 1.06 |
| damage per fight (pass / land) | 10.98 (9.07 / 1.90) | 12.08 (8.63 / **3.45**) |
| event cards per fight | 0.59 | 0.41 |
| rerolls per fight | – | 4.17 |
| Warden share of deaths | 52% | 49% |

**The game got much harder.** Before, you picked the better of two dice you could both see.
Now you have one known die and a blind second chance, so you can aim less. Landing damage
nearly doubled. No numbers were changed; that is for the user to decide.

## Questions for the user
1. Win rate fell from 56% to 32%. Should we make up for it (for example cheaper nudges, a
   bigger nudge, weaker hazards), or is harder fine for now?
2. Is the reroll on the map worth keeping? It mostly saves you from landing back on the
   Entrance.

Shots: `docs/shots/005/` (a die with Reroll, after a reroll, the map with one die).

## After the report: pick either die after a reroll (user, 2026-12-22)
After a reroll the first die stays: you can move by **either** die. The first die slides aside
and only the new one tumbles in; their labels read "move 5" and "or 3". The map shows "6 or 4".

| | 2d6, pick one | must use the reroll | reroll, use either |
|---|---|---|---|
| win rate | 56.0% | 32.0% | **61.5%** |
| damage per fight (pass / land) | 10.98 (9.07 / 1.90) | 12.08 (8.63 / 3.45) | 10.64 (8.71 / 1.93) |
| rerolls per fight | – | 4.17 | 6.65 |

**Design note:** a free reroll that keeps the first die can never hurt, so the bot rerolls
almost every turn (6.65 rerolls in 7.83 turns). It is the old two-dice choice, shown one die at a time.

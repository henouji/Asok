# 005: keep or reroll (one die instead of two)

## Why
Playtesters saw two dice and added them up, as in Monopoly. The old rule was "roll 2d6, pick
one die". The new rule only ever shows one die, so there is nothing to add up.
Work in `/home/henouji/projects/Asok`, on a new branch `sleepytoken/keep-or-reroll` made from
`sleepytoken/hero-plate`.

Read first: the fight turn in `docs/GAME_DESIGN.md` (already updated), `core/combat.gd`,
`core/run_state.gd` (map dice), `scenes/fight_screen.gd`, `scenes/map_screen.gd`.

**This brief changes a rule.** The bot's numbers will move; report old vs new.

## The rule (decided with the user, 2026-12-22)
1. **Roll one die.** Its landing space lights up, as today.
2. **Keep or reroll.** Move by it, or **reroll for free**: a new die replaces it and must be
   used. **One reroll per turn.**
3. **Nudge** (1 Charge, ±1, once per turn) works as before, also after a reroll.
4. **The map uses the same rule:** one die, keep or one free reroll. No nudge on the map.

## Double Step (event card)
It used to mean "use both dice, one after the other". With one die it becomes:
**"Next turn: move twice. Each move gets its own roll (and its own reroll)."**
Nudge stays once for the whole turn.
(This wording was picked to fit the new rule. Flag it in the report if it plays badly.)

## Screens
- **Fight:** the Roll button becomes **Reroll** while a die is waiting to be used and the
  reroll is still available. After the reroll the slot is empty, as it is today while
  choosing. The die tumbles again on a reroll.
- **Hint line:** "Click the die or the glowing space, or reroll. Blue = nudged by 1
  (-1 Charge)." After a reroll: "Rerolled: click the die or the glowing space."
- **Map:** one die, a **Reroll** button next to it until it is used, and the hint "Roll a
  die, then click the highlighted space (or reroll once)."
- **Start screen blurb:** "Roll a die (reroll once if you don't like it) and march...".

## Bot
`scripts/check_full_run.gd` rerolls when the average best score over the six possible new
dice beats the best score of the die it has. On the map it rerolls a die that would land on
the Entrance.

## Rules
- Commit in small checkpoints; each message ends "prompt 005; checkpoint". Never push.
- Don't change `docs/GAME_DESIGN.md`; put design problems in the report.

## Done means
- Tests pass headless, updated for one die (and new tests: reroll once, reroll replaces the
  die, nudge after reroll, Double Step's two rolls, map reroll).
- `scripts/smoke_ui.gd` and `scripts/smoke_playback.gd` pass.
- Bot numbers before and after are in `docs/reports/005-report.md`.
- Shots: a die waiting with the Reroll button, after a reroll, the map with one die.
- This brief is moved to `docs/done/`.

class_name TestHelp
extends RefCounted
## Shared set-up for the combat tests. Layout by index:
## 0 Start | 1 A 2 . 3 D 4 C 5 . | 6 corner | 7 A 8 D 9 . 10 A 11 . | 12 corner
## | 13 . 14 C 15 A 16 D 17 . | 18 corner | 19 A 20 . 21 D 22 C 23 A

## A fight with no event space. Brute by default: its move 0 (Wind-up) builds nothing.
static func fight(seed_in: int = 1, enemy: String = "Brute") -> Combat:
	var r := RunState.new(seed_in)
	r.combat = Combat.new(r, enemy, 0)
	r.phase = "fight"
	r.combat.event_id = -1
	return r.combat

static func at(c: Combat, i: int) -> void:
	c.run.board.player_id = c.run.board.id_at(i)

static func put(c: Combat, i: int, kind: String) -> int:
	var id := c.run.board.id_at(i)
	c.hazards[id] = Enemies.new_hazard(kind)
	return id

## Move by `die` (die 0, given nudge). quiet: hide the event space and make a Brute wind up.
static func go(t, c: Combat, die: int, nudge: int = 0, quiet: bool = true) -> void:
	if quiet:
		c.event_id = -1
		if c.enemy_name == "Brute":
			c.move_index = 0
			c.target_id = -1
	c.dice = [die, die]
	c.phase = "pick"
	for o in c.options():
		if o["die"] == 0 and o["nudge"] == nudge:
			c.play(o)
			return
	t.check(false, "option not available")

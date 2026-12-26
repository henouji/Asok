class_name Training
extends RefCounted
## The practice game that teaches how to play: a short run by the usual rules, on a set ring and a set map.
## Two easy fights with set dice, a campfire, and a last fight without help. The knight can't fall in it
## (RunState.hurt), it is never saved, and scenes/tutorial.gd does the talking.

const SEED := 7

## Per side: A=Attack D=Defend C=Charge .=plot. The empty plot between the two Attacks on the third side
## is where the first new space makes a set of three.
const SIDES := ["DA.", ".C.", "A.A", "D.C"]

## One stop per row, from the Entrance to the last fight.
const STOPS := [
	{"type": "entrance"},
	{"type": "fight", "enemy": "Slime", "kind": "A"},
	{"type": "fight", "enemy": "Shover", "kind": "D"},
	{"type": "rest"},
	{"type": "boss", "enemy": "Brute"},
]

## The first dice of the fight in each row; after them the dice are free.
## Row 1: an Attack, a Charge, an empty corner, and with the reroll an Attack that wins the fight.
## Row 2: a Charge, then a lap past Start with a nudge in reach.
const DICE := {1: [2, 4, 2, 3], 2: [6, 2]}

static func make() -> RunState:
	var r := RunState.new(SEED)
	r.training = true
	r.board = Board.new(SIDES)
	r.map.nodes = []
	r.map.rows = []
	for k in STOPS.size():
		var n := {"type": "", "kind": "", "enemy": "", "elite": false, "row": k, "col": 0,
			"next": [k + 1] if k + 1 < STOPS.size() else [], "cleared": false}
		n.merge(STOPS[k], true)
		r.map.nodes.append(n)
		r.map.rows.append([k])
	r.map.flat = true
	return r

class_name MapBoard
extends RefCounted
## The map: a branching path from the Entrance (node 0) to the boss (the last node), in rows.
## Paths split and rejoin; every link goes one row forward, so a move of N steps from any space
## ends N rows ahead, on whichever space the branches you pick lead to.

var nodes: Array = []   # {type:"entrance"/"fight"/"rest"/"boss", row, col, next:[ids], cleared}
var rows: Array = []    # rows[r] = node ids in that row, top to bottom
var pos: int = 0
var path: Array = [0]   # every space you stopped on, in order
var trail: Array = [0]  # every space you marched over, stops included, in order
var clears: int = 0

func _init(rng: RandomNumberGenerator) -> void:
	var widths: Array = [1]
	for r in range(1, Balance.MAP_ROWS + 1):
		widths.append(2 if r % 2 == 1 else 3)
	widths.append(1)
	for r in widths.size():
		var ids: Array = []
		for c in widths[r]:
			ids.append(nodes.size())
			nodes.append({"type": "fight", "row": r, "col": c, "next": [], "cleared": false})
		rows.append(ids)
	nodes[0]["type"] = "entrance"
	nodes[-1]["type"] = "boss"
	for r in range(Balance.MAP_REST_FROM_ROW, Balance.MAP_ROWS + 1):
		if rng.randi_range(1, 100) <= Balance.MAP_REST_CHANCE_PCT:
			var ids: Array = rows[r]
			nodes[ids[rng.randi_range(0, ids.size() - 1)]]["type"] = "rest"
	for r in rows.size() - 1:
		_link(rows[r], rows[r + 1], rng)

## Links one row to the next without crossings. 2 -> 3: each space reaches the middle and its own
## side. 3 -> 2: the outer spaces go straight on, the middle one can go either way. One of the
## links into or out of the middle is sometimes left out, so not every space forks.
func _link(a: Array, b: Array, rng: RandomNumberGenerator) -> void:
	if a.size() == 1 or b.size() == 1:
		for i in a:
			for j in b:
				nodes[i]["next"].append(j)
		return
	if a.size() == 2 and b.size() == 3:
		nodes[a[0]]["next"] = [b[0], b[1]]
		nodes[a[1]]["next"] = [b[1], b[2]]
		if rng.randi_range(1, 100) <= Balance.MAP_DROP_LINK_PCT:
			nodes[a[rng.randi_range(0, 1)]]["next"].erase(b[1])
	else:   # 3 -> 2
		nodes[a[0]]["next"] = [b[0]]
		nodes[a[1]]["next"] = [b[0], b[1]]
		nodes[a[2]]["next"] = [b[1]]
		if rng.randi_range(1, 100) <= Balance.MAP_DROP_LINK_PCT:
			nodes[a[1]]["next"].erase(b[rng.randi_range(0, 1)])

func boss_id() -> int:
	return nodes.size() - 1

func row_of(id: int) -> int:
	return nodes[id]["row"]

## The spaces a move of `steps` can end on. The boss stops you: overshooting ends on it.
func targets(steps: int) -> Array:
	if row_of(pos) + steps >= row_of(boss_id()):
		return [boss_id()]
	var here: Array = [pos]
	for s in steps:
		var nxt: Array = []
		for i in here:
			for j in nodes[i]["next"]:
				if not nxt.has(j):
					nxt.append(j)
		here = nxt
	here.sort()
	return here

## Moves to a space (one of targets()). Returns its type.
func move_to(id: int) -> String:
	trail.append_array(_route(pos, id))
	pos = id
	path.append(id)
	return nodes[id]["type"]

## One way along the links from a to b (a not included); the first branch that gets there.
func _route(a: int, b: int) -> Array:
	if a == b:
		return []
	for j in nodes[a]["next"]:
		if j == b:
			return [b]
		if row_of(j) < row_of(b):
			var rest := _route(j, b)
			if not rest.is_empty():
				return [j] + rest
	return []

func clear_here() -> void:
	if nodes[pos]["type"] in ["fight", "rest"] and not nodes[pos]["cleared"]:
		nodes[pos]["cleared"] = true
		clears += 1

## Spaces left between you and the boss.
func boss_in() -> int:
	return row_of(boss_id()) - row_of(pos)

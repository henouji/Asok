class_name MapBoard
extends RefCounted
## The map: a branching path from the Entrance (node 0) to the boss (the last node), in rows.
## Paths split and rejoin; every link goes one row forward. Each move follows one link.

var nodes: Array = []   # {type:"entrance"/"fight"/"rest"/"boss", kind, enemy, elite, row, col, next:[ids], cleared}
                        # kind: the kind of space a Fight promises (see WinPick), "" elsewhere
                        # enemy: the monster that waits there; elite: a tougher one (fights only)
var rows: Array = []    # rows[r] = node ids in that row, top to bottom
var pos: int = 0
var path: Array = [0]   # every space you stopped on, in order
var trail: Array = [0]  # every space you marched over, stops included, in order
var clears: int = 0
var flat: bool = false   # monsters and traps stay as weak as in the first row (Training)

func _init(rng: RandomNumberGenerator, world: String = "rampart") -> void:
	var widths: Array = [1]
	for r in range(1, Balance.MAP_ROWS + 1):
		widths.append(2 if r % 2 == 1 else 3)
	widths.append(1)
	for r in widths.size():
		var ids: Array = []
		for c in widths[r]:
			ids.append(nodes.size())
			nodes.append({"type": "fight", "kind": "", "enemy": "", "elite": false, "row": r, "col": c, "next": [], "cleared": false})
		rows.append(ids)
	nodes[0]["type"] = "entrance"
	nodes[-1]["type"] = "boss"
	for r in range(Balance.MAP_REST_FROM_ROW, Balance.MAP_ROWS + 1):
		if rng.randi_range(1, 100) <= Balance.MAP_REST_CHANCE_PCT:
			var ids: Array = rows[r]
			nodes[ids[rng.randi_range(0, ids.size() - 1)]]["type"] = "rest"
	for r in rows.size() - 1:
		_link(rows[r], rows[r + 1], rng)
	for e in nodes:
		if e["type"] == "fight":
			e["kind"] = WinPick.roll_kind(rng)
	_place_enemies(rng, world)
	_place_elites(rng)

## A monster on every Fight, all different within a row, so that a fork is a choice between them.
func _place_enemies(rng: RandomNumberGenerator, world: String) -> void:
	nodes[-1]["enemy"] = Enemies.BOSSES[world]
	for r in range(1, Balance.MAP_ROWS + 1):
		var pool: Array = Enemies.NORMAL[world].filter(func(n): return r > 1 or not n in Enemies.NOT_FIRST)
		for id in rows[r]:
			if nodes[id]["type"] == "fight":
				nodes[id]["enemy"] = pool.pop_at(rng.randi_range(0, pool.size() - 1))

func _place_elites(rng: RandomNumberGenerator) -> void:
	var placed := 0
	for r in range(Balance.MAP_ELITE_FROM_ROW, Balance.MAP_ROWS + 1):
		if rng.randi_range(1, 100) <= Balance.MAP_ELITE_CHANCE_PCT:
			placed += _add_elite(rows[r], rng)
	if placed == 0:   # the widest late row: there is always a way around in it
		_add_elite(rows[Balance.MAP_ROWS - 1], rng)

## Makes one Fight of these an Elite, unless that would leave no way to the boss without one.
func _add_elite(ids: Array, rng: RandomNumberGenerator) -> int:
	var can: Array = ids.filter(func(id): return nodes[id]["type"] == "fight")
	while not can.is_empty():
		var id: int = can.pop_at(rng.randi_range(0, can.size() - 1))
		nodes[id]["elite"] = true
		if way_around(0):
			return 1
		nodes[id]["elite"] = false
	return 0

## True if some way from this space to the boss meets no Elite (the space itself aside).
func way_around(id: int) -> bool:
	if id == boss_id():
		return true
	return nodes[id]["next"].any(func(j): return not nodes[j]["elite"] and way_around(j))

## How far along the map a space is, for monster HP: 0 in the first row.
func depth(id: int) -> int:
	return 0 if flat else maxi(row_of(id) - 1, 0)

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

## Moves to a space ahead (normally one linked from here). Returns its type.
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

class_name LevelUp
extends RefCounted
## Level-up rewards: add_A add_D add_C upgrade remove.

const ALL := ["add_A", "add_D", "add_C", "upgrade", "remove", "corner_shrine", "corner_forge"]

static func label(r: String) -> String:
	match r:
		"add_A": return "Add Attack"
		"add_D": return "Add Defend"
		"add_C": return "Add Charge"
		"upgrade": return "Upgrade a space"
		"remove": return "Remove a space"
		"corner_shrine": return "Corner: Shrine"
		"corner_forge": return "Corner: Forge"
	return r

## Ids of entries that may be clicked for this reward.
static func targets(r: String, board: Board, protected_id: int = -1) -> Array:
	var out: Array = []
	for e in board.entries:
		var ok := false
		match r:
			"upgrade": ok = board.can_upgrade(e["id"])
			"remove": ok = board.can_remove(e["id"], protected_id)
			"corner_shrine", "corner_forge": ok = e["corner"] and e["type"] == "empty"
			_: ok = true  # add: after any entry
		if ok:
			out.append(e["id"])
	return out

static func usable(r: String, board: Board, protected_id: int = -1) -> bool:
	return targets(r, board, protected_id).size() > 0

## 3 different usable rewards (fewer only if fewer exist).
static func offer(board: Board, rng: RandomNumberGenerator, protected_id: int = -1) -> Array:
	var pool: Array = []
	for r in ALL:
		if usable(r, board, protected_id):
			pool.append(r)
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = pool[i]
		pool[i] = pool[j]
		pool[j] = t
	return pool.slice(0, 3)

static func apply(r: String, board: Board, target_id: int, protected_id: int = -1) -> bool:
	if not (target_id in targets(r, board, protected_id)):
		return false
	match r:
		"add_A": return board.insert_after(target_id, "A") >= 0
		"add_D": return board.insert_after(target_id, "D") >= 0
		"add_C": return board.insert_after(target_id, "C") >= 0
		"upgrade": return board.upgrade(target_id)
		"remove": return board.remove(target_id, protected_id)
		"corner_shrine": return board.install_corner(target_id, "shrine")
		"corner_forge": return board.install_corner(target_id, "forge")
	return false

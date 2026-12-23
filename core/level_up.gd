class_name LevelUp
extends RefCounted
## Level-up rewards, picked after a won fight (one per banked level).

const ALL := ["fill_A", "fill_D", "fill_C", "upgrade", "expand", "demolish",
	"corner_shrine", "corner_forge", "fill_R", "fill_X", "fill_K", "fill_H"]
## Rewards that turn a plot into a space, and the space they make.
const FILLS := {"fill_A": "A", "fill_D": "D", "fill_C": "C", "fill_R": "R", "fill_X": "X", "fill_K": "K", "fill_H": "H"}

static func label(r: String) -> String:
	match r:
		"fill_A": return "Fill a plot: Attack"
		"fill_D": return "Fill a plot: Defend"
		"fill_C": return "Fill a plot: Charge"
		"fill_R": return "Archer"
		"fill_X": return "Amplifier"
		"fill_K": return "Cannon"
		"fill_H": return "Field Kitchen"
		"upgrade": return "Upgrade a space"
		"expand": return "Expand (new plot)"
		"demolish": return "Demolish a space"
		"corner_shrine": return "Corner: Shrine"
		"corner_forge": return "Corner: Forge"
	return r

## Ids of entries that may be clicked for this reward.
static func targets(r: String, board: Board, protected_id: int = -1) -> Array:
	var out: Array = []
	for e in board.entries:
		var ok := false
		match r:
			"fill_A", "fill_D", "fill_C", "fill_R", "fill_X", "fill_K", "fill_H": ok = board.can_fill(e["id"]) and board.can_lose_plot()
			"upgrade": ok = board.can_upgrade(e["id"])
			"demolish": ok = board.can_remove(e["id"], protected_id) \
				and (e["type"] != "P" or board.can_lose_plot())
			"corner_shrine", "corner_forge": ok = e["corner"] and e["type"] == "empty"
			"expand": ok = true  # a new plot after any entry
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
		"fill_A": return board.fill(target_id, "A")
		"fill_D": return board.fill(target_id, "D")
		"fill_C": return board.fill(target_id, "C")
		"fill_R": return board.fill(target_id, "R")
		"fill_X": return board.fill(target_id, "X")
		"fill_K": return board.fill(target_id, "K")
		"fill_H": return board.fill(target_id, "H")
		"upgrade": return board.upgrade(target_id)
		"expand": return board.insert_after(target_id, "P") >= 0
		"demolish": return board.remove(target_id, protected_id)
		"corner_shrine": return board.install_corner(target_id, "shrine")
		"corner_forge": return board.install_corner(target_id, "forge")
	return false

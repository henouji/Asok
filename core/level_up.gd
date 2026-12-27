class_name LevelUp
extends RefCounted
## Level-up rewards, picked after a won fight (one per banked level). They shape the ring you have;
## new spaces come only from wins (see WinPick). Each offer has one card of each kind: an Upgrade or a
## Recruit, one Rearrange card (Swap, Demolish or Expand) and one Tower.

const REARRANGE := ["swap", "demolish", "expand"]
## Recruit cards, and the gun an Attack becomes.
const RECRUITS := {"recruit_archer": "R", "recruit_cannon": "K"}
## Tower cards, and the corner piece each one builds.
const TOWERS := {"corner_shrine": "shrine", "corner_forge": "forge", "corner_battery": "battery",
	"corner_banner": "banner", "corner_wizard": "wizard", "corner_cauldron": "cauldron",
	"corner_roost": "roost", "corner_catapult": "catapult", "corner_frost": "frost",
	"corner_storm": "storm", "corner_portal": "portal"}

static func label(r: String) -> String:
	match r:
		"upgrade": return "Upgrade a space"
		"swap": return "Swap two spaces"
		"expand": return "Expand (new plot)"
		"demolish": return "Demolish a space"
		"recruit_archer": return "Recruit: Archer"
		"recruit_cannon": return "Recruit: Cannon"
		"corner_shrine": return "Tower: Shrine"
		"corner_forge": return "Tower: Forge"
		"corner_battery": return "Tower: Battery"
		"corner_banner": return "Tower: Banner"
		"corner_wizard": return "Tower: Wizard Tower"
		"corner_cauldron": return "Tower: Oil Cauldron"
		"corner_roost": return "Tower: Dragon Roost"
		"corner_catapult": return "Tower: Catapult"
		"corner_frost": return "Tower: Frost Tower"
		"corner_storm": return "Tower: Storm Spire"
		"corner_portal": return "Tower: Portal"
	return r

## Ids of entries that may be clicked for this reward. For a Swap these are the first picks; the
## second comes from swap_partners.
static func targets(r: String, board: Board, protected_id: int = -1) -> Array:
	var out: Array = []
	for e in board.entries:
		var ok := false
		match r:
			"upgrade": ok = board.can_upgrade(e["id"])
			"swap": ok = not swap_partners(board, e["id"]).is_empty()
			"demolish": ok = board.can_remove(e["id"], protected_id) \
				and (e["type"] != "P" or board.can_lose_plot())
			_ when RECRUITS.has(r): ok = board.can_recruit(e["id"])
			_ when TOWERS.has(r): ok = board.can_build_tower(e["id"], TOWERS[r])
			"expand": ok = true  # a new plot after any entry
		if ok:
			out.append(e["id"])
	return out

## Ids that `first` can trade places with.
static func swap_partners(board: Board, first: int) -> Array:
	var out: Array = []
	for e in board.entries:
		if board.can_swap(first, e["id"]):
			out.append(e["id"])
	return out

static func usable(r: String, board: Board, protected_id: int = -1) -> bool:
	return targets(r, board, protected_id).size() > 0

## Tower cards that can be used, without those still locked (see Milestones).
static func tower_pool(board: Board, protected_id: int, unlocks: Array) -> Array:
	var locked := Milestones.locked_cards(unlocks)
	return TOWERS.keys().filter(func(r): return not r in locked and usable(r, board, protected_id))

## One card per kind: Upgrade or Recruit, Rearrange, Tower. A kind with nothing to do gives its place to a
## second, different Rearrange card.
static func offer(board: Board, rng: RandomNumberGenerator, protected_id: int = -1, unlocks: Array = []) -> Array:
	var moves: Array = REARRANGE.filter(func(r): return usable(r, board, protected_id))
	var towers := tower_pool(board, protected_id, unlocks)
	var out: Array = []
	var first := "upgrade" if usable("upgrade", board, protected_id) else ""
	if usable("recruit_archer", board, protected_id) and (first == "" or rng.randi_range(1, 100) <= Balance.RECRUIT_PCT):
		first = RECRUITS.keys()[rng.randi_range(0, RECRUITS.size() - 1)]
	out.append(first if first != "" else _take_rearrange(moves, rng))
	out.append(_take_rearrange(moves, rng))
	out.append(_take_rearrange(moves, rng) if towers.is_empty() else towers[rng.randi_range(0, towers.size() - 1)])
	return out.filter(func(r): return r != "")

## n different towers to choose from, for beating an Elite.
static func tower_offer(board: Board, rng: RandomNumberGenerator, n: int, unlocks: Array = []) -> Array:
	var towers := tower_pool(board, -1, unlocks)
	var out: Array = []
	while out.size() < n and not towers.is_empty():
		out.append(towers.pop_at(rng.randi_range(0, towers.size() - 1)))
	return out

## Draws a card out of `pool` by the weights in Balance.REARRANGE_WEIGHT ("" if the pool is empty).
static func _take_rearrange(pool: Array, rng: RandomNumberGenerator) -> String:
	if pool.is_empty():
		return ""
	var total := 0
	for r in pool:
		total += Balance.REARRANGE_WEIGHT[r]
	var n := rng.randi_range(1, total)
	for r in pool:
		n -= Balance.REARRANGE_WEIGHT[r]
		if n <= 0:
			pool.erase(r)
			return r
	return ""

## `second` is the other space of a Swap; the other rewards ignore it.
static func apply(r: String, board: Board, target_id: int, protected_id: int = -1, second: int = -1) -> bool:
	if not (target_id in targets(r, board, protected_id)):
		return false
	match r:
		"upgrade": return board.upgrade(target_id)
		"swap": return board.swap(target_id, second)
		"expand": return board.insert_after(target_id, "P") >= 0
		"demolish": return board.remove(target_id, protected_id)
		_ when RECRUITS.has(r): return board.recruit(target_id, RECRUITS[r])
		_ when TOWERS.has(r): return board.build_tower(target_id, TOWERS[r])
	return false

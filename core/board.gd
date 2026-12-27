class_name Board
extends RefCounted
## The fight ring. entries[0] is Start; then side0 entries, corner, side1 ... Each entry:
## {id:int, corner:bool, type:String, up:bool}. type: "A","D","C" for spaces, "P" for an
## empty plot; corner piece name ("start","empty",...) for corners. Corner pieces are DATA in CORNERS.

const CORNERS := {
	"start": {"name": "Start", "pass": "level_up", "land": "level_up_heal"},
	"empty": {"name": "Empty", "pass": "", "land": ""},
	"shrine": {"name": "Shrine", "pass": "shrine_pass", "land": "shrine_land"},
	"forge": {"name": "Forge", "pass": "forge_pass", "land": "upgrade_pick"},
	"battery": {"name": "Battery", "pass": "fire_before", "land": "fire_both"},
	"banner": {"name": "Banner", "pass": "banner_block", "land": "next_twice"},
	"wizard": {"name": "Wizard Tower", "pass": "zap", "land": "zap_big"},
	"cauldron": {"name": "Oil Cauldron", "pass": "splash", "land": "ignite"},
	"roost": {"name": "Dragon Roost", "pass": "", "land": "dragon"},
	"catapult": {"name": "Catapult", "pass": "throw_one", "land": "throw_all"},
	"frost": {"name": "Frost Tower", "pass": "chill", "land": "freeze"},
	"storm": {"name": "Storm Spire", "pass": "lightning", "land": "lightning_big"},
	"portal": {"name": "Portal", "pass": "", "land": "jump"},
}
const SPACE_TYPES := ["A", "D", "C"]
## Buff spaces (won after fights): R Archer, X Amplifier, K Cannon, H Field Kitchen,
## L Ballista. They never come upgraded, but level-ups, the Forge and Amplifiers upgrade them.
const BUFF_TYPES := ["R", "X", "K", "H", "L"]
## Spaces with a + tier: all but the Amplifier.
const UPGRADABLE := ["A", "D", "C", "R", "K", "H", "L"]
const FILLABLE := ["A", "D", "C", "R", "X", "K", "H", "L"]
## Families, for sets of three. The Amplifier ("X") counts as every family.
const FAMILY := {"A": "A", "R": "A", "K": "A", "L": "A", "D": "D", "H": "D", "C": "C"}
const FAMILIES := ["A", "D", "C"]

var entries: Array = []
var player_id: int = 0
var _next_id: int = 0
var ice: Dictionary = {}   # ids of the icy spots (id -> true). They belong to the place: what stands there can change
var frost: Dictionary = {}   # id -> enemy moves left of the Frost Dragon's ice (set by Combat)
var jam: Dictionary = {}   # Amplifier id -> enemy turns left jammed (set by Combat)

func _init(sides: Array = Balance.START_SIDES) -> void:
	_add(true, "start")
	for side in range(4):
		if side > 0:
			_add(true, "empty")
		for ch in sides[side]:
			_add(false, "P" if ch == "." else ch)
	player_id = entries[0]["id"]

func _add(corner: bool, type: String) -> int:
	var e := {"id": _next_id, "corner": corner, "type": type, "up": false}
	_next_id += 1
	entries.append(e)
	return e["id"]

func size() -> int:
	return entries.size()

## Ordinary entries (spaces and plots). MIN_SPACES counts these.
func space_count() -> int:
	var n := 0
	for e in entries:
		if not e["corner"]:
			n += 1
	return n

func index_of(id: int) -> int:
	for i in entries.size():
		if entries[i]["id"] == id:
			return i
	return -1

func player_index() -> int:
	return index_of(player_id)

func entry(i: int) -> Dictionary:
	return entries[posmod(i, entries.size())]

func id_at(i: int) -> int:
	return entry(i)["id"]

func is_plot(i: int) -> bool:
	var e := entry(i)
	return not e["corner"] and e["type"] == "P"

func plot_ids() -> Array:
	var r: Array = []
	for e in entries:
		if not e["corner"] and e["type"] == "P":
			r.append(e["id"])
	return r

## True while a reward may still use up a plot (Balance.KEEP_PLOTS always stay).
func can_lose_plot() -> bool:
	return plot_ids().size() > Balance.KEEP_PLOTS

## Move forward `steps` (>=1) from index. passed = every index moved over (not the landing).
func forward(from: int, steps: int) -> Dictionary:
	var passed: Array = []
	var n := entries.size()
	for k in range(1, steps):
		passed.append((from + k) % n)
	return {"passed": passed, "landed": (from + steps) % n}

## Move backwards, never triggers anything, stops at Start (index 0). Returns new index.
func back_target(from: int, steps: int) -> int:
	var to := maxi(from - steps, 0)
	while is_icy(to):   # a corner is never icy, so this ends at Start at the latest
		to -= 1
	return to

# ---- ice: nobody can stop on it ----

func is_icy(i: int) -> bool:
	return ice.has(id_at(i)) or frost.has(id_at(i))

## Makes n ordinary entries of every side icy, plots and spaces alike.
func freeze_sides(n: int, rng: RandomNumberGenerator) -> void:
	for c in entries.size():
		if not entries[c]["corner"]:
			continue
		var side := side_indices(c + 1)
		for k in mini(n, side.size()):
			ice[id_at(side.pop_at(rng.randi_range(0, side.size() - 1)))] = true

func corner_data(i: int) -> Dictionary:
	return CORNERS[entry(i)["type"]]

## An Attack directly after a Charge space (in the direction of movement) is primed.
func primed(i: int) -> bool:
	var e := entry(i)
	if e["corner"] or e["type"] != "A":
		return false
	var prev := entry(i - 1)
	return not prev["corner"] and prev["type"] == "C"

## Indices of the side (entries between two corners) that holds index i. [] for a corner.
func side_indices(i: int) -> Array:
	i = posmod(i, entries.size())
	if entries[i]["corner"]:
		return []
	var a := i
	while not entries[a]["corner"]:
		a -= 1
	var out: Array = []
	var j := a + 1
	while j < entries.size() and not entries[j]["corner"]:
		out.append(j)
		j += 1
	return out

## The corners at the two ends of the side that holds index i, as indices. [] for a corner.
func side_corners(i: int) -> Array:
	var side := side_indices(i)
	return [] if side.is_empty() else [side[0] - 1, posmod(side[-1] + 1, entries.size())]

## Guns (the Attack family) a Battery on corner i fires, in ring order: those on the side before it,
## and with `both` also those on the side after it.
func battery_guns(i: int, both: bool) -> Array:
	var spots := side_indices(i - 1)
	if both:
		spots += side_indices(i + 1)
	return spots.filter(func(k): return FAMILY.get(entries[k]["type"], "") == "A")

## The corner across the ring from corner i.
func opposite_corner(i: int) -> int:
	var c := range(entries.size()).filter(func(k): return entries[k]["corner"])
	return c[(c.find(i) + 2) % c.size()]

## Where a landing on index i really ends: a Portal carries you to the corner across the ring.
func exit_of(i: int) -> int:
	return opposite_corner(i) if entry(i)["type"] == "portal" else i

# ---- sets: enough spaces of one family on one side ----

## Families (of FAMILIES) with a complete set on the side that holds index i. A jammed Amplifier
## does not count, and Amplifiers alone make no set. Next to a Banner fewer spaces are enough.
func side_sets(i: int) -> Array:
	var n := {"A": 0, "D": 0, "C": 0}
	var wild := 0
	for k in side_indices(i):
		var e: Dictionary = entries[k]
		if e["type"] == "X":
			wild += 0 if jam.has(e["id"]) else 1
		elif FAMILY.has(e["type"]):
			n[FAMILY[e["type"]]] += 1
	var need := Balance.SET_SIZE
	for k in side_corners(i):
		if entries[k]["type"] == "banner":
			need = Balance.BANNER_SET_SIZE
	var out: Array = []
	for f in FAMILIES:
		if n[f] > 0 and n[f] + wild >= need:
			out.append(f)
	return out

## True if some side has a set of this family.
func has_set(family: String) -> bool:
	for i in entries.size():
		if entries[i]["corner"] and family in side_sets(i + 1):
			return true
	return false

## The most Charge you can hold.
func charge_cap() -> int:
	return Balance.CHARGE_CAP + (Balance.SET_CHARGE_CAP if has_set("C") else 0)

## Families of the sets that entry i is part of: one at most, but an Amplifier can be in several.
func sets_at(i: int) -> Array:
	var e := entry(i)
	if e["corner"] or e["type"] == "P" or jam.has(e["id"]):
		return []
	var sets := side_sets(i)
	if e["type"] == "X":
		return sets
	return [FAMILY[e["type"]]] if FAMILY[e["type"]] in sets else []

## What putting `type` on entry `id` ("P" = taking its space away) does to the sets of its side:
## {gained: [family], lost: [family]}. Changes nothing.
func set_change(id: int, type: String) -> Dictionary:
	var i := index_of(id)
	if i < 0 or entries[i]["corner"]:
		return {"gained": [], "lost": []}
	var before := side_sets(i)
	var old: String = entries[i]["type"]
	entries[i]["type"] = type
	var after := side_sets(i)
	entries[i]["type"] = old
	return {"gained": after.filter(func(f): return not f in before),
		"lost": before.filter(func(f): return not f in after)}

## What building `piece` on corner `id` does to the sets of the two sides next to it, in the form of
## swap_change. Changes nothing.
func tower_change(id: int, piece: String) -> Dictionary:
	var i := index_of(id)
	if i < 0 or not entries[i]["corner"]:
		return {"gained": [], "lost": []}
	var old: String = entries[i]["type"]
	return _sides_change([i - 1, i + 1], func(): entries[i]["type"] = piece, func(): entries[i]["type"] = old)

## What swapping a and b does to the sets of their sides, in the form of set_change. A family that
## one side gains and the other loses is in both lists. Changes nothing.
func swap_change(a: int, b: int) -> Dictionary:
	if not can_swap(a, b):
		return {"gained": [], "lost": []}
	var ia := index_of(a)
	var ib := index_of(b)
	var sides := [ia] if ib in side_indices(ia) else [ia, ib]
	return _sides_change(sides, func(): _trade(ia, ib), func(): _trade(ia, ib))

## The sets that `change` makes and breaks on these sides (one index on each); `undo` takes it back.
func _sides_change(sides: Array, change: Callable, undo: Callable) -> Dictionary:
	var out := {"gained": [], "lost": []}
	var before := sides.map(func(i): return side_sets(i))
	change.call()
	var after := sides.map(func(i): return side_sets(i))
	undo.call()
	for k in sides.size():
		for f in FAMILIES:
			if f in after[k] and not f in before[k] and not f in out["gained"]:
				out["gained"].append(f)
			if f in before[k] and not f in after[k] and not f in out["lost"]:
				out["lost"].append(f)
	return out

# ---- editing: all keep the player on the same space, via ids ----

## Insert a space ("A","D","C") or an empty plot ("P") after entry `id`.
func insert_after(id: int, type: String) -> int:
	var i := index_of(id)
	if i < 0 or not (type == "P" or type in FILLABLE):
		return -1
	var e := {"id": _next_id, "corner": false, "type": type, "up": false}
	_next_id += 1
	entries.insert(i + 1, e)
	return e["id"]

func can_fill(id: int) -> bool:
	var i := index_of(id)
	return i >= 0 and is_plot(i)

## Turn a plot into a space of `type`.
func fill(id: int, type: String) -> bool:
	if not can_fill(id) or not (type in FILLABLE):
		return false
	entries[index_of(id)]["type"] = type
	return true

## Put a space on an ordinary entry, a plot or a space alike; what stood there is gone.
func set_space(id: int, type: String, up: bool = false) -> bool:
	var i := index_of(id)
	if i < 0 or entries[i]["corner"] or not (type in FILLABLE):
		return false
	entries[i]["type"] = type
	entries[i]["up"] = up and type in UPGRADABLE
	return true

func can_remove(id: int, protected_id: int = -1) -> bool:
	var i := index_of(id)
	if i < 0 or entries[i]["corner"]:
		return false
	if id == player_id or id == protected_id:
		return false
	return space_count() > Balance.MIN_SPACES

func remove(id: int, protected_id: int = -1) -> bool:
	if not can_remove(id, protected_id):
		return false
	entries.remove_at(index_of(id))
	ice.erase(id)
	frost.erase(id)
	return true

func can_upgrade(id: int) -> bool:
	var i := index_of(id)
	return i >= 0 and not entries[i]["corner"] and entries[i]["type"] in UPGRADABLE \
		and not entries[i]["up"]

## True if the space is upgraded (+): by an upgrade, or because an active (not jammed) Amplifier
## stands right next to it on the ring.
func up_at(i: int) -> bool:
	var e := entry(i)
	if e["corner"] or not e["type"] in UPGRADABLE:
		return false
	if e["up"]:
		return true
	for d in [-1, 1]:
		var n := entry(i + d)
		if not n["corner"] and n["type"] == "X" and not jam.has(n["id"]):
			return true
	return false

## Two different ordinary entries, spaces or plots. Two that are the same would change nothing.
func can_swap(a: int, b: int) -> bool:
	var i := index_of(a)
	var j := index_of(b)
	if i < 0 or j < 0 or entries[i]["corner"] or entries[j]["corner"]:
		return false
	return entries[i]["type"] != entries[j]["type"] or entries[i]["up"] != entries[j]["up"]

## Trade what stands on two entries, upgrades included. The ids stay in place, and so does the player.
func swap(a: int, b: int) -> bool:
	if not can_swap(a, b):
		return false
	_trade(index_of(a), index_of(b))
	return true

func _trade(i: int, j: int) -> void:
	for k in ["type", "up"]:
		var v = entries[i][k]
		entries[i][k] = entries[j][k]
		entries[j][k] = v

func amplifier_ids() -> Array:
	var r: Array = []
	for e in entries:
		if not e["corner"] and e["type"] == "X":
			r.append(e["id"])
	return r

func upgrade(id: int) -> bool:
	if not can_upgrade(id):
		return false
	entries[index_of(id)]["up"] = true
	return true

## Turn an Attack into another gun. An upgrade stays.
func can_recruit(id: int) -> bool:
	var i := index_of(id)
	return i >= 0 and not entries[i]["corner"] and entries[i]["type"] == "A"

func recruit(id: int, type: String) -> bool:
	return can_recruit(id) and set_space(id, type, entries[index_of(id)]["up"])

## A tower goes on an empty corner. Once none is left it replaces a different tower, never Start.
func can_build_tower(id: int, piece: String) -> bool:
	var i := index_of(id)
	if i < 0 or not entries[i]["corner"] or not CORNERS.has(piece) or piece in ["start", "empty"]:
		return false
	var old: String = entries[i]["type"]
	if not empty_corner_ids().is_empty():
		return old == "empty"
	return old != "start" and old != piece

func build_tower(id: int, piece: String) -> bool:
	if not can_build_tower(id, piece):
		return false
	entries[index_of(id)]["type"] = piece
	return true

func empty_corner_ids() -> Array:
	var r: Array = []
	for e in entries:
		if e["corner"] and e["type"] == "empty":
			r.append(e["id"])
	return r

func counts() -> Dictionary:
	var c := {"A": 0, "D": 0, "C": 0, "P": 0, "R": 0, "X": 0, "K": 0, "H": 0, "L": 0}
	for e in entries:
		if not e["corner"]:
			c[e["type"]] += 1
	return c

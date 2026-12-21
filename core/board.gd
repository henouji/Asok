class_name Board
extends RefCounted
## The fight ring. entries[0] is Start; then side0 spaces, corner, side1 ... Each entry:
## {id:int, corner:bool, type:String, up:bool}. type: "A","D","C" for spaces; corner piece
## name ("start","empty",...) for corners. Corner pieces are DATA in CORNERS.

const CORNERS := {
	"start": {"name": "Start", "pass": "level_up", "land": "level_up_heal"},
	"empty": {"name": "Empty", "pass": "", "land": ""},
	"shrine": {"name": "Shrine", "pass": "heal_2", "land": "heal_25pct"},
	"forge": {"name": "Forge", "pass": "charge_1", "land": "upgrade_pick"},
}

var entries: Array = []
var player_id: int = 0
var _next_id: int = 0

func _init() -> void:
	_add(true, "start")
	for side in range(4):
		if side > 0:
			_add(true, "empty")
		for ch in Balance.START_SIDES[side]:
			_add(false, ch)
	player_id = entries[0]["id"]

func _add(corner: bool, type: String) -> int:
	var e := {"id": _next_id, "corner": corner, "type": type, "up": false}
	_next_id += 1
	entries.append(e)
	return e["id"]

func size() -> int:
	return entries.size()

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
	return entries[i % entries.size()]

func id_at(i: int) -> int:
	return entry(i)["id"]

## Move forward `steps` (>=1) from index. Returns {passed:[indices of corners passed],
## landed:index}. Passing = steps before the last one.
func forward(from: int, steps: int) -> Dictionary:
	var passed: Array = []
	var n := entries.size()
	for k in range(1, steps):
		var i := (from + k) % n
		if entries[i]["corner"]:
			passed.append(i)
	return {"passed": passed, "landed": (from + steps) % n}

## Move backwards, never triggers corners, stops at Start (index 0). Returns new index.
func back_target(from: int, steps: int) -> int:
	return maxi(from - steps, 0)

func corner_data(i: int) -> Dictionary:
	return CORNERS[entries[i]["type"]]

# ---- editing: all keep the player on the same space, via ids ----

func insert_after(id: int, type: String) -> int:
	var i := index_of(id)
	if i < 0 or not (type in ["A", "D", "C"]):
		return -1
	var e := {"id": _next_id, "corner": false, "type": type, "up": false}
	_next_id += 1
	entries.insert(i + 1, e)
	return e["id"]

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
	return true

func can_upgrade(id: int) -> bool:
	var i := index_of(id)
	return i >= 0 and not entries[i]["corner"] and not entries[i]["up"]

func upgrade(id: int) -> bool:
	if not can_upgrade(id):
		return false
	entries[index_of(id)]["up"] = true
	return true

func install_corner(id: int, piece: String) -> bool:
	var i := index_of(id)
	if i < 0 or not entries[i]["corner"] or entries[i]["type"] != "empty" or not CORNERS.has(piece):
		return false
	entries[i]["type"] = piece
	return true

func empty_corner_ids() -> Array:
	var r: Array = []
	for e in entries:
		if e["corner"] and e["type"] == "empty":
			r.append(e["id"])
	return r

func counts() -> Dictionary:
	var c := {"A": 0, "D": 0, "C": 0}
	for e in entries:
		if not e["corner"]:
			c[e["type"]] += 1
	return c

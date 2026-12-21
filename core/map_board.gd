class_name MapBoard
extends RefCounted
## The map ring: entries[0] = Entrance, then 8 encounters. Cleared ones are skipped when counting.

var entries: Array = []   # {type:"entrance"/"fight"/"rest", cleared:bool}
var pos: int = 0
var clears: int = 0

func _init(rng: RandomNumberGenerator) -> void:
	entries.append({"type": "entrance", "cleared": false})
	var kinds: Array = []
	for i in Balance.MAP_FIGHTS:
		kinds.append("fight")
	for i in Balance.MAP_RESTS:
		kinds.append("rest")
	# seeded Fisher-Yates
	for i in range(kinds.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = t
	for k in kinds:
		entries.append({"type": k, "cleared": false})

func counts(i: int) -> bool:
	return i == 0 or not entries[i]["cleared"]

func target(steps: int) -> int:
	var i := pos
	var n := entries.size()
	for s in steps:
		i = (i + 1) % n
		while not counts(i):
			i = (i + 1) % n
	return i

func clear_here() -> void:
	if pos != 0 and not entries[pos]["cleared"]:
		entries[pos]["cleared"] = true
		clears += 1

func boss_in() -> int:
	return maxi(Balance.BOSS_AFTER_CLEARS - clears, 0)

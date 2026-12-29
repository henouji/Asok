class_name Worlds
extends RefCounted
## The places a run can be played in. A run keeps its world's id in run.world. A world other than the
## Rampart is an unlock of the same id.
## model: its picture. ice: icy spots on each side of the ring (see Board.ice). music: what its tracks' names start with.

const DATA := {
	"rampart": {"name": "The Rampart", "model": "tower_start", "ice": 0, "music": "",
		"text": "The castle wall, where the siege began."},
	"frozen": {"name": "The Frozen Keep", "model": "ice_block", "ice": 1, "music": "frozen_",
		"text": "Icy spots on the wall: stop on one and you slide a space on."},
}

static func available() -> Array:
	return DATA.keys().filter(func(id): return id == "rampart" or Unlocks.has(id))

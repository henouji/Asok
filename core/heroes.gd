class_name Heroes
extends RefCounted
## The characters you can play. A run keeps its character's id in run.hero; what is special about each one
## is in Combat (the witch: kegs). model: its voxel model. A character other than the Knight is an unlock of the same id.

const DATA := {
	"knight": {"name": "The Knight", "model": "knight", "hp": Balance.PLAYER_HP,
		"text": "Fires all the powder kegs you hold with your next Attack."},
	"witch": {"name": "The Witch", "model": "witch", "hp": Balance.WITCH_HP,
		"text": "Throws kegs onto the wall. Walk over one to blow it up, with any trap there."},
}

static func available() -> Array:
	return DATA.keys().filter(func(id): return id == "knight" or Unlocks.has(id))

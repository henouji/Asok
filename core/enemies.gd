class_name Enemies
extends RefCounted
## The five enemies. Moves repeat in order. Move types:
## attack(v) windup block(v) rot shove lock block_rot(v)

const NORMAL := ["Slime", "Brute", "Hexer", "Shover"]
const BOSS := "Warden"

const DATA := {
	"Slime": {"hp": 18, "moves": [["attack", 5], ["attack", 5], ["block", 6]]},
	"Brute": {"hp": 26, "moves": [["attack", 4], ["windup", 0], ["attack", 14]]},
	"Hexer": {"hp": 20, "moves": [["attack", 4], ["rot", 0]]},
	"Shover": {"hp": 22, "moves": [["attack", 6], ["shove", 0]]},
	"Warden": {"hp": 70, "moves": [["attack", 8], ["lock", 0], ["attack", 12], ["block_rot", 10]]},
}

static func max_hp(name: String, cleared: int) -> int:
	var base: int = DATA[name]["hp"]
	return base + base * cleared * Balance.ENEMY_HP_PER_CLEAR_PCT / 100

static func move(name: String, index: int) -> Array:
	var m: Array = DATA[name]["moves"]
	return m[index % m.size()]

static func describe(mv: Array) -> String:
	match mv[0]:
		"attack": return "Attack %d" % mv[1]
		"windup": return "Wind-up (nothing)"
		"block": return "Block %d" % mv[1]
		"rot": return "Rot a space"
		"shove": return "Shove you back %d" % Balance.SHOVE_STEPS
		"lock": return "Lock a space"
		"block_rot": return "Block %d + Rot" % mv[1]
	return "?"

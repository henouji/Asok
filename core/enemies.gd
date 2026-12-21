class_name Enemies
extends RefCounted
## The five enemies. Moves repeat in order. They never attack directly; they build on the board.
## Move types: ["build", hazard_kind]  ["windup"]  ["shove"]  ["lock"]

const NORMAL := ["Slime", "Brute", "Hexer", "Shover"]
const BOSS := "Warden"

const DATA := {
	"Slime": {"hp": 18, "moves": [["build", "spikes"], ["build", "spikes"], ["build", "ooze"]]},
	"Brute": {"hp": 26, "moves": [["windup"], ["build", "big_spikes"]]},
	"Hexer": {"hp": 20, "moves": [["build", "spikes"], ["build", "rot"]]},
	"Shover": {"hp": 22, "moves": [["build", "spikes"], ["shove"]]},
	"Warden": {"hp": 40, "moves": [["build", "spikes"], ["build", "wall"], ["build", "big_spikes"], ["lock"]]},
}

static func max_hp(name: String, cleared: int) -> int:
	var base: int = DATA[name]["hp"]
	return base + base * cleared * Balance.ENEMY_HP_PER_CLEAR_PCT / 100

static func move(name: String, index: int) -> Array:
	var m: Array = DATA[name]["moves"]
	return m[index % m.size()]

## "Spikes 2/8" style label of a hazard dictionary {kind, pass, land}.
static func hazard_label(h: Dictionary) -> String:
	var nm: String = Balance.HAZARDS[h["kind"]]["name"]
	match h["kind"]:
		"wall":
			return nm if h["land"] == 0 else "%s %d" % [nm, h["land"]]
		"ooze":
			return nm if h["pass"] == 0 and h["land"] == 0 else "%s %d/%d" % [nm, h["pass"], h["land"]]
	return "%s %d/%d" % [nm, h["pass"], h["land"]]

static func new_hazard(kind: String) -> Dictionary:
	var d: Dictionary = Balance.HAZARDS[kind]
	return {"kind": kind, "pass": d["pass"], "land": d["land"]}

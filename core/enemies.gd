class_name Enemies
extends RefCounted
## The five enemies. Moves repeat in order. They never attack directly; they build on the board.
## Move types: ["build", hazard_kind]  ["windup"]  ["shove"]  ["lock"]  ["jam"]

const NORMAL := ["Slime", "Brute", "Hexer", "Shover"]
const BOSS := "Warden"
## Too rough for the first row of the map.
const NOT_FIRST := ["Brute"]

const DATA := {
	"Slime": {"hp": 14, "moves": [["build", "spikes"], ["build", "spikes"], ["build", "ooze"]]},
	"Brute": {"hp": 20, "moves": [["windup"], ["build", "big_spikes"]]},
	"Hexer": {"hp": 16, "moves": [["build", "spikes"], ["build", "rot"], ["jam"]]},
	"Shover": {"hp": 18, "moves": [["build", "spikes"], ["shove"]]},
	"Warden": {"hp": 48, "moves": [["build", "spikes"], ["build", "wall"], ["build", "big_spikes"], ["lock"]]},
}

## depth: rows of the map behind you (0 in the first row).
static func max_hp(name: String, depth: int, elite: bool = false) -> int:
	var base: int = DATA[name]["hp"]
	var hp := base + base * depth * Balance.ENEMY_HP_PER_ROW_PCT / 100
	return hp * Balance.ELITE_HP_PCT / 100 if elite else hp

static func move(name: String, index: int) -> Array:
	var m: Array = DATA[name]["moves"]
	return m[index % m.size()]

## "Spikes  pass 4  land 10" style label of a hazard dictionary {kind, pass, land}.
static func hazard_label(h: Dictionary) -> String:
	var nm: String = Balance.HAZARDS[h["kind"]]["name"]
	var nums := hazard_numbers(h)
	return nm if nums == "" else "%s  %s" % [nm, nums]

## Just the damage part, naming each number: "pass 4  land 10", "land 4"; "" if both are 0.
static func hazard_numbers(h: Dictionary) -> String:
	var parts: Array[String] = []
	if h["pass"] > 0:
		parts.append("pass %d" % h["pass"])
	if h["land"] > 0:
		parts.append("land %d" % h["land"])
	return "  ".join(parts)

## What a hazard does, in glyphs (see scenes/glyph.gd): "{pass}4 {land}10", "{stop}".
static func hazard_glyphs(h: Dictionary) -> String:
	var out: Array[String] = []
	if h["kind"] == "wall":
		out.append("{stop}")
	if h["pass"] > 0:
		out.append("{pass}%d" % h["pass"])
	if h["land"] > 0:
		out.append("{land}%d" % h["land"])
	match h["kind"]:
		"rot": out.append("{nokeg}")
		"ooze": out.append("{nonudge}")
	return " ".join(out)

## The same in words, for hovering: "Spikes: pass 4 damage, land 10 damage".
static func hazard_words(h: Dictionary) -> String:
	var out: Array[String] = []
	if h["kind"] == "wall":
		out.append("stops you, then breaks")
	if h["pass"] > 0:
		out.append("pass %d damage" % h["pass"])
	if h["land"] > 0:
		out.append("land %d damage" % h["land"])
	match h["kind"]:
		"rot": out.append("landing loses all Charge")
		"ooze": out.append("landing stops nudges next turn")
	return "%s: %s" % [Balance.HAZARDS[h["kind"]]["name"], ", ".join(out)]

static func new_hazard(kind: String) -> Dictionary:
	var d: Dictionary = Balance.HAZARDS[kind]
	return {"kind": kind, "pass": d["pass"], "land": d["land"]}

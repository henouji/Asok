class_name Enemies
extends RefCounted
## The five enemies. Moves repeat in order. They never attack directly; they build on the board.
## Move types: ["build", hazard_kind]  ["windup"]  ["shove"]  ["lock"]  ["jam"]  ["spread"] (Ooze)  ["curse"]

const NORMAL := ["Slime", "Brute", "Hexer", "Shover"]
const BOSS := "Warden"
## Too rough for the first row of the map.
const NOT_FIRST := ["Brute"]

const DATA := {
	"Slime": {"hp": 16, "moves": [["build", "spikes"], ["build", "ooze"], ["spread"]]},
	"Brute": {"hp": 20, "moves": [["windup"], ["build", "big_spikes"]]},
	"Hexer": {"hp": 16, "moves": [["build", "spikes"], ["build", "rot"], ["jam"], ["curse"]]},
	"Shover": {"hp": 16, "moves": [["build", "spikes"], ["shove"]]},
	"Warden": {"hp": 44, "moves": [["build", "spikes"], ["build", "wall"], ["build", "big_spikes"], ["lock"]]},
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
		out.append("stops you")
	if h["pass"] > 0:
		out.append("pass %d damage" % h["pass"])
	if h["land"] > 0:
		out.append("land %d damage" % h["land"])
	match h["kind"]:
		"rot": out.append("landing loses all Charge")
		"ooze": out.append("no nudge next turn, and a space under it does nothing")
	return "%s: %s. Landing breaks it" % [Balance.HAZARDS[h["kind"]]["name"], ", ".join(out)]

## level: how many times it was strengthened. depth: rows of the map behind you.
static func new_hazard(kind: String, depth: int = 0) -> Dictionary:
	var d: Dictionary = Balance.HAZARDS[kind]
	var k := 1.0 + depth * Balance.TRAP_PER_ROW_PCT / 100.0
	return {"kind": kind, "pass": roundi(d["pass"] * k), "land": roundi(d["land"] * k), "level": 0}

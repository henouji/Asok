class_name Enemies
extends RefCounted
## The enemies. Moves repeat in order. They never attack directly; they build on the board.
## Move types: ["build", hazard_kind]  ["windup"]  ["shove"]  ["lock"]  ["jam"]  ["spread"] (Ooze)  ["curse"]
## and in the Frozen Keep ["web"]  ["howl"]  ["snow"]  ["crack"]  ["rest"]  ["breath"]

## Who waits in each world (see Worlds).
const NORMAL := {"rampart": ["Slime", "Brute", "Hexer", "Shover"], "frozen": ["Ice Spider", "Frost Wolf", "Snowman", "Mammoth"]}
const BOSSES := {"rampart": "Warden", "frozen": "Frost Dragon"}
## Too rough for the first row of the map.
const NOT_FIRST := ["Brute", "Mammoth"]

const DATA := {
	"Slime": {"hp": 16, "moves": [["build", "spikes"], ["build", "ooze"], ["spread"]]},
	"Brute": {"hp": 20, "moves": [["windup"], ["build", "big_spikes"]]},
	"Hexer": {"hp": 16, "moves": [["build", "spikes"], ["build", "rot"], ["jam"], ["curse"]]},
	"Shover": {"hp": 16, "moves": [["build", "spikes"], ["shove"]]},
	"Ice Spider": {"hp": 16, "moves": [["build", "spikes"], ["web"], ["web"]]},
	"Frost Wolf": {"hp": 16, "moves": [["build", "spikes"], ["howl"]]},
	"Snowman": {"hp": 16, "moves": [["build", "spikes"], ["snow"], ["build", "spikes"]]},
	"Mammoth": {"hp": 22, "moves": [["crack"], ["build", "big_spikes"], ["rest"]]},
	"Frost Dragon": {"hp": 44, "moves": [["build", "spikes"], ["breath"], ["build", "big_spikes"], ["breath"]]},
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

## True for a trap that stops you where it stands.
static func stops(kind: String) -> bool:
	return kind in ["wall", "snow_wall"]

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
	if h.get("slide", 0) > 0:
		parts.append("slide %d" % h["slide"])
	return "  ".join(parts)

## What a hazard does, in glyphs (see scenes/glyph.gd): "{pass}4 {land}10", "{stop}".
static func hazard_glyphs(h: Dictionary) -> String:
	var out: Array[String] = []
	if stops(h["kind"]):
		out.append("{stop}")
	if h["pass"] > 0:
		out.append("{pass}%d" % h["pass"])
	if h["land"] > 0:
		out.append("{land}%d" % h["land"])
	if h.get("slide", 0) > 0:
		out.append("{slick}%d" % h["slide"])
	match h["kind"]:
		"rot": out.append("{nokeg}")
		"ooze": out.append("{nonudge}")
	return " ".join(out)

## The worst of it alone, for the bubble over the monster: "-10{heart}" for landing on it, "{stop}".
static func hazard_threat(h: Dictionary) -> String:
	if stops(h["kind"]):
		return "{stop}"
	var hurt := maxi(h["land"], h.get("slide", 0))
	if hurt > 0:
		return "-%d{heart}" % hurt
	return "{nonudge}" if h["kind"] == "ooze" else ""

## The same in words, for hovering: "Spikes: pass 4 damage, land 10 damage".
static func hazard_words(h: Dictionary) -> String:
	var out: Array[String] = []
	if stops(h["kind"]):
		out.append("stops you")
	if h["pass"] > 0:
		out.append("pass %d damage" % h["pass"])
	if h["land"] > 0:
		out.append("land %d damage" % h["land"])
	if h.get("slide", 0) > 0:
		out.append("sliding over it costs %d HP and seals it" % h["slide"])
	if h.has("melt"):
		out.append("melts in %d turn%s" % [h["melt"], "" if h["melt"] == 1 else "s"])
	match h["kind"]:
		"rot": out.append("landing loses all Charge")
		"ooze": out.append("no nudge next turn, and a space under it does nothing")
	return "%s: %s%s" % [Balance.HAZARDS[h["kind"]]["name"], ", ".join(out), "" if h.has("slide") else ". Landing breaks it"]

## level: how many times it was strengthened. depth: rows of the map behind you.
static func new_hazard(kind: String, depth: int = 0) -> Dictionary:
	var d: Dictionary = Balance.HAZARDS[kind]
	var k := 1.0 + depth * Balance.TRAP_PER_ROW_PCT / 100.0
	var h := {"kind": kind, "pass": roundi(d["pass"] * k), "land": roundi(d["land"] * k), "level": 0}
	if d.has("slide"):
		h["slide"] = roundi(d["slide"] * k)
	if kind == "snow_wall":
		h["melt"] = Balance.SNOW_MELT
	return h

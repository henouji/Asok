class_name Glyph
extends RefCounted
## The little pictures used in place of words. Any text drawn with UI.text, text_c, badge or pill can
## hold them by name in braces: "{land}10 {pass}4". Each is a 32 x 32 SVG, drawn once per size and
## cached. The words for them are in KEY, shown in the "?" help.

const INK := "#3a3550"
const O := " stroke='#3a3550' stroke-width='2.4' stroke-linejoin='round' stroke-linecap='round'"
const TILE := "<path d='M5 23h22v6H5z' fill='#c9c2b2'" + O + "/>"
const NO := "<path d='M5 27L27 5' stroke='#fff8ea' stroke-width='7' stroke-linecap='round'/><path d='M5 27L27 5' stroke='#d63a2f' stroke-width='4' stroke-linecap='round'/>"
const KEG := "<path d='M9 5h14q5 11 0 23H9Q4 16 9 5z' fill='#b5773c'" + O + "/><path d='M7 11h18M7 22h18' stroke='#3a3550' stroke-width='3'/>"
const DIE := "<rect x='4' y='4' width='24' height='24' rx='6' fill='#fffdf6'" + O + "/>"
const PIP := "<circle cx='11' cy='11' r='2.6' fill='#3a3550'/><circle cx='16' cy='16' r='2.6' fill='#3a3550'/><circle cx='21' cy='21' r='2.6' fill='#3a3550'/>"
const NUDGE := "<path d='M13 7L3 16l10 9zM19 7l10 9-10 9z' fill='#27a7d8'" + O + "/>"
const BOLT := "<path d='M18 2L6 18h8l-2 12 14-17h-9z' fill='#f2b724'" + O + "/>"
const SET := "<path d='M3 11h8v10H3zM12 11h8v10h-8zM21 11h8v10h-8z' fill='#f2b724'" + O + "/>"

const ART := {
	# numbers and effects
	"heart": "<path d='M16 28C4 19 3 13 4 9c2-6 9-6 12-1 3-5 10-5 12 1 1 4 0 10-12 19z' fill='#e0523f'" + O + "/><path d='M9 9q-2 1-1 4' stroke='#fff' stroke-width='2' fill='none' stroke-linecap='round'/>",
	"hit": "<path d='M9.500 22.500L4.500 27.500' stroke='#3a3550' stroke-width='8' stroke-linecap='round'/><path d='M9.500 22.500L4.500 27.500' stroke='#b5773c' stroke-width='3.500' stroke-linecap='round'/><path d='M29.500 2.500L28 11 15.500 23.500 8.500 16.500 21 4z' fill='#e4e9f2'" + O + "/><path d='M27 5L12.500 19.500' stroke='#9aa4b8' stroke-width='2.200' stroke-linecap='round'/><path d='M6.500 14.500l11 11' stroke='#3a3550' stroke-width='8' stroke-linecap='round'/><path d='M6.500 14.500l11 11' stroke='#e0523f' stroke-width='3.800' stroke-linecap='round'/>",   # a sword
	"shield": "<path d='M5 5q11 2 22 0v11q-1 9-11 13Q6 25 5 16z' fill='#2f5fb8'" + O + "/><path d='M16 6v21M6 14h20' stroke='#ffd45e' stroke-width='3'/>",
	"keg": KEG,
	"nokeg": KEG + NO,
	"level": "<path d='M16 3l12 12h-7v5H11v-5H4zM11 23h10v5H11z' fill='#3fb35a'" + O + "/>",
	"star": "<path d='M16 2l4 9 10 1-7.500 6.500L25 29l-9-5.500L7 29l2.500-10.500L2 12l10-1z' fill='#f2b724'" + O + "/>",
	"pass": TILE + "<path d='M4 17Q15 1 25 13' stroke='#3a3550' stroke-width='6.500' fill='none' stroke-linecap='round'/><path d='M29 19l-1-12-10 6z' fill='#27a7d8'" + O + "/><path d='M4 17Q15 1 25 13' stroke='#27a7d8' stroke-width='3' fill='none' stroke-linecap='round'/>",
	"land": TILE + "<path d='M12.500 3h7v8h6L16 21 6.500 11h6z' fill='#f2b724'" + O + "/>",
	"set": SET,
	"noset": SET + NO,
	"plus": "<path d='M12 4h8v8h8v8h-8v8h-8v-8H4v-8h8z' fill='#3fb35a'" + O + "/>",
	"nudge": NUDGE,
	"nonudge": NUDGE + NO,
	"bolt": BOLT,
	"nobolt": BOLT + NO,
	"ok": "<path d='M5 17l7 8L27 7' stroke='#3a3550' stroke-width='9' fill='none' stroke-linecap='round' stroke-linejoin='round'/><path d='M5 17l7 8L27 7' stroke='#3fb35a' stroke-width='5' fill='none' stroke-linecap='round' stroke-linejoin='round'/>",
	"no": "<path d='M7 7l18 18M25 7L7 25' stroke='#3a3550' stroke-width='9' stroke-linecap='round'/><path d='M7 7l18 18M25 7L7 25' stroke='#d63a2f' stroke-width='5' stroke-linecap='round'/>",
	"stop": "<path d='M10 3h12l7 7v12l-7 7H10l-7-7V10z' fill='#d63a2f'" + O + "/><path d='M9 16h14' stroke='#fff' stroke-width='5'/>",
	"menu": "<path d='M5 8h22M5 16h22M5 24h22' stroke='#3a3550' stroke-width='5' stroke-linecap='round'/>",
	# the board and the enemy's moves
	"spikes": "<path d='M2 27L7 8l5 19zM20 27l5-19 5 19zM10 27l6-23 6 23z' fill='#8b93a3'" + O + "/>",
	"big_spikes": "<path d='M2 28L7 6l5 22zM20 28l5-22 5 22zM10 28l6-26 6 26z' fill='#d1483a'" + O + "/>",
	"rot": "<path d='M4 27q-1-9 7-9 0-6 6-6 7 0 7 8 5 1 4 7z' fill='#5f8a2c'" + O + "/><path d='M5 13q0-8 8-8t8 8z' fill='#d64a3a'" + O + "/><circle cx='11' cy='9.500' r='1.600' fill='#fff'/><circle cx='16' cy='10' r='1.600' fill='#fff'/>",
	"ooze": "<path d='M16 3q4 9 9 13 5 11-9 12-14-1-9-12 5-4 9-13z' fill='#8d3fc4'" + O + "/><circle cx='12' cy='20' r='2.800' fill='#e0b8ff'/>",
	"wall": "<path d='M4 7h24v20H4z' fill='#b5773c'" + O + "/><path d='M4 14h24M4 20.500h24M16 7v7M10 14v6.500M22 14v6.500M16 20.500V27' stroke='#3a3550' stroke-width='2'/>",
	"slick": "<path d='M4 24L10 6l5 8 4-11 9 21-6 5H9z' fill='#8fd8f7'" + O + "/><path d='M11 11l1 12M19 8l2 13' stroke='#fff' stroke-width='2.400' stroke-linecap='round'/>",
	"web": "<path d='M16 3v26M3 16h26M7 7l18 18M25 7L7 25' stroke='#3a3550' stroke-width='5.500' stroke-linecap='round'/><path d='M16 3v26M3 16h26M7 7l18 18M25 7L7 25M16 9l5 2 2 5-2 5-5 2-5-2-2-5 2-5z' stroke='#bdeaff' stroke-width='2.400' stroke-linecap='round' fill='none'/>",
	"snow_wall": "<path d='M4 8h24v19H4z' fill='#ffffff'" + O + "/><path d='M4 14.500h24M4 21h24M16 8v6.500M10 14.500V21M22 14.500V21M16 21v6' stroke='#7fa8c8' stroke-width='2.200'/>",
	"crack": "<path d='M4 9l12-5 12 5-2 15-10 5-10-5z' fill='#8fd8f7'" + O + "/><path d='M15 4l-3 8 6 4-4 6 3 7M18 16l7-3M14 22l-7-2' stroke='#1f4f86' stroke-width='2.800' fill='none' stroke-linecap='round' stroke-linejoin='round'/>",
	"wind": "<path d='M3 12h16q5-1 4-5-3-4-6 0M3 18h23q4 1 3 5-3 4-6 0M3 24h12q3 1 2 4' stroke='#3a3550' stroke-width='6' fill='none' stroke-linecap='round'/><path d='M3 12h16q5-1 4-5-3-4-6 0M3 18h23q4 1 3 5-3 4-6 0M3 24h12q3 1 2 4' stroke='#bfe6f7' stroke-width='2.600' fill='none' stroke-linecap='round'/>",
	"lock": "<path d='M10 15v-5a6 6 0 0 1 12 0v5' stroke='#3a3550' stroke-width='6.500' fill='none'/><path d='M10 15v-5a6 6 0 0 1 12 0v5' stroke='#aab0bd' stroke-width='2.800' fill='none'/><rect x='5' y='14' width='22' height='15' rx='3' fill='#e5b42c'" + O + "/><circle cx='16' cy='21' r='2.500' fill='#3a3550'/>",
	"shove": "<path d='M16 5v7h12v8H16v7L3 16z' fill='#d1483a'" + O + "/>",
	"dots": "<circle cx='6' cy='17' r='3.200' fill='#3a3550'/><circle cx='16' cy='17' r='3.200' fill='#3a3550'/><circle cx='26' cy='17' r='3.200' fill='#3a3550'/>",
	"plot": "<rect x='5' y='5' width='22' height='22' rx='3' fill='#fff8ea' stroke='#3a3550' stroke-width='2.800' stroke-dasharray='5 3.600'/>",
	"space": "<rect x='5' y='5' width='22' height='22' rx='3' fill='#c9c2b2'" + O + "/>",
	"start": "<path d='M8 30V3' stroke='#3a3550' stroke-width='3.500' stroke-linecap='round'/><path d='M9 4h19l-5 6.500 5 6.500H9z' fill='#d1483a'" + O + "/>",
	"banner": "<path d='M16 30V3' stroke='#3a3550' stroke-width='3.500' stroke-linecap='round'/><path d='M6 5h20v19l-5-4-5 5-5-5-5 4z' fill='#b5369c'" + O + "/><path d='M16 8v9M11.500 12.500h9' stroke='#ffd45e' stroke-width='3'/>",
	"fire": "<path d='M17 2q10 9 9 18-2 10-10 10T6 21q-1-5 4-10 0 4 3 5 4-7 4-14z' fill='#ff8a2a'" + O + "/><path d='M16 16q5 5 4 9-1 3-4 3t-4-3q-1-4 4-9z' fill='#ffd45e'/>",
	"ice": "<path d='M16 2v28M4 9l24 14M28 9L4 23' stroke='#3a3550' stroke-width='7.500' stroke-linecap='round'/><path d='M16 2v28M4 9l24 14M28 9L4 23' stroke='#8fdcf7' stroke-width='3.600' stroke-linecap='round'/>",
	"portal": "<ellipse cx='16' cy='16' rx='10' ry='14' fill='#b14cf0'" + O + "/><path d='M16 7q7 2 5 10-3 7-8 3-3-6 3-7 3 1 1 4' stroke='#ffd9f6' stroke-width='2.600' fill='none' stroke-linecap='round'/>",
	# the run
	"wins": "<path d='M8 4h16v7q0 9-8 9t-8-9z' fill='#f2b724'" + O + "/><path d='M8 7H3q0 8 7 8M24 7h5q0 8-7 8' fill='none'" + O + "/><path d='M16 20v5M10 28h12' stroke='#3a3550' stroke-width='3.500' stroke-linecap='round'/>",
	"turn": "<path d='M7 4h18v3q0 5-6 9 6 4 6 9v3H7v-3q0-5 6-9-6-4-6-9z' fill='#dff3ff'" + O + "/><path d='M10 26q1-5 6-6 5 1 6 6zM11 9h10q-1 4-5 6-4-2-5-6z' fill='#f2b724'/>",
	"seed": "<path d='M16 29V15' stroke='#3a3550' stroke-width='3.500' stroke-linecap='round'/><path d='M16 17Q4 17 4 6q12 0 12 11zM16 14q0-9 12-9 0 10-12 9z' fill='#3fb35a'" + O + "/>",
	"crown": "<path d='M4 26L3 9l7 6 6-10 6 10 7-6-1 17z' fill='#f2b724'" + O + "/>",
	"skull": "<path d='M16 3q12 0 12 11 0 6-5 8v6H9v-6q-5-2-5-8Q4 3 16 3z' fill='#fffdf6'" + O + "/><circle cx='11' cy='14' r='3.200' fill='#3a3550'/><circle cx='21' cy='14' r='3.200' fill='#3a3550'/><path d='M14 28v-4M18 28v-4' stroke='#3a3550' stroke-width='2'/>",
	"elite": "<path d='M5 27L6 12 2 3l9 5h10l9-5-4 9 1 15z' fill='#d1483a'" + O + "/><path d='M9 15l6 3M23 15l-6 3' stroke='#fff1a8' stroke-width='3.500' stroke-linecap='round'/><path d='M10 24h12' stroke='#3a3550' stroke-width='3' stroke-linecap='round'/>",
	"tower": "<path d='M5 3h6v4h3V3h5v4h3V3h5v10l-4 3v13H9V16l-4-3z' fill='#c9c2b2'" + O + "/><path d='M13 29v-6q3-4 6 0v6z' fill='#3a3550'/>",
	"card": "<rect x='7' y='3' width='18' height='26' rx='3.500' fill='#fff1c2'" + O + "/><path d='M16 9l2 5 5 1-4 3 1 5-4-3-4 3 1-5-4-3 5-1z' fill='#f2b724'/>",
	"chest": "<path d='M4 14q0-8 6-8h12q6 0 6 8v13H4z' fill='#b5773c'" + O + "/><path d='M4 15h24' stroke='#3a3550' stroke-width='2.400'/><rect x='13' y='12' width='6' height='8' rx='1' fill='#f2b724'" + O + "/>",
	"rest": "<path d='M16 3q9 8 7 15-2 5-7 5t-7-5q-1-4 3-7 0 3 2 4 3-5 2-12z' fill='#ff8a2a'" + O + "/><path d='M5 28l22-5M5 23l22 5' stroke='#3a3550' stroke-width='5' stroke-linecap='round'/><path d='M5 28l22-5M5 23l22 5' stroke='#b5773c' stroke-width='2.200' stroke-linecap='round'/>",
	# doing things
	"throw": "<path d='M4 17Q9 3 21 8' stroke='#3a3550' stroke-width='6' fill='none' stroke-linecap='round'/><path d='M19 1l10 8-11 6z' fill='#fffdf6'" + O + "/><path d='M4 17Q9 3 21 8' stroke='#fffdf6' stroke-width='2.600' fill='none' stroke-linecap='round'/><path d='M12 18h12q4 5 0 11H12q-4-6 0-11z' fill='#b5773c'" + O + "/><path d='M11 21.500h14M11 26h14' stroke='#3a3550' stroke-width='2'/>",
	"boom": "<path d='M16 1l3 6 7-4-1 8 6 4-6 4 1 8-7-3-3 7-4-7-7 3 1-8-5-4 5-4-1-8 7 4z' fill='#ff8a2a'" + O + "/><path d='M11 8h10q4 7 0 15H11q-4-8 0-15z' fill='#b5773c'" + O + "/><path d='M9.500 12h13M9.500 19h13' stroke='#3a3550' stroke-width='2.200'/>",
	"die": DIE + PIP,
	"reroll": "<path d='M26 12A11 11 0 1 0 27 19' stroke='#3a3550' stroke-width='7' fill='none' stroke-linecap='round'/><path d='M29 3v12H17z' fill='#fffdf6'" + O + "/><path d='M25 11A11 11 0 1 0 27 19' stroke='#fffdf6' stroke-width='3' fill='none' stroke-linecap='round'/>",
	"token": "<circle cx='16' cy='16' r='13' fill='#f2b724'" + O + "/><path d='M22 13A7 7 0 1 0 22.500 18.500' stroke='#3a3550' stroke-width='3.400' fill='none' stroke-linecap='round'/><path d='M25 7v8.500h-8.500z' fill='#3a3550'/>",
	"go": "<path d='M4 12h12V4l13 12-13 12v-8H4z' fill='#fffdf6'" + O + "/>",
	"back": "<path d='M28 12H16V4L3 16l13 12v-8h12z' fill='#27a7d8'" + O + "/>",
	"swap": "<path d='M3 6.500h15V2l11 7.500L18 16v-4H3z' fill='#27a7d8'" + O + "/><path d='M29 25.500H14V30L3 22.500 14 16v4h15z' fill='#f2b724'" + O + "/>",
}

## The words, for the key: glyph -> what it means.
const KEY := [["land", "land on it"], ["pass", "pass it"], ["hit", "damage"], ["shield", "Block"],
	["heart", "HP"], ["keg", "Charge"], ["token", "reroll token"], ["set", "set bonus"], ["plus", "upgrade"],
	["nudge", "nudge by 1"], ["ok", "safe"], ["level", "level"], ["wins", "fights won"],
	["turn", "turns"], ["crown", "boss"], ["elite", "Elite"], ["tower", "tower"], ["seed", "seed"],
	["banner", "next space x2"], ["fire", "burning"], ["boom", "thrown keg"],
	["ice", "frozen"], ["portal", "to the corner across"]]

static var _cache := {}
static var _token: RegEx = null

## The picture at `px` pixels a side, rendered at twice that so it stays sharp in a bigger window.
static func image(name: String, px: int) -> Image:
	var key := "%s|%d" % [name, px]
	if not _cache.has(key):
		var im := Image.new()
		im.load_svg_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='32' height='32' viewBox='0 0 32 32' fill='none'>%s</svg>" % ART[name], px / 16.0)
		_cache[key] = im
	return _cache[key]

static func draw(ci: CanvasItem, name: String, center: Vector2, px: int, alpha: float = 1.0) -> void:
	Pnt.icon(ci, image(name, px), Rect2(center - Vector2(px, px) / 2.0, Vector2(px, px)), alpha)

## Splits "{land}10 {pass}4" into [["land", true], ["10 ", false], ["pass", true], ["4", false]].
## A name in braces that is not a glyph stays as text.
static func parts(s: String) -> Array:
	if not "{" in s:
		return [[s, false]]
	if _token == null:
		_token = RegEx.create_from_string("\\{(\\w+)\\}")
	var out: Array = []
	var at := 0
	for m in _token.search_all(s):
		if not ART.has(m.get_string(1)):
			continue
		if m.get_start() > at:
			out.append([s.substr(at, m.get_start() - at), false])
		out.append([m.get_string(1), true])
		at = m.get_end()
	if at < s.length():
		out.append([s.substr(at), false])
	return out

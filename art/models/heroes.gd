extends RefCounted
## The player's other characters. Same format as actors.gd; each stands on one space and faces +z.

const MODELS := {
	"witch": {
		# Witch (the sapper): crooked hat, ginger hair, a flask of glowing powder in one hand.
		"palette": {"q": "#3b2560", "p": "#6a3fa8", "o": "#2a2036", "y": "#f3c13a", "s": "#f0bd94", "h": "#e07a2c", "e": "#2a2036", "w": "#33244f", "W": "#4a3570", "b": "#e0523f", "g": "#7dff8e", "c": "#9a6b3f"},
		"glow": ["g"],
		"layers": [
			["........", "..qqqq..", ".qqqqqq.", ".qqqqqq.", "..qqqq..", "........"],
			["........", "..pppp..", ".pppppp.", ".pppppp.", "..pppp..", "........"],
			["........", "..pppp..", "..pppp..", "..pppp..", "..pppp..", "........"],
			["........", "........", "..oooo..", "..oyyo..", "........", "........"],
			["........", "........", ".pppppp.", ".pppppp.", ".s....s.", "........"],
			["........", "..hhhh..", ".pppppp.", ".pppppp.", "......gg", "......gg"],
			["........", "..hhhh..", ".hssssh.", "..ssss..", "......gg", "......gg"],
			["........", "..hhhh..", ".hssssh.", "..esse..", "......c.", "........"],
			["........", "..hhhh..", ".hhhhhh.", "..hhhh..", "........", "........"],
			[".wwwwww.", "wwwwwwww", "wwwwwwww", "wwwwwwww", "wwwwwwww", ".wwwwww."],
			["........", "..bbbb..", "..bbbb..", "..byyb..", "........", "........"],
			["........", "..WWWW..", "..WWWW..", "..WWWW..", "........", "........"],
			["........", "..WWW...", "..WWW...", "........", "........", "........"],
			["........", "...WW...", "...WW...", "........", "........", "........"],
			["........", "...WWW..", "........", "........", "........", "........"],
			["........", ".....W..", "........", "........", "........", "........"],
		],
	},
	"turtle": {
		# Turtle: the shell on its back is the shield. Red scarf.
		"palette": {"g": "#6fbf5a", "G": "#4f9a45", "d": "#7a5233", "x": "#c08a4a", "c": "#f2e2a8", "r": "#e0523f", "e": "#2a2036"},
		"layers": [
			{"n": 2, "rows": ["........", "........", "........", ".GG..GG.", ".GG..GG.", "........", "........"]},
			["........", "..dddd..", ".dddddd.", ".gggggg.", "..cccc..", "........", "........"],
			["..dddd..", ".dddddd.", ".dddddd.", ".gggggg.", ".gccccg.", "........", "........"],
			["..dxxd..", ".xddddx.", "dddddddd", "gggggggg", ".gccccg.", "g......g", "........"],
			["..dxxd..", ".xddddx.", "dddddddd", "gggggggg", ".gccccg.", "g......g", "........"],
			["..dddd..", ".dddddd.", "dddddddd", "gggggggg", ".gccccg.", "........", "........"],
			["........", ".dxxxxd.", ".dddddd.", "..gggg..", "..cccc..", "........", "........"],
			["........", "..dddd..", "..rrrr..", ".rrrrrr.", ".rrrrrr.", "..rr....", "........"],
			["........", "........", "........", "..gggg..", "..gggg..", "..gggg..", "...cc..."],
			["........", "........", "........", "..gggg..", "..gggg..", "..egge..", "........"],
			["........", "........", "........", "..gGGg..", "..gggg..", "..gggg..", "........"],
		],
	},
	"golem": {
		# Golem: a piece of the castle wall that got up. Battlements for a crown, a glowing rune.
		"palette": {"s": "#a9aebb", "d": "#7f8595", "m": "#6fbf5a", "e": "#63d8ff"},
		"glow": ["e"],
		"layers": [
			{"n": 2, "rows": ["..........", "..........", "..ddd.ddd.", "..ddd.ddd.", "..........", ".........."]},
			["..........", "..........", "dd.sssss.d", "dd.sssss.d", "..........", ".........."],
			["..........", "..ssssss..", "ddssssssdd", "ddssssssdd", "..ssssss..", ".........."],
			["..........", "..sdsssd..", "dssssssssd", "dssssssssd", "..ssdess..", ".........."],
			["..........", "..ssssss..", "ssssssssss", "ssssssssss", "..seedss..", ".........."],
			["..........", "..ssdsss..", "ssssssssss", "ssssssssss", "..sssess..", ".........."],
			["..........", "..mmssss..", "mmsssssmms", "mssssssmss", "..ssssss..", ".........."],
			["..........", "..........", "...ssss...", "...ssss...", "...ssss...", ".........."],
			["..........", "..........", "...ssss...", "...ssss...", "...esse...", ".........."],
			["..........", "..........", "...ssss...", "...ssss...", "...ssss...", ".........."],
			["..........", "..........", "...s..m...", "..........", "...s..s...", ".........."],
		],
	},
	"dwarf": {
		# Dwarf: short and wide, ginger beard, holding a castle door as a shield.
		"palette": {"b": "#3a3542", "t": "#3f8f6b", "l": "#6b4428", "y": "#f3c13a", "s": "#f0bd94", "o": "#e58a2e", "e": "#2a2036", "h": "#b5452f", "w": "#a06a38", "W": "#83542b", "i": "#4b5060"},
		"layers": [
			["..........", "...bb.bb..", "...bb.bb..", "...bb.bb..", "..........", ".........."],
			["..........", "...tttttt.", "...tttttt.", "...tttttt.", "..........", "wWwWw....."],
			["..........", "...llllll.", "...llllll.", "...llyyll.", "..........", "iiiii....."],
			["..........", "...tttttt.", "..tttttttt", "..tttttttt", "....oooo..", "wWwWw....."],
			["..........", "...tttttt.", "..tttttttt", "..tttttttt", "..s.oooo.s", "wWyWw....."],
			["..........", "...tttttt.", "...tttttt.", "...oooooo.", "...oooooo.", "wWwWw....."],
			["..........", "...oooooo.", "...ssssss.", "...osssso.", "....ooo...", "iiiii....."],
			["..........", "...oooooo.", "...ssssss.", "...sesses.", ".....ss...", "wWwWw....."],
			["..........", "...hhhhhh.", "...hhhhhh.", "...hhhhhh.", "..........", ".wWw......"],
			["..........", "....hhhh..", "....hhhh..", "....hhhh..", "..........", ".........."],
			["..........", "....hh....", "....hh....", "..........", "..........", ".........."],
		],
	},
}

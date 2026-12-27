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
}

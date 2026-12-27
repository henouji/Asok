extends RefCounted
## Hazard models (built on plots by enemies).
## Voxel models: palette of named colours, then layers from the bottom up. Each layer is a
## grid of characters: one string per row (z, back to front), one char per cube (x, left to
## right); "." = empty. {"n": k, "rows": [...]} repeats a layer k times. One unit = one cube.
## "mix": {"s": ["t", 0.2]} swaps some "s" cubes for "t" (seeded per space). "glow" keys are
## drawn unshaded. "tint" / "tint_light" / "tint_dark" take the colour given when building.

const MODELS := {
	"spikes": {
		# Spikes: steel spikes rising out of the plot.
		"palette": {"k": "#aeb5c2", "K": "#eef1f6", "R": "#b23a30", "b": "#5a5f6b"},
		"layers": [
			["........", "........", "..bbbb..", "..bbbb..", "..bbbb..", "..bbbb..", "........", "........"],
			{"n": 2, "rows": ["........", "........", "..k.....", ".....k..", "..k.k...", "...k....", "........", "........"]},
			["........", "........", "..K.....", ".....k..", "..K.k...", "...k....", "........", "........"],
			["........", "........", "........", ".....K..", "....k...", "...K....", "........", "........"],
			["........", "........", "........", "........", "....K...", "........", "........", "........"],
		],
	},
	"big_spikes": {
		# Big Spikes: more and taller spikes.
		"palette": {"k": "#aeb5c2", "K": "#eef1f6", "R": "#b23a30", "b": "#5a5f6b"},
		"layers": [
			["........", "........", "..bbbb..", "..bbbb..", "..bbbb..", "..bbbb..", "........", "........"],
			{"n": 2, "rows": ["........", "........", "..k.kk..", "...k....", "..k.kk..", "..kk.k..", "........", "........"]},
			["........", "........", "..k.kk..", "...kk...", "..kkkk..", "..kk.k..", "........", "........"],
			["........", "........", "..k.Rk..", "...k....", "..R.kk..", "..kk.k..", "........", "........"],
			["........", "........", "..R..k..", "...k....", "....kR..", "..kR.R..", "........", "........"],
			["........", "........", ".....R..", "...k....", "....k...", "..R.....", "........", "........"],
			["........", "........", "........", "...k....", "....R...", "........", "........", "........"],
			["........", "........", "........", "...R....", "........", "........", "........", "........"],
		],
	},
	"rot": {
		# Rot: moss and mushrooms spreading over the plot.
		"palette": {"m": "#5f8a2c", "M": "#7fae3e", "o": "#4a3a22", "e": "#efe6cf", "c": "#d64a3a", "d": "#fff6e0"},
		"layers": [
			["........", "........", "..mmmm..", "..mmmm..", "..mmmm..", "..mmmm..", "........", "........"],
			["........", "........", "..MMMe..", "..Mo.M..", "..MeoM..", "..MMMM..", "........", "........"],
			["........", "..M..c..", "MM...cd.", ".M......", "...e..M.", "......MM", "...MM...", "....M..."],
			["........", "........", "........", "..dcc...", "..ccc...", "..ccd...", "........", "........"],
			["........", "........", "........", "........", "...d....", "........", "........", "........"],
		],
	},
	"keg": {
		# Keg: the witch's barrel of powder, two iron hoops and a lit fuse.
		"palette": {"w": "#b5773c", "W": "#8c5527", "i": "#3f3a4c", "t": "#d89b5a", "f": "#efe6cf", "l": "#ffd45e"},
		"glow": ["l"],
		"layers": [
			[".wWw.", "wwwww", "WwwwW", "wwwww", ".wWw."],
			["iiiii", "iwwwi", "iwwwi", "iwwwi", "iiiii"],
			["wWwWw", "WwwwW", "wwwww", "WwwwW", "wWwWw"],
			["wWwWw", "WwwwW", "wwwww", "WwwwW", "wWwWw"],
			["iiiii", "iwwwi", "iwwwi", "iwwwi", "iiiii"],
			[".ttt.", "ttttt", "ttttt", "ttttt", ".ttt."],
			[".....", ".....", "..f..", ".....", "....."],
			[".....", ".....", "...l.", ".....", "....."],
		],
	},
	"ooze": {
		# Ooze: a purple puddle in a few layers.
		"palette": {"o": "#7a2fb0", "O": "#a256e0", "q": "#e0b8ff"},
		"glow": ["q"],
		"layers": [
			["........", "........", "..oooo..", "..oooo..", "..oooo..", "..oooo..", "........", "........"],
			["........", "..oooo..", ".oooooo.", ".oooooo.", ".oooooo.", ".oooooo.", "..oooo..", "........"],
			["........", "........", "..OOOO..", ".qOOOO..", "..OOOO..", "...O.q..", "........", "........"],
			["........", "........", "........", "...q....", "........", "........", "........", "........"],
		],
	},
	"wall": {
		# Wall: a rough barricade of planks and stones across the walkway, taller than the knight.
		"palette": {"P": "#9a6a36", "Q": "#b98244", "B": "#5e3f22", "S": "#8d877c", "T": "#a7a194"},
		"layers": [
			["...PP...", ".T.QQ.S.", "..TPP...", "...QQ.S.", "...PP...", ".T.QQ...", "..TPPST.", "...QQ..."],
			["...PP...", ".T.QQ...", "...PP...", "...QQ.S.", "...PP...", "...QQ...", "..TPP...", "...QQ..."],
			["...PP...", "...QQ...", "...PP...", "...QQ...", "...PP...", "...QQ...", "...PP...", "...QQ..."],
			["..BPPB..", "..BQQB..", "..BPPB..", "..BQQB..", "..BPPB..", "..BQQB..", "..BPPB..", "..BQQB.."],
			{"n": 4, "rows": ["...PP...", "...QQ...", "...PP...", "...QQ...", "...PP...", "...QQ...", "...PP...", "...QQ..."]},
			["..BPPB..", "..BQQB..", "..BPPB..", "..BQQB..", "..BPPB..", "..BQQB..", "..BPPB..", "..BQQB.."],
			{"n": 3, "rows": ["...PP...", "...QQ...", "...PP...", "...QQ...", "...PP...", "...QQ...", "...PP...", "...QQ..."]},
			["...PP...", "...QQ...", "........", "...QQ...", "...PP...", "...QQ...", "...PP...", "...QQ..."],
			["...PP...", "........", "........", "...QQ...", "........", "........", "........", "........"],
		],
	},
}

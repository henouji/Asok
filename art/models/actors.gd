extends RefCounted
## Actors: the knight, the enemy placeholder, the die.
## Voxel models: palette of named colours, then layers from the bottom up. Each layer is a
## grid of characters: one string per row (z, back to front), one char per cube (x, left to
## right); "." = empty. {"n": k, "rows": [...]} repeats a layer k times. One unit = one cube.
## "mix": {"s": ["t", 0.2]} swaps some "s" cubes for "t" (seeded per space). "glow" keys are
## drawn unshaded. "tint" / "tint_light" / "tint_dark" take the colour given when building.

const MODELS := {
	"knight": {
		# Knight (player): helmet with a red plume, blue tabard, sword. Faces +z.
		"palette": {"b": "#3a3542", "l": "#8e95a3", "t": "#2f63b8", "y": "#f3c13a", "a": "#c3c9d4", "h": "#dde2ea", "v": "#2a2733", "s": "#e0a77c", "r": "#e0523f", "k": "#f2f4f8", "g": "#f3c13a", "n": "#7a5233"},
		"layers": [
			{"n": 2, "rows": ["......", ".b..b.", ".b..b.", "......"]},
			["......", ".l..l.", ".l..l.", "......"],
			["......", ".tttt.", ".tttt.", "......"],
			["......", "atttta", "atyyta", ".....n"],
			["......", "atttta", "atttta", "....gg"],
			["......", "aaaaaa", "aaaaaa", ".....k"],
			[".hhhh.", ".hhhh.", ".hssh.", ".....k"],
			[".hhhh.", ".hhhh.", ".hvvh.", ".....k"],
			[".hhhh.", ".hhhh.", ".hhhh.", ".....k"],
			["..rr..", "..rr..", "......", ".....k"],
			["..rr..", "......", "......", "......"],
		],
	},
	"enemy": {
		# Enemy placeholder: one blocky figure, tinted with each enemy's colour. Faces +z.
		"palette": {"b": "tint", "B": "tint_light", "d": "tint_dark", "W": "#ffffff", "p": "#1d1b24", "m": "#2a1f22", "h": "#efe6cf", "T": "#fff6e0"},
		"layers": [
			[".........", ".ddd.ddd.", ".ddd.ddd.", ".ddd.ddd.", ".........", "........."],
			{"n": 3, "rows": [".........", ".........", "..bb.bb..", "..bb.bb..", ".........", "........."]},
			[".........", ".bbbbbbb.", "dbbbbbbbd", "dbbbbbbbd", ".bbbbbbb.", "........."],
			{"n": 4, "rows": [".........", ".bbbbbbb.", "bbbbbbbbb", "bbbbbbbbb", ".bbBBBbb.", "........."]},
			[".........", ".bbbbbbb.", ".bbbbbbb.", ".bbbbbbb.", ".bbbbbbb.", "........."],
			[".........", ".bbbbbbb.", ".bbbbbbb.", ".bbbbbbb.", ".bbTmTbb.", "........."],
			[".........", ".bbbbbbb.", ".bbbbbbb.", ".bbbbbbb.", ".bWpbpWb.", "........."],
			[".........", ".bbbbbbb.", ".bbbbbbb.", ".bbbbbbb.", ".bWWbWWb.", "........."],
			[".........", ".bbbbbbb.", ".bbbbbbb.", ".bbbbbbb.", ".bbbbbbb.", "........."],
			[".........", ".........", ".hbbbbbh.", "..bbbbb..", ".........", "........."],
			[".........", ".........", ".h.....h.", ".........", ".........", "........."],
		],
	},
	"die": {
		# Die: a rounded cube with pips. +y=1, -y=6, +z=2, -z=5, +x=3, -x=4.
		"palette": {"w": "#fbf8f0", "p": "#2a2733", "r": "#d4523f"},
		"layers": [
			[".wwwww.", "wpwwwpw", "wwwwwww", "wpwwwpw", "wwwwwww", "wpwwwpw", ".wwwww."],
			["wpwwwpw", "pwwwwww", "wwwwwww", "wwwwwww", "wwwwwww", "pwwwwwp", "wwwwwpw"],
			["wwwwwww", "wwwwwww", "wwwwwww", "wwwwwww", "wwwwwww", "wwwwwww", "wwwwwww"],
			["wwwpwww", "wwwwwww", "wwwwwww", "wwwwwwp", "wwwwwww", "wwwwwww", "wwwwwww"],
			["wwwwwww", "wwwwwww", "wwwwwww", "wwwwwww", "wwwwwww", "wwwwwww", "wwwwwww"],
			["wpwwwpw", "pwwwwwp", "wwwwwww", "wwwwwww", "wwwwwww", "pwwwwww", "wpwwwww"],
			[".wwwww.", "wwwwwww", "wwwwwww", "wwwrwww", "wwwwwww", "wwwwwww", ".wwwww."],
		],
	},
}

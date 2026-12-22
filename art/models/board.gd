extends RefCounted
## Board models: the walkway, plots, inlays and icons, corners.
## Voxel models: palette of named colours, then layers from the bottom up. Each layer is a
## grid of characters: one string per row (z, back to front), one char per cube (x, left to
## right); "." = empty. {"n": k, "rows": [...]} repeats a layer k times. One unit = one cube.
## "mix": {"s": ["t", 0.2]} swaps some "s" cubes for "t" (seeded per space). "glow" keys are
## drawn unshaded. "tint" / "tint_light" / "tint_dark" take the colour given when building.

const MODELS := {
	"walkway": {
		# Walkway block: wall body and a light stone top (darker stones mixed in per space).
		"palette": {"v": "#a69e8c", "w": "#c8c0ae", "x": "#b7af9c", "s": "#e2dccd", "t": "#bdb5a3"},
		"mix": {"s": ["t", 0.22], "w": ["x", 0.15]},
		"layers": [
			["vvvvvvvv", "vvvvvvvv", "vvvvvvvv", "vvvvvvvv", "vvvvvvvv", "vvvvvvvv", "vvvvvvvv", "vvvvvvvv"],
			{"n": 4, "rows": ["wwwwwwww", "wwwwwwww", "wwwwwwww", "wwwwwwww", "wwwwwwww", "wwwwwwww", "wwwwwwww", "wwwwwwww"]},
			["ssssssss", "ssssssss", "ssssssss", "ssssssss", "ssssssss", "ssssssss", "ssssssss", "ssssssss"],
		],
	},
	"parapet": {
		# Crenellated parapet on the outer edge (row 0); sits on the walkway (y 6).
		"palette": {"p": "#d6cfbf", "q": "#bfb7a6"},
		"mix": {"p": ["q", 0.2]},
		"layers": [
			["pppppppp", "........", "........", "........", "........", "........", "........", "........"],
			{"n": 2, "rows": ["pp..pp..", "........", "........", "........", "........", "........", "........", "........"]},
		],
	},
	"parapet_broken": {
		# Broken parapet over a plot.
		"palette": {"p": "#d6cfbf", "q": "#bfb7a6"},
		"mix": {"p": ["q", 0.2]},
		"layers": [
			["pp....pp", "........", "........", "........", "........", "........", "........", "........"],
			["pp......", "........", "........", "........", "........", "........", "........", "........"],
			["p.......", "........", "........", "........", "........", "........", "........", "........"],
		],
	},
	"filler": {
		# Plain walkway (fills a side that is shorter than the opposite one).
		"palette": {"v": "#a69e8c", "w": "#c8c0ae", "x": "#b7af9c", "s": "#e2dccd", "t": "#bdb5a3"},
		"mix": {"s": ["t", 0.22], "w": ["x", 0.15]},
		"layers": [
			["vvvvvvvv", "vvvvvvvv", "vvvvvvvv", "vvvvvvvv", "vvvvvvvv", "vvvvvvvv", "vvvvvvvv", "vvvvvvvv"],
			{"n": 4, "rows": ["wwwwwwww", "wwwwwwww", "wwwwwwww", "wwwwwwww", "wwwwwwww", "wwwwwwww", "wwwwwwww", "wwwwwwww"]},
			["ssssssss", "ssssssss", "ssssssss", "ssssssss", "ssssssss", "ssssssss", "ssssssss", "ssssssss"],
		],
	},
	"plot": {
		# Empty plot: broken walkway, a dark gap in the middle and some rubble.
		"palette": {"v": "#a69e8c", "w": "#c8c0ae", "x": "#b7af9c", "s": "#e2dccd", "t": "#bdb5a3", "g": "#5d5549", "r": "#9c9483", "k": "#7f776a"},
		"mix": {"s": ["t", 0.3], "w": ["x", 0.2]},
		"layers": [
			["vvvvvvvv", "vvvvvvvv", "vvvvvvvv", "vvvvvvvv", "vvvvvvvv", "vvvvvvvv", "vvvvvvvv", "vvvvvvvv"],
			{"n": 2, "rows": ["wwwwwwww", "wwwwwwww", "wwwwwwww", "wwwwwwww", "wwwwwwww", "wwwwwwww", "wwwwwwww", "wwwwwwww"]},
			["wwwwwwww", "wwwwwwww", "wwggggww", "wwggggww", "wwggggww", "wwggggww", "wwwwwwww", "wwwwwwww"],
			["wwwwwwww", "wwwwwwww", "ww....ww", "ww.r..ww", "ww..k.ww", "ww....ww", "wwwwwwwk", "wwwkwwww"],
			["ss.sssss", "sss.ss.s", "ss....ss", "ss....s.", ".s....ss", "ss....ss", "s.ssss..", "sss...ss"],
			[".....r..", ".r......", "........", "......r.", "........", "........", "r.......", "........"],
		],
	},
	"plate": {
		# Coloured inlay on top of a space (colour = the space type).
		"palette": {"c": "tint", "G": "#f3c13a", "e": "tint_dark"},
		"layers": [
			["........", ".eeeeee.", ".ecccce.", ".ecccce.", ".ecccce.", ".ecccce.", ".eeeeee.", "........"],
		],
	},
	"plate_up": {
		# Inlay of an upgraded (+) space: gold rim.
		"palette": {"c": "tint", "G": "#f3c13a", "e": "tint_dark"},
		"layers": [
			["........", ".GGGGGG.", ".GccccG.", ".GccccG.", ".GccccG.", ".GccccG.", ".GGGGGG.", "........"],
		],
	},
	"icon_cannon": {
		# Cannon (Attack): iron barrel on a wooden carriage, the muzzle toward +z (aimed at the enemy).
		"palette": {"w": "#8a5a33", "k": "#3b3540", "K": "#9aa1ad", "b": "#4a4f5c", "B": "#7a8191", "r": "#2d3038", "h": "#111111"},
		"layers": [
			[".www.", ".www.", "kwwwk", ".www.", ".....", ".....", "....."],
			[".www.", "kwwwk", "KwwwK", "kwbwk", "..b..", "..b..", "..r.."],
			["..b..", ".bbb.", "kbbbk", ".bbb.", ".bbb.", ".bbb.", ".rrr."],
			["..B..", ".bBb.", ".bBb.", ".bBb.", ".bBb.", ".bBb.", ".rhr."],
			[".....", "..b..", "..b..", "..b..", "..b..", "..b..", "..r.."],
		],
	},
	"icon_cannon_up": {
		# Attack+: a brass cannon with a bright band, on a red carriage.
		"palette": {"w": "#7a3f2a", "k": "#3b3540", "K": "#f3c13a", "g": "#c98f2a", "G": "#f6d16b", "r": "#8a5a14", "h": "#111111", "y": "#fff1a8", "Y": "#ffffff"},
		"layers": [
			[".www.", ".www.", "kwwwk", ".www.", ".....", ".....", "....."],
			[".www.", "kwwwk", "KwwwK", "kwgwk", "..g..", "..g..", "..r.."],
			["..g..", ".ggg.", "kgggk", ".ggg.", ".yyy.", ".ggg.", ".rrr."],
			["..G..", ".gGg.", ".gGg.", ".gGg.", ".yYy.", ".gGg.", ".rhr."],
			[".....", "..g..", "..g..", "..g..", "..g..", "..g..", "..r.."],
		],
	},
	"icon_shield": {
		# Shield icon (Defend), standing upright, facing +z.
		"palette": {"h": "#aab1bd", "b": "#3f78d8", "y": "#f3c13a"},
		"layers": [
			["...h...", "...h..."],
			["..hyh..", "..hyh.."],
			[".hbybh.", ".hbybh."],
			["hbbybbh", "hbbybbh"],
			["hyyyyyh", "hyyyyyh"],
			["hbbybbh", "hbbybbh"],
			["hbbybbh", "hbbybbh"],
			["hhhhhhh", "hhhhhhh"],
		],
	},
	"icon_shield_up": {
		# Defend+: a taller shield with a gold rim.
		"palette": {"g": "#f3c13a", "b": "#3f78d8", "y": "#ffffff"},
		"layers": [
			["...g...", "...g..."],
			["..gyg..", "..gyg.."],
			[".gbybg.", ".gbybg."],
			["gbbybbg", "gbbybbg"],
			["gbbybbg", "gbbybbg"],
			["gyyyyyg", "gyyyyyg"],
			["gbbybbg", "gbbybbg"],
			["gbbybbg", "gbbybbg"],
			["ggggggg", "ggggggg"],
		],
	},
	"icon_crystal": {
		# Crystal icon (Charge), standing upright.
		"palette": {"l": "#f4e9ff", "L": "#c79bf5", "p": "#8a55d4"},
		"glow": ["l"],
		"layers": [
			["...p...", "...p..."],
			["..Lpp..", "..Lpp.."],
			[".lLLpp.", ".lLLpp."],
			[".lLLLp.", ".lLLLp."],
			[".lLLLp.", ".lLLLp."],
			[".llLLp.", ".llLLp."],
			["..llL..", "..llL.."],
			["...l...", "...l..."],
		],
	},
	"icon_crystal_up": {
		# Charge+: a big crystal with two small ones, on a gold band.
		"palette": {"l": "#f4e9ff", "L": "#c79bf5", "p": "#8a55d4", "g": "#f3c13a"},
		"glow": ["l"],
		"layers": [
			["ggggggggg", "ggggggggg"],
			["...Lpp...", "...Lpp..."],
			[".p.LLpp.p", ".p.LLpp.p"],
			["pLlLLLpLp", "pLlLLLpLp"],
			["LllLLLpLp", "LllLLLpLp"],
			["l.lLLLp.l", "l.lLLLp.l"],
			["..llLLp..", "..llLLp.."],
			["...llL...", "...llL..."],
			["....l....", "....l...."],
		],
	},
	"primed": {
		# Primed Attack: a small glowing purple cube on the icon.
		"palette": {"q": "#d9a6ff"},
		"glow": ["q"],
		"layers": [
			["........", "........", "........", "........", "........", "........", "......q.", "........"],
		],
	},
	"corner_base": {
		# Corner platform: walkway block; the outer sides are x = 0 and z = 0.
		"palette": {"v": "#a69e8c", "w": "#c8c0ae", "x": "#b7af9c", "s": "#e2dccd", "t": "#bdb5a3"},
		"mix": {"s": ["t", 0.22], "w": ["x", 0.15]},
		"layers": [
			["vvvvvvvv", "vvvvvvvv", "vvvvvvvv", "vvvvvvvv", "vvvvvvvv", "vvvvvvvv", "vvvvvvvv", "vvvvvvvv"],
			{"n": 4, "rows": ["wwwwwwww", "wwwwwwww", "wwwwwwww", "wwwwwwww", "wwwwwwww", "wwwwwwww", "wwwwwwww", "wwwwwwww"]},
			["ssssssss", "ssssssss", "ssssssss", "ssssssss", "ssssssss", "ssssssss", "ssssssss", "ssssssss"],
		],
	},
	"corner_parapet": {
		# Parapet along both outer sides of a corner.
		"palette": {"p": "#d6cfbf", "q": "#bfb7a6"},
		"mix": {"p": ["q", 0.2]},
		"layers": [
			["pppppppp", "p.......", "p.......", "p.......", "p.......", "p.......", "p.......", "p......."],
			{"n": 2, "rows": ["pp..pp..", "p.......", "........", "........", "p.......", "p.......", "........", "........"]},
		],
	},
	"tower_start": {
		# Start: the gatehouse tower (6x6), centred on the corner's outer point.
		"palette": {"w": "#cfc7b5", "x": "#bab19e", "v": "#a69e8c", "k": "#3f3a46", "c": "#e2dccd", "d": "#6b4a2b", "b": "#2f63b8"},
		"mix": {"w": ["x", 0.2]},
		"layers": [
			["vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv"],
			{"n": 2, "rows": ["wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww"]},
			["bbbbbb", "bbbbbb", "bbbbbb", "bbbbbb", "bbbbbb", "bbbbbb"],
			["wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww"],
			{"n": 2, "rows": ["wwwwww", "wwwwww", "wwwwwk", "wwwwww", "wwwwww", "wwkwww"]},
			{"n": 2, "rows": ["wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww"]},
			["wwwwww", "wwwwww", "wwwwwk", "wwwwww", "wwwwww", "wwkwww"],
			["wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww"],
			["cccccc", "cccccc", "cccccc", "cccccc", "cccccc", "cccccc"],
			["w.w.w.", ".d...w", "w.....", ".....w", "w.....", ".w.w.w"],
			{"n": 10, "rows": ["......", ".d....", "......", "......", "......", "......"]},
		],
	},
	"flag_big": {
		# Gatehouse flag (it waves): hangs from the pole at x = 0.
		"palette": {"F": "#e0523f", "Y": "#f3c13a", "W": "#fff6dc"},
		"layers": [
			["FFFFF."],
			["FFFFFF"],
			{"n": 2, "rows": ["YYWWYY"]},
			["FFFFFF"],
			["FFFFF."],
		],
	},
	"tower_stump": {
		# Empty corner slot: a short, plain tower stump.
		"palette": {"w": "#cfc7b5", "x": "#bab19e", "v": "#a69e8c", "k": "#3f3a46", "c": "#e2dccd"},
		"mix": {"w": ["x", 0.25]},
		"layers": [
			["vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv"],
			{"n": 2, "rows": ["wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww"]},
			["cccccc", "cccccc", "cccccc", "cccccc", "cccccc", "cccccc"],
			["ww...w", "w.....", "......", "w.....", ".....w", "...www"],
		],
	},
	"tower_shrine": {
		# Shrine corner: a tower with a glowing altar on top.
		"palette": {"w": "#cfc7b5", "x": "#bab19e", "v": "#a69e8c", "k": "#3f3a46", "c": "#e2dccd", "a": "#f4f1e8", "A": "#d9d3c4", "G": "#8ff0d0", "g": "#5fd6b0"},
		"glow": ["G", "g"],
		"mix": {"w": ["x", 0.2]},
		"layers": [
			["vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv"],
			{"n": 6, "rows": ["wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww"]},
			["cccccc", "cccccc", "cccccc", "cccccc", "cccccc", "cccccc"],
			["w.w.w.", ".....w", "w.AA..", "..AA.w", "w.....", ".w.w.w"],
			["......", "......", "..aa..", "..aa..", "......", "......"],
			["......", "......", "..Gg..", "..gG..", "......", "......"],
			["......", "......", "...G..", "..G...", "......", "......"],
			["......", "......", "......", "...G..", "......", "......"],
		],
	},
	"tower_forge": {
		# Forge corner: a tower with an anvil and a fire on top.
		"palette": {"w": "#cfc7b5", "x": "#bab19e", "v": "#a69e8c", "k": "#3f3a46", "c": "#e2dccd", "n": "#4a4d57", "N": "#6c707c", "f": "#ff8a2a", "y": "#ffd45e", "r": "#d4523f", "o": "#5b3a24"},
		"glow": ["f", "y"],
		"mix": {"w": ["x", 0.2]},
		"layers": [
			["vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv"],
			{"n": 6, "rows": ["wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww"]},
			["cccccc", "cccccc", "cccccc", "cccccc", "cccccc", "cccccc"],
			["w.w.w.", ".oo..w", "w.....", "..nnnw", "w.....", ".w.w.w"],
			["......", ".fr...", "......", "...n..", "......", "......"],
			["......", ".yf...", "......", ".NNNN.", "......", "......"],
			["......", ".f....", "......", "......", "......", "......"],
			["......", ".y....", "......", "......", "......", "......"],
		],
	},
}

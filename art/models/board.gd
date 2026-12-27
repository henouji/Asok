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
	"ice_rim": {
		# An icy spot: a sheet of ice around the inlay, a few shards on it and snow on the parapet.
		"palette": {"i": "#8fd8f7", "I": "#d3f3ff", "s": "#ffffff"},
		"mix": {"i": ["I", 0.3]},
		"layers": [
			["........", "iiiiiiii", "i......i", "i......i", "i......i", "i......i", "iiiiiiii", "iiiiiiii"],
			["........", "Ii....iI", "........", "i.......", ".......i", "........", "i......I", "I.i..I.i"],
			["........", "I......I", "........", "........", "........", "........", "........", "I......I"],
			["ss..ss..", "........", "........", "........", "........", "........", "........", "........"],
		],
	},
	"ice_wall": {
		# An icy spot: ice hanging down both faces of the wall below it (from y 1 up to the walkway).
		"palette": {"i": "#8fd8f7", "I": "#d3f3ff"},
		"mix": {"i": ["I", 0.3]},
		"layers": [
			[".i...i..", "........", "........", "........", "........", "........", "........", "..i...i."],
			[".i.i.ii.", "........", "........", "........", "........", "........", "........", ".ii.i.i."],
			["ii.iiii.", "........", "........", "........", "........", "........", "........", ".iiii.ii"],
			["iiiiiiii", "........", "........", "........", "........", "........", "........", "iiiiiiii"],
			["iiiiiiii", "i......i", "i......i", "i......i", "i......i", "i......i", "i......i", "iiiiiiii"],
		],
	},
	"ice_block": {
		# A cluster of ice, the Frozen Keep's picture.
		"palette": {"i": "#8fd8f7", "I": "#d3f3ff", "b": "#5fb4e0"},
		"mix": {"i": ["b", 0.2]},
		"layers": [
			[".iiii.", "iiiiii", "iiiiii", "iiiiii", "iiiiii", ".iiii."],
			["......", ".iiii.", "iiiii.", ".iiiii", ".iii..", "......"],
			{"n": 2, "rows": ["......", "..ii..", "i.iii.", "..iiI.", ".I....", "......"]},
			{"n": 2, "rows": ["......", "..ii..", "..iI..", "....I.", "......", "......"]},
			{"n": 2, "rows": ["......", "..i...", "..iI..", "......", "......", "......"]},
			["......", "......", "..I...", "......", "......", "......"],
		],
	},
	"set_trim": {
		# A space of a set: cloth in the family's colour between the merlons, a gold rail on top.
		# Goes over the parapet's upper layers (y 7).
		"palette": {"c": "tint", "G": "#f3c13a"},
		"layers": [
			{"n": 2, "rows": ["..cc..cc", "........", "........", "........", "........", "........", "........", "........"]},
			["GGGGGGGG", "........", "........", "........", "........", "........", "........", "........"],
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
	"icon_archer": {
		# Archer (buff): a wooden bow with a drawn arrow, standing upright, facing +z.
		"palette": {"w": "#8a5a33", "W": "#b5773c", "s": "#f4f1e8", "g": "#9aa1ad", "r": "#e0523f", "f": "#ffffff"},
		"layers": [
			["WWWWWWW", "WWWWWWW"],
			["..w.s..", "..w.s.."],
			[".w..s..", ".w..s.."],
			["w..gs..", "w..gs.."],
			["w..gs..", "w..gs.."],
			["w..gs..", "w..gs.."],
			[".w..s..", ".w..s.."],
			["..w.s..", "..w.s.."],
			["...rr..", "...rr.."],
		],
	},
	"icon_amp": {
		# Amplifier (buff): a stone pylon with a glowing gold orb that powers its neighbours.
		"palette": {"v": "#a69e8c", "w": "#cfc7b5", "g": "#f3c13a", "y": "#fff1a8", "Y": "#ffffff"},
		"glow": ["g", "y", "Y"],
		"layers": [
			["vvvvvv", "vvvvvv"],
			[".wwww.", ".wwww."],
			["..ww..", "..ww.."],
			["..ww..", "..ww.."],
			[".gyyg.", ".gyyg."],
			[".gyYg.", ".gyYg."],
			["..gg..", "..gg.."],
		],
	},
	"icon_amp_off": {
		# Jammed Amplifier: the same pylon, the orb dull grey, a red band across it.
		"palette": {"v": "#a69e8c", "w": "#cfc7b5", "d": "#6b6f7a", "D": "#8a8e99", "r": "#e0523f"},
		"layers": [
			["vvvvvv", "vvvvvv"],
			[".wwww.", ".wwww."],
			["..ww..", "..ww.."],
			["..ww..", "..ww.."],
			[".dDDd.", ".dDDd."],
			["rrrrrr", "rrrrrr"],
			["..dd..", "..dd.."],
		],
	},
	"icon_mortar": {
		# Cannon (buff): a squat iron mortar pointing up, with a lit fuse.
		"palette": {"b": "#4a4f5c", "B": "#7a8191", "k": "#3b3540", "w": "#8a5a33", "f": "#ffd45e", "o": "#ff8a2a"},
		"glow": ["f", "o"],
		"layers": [
			["wwwwwww", "wwwwwww"],
			[".kbbbk.", ".kbbbk."],
			[".bBBBb.", ".bBBBb."],
			[".bBBBb.", ".bBBBb."],
			["bbbbbbb", "bbbbbbb"],
			["bk...kb", "bk...kb"],
			["b.....b", "b.....b"],
			["...o...", "...f..."],
		],
	},
	"icon_pot": {
		# Field Kitchen (buff): an iron stew pot over a little fire, steam rising.
		"palette": {"k": "#3b3540", "n": "#4a4f5c", "N": "#7a8191", "g": "#6fcf5a", "o": "#ff8a2a", "f": "#ffd45e", "s": "#ffffff", "w": "#8a5a33"},
		"glow": ["o", "f", "s"],
		"layers": [
			["w.ooo.w", "w.ooo.w"],
			["w.ofo.w", "w.ofo.w"],
			[".nnnnn.", ".nnnnn."],
			["nNNNNNn", "nNNNNNn"],
			["nNNNNNn", "nNNNNNn"],
			["nggggon", "nggggon"],
			[".s...s.", "..s.s.."],
			["...s...", ".s...s."],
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
	"tower_battery": {
		# Battery corner: gun ports with barrels toward the courtyard (+x and +z), cannonballs on top.
		"palette": {"w": "#cfc7b5", "x": "#bab19e", "v": "#a69e8c", "k": "#3f3a46", "c": "#e2dccd", "r": "#e0523f", "b": "#4a4f5c", "B": "#7a8191", "n": "#2d3038", "N": "#6c707c"},
		"mix": {"w": ["x", 0.2]},
		"layers": [
			["vvvvvv..", "vvvvvv..", "vvvvvv..", "vvvvvv..", "vvvvvv..", "vvvvvv..", "........", "........"],
			{"n": 2, "rows": ["wwwwww..", "wwwwww..", "wwwwww..", "wwwwww..", "wwwwww..", "wwwwww..", "........", "........"]},
			["rrrrrr..", "rrrrrr..", "rrrrrr..", "rrrrrr..", "rrrrrr..", "rrrrrr..", "........", "........"],
			["wwwwww..", "wwwwww..", "wwwwwkbn", "wwwwwkbn", "wwwwww..", "wwkkww..", "..bb....", "..nn...."],
			["wwwwww..", "wwwwww..", "wwwwwkBn", "wwwwwkBn", "wwwwww..", "wwkkww..", "..BB....", "..nn...."],
			["wwwwww..", "wwwwww..", "wwwwww..", "wwwwww..", "wwwwww..", "wwwwww..", "........", "........"],
			["cccccc..", "cccccc..", "cccccc..", "cccccc..", "cccccc..", "cccccc..", "........", "........"],
			["w.w.w...", ".....w..", "w.nnn...", "..nnnw..", "w.nnn...", ".w.w.w..", "........", "........"],
			["........", "........", "...n....", "..nnn...", "...n....", "........", "........", "........"],
			["........", "........", "........", "...N....", "........", "........", "........", "........"],
		],
	},
	"tower_banner": {
		# Banner corner: a long cloth with a gold cross hangs from a crossbar (Start's flag flies sideways).
		"palette": {"w": "#cfc7b5", "x": "#bab19e", "v": "#a69e8c", "c": "#e2dccd", "p": "#6b4a2b", "m": "#b5369c", "G": "#f3c13a", "g": "#fff1b8"},
		"mix": {"w": ["x", 0.2]},
		"layers": [
			["vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv"],
			{"n": 4, "rows": ["wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww"]},
			["cccccc", "cccccc", "cccccc", "cccccc", "cccccc", "cccccc"],
			["w.w.w.", ".....w", "w.p...", ".....w", "w.....", ".w.w.w"],
			["......", "......", "..p...", "......", "......", "......"],
			["......", "......", "..p...", "m...m.", "......", "......"],
			["......", "......", "..p...", "mm.mm.", "......", "......"],
			["......", "......", "..p...", "mmmmm.", "......", "......"],
			["......", "......", "..p...", "mmGmm.", "......", "......"],
			["......", "......", "..p...", "mGGGm.", "......", "......"],
			["......", "......", "..p...", "mmGmm.", "......", "......"],
			["......", "......", "..p...", "mmmmm.", "......", "......"],
			["......", "......", "..p...", "GGGGG.", "......", "......"],
			["......", "......", "ppppp.", "......", "......", "......"],
			["......", "......", "..g...", "......", "......", "......"],
		],
	},
	"tower_wizard": {
		# Wizard corner: a slim tower with lit windows, a pointed violet roof and a glowing orb.
		"palette": {"w": "#cfc7b5", "x": "#bab19e", "v": "#a69e8c", "c": "#e2dccd", "p": "#6a54d8", "P": "#5341b5", "s": "#f3c13a", "G": "#9ff0ff", "g": "#e9fdff"},
		"glow": ["G", "g"],
		"mix": {"w": ["x", 0.2], "p": ["P", 0.25]},
		"layers": [
			["vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv"],
			{"n": 4, "rows": ["......", ".wwww.", ".wwww.", ".wwww.", ".wwww.", "......"]},
			{"n": 2, "rows": ["......", ".wwww.", ".wwwG.", ".wwww.", ".wwGw.", "......"]},
			{"n": 2, "rows": ["......", ".wwww.", ".wwww.", ".wwww.", ".wwww.", "......"]},
			["cccccc", "cccccc", "cccccc", "cccccc", "cccccc", "cccccc"],
			["pppppp", "pppppp", "ppppps", "pppppp", "pppppp", "ppsppp"],
			{"n": 2, "rows": ["......", ".pppp.", ".pppp.", ".pppp.", ".pppp.", "......"]},
			{"n": 2, "rows": ["......", "......", "..pp..", "..pp..", "......", "......"]},
			["......", "......", "..ss..", "..ss..", "......", "......"],
			["......", "..GG..", ".GggG.", ".GggG.", "..GG..", "......"],
			["......", "..GG..", ".GggG.", ".GggG.", "..GG..", "......"],
			["......", "......", "..GG..", "..GG..", "......", "......"],
		],
	},
	"tower_cauldron": {
		# Oil Cauldron corner: a black pot of glowing oil over a fire, spilling toward the courtyard.
		"palette": {"w": "#cfc7b5", "x": "#bab19e", "v": "#a69e8c", "c": "#e2dccd", "n": "#33303c", "N": "#565264", "o": "#ff9a2e", "y": "#ffd45e", "r": "#e0523f", "b": "#6b4a2b"},
		"glow": ["o", "y", "r"],
		"mix": {"w": ["x", 0.2]},
		"layers": [
			["vvvvvv..", "vvvvvv..", "vvvvvv..", "vvvvvv..", "vvvvvv..", "vvvvvv..", "........", "........"],
			{"n": 4, "rows": ["wwwwww..", "wwwwww..", "wwwwww..", "wwwwww..", "wwwwww..", "wwwwww..", "........", "........"]},
			["cccccc..", "cccccc..", "cccccc..", "cccccc..", "cccccc..", "cccccc..", "........", "........"],
			["b....b..", ".ryyr...", ".yooy...", ".yooy...", ".ryyr...", "b....b..", "........", "........"],
			[".nnnn...", "nnnnnn..", "nnnnnn..", "nnnnnn..", "nnnnnn..", ".nnnn...", "........", "........"],
			["nnnnnn..", "nnnnnn..", "nnnnnno.", "nnnnnn..", "nnnnnn..", "nnnnnn..", "..o.....", "........"],
			["nnnnnn..", "nnnnnn..", "nnnnnno.", "nnnnnno.", "nnnnnn..", "nnnnnn..", "..oo....", "........"],
			["NNNNNN..", "NooooN..", "Nooyoooo", "Noyooooo", "NooooN..", "NNooNN..", "..oo....", "..oo...."],
		],
	},
	"tower_roost": {
		# Dragon Roost corner: a red dragon with spread wings on a nest, looking over the courtyard (+z).
		"palette": {"w": "#cfc7b5", "x": "#bab19e", "v": "#a69e8c", "c": "#e2dccd", "t": "#c99a4a", "T": "#a97b34", "r": "#d8432f", "R": "#a92f22", "y": "#f6c65b", "h": "#fff1d0", "k": "#2b2430", "o": "#ff8a2a"},
		"glow": ["o"],
		"mix": {"w": ["x", 0.2], "t": ["T", 0.4]},
		"layers": [
			["vvvvvv..", "vvvvvv..", "vvvvvv..", "vvvvvv..", "vvvvvv..", "vvvvvv..", "........", "........"],
			{"n": 4, "rows": ["wwwwww..", "wwwwww..", "wwwwww..", "wwwwww..", "wwwwww..", "wwwwww..", "........", "........"]},
			["cccccc..", "cccccc..", "cccccc..", "cccccc..", "cccccc..", "cccccc..", "........", "........"],
			["tttttt..", "tttttt..", "tttttt..", "tttttt..", "tttttt..", "tttttt..", "........", "........"],
			["tRtttt..", "t.rr.t..", "t.rr.t..", "t.rr.t..", "t.yy.t..", "tttttt..", "........", "........"],
			["RR......", "..rr....", "..rr....", ".rrrr...", ".ryyr...", "........", "........", "........"],
			["........", "..rr....", "R.rr.R..", ".rrrr...", "..yy....", "........", "........", "........"],
			["........", "R....R..", "RR..RR..", "..rr....", "..rr....", "........", "........", "........"],
			["R....R..", "RR..RR..", ".R..R...", "..rr....", "..rr....", "..rr....", "..oo....", "........"],
			["RR..RR..", "R....R..", "........", "..rr....", ".krrk...", "..rr....", "..rr....", "........"],
			["R....R..", "........", "........", ".h..h...", "..rr....", "........", "........", "........"],
			["........", "........", ".h..h...", "........", "........", "........", "........", "........"],
		],
	},
	"tower_catapult": {
		# Catapult corner: a wooden frame with its arm drawn back and a boulder in the cup, aimed at the courtyard.
		"palette": {"w": "#cfc7b5", "x": "#bab19e", "v": "#a69e8c", "c": "#e2dccd", "b": "#8a5a33", "B": "#b5773c", "n": "#6c707c", "N": "#8b93a3", "r": "#e2b06a"},
		"mix": {"w": ["x", 0.2], "n": ["N", 0.3]},
		"layers": [
			["vvvvvv..", "vvvvvv..", "vvvvvv..", "vvvvvv..", "vvvvvv..", "vvvvvv..", "........", "........"],
			{"n": 3, "rows": ["wwwwww..", "wwwwww..", "wwwwww..", "wwwwww..", "wwwwww..", "wwwwww..", "........", "........"]},
			["cccccc..", "cccccc..", "cccccc..", "cccccc..", "cccccc..", "cccccc..", "........", "........"],
			["BB..BB..", "BB..BB..", "BB..BB..", "BB..BB..", "BB..BB..", "BBBBBB..", "........", "........"],
			["........", "........", "B....B..", "B....B..", "..rr....", "..rr....", "........", "........"],
			["........", "........", "B....B..", "B.rr.B..", "..rr....", "........", "........", "........"],
			["........", "........", "BbrrbB..", "B.rr.B..", "........", "........", "........", "........"],
			["........", "..rr....", "B.rr.B..", "B....B..", "........", "........", "........", "........"],
			["..rr....", "..rr....", "BbbbbB..", "........", "........", "........", "........", "........"],
			[".rrrr...", ".rrrr...", ".rrrr...", "........", "........", "........", "........", "........"],
			[".nnnn...", ".nnnn...", ".nnnn...", "........", "........", "........", "........", "........"],
			[".nnnn...", ".nnnn...", ".nnnn...", "........", "........", "........", "........", "........"],
			["..nn....", "..nn....", "........", "........", "........", "........", "........", "........"],
		],
	},
	"tower_frost": {
		# Frost corner: a pale tower hung with icicles, a tall glowing crystal of ice on top.
		"palette": {"w": "#cfc7b5", "x": "#bab19e", "v": "#a69e8c", "c": "#e2dccd", "i": "#bfe9f7", "I": "#8fd2ee", "G": "#6fd0f5", "g": "#e6fbff", "s": "#f7fcff"},
		"glow": ["G", "g"],
		"mix": {"w": ["x", 0.2], "i": ["I", 0.35]},
		"layers": [
			["vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv"],
			{"n": 2, "rows": ["wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww"]},
			["wwwwww", "wwwwww", "wwwwwi", "wwwwww", "wwwwwi", "wiwwiw"],
			["wwwwww", "wwwwwi", "wwwwwi", "wwwwwi", "wwwwwi", "wiiwii"],
			["iiiiii", "iiiiii", "iiiiii", "iiiiii", "iiiiii", "iiiiii"],
			["s.s.s.", ".....s", "s.GG..", "..GG.s", "s.....", ".s.s.s"],
			["......", "..Gg..", ".GggG.", ".gGGG.", "..GG..", "......"],
			["......", "..gG..", ".GggG.", ".gGGG.", "..Gg..", "......"],
			["......", "......", "..gGG.", ".GGG..", "..G...", "......"],
			["......", "......", "..gG..", "..GG..", "......", "......"],
			["......", "......", "..Gg..", "...G..", "......", "......"],
			["......", "......", "...G..", "......", "......", "......"],
		],
	},
	"tower_storm": {
		# Storm corner: a dark slate spire with copper rings and a crackling ball on its rod.
		"palette": {"w": "#5d6480", "x": "#4b516b", "v": "#a69e8c", "c": "#3d4259", "o": "#d98a45", "O": "#b86d2f", "y": "#ffe45e", "Y": "#fff7c2"},
		"glow": ["y", "Y"],
		"mix": {"w": ["x", 0.25]},
		"layers": [
			["vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv"],
			{"n": 3, "rows": ["wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww"]},
			["cccccc", "cccccc", "cccccc", "cccccc", "cccccc", "cccccc"],
			{"n": 2, "rows": ["......", ".wwww.", ".wwww.", ".wwww.", ".wwww.", "......"]},
			["......", ".oooo.", ".owwo.", ".owwo.", ".oooo.", "......"],
			{"n": 2, "rows": ["......", "......", "..ww..", "..ww..", "......", "......"]},
			["......", "..OO..", ".OooO.", ".OooO.", "..OO..", "......"],
			["......", "......", "..oo..", "..oo..", "......", "......"],
			["......", "..yy..", ".yYYy.", ".yYYy.", "..yy..", "......"],
			["y.....", "..yy..", ".yYYy.", ".yYYy.", "..yy..", ".....y"],
			[".y....", "......", "..yy..", "..yy..", "......", "....y."],
			["y.....", "......", "......", "......", "......", ".....y"],
		],
	},
	"tower_portal": {
		# Portal corner: a stone ring filled with swirling light, facing the camera.
		"palette": {"w": "#cfc7b5", "x": "#bab19e", "v": "#a69e8c", "c": "#e2dccd", "k": "#4a4560", "K": "#5f597a", "P": "#ff5fd2", "p": "#b14cf0", "g": "#ffd9f6"},
		"glow": ["P", "p", "g"],
		"mix": {"w": ["x", 0.2], "k": ["K", 0.35]},
		"layers": [
			["vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv", "vvvvvv"],
			{"n": 3, "rows": ["wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww"]},
			["cccccc", "cccccc", "cccccc", "cccccc", "cccccc", "cccccc"],
			["......", "......", ".kkkk.", ".kkkk.", "......", "......"],
			["......", "......", "kkPPkk", "kkpPkk", "......", "......"],
			["......", "......", "kPpPPk", "kPpPPk", "......", "......"],
			["......", "......", "kpgpPk", "kpgpPk", "......", "......"],
			["......", "......", "kPpgpk", "kPpgpk", "......", "......"],
			["......", "......", "kPPpPk", "kPPpPk", "......", "......"],
			["......", "......", "kkPpkk", "kkPpkk", "......", "......"],
			["......", "......", ".kkkk.", ".kkkk.", "......", "......"],
		],
	},
	"ice": {
		# Shards of ice round a frozen monster's feet; open in the middle.
		"palette": {"i": "#bfe9f7", "I": "#8fd2ee", "g": "#e6fbff"},
		"mix": {"i": ["I", 0.4]},
		"layers": [
			["..ii.ii.ii..", ".iiiiiiiiii.", "ii........ii", "ii........ii", ".i........i.", "ii........ii", "ii........ii", ".i........i.", ".iiiiiiiiii.", "..ii.iii.ii."],
			["..i...i..i..", ".ii..ii..ii.", "i.........i.", "ii........ii", "...........i", "i.........i.", "ii........ii", "............", ".ii..ii..ii.", "..i...i..i.."],
			["......i.....", ".ii..ii...i.", "............", "ii........i.", "............", "i..........i", ".i........i.", "............", "..i..ii..ii.", ".........i.."],
			["............", ".g....g.....", "............", ".g..........", "............", "...........g", ".g..........", "............", ".....g...g..", "............"],
		],
	},
	"icon_ballista": {
		# Ballista: a giant crossbow on a wooden stand, its bolt pointing +z.
		"palette": {"w": "#8a5a33", "W": "#b5773c", "d": "#5e3f22", "s": "#f4f1e8", "n": "#9aa1ad", "t": "#1f9e9e"},
		"layers": [
			[".......", ".d...d.", ".d...d.", ".ddddd.", ".d...d.", ".d...d.", ".d...d.", ".......", ".......", ".......", "......."],
			[".......", ".......", "..ddd..", "..ddd..", "..ddd..", "..ddd..", ".......", ".......", ".......", ".......", "......."],
			[".......", ".......", ".......", "..www..", "..www..", ".......", ".......", ".......", ".......", ".......", "......."],
			["...W...", "...W...", "..WWW..", "..WWW..", "..WWW..", "..WWW..", "..WWW..", "...W...", ".......", ".......", "......."],
			["...W...", "...W...", "...s...", "..s.s..", ".s...s.", "ts...st", "tt.W.tt", ".ttWtt.", "..tWt..", ".......", "......."],
			[".......", "..t.t..", "...d...", "...d...", "...d...", "...d...", "...d...", "...d...", "...d...", "..nnn..", "...n..."],
		],
	},
	# upgraded (+) buff spaces: the same piece with gold parts
	"icon_archer_up": {"like": "icon_archer", "palette": {"w": "#d99a1e", "W": "#f3c13a", "r": "#3fb35a"}},
	"mortar_siege_up": {"like": "mortar_siege", "palette": {"e": "#f3c13a", "c": "#d99a1e"}},
	"icon_pot_up": {"like": "icon_pot", "palette": {"N": "#f3c13a", "n": "#d99a1e"}},
	"icon_ballista_up": {"like": "icon_ballista", "palette": {"W": "#f3c13a", "d": "#d99a1e", "n": "#fff1a8"}},
}

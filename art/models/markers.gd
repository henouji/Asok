extends RefCounted
## Markers on spaces: lock, event banner.
## Voxel models: palette of named colours, then layers from the bottom up. Each layer is a
## grid of characters: one string per row (z, back to front), one char per cube (x, left to
## right); "." = empty. {"n": k, "rows": [...]} repeats a layer k times. One unit = one cube.
## "mix": {"s": ["t", 0.2]} swaps some "s" cubes for "t" (seeded per space). "glow" keys are
## drawn unshaded. "tint" / "tint_light" / "tint_dark" take the colour given when building.

const MODELS := {
	"lock": {
		# Locked space: chains across the top and a padlock (sits at y 8).
		"palette": {"n": "#7d8391", "N": "#a3a9b5", "L": "#e5b42c", "l": "#b8860b", "k": "#3a2a10"},
		"layers": [
			["N......N", ".n....n.", "..N..N..", "...LL...", "...LL...", "..n..n..", ".N....N.", "n......n"],
			["........", "........", "........", "...LL...", "...kl...", "........", "........", "........"],
			["........", "........", "........", "...LL...", "...kL...", "........", "........", "........"],
			["........", "........", "........", "...NN...", "........", "........", "........", "........"],
		],
	},
	"event_banner": {
		# Event space: a banner on a pole with a '?' (faces +z, towards the camera).
		"palette": {"p": "#7a5233", "F": "#f3c13a", "D": "#3a2a10", "g": "#fff1b8"},
		"layers": [
			{"n": 4, "rows": ["........", "........", "........", "........", "........", "........", ".p......", "........"]},
			["........", "........", "........", "........", "........", "........", ".pFFFFF.", "........"],
			["........", "........", "........", "........", "........", "........", ".pFFDFF.", "........"],
			["........", "........", "........", "........", "........", "........", ".pFFFFF.", "........"],
			["........", "........", "........", "........", "........", "........", ".pFFDDF.", "........"],
			["........", "........", "........", "........", "........", "........", ".pFFFDF.", "........"],
			["........", "........", "........", "........", "........", "........", ".pFDDDF.", "........"],
			["........", "........", "........", "........", "........", "........", ".pFFFFF.", "........"],
			["........", "........", "........", "........", "........", "........", ".g......", "........"],
		],
	},
}

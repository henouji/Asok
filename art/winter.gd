class_name Winter
extends RefCounted
## Snow over the land around the walls, for the Frozen Keep: what is green turns to snow and the water freezes pale. Everything else
## keeps its colour. Used on the grids the island, its trees and its water are built from.

const SNOW := Color("#f3f8fd")
const SHADE := Color("#b9cfe2")
const FROST := Color("#dcecf6")
const SKY := [Color("#8fb4d6"), Color("#c3d9ea"), Color("#eef5fa")]   # top, middle, bottom

static func colour(c: Color) -> Color:
	if c.s > 0.25 and c.h > 0.19 and c.h < 0.45:   # grass and leaves
		return SHADE.lerp(SNOW, clampf((c.v - 0.45) / 0.3, 0.0, 1.0))
	if c.s > 0.05 and c.h > 0.5 and c.h < 0.66:   # water
		return c.lerp(FROST, 0.55)
	return c

## A copy of the grid under snow.
static func grid(g: Dictionary) -> Dictionary:
	var cells := {}
	for p in g["cells"]:
		cells[p] = colour(g["cells"][p])
	return {"cells": cells, "glow": g["glow"]}

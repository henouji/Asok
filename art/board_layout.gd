class_name BoardLayout
extends RefCounted
## Where every board entry sits in the 3D world. The ring is laid on a grid of 1 x 1 cells (one
## cell = one space = 8 x 8 cubes): Start at cell (0, 0), side 0 runs along +x, side 1 along +z,
## side 2 back along -x, side 3 back along -z. Seen by IsoCam the ring is a diamond with Start
## at the top point. A side shorter than the opposite one is padded with plain walkway cells, so
## the corners stay at the four points of the diamond.
##
## Every cell also has a quarter-turn q (Vox.rotated / node rotation) that turns the model's
## row 0 (the parapet side) to face out of the ring.

const TOP := 6 * Vox.UNIT          # walkway height (6 cubes)
const SIDE_Q := [0, 3, 2, 1]       # quarter turns per side (and per corner)

## {cells: [{cell, q, corner, side}] per board index, fillers: [{cell, q}], w, d, center}
static func make(board: Board) -> Dictionary:
	var corner_idx: Array = []
	for i in board.size():
		if board.entries[i]["corner"]:
			corner_idx.append(i)
	var counts: Array = []
	for s in 4:
		var a: int = corner_idx[s]
		var b: int = corner_idx[s + 1] if s < 3 else board.size()
		counts.append(b - a - 1)
	var w: int = maxi(maxi(counts[0], counts[2]), 1)
	var d: int = maxi(maxi(counts[1], counts[3]), 1)
	var corners := [Vector2i(0, 0), Vector2i(w + 1, 0), Vector2i(w + 1, d + 1), Vector2i(0, d + 1)]
	var cells: Array = []
	cells.resize(board.size())
	var fillers: Array = []
	for s in 4:
		cells[corner_idx[s]] = {"cell": corners[s], "q": SIDE_Q[s], "corner": true, "side": s}
		var slots := _side_slots(s, w, d)
		var n: int = counts[s]
		var used := {}
		for j in n:
			var k := int(floor((j + 0.5) * slots.size() / float(n)))
			used[k] = true
			cells[corner_idx[s] + 1 + j] = {"cell": slots[k], "q": SIDE_Q[s], "corner": false, "side": s}
		for k in slots.size():
			if not used.has(k):
				fillers.append({"cell": slots[k], "q": SIDE_Q[s], "side": s})
	return {"cells": cells, "fillers": fillers, "w": w, "d": d,
		"center": Vector3((w + 2) / 2.0, 0, (d + 2) / 2.0)}

static func _side_slots(s: int, w: int, d: int) -> Array:
	var out: Array = []
	match s:
		0:
			for x in range(1, w + 1): out.append(Vector2i(x, 0))
		1:
			for z in range(1, d + 1): out.append(Vector2i(w + 1, z))
		2:
			for x in range(w, 0, -1): out.append(Vector2i(x, d + 1))
		3:
			for z in range(d, 0, -1): out.append(Vector2i(0, z))
	return out

static func cell_center(cell: Vector2i) -> Vector3:
	return Vector3(cell.x + 0.5, 0, cell.y + 0.5)

## Toward the courtyard from a space on side s.
static func inward(side: int) -> Vector3:
	return [Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(1, 0, 0)][side]

const STAND_OUT := 0.16    # the knight stands on the outer half (by the parapet)
const ICON_IN := 0.2       # the icon sits on the inner half (a cannon pokes over the edge)

## Where the knight stands on entry i (corners: the inner part of the platform, off the tower;
## spaces: the outer half, so the icon on the inner half stays in view).
static func stand(lay: Dictionary, i: int) -> Vector3:
	var c: Dictionary = lay["cells"][i]
	var p := cell_center(c["cell"]) + Vector3(0, TOP, 0)
	if not c["corner"]:
		p -= inward(c["side"]) * STAND_OUT
	else:
		var inward: Vector3 = (lay["center"] - cell_center(c["cell"])) * Vector3(1, 0, 1)
		p += Vector3(signf(inward.x), 0, signf(inward.z)) * 0.17
	return p

## Rotation (radians about Y) of a quarter-turn count.
static func yaw(q: int) -> float:
	return q * PI / 2.0

## Points that bound the whole scene (for IsoCam.fit): the ring with its towers and flag.
static func bounds(lay: Dictionary) -> Array:
	var w: int = lay["w"]
	var d: int = lay["d"]
	var pts: Array = []
	for x in [-0.3, w + 2.3]:
		for z in [-0.3, d + 2.3]:
			pts.append(Vector3(x, 0, z))
			pts.append(Vector3(x, 1.2, z))
	pts.append(Vector3(-0.4, 3.3, -0.4))   # the gatehouse flag at the top point
	return pts

## The model parts of one board entry, in an 8 x 8 cell frame (the space's own rotation is applied
## later by the node / the painter). Returns {key, parts}.
static func entry_parts(board: Board, i: int, variant: int) -> Dictionary:
	var e: Dictionary = board.entries[i]
	if e["corner"]:
		var tw := "tower_stump"
		match e["type"]:
			"start": tw = "tower_start"
			"shrine": tw = "tower_shrine"
			"forge": tw = "tower_forge"
		return {"key": "corner|%s|%d" % [e["type"], variant], "parts": [
			{"m": "corner_base", "at": Vector3i(0, 0, 0), "variant": variant},
			{"m": "corner_parapet", "at": Vector3i(0, 6, 0), "variant": variant},
			{"m": tw, "at": Vector3i(-3, 6, -3), "variant": variant},
		]}
	if e["type"] == "P":
		return {"key": "plot|%d" % variant, "parts": [
			{"m": "plot", "at": Vector3i.ZERO, "variant": variant},
			{"m": "parapet_broken", "at": Vector3i(0, 6, 0), "variant": variant},
		]}
	var up: bool = board.up_at(i)
	var parts := [
		{"m": "walkway", "at": Vector3i.ZERO, "variant": variant},
		{"m": "parapet", "at": Vector3i(0, 6, 0), "variant": variant},
		{"m": "plate_up" if up else "plate", "at": Vector3i(0, 6, 0), "tint": space_colour(e["type"])},
	]
	var primed := board.primed(i)
	if primed:
		parts.append({"m": "primed", "at": Vector3i(0, 8 if up else 7, 0)})
	var sets := board.sets_at(i)
	if not sets.is_empty():
		parts.append({"m": "set_trim", "at": Vector3i(0, 7, 0), "tint": space_colour(sets[0])})
	return {"key": "space|%s|%s|%s|%s|%d" % [e["type"], up, primed, "".join(sets), variant], "parts": parts}

static func filler_parts(variant: int) -> Dictionary:
	return {"key": "filler|%d" % variant, "parts": [
		{"m": "filler", "at": Vector3i.ZERO, "variant": variant},
		{"m": "parapet", "at": Vector3i(0, 6, 0), "variant": variant},
	]}

## The icon model of entry i ("" for corners and plots). It is its own node on the inner half of
## the space: a cannon aimed at the enemy (Attack), else turned to face +z (the camera side).
static func icon_of(board: Board, i: int) -> String:
	var e: Dictionary = board.entries[i]
	if e["corner"] or not e["type"] in Board.FILLABLE:
		return ""
	match e["type"]:
		"R": return "icon_archer"
		"X": return "icon_amp_off" if board.jam.has(e["id"]) else "icon_amp"
		"K": return "mortar_siege"
		"H": return "icon_pot"
	return {"A": "cannon_siege", "D": "icon_shield", "C": "icon_crystal"}[e["type"]] + ("_up" if board.up_at(i) else "")

## Game colours of the space types (Attack red, Defend blue, Charge purple). They also differ in
## lightness: Defend is darkest, Charge lightest.
static func space_colour(t: String) -> Color:
	match t:
		"A": return Color("#e0523f")
		"D": return Color("#2f5fb8")
		"C": return Color("#b48ae8")
		"R": return Color("#3fb35a")
		"X": return Color("#f3c13a")
		"K": return Color("#ff8a2a")
		"H": return Color("#f27da5")
	return Color.WHITE

## Variant of the stone mix for an entry (4 looks, so meshes are shared).
static func variant_of(id: int) -> int:
	return 1 + posmod(id * 7 + 3, 4)

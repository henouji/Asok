class_name Vox
extends RefCounted
## Voxel model data (art/models/*.gd) turned into grids of coloured cubes.
## A grid is {"cells": {Vector3i: Color}, "glow": {Vector3i: true}}, in model units (one unit =
## one cube). The 3D view (VoxelMesh) and the CPU preview (VoxPaint) both read grids, so they
## always show the same models.

const UNIT := 0.125   # world size of one cube; a board space is 8 x 8 cubes = 1.0

const SOURCES := [
	preload("res://art/models/board.gd"),
	preload("res://art/models/hazards.gd"),
	preload("res://art/models/markers.gd"),
	preload("res://art/models/actors.gd"),
	preload("res://art/models/siege.gd"),
	preload("res://art/models/heroes.gd"),
	preload("res://art/models/frost.gd"),
]

static var _defs: Dictionary = {}
static var _grids: Dictionary = {}

static func defs() -> Dictionary:
	if _defs.is_empty():
		for src in SOURCES:
			_defs.merge(src.MODELS)
		for nm in _defs.keys():   # {"like": other, "palette": {...}}: that model with some colours changed
			var d: Dictionary = _defs[nm]
			if d.has("like"):
				var m: Dictionary = _defs[d["like"]].duplicate()
				m["palette"] = m["palette"].merged(d["palette"], true)
				_defs[nm] = m
	return _defs

static func has(name: String) -> bool:
	return defs().has(name)

## Footprint and height of a model, in cubes.
static func size_of(name: String) -> Vector3i:
	var d: Dictionary = defs()[name]
	var h := 0
	var rows: Array = []
	for L in d["layers"]:
		if L is Dictionary:
			h += int(L["n"])
			rows = L["rows"]
		else:
			h += 1
			rows = L as Array
	return Vector3i(String(rows[0]).length(), h, rows.size())

static func _colour(v: String, tint: Color) -> Color:
	match v:
		"tint": return tint
		"tint_light": return tint.lerp(Color.WHITE, 0.35)
		"tint_dark": return tint.darkened(0.35)
	return Color(v)

## The grid of one model. variant > 0 applies its "mix" (darker stones etc.), seeded by variant.
static func grid(name: String, tint: Color = Color.WHITE, variant: int = 0) -> Dictionary:
	var key := "%s|%s|%d" % [name, tint.to_html(), variant]
	if _grids.has(key):
		return _grids[key]
	var d: Dictionary = defs()[name]
	var pal: Dictionary = {}
	for k in d["palette"]:
		pal[k] = _colour(d["palette"][k], tint)
	var glow_keys: Array = d.get("glow", [])
	var mix: Dictionary = d.get("mix", {})
	var rng := RandomNumberGenerator.new()
	rng.seed = variant * 7919 + 17
	var cells := {}
	var glow := {}
	var y := 0
	for L in d["layers"]:
		var n := 1
		var rows: Array = []
		if L is Dictionary:
			n = int(L["n"])
			rows = L["rows"]
		else:
			rows = L
		for r in n:
			for z in rows.size():
				var row: String = rows[z]
				for x in row.length():
					var ch := row[x]
					if ch == ".":
						continue
					if variant > 0 and mix.has(ch) and rng.randf() < float(mix[ch][1]):
						ch = mix[ch][0]
					var p := Vector3i(x, y, z)
					cells[p] = pal[ch]
					if ch in glow_keys:
						glow[p] = true
			y += 1
	var g := {"cells": cells, "glow": glow}
	_grids[key] = g
	return g

## Rotate a grid a quarter turn q times about +Y (Godot's sense: q = 3 turns -z into +x), keeping
## it in the footprint [0, w) x [0, d).
static func rotated(g: Dictionary, q: int, w: int, d: int) -> Dictionary:
	q = posmod(q, 4)
	if q == 0:
		return g
	var cells := {}
	var glow := {}
	for p in g["cells"]:
		var n := _rot(p, q, w, d)
		cells[n] = g["cells"][p]
		if g["glow"].has(p):
			glow[n] = true
	return {"cells": cells, "glow": glow}

static func _rot(p: Vector3i, q: int, w: int, d: int) -> Vector3i:
	match q:
		1: return Vector3i(p.z, p.y, w - 1 - p.x)
		2: return Vector3i(w - 1 - p.x, p.y, d - 1 - p.z)
		3: return Vector3i(d - 1 - p.z, p.y, p.x)
	return p

## Several models in one grid. parts: [{m, at: Vector3i, tint?, variant?, rot?}]. Later parts
## overwrite earlier cubes where they overlap.
static func compose(parts: Array) -> Dictionary:
	var cells := {}
	var glow := {}
	for part in parts:
		var nm: String = part["m"]
		var g := grid(nm, part.get("tint", Color.WHITE), part.get("variant", 0))
		var sz := size_of(nm)
		if part.get("rot", 0) != 0:
			g = rotated(g, part["rot"], sz.x, sz.z)
		var at: Vector3i = part.get("at", Vector3i.ZERO)
		for p in g["cells"]:
			cells[p + at] = g["cells"][p]
			if g["glow"].has(p):
				glow[p + at] = true
	return {"cells": cells, "glow": glow}

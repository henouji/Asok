class_name Map3D
extends Node3D
## The map in 3D voxels: a long floating island with the path laid across it from the Entrance
## (left) to the boss (right). Spaces are stone slabs with a coloured top (Fight red, Elite gold, Rest green)
## and what waits there on top (a monster, a campfire, the Warden); links are stepping stones.
## Beside each monster stands the icon of the kind of space that Fight promises.
## Same camera, light and CPU preview as the fight board (Board3D). It only shows things: the map
## screen tells it what to show and draws the text over it at cam.project() of tile_top().

const DX := 2.6          # world units between rows, along the screen's right
const DZ := 1.9          # world units between lanes, towards the camera
const TILE := 10         # cubes across a space (1.25 world units)
const BOSS_TILE := 14
const TILE_H := 4        # cubes from the grass to the top of a slab
const FIT_RECT := Rect2(24, 80, 1232, 500)

const COL := {
	"entrance": Color("#f2b724"), "fight": Color("#e0523f"), "rest": Color("#3fb35a"), "boss": Color("#6a3bb0"), "elite": Color("#f2a31c"),
}
const BOSS_H := 14.0       # height of the boss on its space, in cubes
const WARDEN := Color("#5c6b8a")
const MONSTER_H := 9.0     # height of a monster on its space, in cubes, and of an Elite
const ELITE_H := 12.0
const MONSTER_DEPTH := 11.0   # a long one (the Shover) is drawn smaller, so that it fits

## The promised kind's icon: the board's own, and a gold star for "any buff space".
const KIND_ICON := {"A": "icon_cannon", "D": "icon_shield", "C": "icon_crystal"}

var cam := IsoCam.new()
var camera: Camera3D
var right := Vector3.RIGHT   # the screen's right, on the ground
var toward := Vector3.BACK   # towards the camera (screen down), on the ground
var map: MapBoard
var tiles: Dictionary = {}   # node id -> Node3D (slab + what stands on it)
var knight: Node3D
var hero := "knight"   # whose model marches (see Heroes); set it before the map is added
var winter := false   # the Frozen Keep: snow on the land
var hover := -1
var instant := false
var _ground: Node3D
var _path: Node3D
var _sig := ""
var _t := 0.0

func _ready() -> void:
	Daylight.light(self, 60.0)
	camera = Camera3D.new()
	camera.current = true
	add_child(camera)
	right = Vector3(cam.basis.x.x, 0, cam.basis.x.z).normalized()
	toward = Vector3(cam.basis.z.x, 0, cam.basis.z.z).normalized()
	_ground = Node3D.new()
	add_child(_ground)
	_path = Node3D.new()
	add_child(_path)
	knight = Node3D.new()
	var km := MeshInstance3D.new()
	var hm: String = Heroes.DATA[hero]["model"]
	var hs := Vox.size_of(hm)
	km.mesh = VoxelMesh.model(hm)
	_tag(km, Vox.grid(hm), Vector3(hs.x / 2.0, 0, hs.z / 2.0))
	knight.add_child(km)
	knight.scale = Vector3.ONE * 0.8
	add_child(knight)

func _tag(n: MeshInstance3D, g: Dictionary, origin: Vector3) -> void:
	n.set_meta("grid", g)
	n.set_meta("origin", origin)

func _mesh(key: String, g: Dictionary, origin: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = VoxelMesh.build(key, g, origin)
	_tag(m, g, origin)
	return m

# ---------------------------------------------------------------- layout

## Where a space sits on the grass (its centre, y = 0).
func spot(id: int) -> Vector3:
	var e: Dictionary = map.nodes[id]
	var w: int = map.rows[e["row"]].size()
	return right * (e["row"] * DX) + toward * ((e["col"] - (w - 1) / 2.0) * DZ)

func _half(id: int) -> float:
	return (BOSS_TILE if map.nodes[id]["type"] == "boss" else TILE) * Vox.UNIT / 2.0

## The middle of a space's top face.
func tile_top(id: int) -> Vector3:
	var y := TILE_H * Vox.UNIT
	if tiles.has(id):
		y += tiles[id].position.y
	return spot(id) + Vector3(0, y, 0)

## The space under a screen point, or -1.
func pick(s: Vector2) -> int:
	for id in tiles:
		var p := tile_top(id)
		var h := _half(id) + 0.08
		var quad := PackedVector2Array()
		for o in [Vector3(-h, 0, -h), Vector3(h, 0, -h), Vector3(h, 0, h), Vector3(-h, 0, h)]:
			quad.append(cam.project(p + o))
		if Geometry2D.is_point_in_polygon(s, quad):
			return id
	return -1

func knight_spot(id: int) -> Vector3:
	if map.nodes[id]["type"] == "entrance":
		return tile_top(id) + toward * 0.75 + right * 0.45   # in front of the tower, on the grass side
	return tile_top(id) + toward * 0.3 - right * 0.25

# ---------------------------------------------------------------- building

## Show the map as it is: targets = {id: die} lit, route = {Vector2i(a, b): true} links lit.
func show_map(m: MapBoard, targets: Dictionary, route: Dictionary) -> void:
	var first := map == null
	map = m
	if first:
		_build_island()
		var pts: Array = []
		for id in m.nodes.size():
			var h := _half(id)
			for o in [Vector3(-h, 0, -h), Vector3(h, 0, h), Vector3(-h, 0, h), Vector3(h, 0, -h)]:
				pts.append(spot(id) + o)
			pts.append(spot(id) + Vector3(0, 2.2 if m.nodes[id]["type"] in ["boss", "entrance"] else 1.4, 0))
		cam.fit(pts, FIT_RECT)
		cam.apply(camera)
	var sig := "%s|%s|%s|%d" % [str(m.path), str(targets.keys()), str(route.keys()), m.pos]
	if sig == _sig:
		return
	_sig = sig
	for n in _path.get_children():
		_path.remove_child(n)
		n.queue_free()
	tiles.clear()
	var here_row := m.row_of(m.pos)
	var walked := {}
	for k in range(1, m.trail.size()):
		walked[Vector2i(m.trail[k - 1], m.trail[k])] = true
	for i in m.nodes.size():
		for j in m.nodes[i]["next"]:
			var st := "path"
			if walked.has(Vector2i(i, j)):
				st = "walked"
			elif route.has(Vector2i(i, j)):
				st = "lit"
			elif m.row_of(i) < here_row:
				st = "behind"
			_stones(i, j, st)
	for id in m.nodes.size():
		var e: Dictionary = m.nodes[id]
		var gone: bool = e["row"] <= here_row and not m.path.has(id)
		var st := "gone" if gone else ("done" if e["cleared"] else ("lit" if targets.has(id) else "open"))
		_tile(id, st)
	knight.position = knight_spot(m.pos)

func _tile(id: int, st: String) -> void:
	var t: String = map.nodes[id]["type"]
	var n := Node3D.new()
	n.position = spot(id)
	_path.add_child(n)
	tiles[id] = n
	var size := BOSS_TILE if t == "boss" else TILE
	var look := "elite" if map.nodes[id]["elite"] else t
	var g := _slab_grid(size, COL[look], st)
	var o := Vector3(size / 2.0, 0, size / 2.0)
	n.add_child(_mesh("mslab|%s|%s" % [look, st], g, o))
	if st == "gone":
		return
	var top := TILE_H * Vox.UNIT
	var on: MeshInstance3D = null
	match t:
		"fight":
			if st == "done":
				on = _flag()
			else:
				on = _monster(map.nodes[id]["enemy"], ELITE_H if map.nodes[id]["elite"] else MONSTER_H)
				var ic := _kind_icon(map.nodes[id]["kind"])
				ic.position = Vector3(0, top, 0) + right * 0.36 + toward * 0.16
				n.add_child(ic)
		"rest":
			if st == "done":
				on = _flag()
			else:
				on = _mesh("mcampfire", _campfire_grid(), Vector3(3.5, 0, 3.5))
				on.scale = Vector3.ONE * 0.9
		"boss":
			if map.nodes[id]["enemy"] != Enemies.BOSSES["rampart"]:   # the practice game ends with a smaller one, the Frozen Keep with its own
				on = _monster(map.nodes[id]["enemy"], BOSS_H)
				on.position = Vector3(0, top, 0)
				n.add_child(on)
				return
			var boss := Board3D.enemy_model(Enemies.BOSSES["rampart"])
			var bs := Vox.size_of(boss)
			on = _mesh("mwarden", Vox.grid(boss, WARDEN), Vector3(bs.x / 2.0, 0, bs.z / 2.0))
			on.scale = Vector3.ONE * BOSS_H / bs.y
		"entrance":
			on = _mesh("mtower", Vox.grid("tower_stump"), Vector3(3, 0, 3))
			on.scale = Vector3.ONE * 1.1
	if on != null:
		on.position = Vector3(0, top, 0)
		if t == "fight" and st != "done":
			on.position -= right * 0.24   # room for the icon
		n.add_child(on)

func _monster(nm: String, h: float) -> MeshInstance3D:
	var key := Board3D.enemy_model(nm)
	var sz := Vox.size_of(key)
	var m := _mesh("mmonster|" + nm, Vox.grid(key, Board3D.ENEMY_COL[nm]), Vector3(sz.x / 2.0, 0, sz.z / 2.0))
	m.scale = Vector3.ONE * minf(h / sz.y, h / MONSTER_H * MONSTER_DEPTH / maxf(sz.x, sz.z))
	return m

func _kind_icon(kind: String) -> MeshInstance3D:
	var m: MeshInstance3D
	if KIND_ICON.has(kind):
		var sz := Vox.size_of(KIND_ICON[kind])
		m = _mesh("mkind|" + kind, Vox.grid(KIND_ICON[kind]), Vector3(sz.x / 2.0, 0, sz.z / 2.0))
	else:
		m = _mesh("mkind|star", _star_grid(), Vector3(4.5, 0, 4.5))
		m.rotation.y = atan2(-right.z, right.x)   # its top point away from the camera
	m.scale = Vector3.ONE * 0.75
	return m

func _flag() -> MeshInstance3D:
	var f := _mesh("mflag", _flag_grid(), Vector3(1, 0, 1))
	return f

## The stepping stones along the link a -> b, between the two slabs.
func _stones(a: int, b: int, st: String) -> void:
	var pa := spot(a)
	var pb := spot(b)
	var d := pb - pa
	var L := d.length()
	var from := _half(a) + 0.2
	var to := L - _half(b) - 0.2
	var n := maxi(1, int(round((to - from) / 0.42)) + 1)
	for k in n:
		var s := from + (to - from) * (k / float(maxi(n - 1, 1)) if n > 1 else 0.5)
		var p := pa + d * (s / L)
		var m := _mesh("mstone|%s|%d" % [st, k % 2], _stone_grid(st, k % 2), Vector3(1.5, 0, 1.5))
		m.position = p
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_path.add_child(m)

static func _slab_grid(size: int, col: Color, st: String) -> Dictionary:
	var cells := {}
	var glow := {}
	var top := col
	match st:
		"gone": top = Color("#c9c2b0")
		"done": top = col.lerp(Color("#d8d4cc"), 0.7)
		"lit": top = col.lerp(Color.WHITE, 0.2)
	var rim := Color("#fff1a8") if st == "lit" else Color("#b9b3a6")
	for x in size:
		for z in size:
			var edge := x == 0 or z == 0 or x == size - 1 or z == size - 1
			var corner := (x == 0 or x == size - 1) and (z == 0 or z == size - 1)
			if corner:
				continue   # rounded corners
			for y in TILE_H:
				var h := sin(x * 12.9898 + z * 78.233 + y * 3.1) * 43758.5453
				var nn := h - floorf(h)
				var c := Color("#a9a49a") if nn > 0.4 else Color("#8d877c")
				if y == TILE_H - 1:
					c = rim if edge else (top if nn > 0.25 else top.darkened(0.08))
					if edge and st == "lit":
						glow[Vector3i(x, y, z)] = true
				elif y == 0:
					c = Color("#7c766c")
				cells[Vector3i(x, y, z)] = c
	return {"cells": cells, "glow": glow}

static func _stone_grid(st: String, v: int) -> Dictionary:
	var c := Color("#e3cf94")
	match st:
		"walked": c = Color("#f2b724")
		"lit": c = Color("#fff1a8")
		"behind": c = Color("#c9c2b0")
	var cells := {}
	var glow := {}
	for x in 3:
		for z in 3:
			if (x != 1 and z != 1) and v == 1:
				continue   # every other stone is a rounder one
			cells[Vector3i(x, 0, z)] = c if (x + z) % 2 == 0 else c.darkened(0.07)
			if st == "lit":
				glow[Vector3i(x, 0, z)] = true
	return {"cells": cells, "glow": glow}

## A campfire: crossed logs and a flame.
static func _campfire_grid() -> Dictionary:
	var cells := {}
	var glow := {}
	for k in range(1, 6):
		cells[Vector3i(k, 0, 3)] = Color("#7a5233")
		cells[Vector3i(3, 0, k)] = Color("#5e3f22")
	for p in [Vector3i(3, 1, 3), Vector3i(2, 1, 3), Vector3i(4, 1, 3), Vector3i(3, 1, 2), Vector3i(3, 1, 4),
			Vector3i(3, 2, 3), Vector3i(2, 2, 3), Vector3i(3, 2, 4), Vector3i(3, 3, 3), Vector3i(3, 4, 3)]:
		cells[p] = Color("#ff8a2a") if p.y <= 2 else Color("#ffd84a")
		glow[p] = true
	cells[Vector3i(3, 2, 2)] = Color("#ffd84a")
	glow[Vector3i(3, 2, 2)] = true
	for p in [Vector3i(0, 0, 0), Vector3i(6, 0, 1), Vector3i(1, 0, 6), Vector3i(6, 0, 6)]:
		cells[p] = Color("#8d877c")   # ring stones
	return {"cells": cells, "glow": glow}

## A gold star, lying on the slab (the camera looks down on it): any buff space.
static func _star_grid() -> Dictionary:
	var cells := {}
	var shape := ["....#....", "....#....", "...###...", "#########", ".#######.", "..#####..", "..#####..", ".###.###.", ".#.....#."]
	for z in shape.size():
		for x in 9:
			if shape[z][x] == "#":
				for y in 2:
					cells[Vector3i(x, y, z)] = Color("#f2b724")
	return {"cells": cells, "glow": {}}

## A small gold pennant: the space is done.
static func _flag_grid() -> Dictionary:
	var cells := {}
	for y in 8:
		cells[Vector3i(1, y, 1)] = Color("#7a5233")
	for y in range(5, 8):
		for x in range(2, 2 + (8 - y)):
			cells[Vector3i(x, y, 1)] = Color("#f2b724")
	return {"cells": cells, "glow": {}}

## A long rounded island under the path, with trees and rocks along its edges and clouds below.
const ISLAND_CUBE := 0.5

## The land as this world shows it.
func _season(g: Dictionary) -> Dictionary:
	return Winter.grid(g) if winter else g

func _build_island() -> void:
	var k := ISLAND_CUBE / Vox.UNIT
	var last := map.rows.size() - 1
	var ctr := right * (last * DX / 2.0)
	var lh := last * DX / 2.0 + 2.4     # half length, along the path
	var wh := DZ + 2.2                  # half width, across it
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 + last
	var ph := rng.randf() * TAU
	var span := int(ceil((lh + 1.5) / ISLAND_CUBE))
	var top := 9
	var cells := {}
	for x in range(-span, span + 1):
		for z in range(-span, span + 1):
			var p := Vector3(x, 0, z) * ISLAND_CUBE
			var u := p.dot(right)
			var v := p.dot(toward)
			var a := u / lh
			var b := v / (wh + 0.45 * sin(u * 0.9 + ph) + 0.3 * sin(u * 2.3))
			var r := pow(pow(absf(a), 4.0) + pow(absf(b), 2.0), 0.25)
			if r > 1.0:
				continue
			var inner := (1.0 - r) * 6.0
			var depth := clampi(2 + int(inner * 0.9 + 0.8 * sin(x * 1.7 + z * 0.9)), 2, top)
			for y in range(top - depth, top + 1):
				var h := sin(x * 12.9898 + z * 78.233 + y * 3.1) * 43758.5453
				var n := h - floorf(h)
				var col: Color
				if y == top:
					col = Color("#8fcd63") if n > 0.35 else Color("#82c257")
					if inner < 0.5:
						col = Color("#79b852")
				elif y == top - 1:
					col = Color("#6fae4a") if inner < 0.6 else Color("#9a6b3f")
				elif y >= top - 3:
					col = Color("#9a6b3f") if n > 0.4 else Color("#8a5d35")
				else:
					col = Color("#8d877c") if n > 0.5 else (Color("#7c766c") if n > 0.15 else Color("#6e695f"))
				cells[Vector3i(x + span, y, z + span)] = col
	var g := _season({"cells": cells, "glow": {}})
	var origin := Vector3(span + 0.5, top + 1, span + 0.5)
	var isl := _mesh("mapisland|%d|%s" % [last, winter], g, origin)
	isl.set_meta("under", true)
	isl.scale = Vector3.ONE * k
	isl.position = ctr + Vector3(0, -0.04, 0)
	isl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground.add_child(isl)
	# trees and rocks along the edges, clear of the path
	var placed: Array = []
	var tries := 0
	while placed.size() < 18 and tries < 600:
		tries += 1
		var u := rng.randf_range(-lh + 0.8, lh - 0.8)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var v := side * rng.randf_range(DZ + 1.5, wh - 0.2)
		var pos := ctr + right * u + toward * v
		var a2 := (u) / lh
		var b2 := v / (wh + 0.45 * sin((pos.dot(right)) * 0.9 + ph))
		if pow(absf(a2), 4.0) + pow(absf(b2), 2.0) > 0.8:
			continue   # too near the edge
		var free := true
		for q in placed:
			if q.distance_to(pos) < 1.0:
				free = false
		if not free:
			continue
		placed.append(pos)
		var tree := placed.size() % 3 != 0
		var mg := _season(Board3D._tree_grid(placed.size() % 3) if tree else Board3D._rock_grid(placed.size()))
		var m := _mesh("%s%d|%s" % ["tree" if tree else "rock", placed.size() % 3, winter], mg, Vector3(3.5, 0, 3.5))
		m.scale = Vector3.ONE * (rng.randf_range(1.1, 1.4) if tree else 1.2)
		m.position = pos + Vector3(0, -0.04, 0)
		m.rotation.y = round(rng.randf() * 4.0) * PI / 2.0
		_ground.add_child(m)
	var spots: Array = []
	for i in 130:
		var u := rng.randf_range(-lh + 0.6, lh - 0.6)
		var v := (1.0 if i % 2 == 0 else -1.0) * rng.randf_range(0.0, wh - 0.5)
		if pow(absf(u) / lh, 4.0) + pow(absf(v) / wh, 2.0) < 0.75 and not _on_path(ctr + right * u + toward * v):
			spots.append(ctr + right * u + toward * v)
	if not winter:
		_ground.add_child(Board3D.meadow(spots, "map%d|%d" % [last, map.nodes.size()]))
	for i in 6:
		var cg := Board3D._cloud_grid(i)
		var cl := _mesh("cloud%d" % i, cg, Vector3(5, 0, 4))
		cl.set_meta("under", true)
		cl.scale = Vector3.ONE * 3.0
		var u := lerpf(-lh, lh, (i + 0.5) / 6.0) + rng.randf_range(-1.0, 1.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		cl.position = ctr + right * u + toward * side * (wh + rng.randf_range(1.5, 3.0)) + Vector3(0, rng.randf_range(-4.0, -2.0), 0)
		cl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ground.add_child(cl)

## Is p on a space, or on the stones between two?
func _on_path(p: Vector3) -> bool:
	for id in map.nodes.size():
		if spot(id).distance_to(p) < _half(id) * 1.5 + 0.2:
			return true
		for j in map.nodes[id]["next"]:
			if Geometry3D.get_closest_point_to_segment(p, spot(id), spot(j)).distance_to(p) < 0.45:
				return true
	return false

# ---------------------------------------------------------------- motion

func _process(dt: float) -> void:
	_t += dt
	for id in tiles:
		var goal := 0.08 if id == hover else 0.0
		tiles[id].position.y = lerpf(tiles[id].position.y, goal, minf(1.0, dt * 14.0))

## The knight hops along the spaces in ids, one stomp each, then done() runs.
func march(ids: Array, done: Callable) -> void:
	if instant or ids.is_empty():
		if not ids.is_empty():
			knight.position = knight_spot(ids[-1])
		done.call()
		return
	var tw := create_tween()
	for id in ids:
		var to := knight_spot(id)
		var mid := (knight.position + to) / 2.0 + Vector3(0, 0.35, 0)
		tw.tween_property(knight, "position", mid, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(knight, "position", to, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(Sfx.play.bind("step"))
		tw.tween_interval(0.05)
	tw.tween_interval(0.2)
	tw.tween_callback(done)

# ---------------------------------------------------------------- CPU preview (shots)

func paint(img: Image) -> void:
	var items: Array = []
	_collect(self, items)
	var under: Array = []
	var rest: Array = []
	for it in items:
		(under if it.get("under", false) else rest).append(it)
	VoxPaint.paint(img, cam, under)
	VoxPaint.paint(img, cam, rest)

func _collect(n: Node, items: Array) -> void:
	for ch in n.get_children():
		if ch is Node3D and not ch.visible:
			continue
		if ch is MeshInstance3D and ch.has_meta("grid") and not ch.is_queued_for_deletion():
			items.append({"grid": ch.get_meta("grid"), "xform": ch.global_transform, "origin": ch.get_meta("origin"),
				"under": ch.get_meta("under", false)})
		_collect(ch, items)

class_name Diorama
extends Node3D
## A small floating island with a scene on it, for the screens between and after the fights: a camp at dusk (Rest) and
## the player on a podium with the Warden flat on its back (Victory). Same models, light and camera as the board.

const ISLAND_CUBE := 0.5
const TOP := 5          # cubes of ground under the grass

var kind := "camp"      # or "podium"
var hero := "knight"    # who sits or stands there (see Heroes)
var winter := false   # the Frozen Keep: snow on the land
var boss_name: String = Enemies.BOSSES["rampart"]   # who lies beaten beside the podium
var fit_rect := Rect2(240, 120, 800, 420)
var radius := 4.2       # of the island
var cam := IsoCam.new()
var player: Node3D
var _fire: OmniLight3D
var _flame: Node3D
var _sparks: Array = []
var _t := 0.0

func _ready() -> void:
	Daylight.light(self, 80.0, kind == "camp")
	var camera := Camera3D.new()
	camera.current = true
	add_child(camera)
	_island()
	if kind == "camp":
		_camp()
	else:
		_podium()
	var r := radius * 0.95
	var pts: Array = [Vector3(0, 3.4, 0)]
	for k in 12:
		pts.append(Vector3(cos(TAU * k / 12.0), 0, sin(TAU * k / 12.0)) * r)
	cam.fit(pts, fit_rect)
	cam.apply(camera)

func _process(dt: float) -> void:
	_t += dt
	if kind == "podium":   # small jumps for joy
		var hop := absf(sin(_t * 4.0)) if fmod(_t, 3.2) < 1.57 else 0.0
		player.position.y = PODIUM_H + 0.32 * hop
		return
	player.scale.y = player.scale.x * (1.0 + 0.025 * sin(_t * 2.2))
	var flick := 0.5 + 0.3 * sin(_t * 9.0) + 0.2 * sin(_t * 23.0 + 1.0)
	_fire.light_energy = 1.1 + 0.35 * flick
	_flame.scale = Vector3(1.7, 1.6 + 0.3 * flick, 1.7)
	for k in _sparks.size():
		var u := fmod(_t * 0.45 + k / float(_sparks.size()), 1.0)
		_sparks[k].position = Vector3(0.3 * sin(k * 2.4 + u * 4.0), 0.7 + 2.4 * u, 0.3 * cos(k * 1.7 + u * 3.0))
		_sparks[k].scale = Vector3.ONE * 0.6 * (1.0 - u)

func _put(key: String, g: Dictionary, origin: Vector3, at: Vector3, yaw: float = 0.0, size: float = 1.0) -> MeshInstance3D:
	if winter and (key.begins_with("dioisland") or key.begins_with("tree")):
		g = Winter.grid(g)
		key += "|snow"
	var m := MeshInstance3D.new()
	m.mesh = VoxelMesh.build(key, g, origin)
	m.position = at
	m.rotation.y = deg_to_rad(yaw)
	m.scale = Vector3.ONE * size
	add_child(m)
	return m

func _model(nm: String, at: Vector3, yaw: float = 0.0, size: float = 1.0, tint: Color = Color.WHITE) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = VoxelMesh.model(nm, tint)
	m.position = at
	m.rotation.y = deg_to_rad(yaw)
	m.scale = Vector3.ONE * size
	add_child(m)
	return m

func _island() -> void:
	var span := int(ceil(radius / ISLAND_CUBE)) + 1
	var cells := {}
	for x in range(-span, span + 1):
		for z in range(-span, span + 1):
			var a := atan2(z, x)
			var inner := radius / ISLAND_CUBE + 0.5 * sin(3.0 * a + 1.0) + 0.4 * sin(5.0 * a) - Vector2(x, z).length()
			if inner < 0.0:
				continue
			for y in range(maxi(0, TOP - 1 - int(inner * 0.8 + 0.8 * sin(x * 1.7 + z * 0.9))), TOP + 1):
				var n := Board3D._hash(x, z, y)
				var col := Color("#8fcd63") if n > 0.35 else Color("#82c257")
				if y < TOP:
					col = Color("#9a6b3f") if n > 0.4 else Color("#8a5d35")
				if y < TOP - 2:
					col = Color("#8d877c") if n > 0.4 else Color("#7c766c")
				cells[Vector3i(x + span, y, z + span)] = col
	_put("dioisland|%.1f" % radius, {"cells": cells, "glow": {}}, Vector3(span + 0.5, TOP + 1, span + 0.5), Vector3.ZERO, 0.0, ISLAND_CUBE / Vox.UNIT)
	var spots: Array = []
	for i in 34:
		var p := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (radius - 0.5) * sqrt((i + 6) / 40.0)
		if p.length() > 1.7:
			spots.append(p)
	if winter:
		return
	var tufts := Board3D.meadow(spots, "dio%.1f" % radius)
	tufts.position.y = 0.0
	add_child(tufts)

## Trees and rocks at the back of the island. Each: [angle in degrees, distance, "tree" or "rock", which one].
func _wood(list: Array) -> void:
	for e in list:
		var a := deg_to_rad(e[0])
		var g := Board3D._tree_grid(e[3]) if e[2] == "tree" else Board3D._rock_grid(e[3])
		_put("%s%d" % [e[2], e[3]], g, Vector3(3.5, 0, 3.5), Vector3(cos(a), 0, sin(a)) * e[1], 90.0 * e[3], 1.45 if e[2] == "tree" else 1.0)

# The camera looks from +x +z, so the back of the island is at -x -z (225 degrees round).

func _camp() -> void:
	_wood([[180, 3.5, "tree", 1], [212, 3.3, "tree", 2], [250, 3.4, "tree", 0], [285, 3.4, "tree", 2], [150, 3.4, "rock", 1], [318, 3.2, "rock", 0]])
	_put("tent", _tent_grid(), Vector3(8, 0, 6), Vector3(-2.0, 0, 0.1), 90.0, 1.25)
	_flame = _put("mcampfire", Map3D._campfire_grid(), Vector3(3.5, 0, 3.5), Vector3.ZERO, 0.0, 1.7)
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # the light sits in it
	_put("log", _log_grid(), Vector3(5, 0, 1.5), Vector3(0.45, 0, -2.2), 0.0, 1.3)
	player = _model(Heroes.DATA[hero]["model"], Vector3(0.45, 0, -1.6), -15.0, 1.35)
	_fire = OmniLight3D.new()
	_fire.light_color = Color("#ff9a45")
	_fire.omni_range = 5.5
	_fire.position = Vector3(0, 1.1, 0)
	add_child(_fire)
	for k in 7:
		var s := _put("spark", {"cells": {Vector3i.ZERO: Color("#ffc04d")}, "glow": {Vector3i.ZERO: true}}, Vector3(0.5, 0.5, 0.5), Vector3.ZERO)
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sparks.append(s)

const PODIUM_H := 0.75

func _podium() -> void:
	_wood([[172, 3.6, "tree", 1], [200, 3.5, "tree", 0], [255, 3.6, "tree", 2], [278, 3.5, "tree", 1], [140, 3.4, "rock", 0]])
	_put("podium", _podium_grid(), Vector3(9, 0, 9), Vector3.ZERO)
	for k in 2:   # a banner on each side
		var at := Vector3(-1.9, 0, 1.0) if k == 0 else Vector3(1.0, 0, -1.9)
		_put("vbanner", _banner_grid(), Vector3(2.5, 0, 0.5), at, 45.0, 1.5)
	player = _model(Heroes.DATA[hero]["model"], Vector3(0, PODIUM_H, 0), 45.0, 1.5)
	var w := Board3D.enemy_model(boss_name)
	var boss := _model(w, Vector3(2.5, 0.75, 0.9), 0.0, 0.8, Board3D.ENEMY_COL[boss_name])
	boss.basis = (Basis(Vector3.UP, deg_to_rad(130.0)) * Basis(Vector3.RIGHT, -PI / 2.0)).scaled(Vector3.ONE * 0.7)

## A ridge tent, open at the front (+z).
static func _tent_grid() -> Dictionary:
	var cells := {}
	for z in 12:
		for y in 9:
			var half := 8 - y
			for x in range(8 - half, 8 + half):
				var skin := x == 8 - half or x == 7 + half or y == 8
				if not skin and z > 0:
					continue
				cells[Vector3i(x, y, z)] = Color("#fff3da") if (z / 2) % 2 == 0 else Color("#e0523f")
				if not skin:
					cells[Vector3i(x, y, z)] = Color("#8a3b30")
	for y in 10:
		cells[Vector3i(8, y, 11)] = Color("#7a5233")
	return {"cells": cells, "glow": {}}

static func _log_grid() -> Dictionary:
	var cells := {}
	for x in 10:
		for y in 3:
			for z in 3:
				if y == 2 and z != 1:
					continue
				cells[Vector3i(x, y, z)] = Color("#d9a56b") if x in [0, 9] else (Color("#7a5233") if (x + z) % 3 > 0 else Color("#6a4529"))
	return {"cells": cells, "glow": {}}

## Three round steps, the top one gold.
static func _podium_grid() -> Dictionary:
	var cells := {}
	for y in 6:
		var r := [9.0, 9.0, 7.2, 7.2, 5.2, 5.2][y] as float
		for x in 18:
			for z in 18:
				if Vector2(x - 8.5, z - 8.5).length() < r:
					var c := Color("#e2dccd") if Board3D._hash(x, z, y) > 0.25 else Color("#cfc8b6")
					cells[Vector3i(x, y, z)] = c if y != 5 else (Color("#f2b724") if Vector2(x - 8.5, z - 8.5).length() > 3.9 else Color("#f7d264"))
	return {"cells": cells, "glow": {}}

## A tall blue and gold banner on a pole.
static func _banner_grid() -> Dictionary:
	var cells := {}
	for y in 16:
		cells[Vector3i(2, y, 0)] = Color("#7a5233")
	for x in 5:
		for y in range(5 + int(x in [0, 4]) * -1 + int(x == 2), 15):
			cells[Vector3i(x, y, 1)] = Color("#f2b724") if x in [0, 4] or y == 14 or (x == 2 and y in [9, 10, 11]) else Color("#2f63b8")
	cells[Vector3i(2, 16, 0)] = Color("#f2b724")
	return {"cells": cells, "glow": {}}

class_name Board3D
extends Node3D
## The fight board in 3D: the rampart ring, its towers, hazards, the knight, the enemy in the
## courtyard, the dice. Daylight: one warm sun with soft shadows, a light sky and an ambient fill.
## It only shows things; the fight screen tells it what to show (sync from the Combat state, or
## one animation per event during playback). Text over the 3D view is drawn by the HUD, at
## cam.project() of the points given here.

const ENEMY_COL := {
	"Slime": Color("#4fb85f"), "Brute": Color("#d0742f"), "Hexer": Color("#8a55d4"),
	"Shover": Color("#d29a1e"), "Warden": Color("#5c6b8a"),
	"Ice Spider": Color("#3f6fb5"), "Frost Wolf": Color("#6f8bb0"), "Snowman": Color("#5fb4d8"), "Mammoth": Color("#a06238"),
	"Frost Dragon": Color("#3a8fc9"),
}
const DIE_SCALE := 0.62
const ENEMY_SCALE := 0.85
const ENEMY_DEPTH := 17.0   # a monster longer than this (the Shover) is drawn smaller: the dice need the room
const ICON_SCALE := 0.9
const GUN_SCALE := 0.7
## Guns turn about a point under the carriage, so the barrel (not the carriage) reaches out over
## the courtyard. muzzle = the middle of the bore's front face, in cubes from the model's corner.
const GUNS := {
	"cannon_siege": {"pivot": Vector3(3.5, 0, 5.5), "muzzle": Vector3(3.5, 5.5, 13)},
	"cannon_siege_up": {"pivot": Vector3(3.5, 0, 5.5), "muzzle": Vector3(3.5, 6.5, 13)},
	"mortar_siege": {"pivot": Vector3(3.5, 0, 4.5)},
	"mortar_siege_up": {"pivot": Vector3(3.5, 0, 4.5)},
	"icon_ballista_up": {"pivot": Vector3(3.5, 0, 4.5), "muzzle": Vector3(3.5, 5.5, 11)},
	"icon_ballista": {"pivot": Vector3(3.5, 0, 4.5), "muzzle": Vector3(3.5, 5.5, 11)},
}
## Where the ring goes on the 1280 x 720 screen: the full width, from under the log strip (the
## hero plate is above it) down to the top of the Roll button at the bottom middle.
const FIT_RECT := Rect2(16, 156, 1248, 462)
const ZOOM := 0.55        # closest zoom, as a share of the whole-ring view
const FOCUS_PAD := 0.9    # world units kept around the knight and each focus point
const PULL := 0.2         # how far the view leans from the knight toward the courtyard
const SHOW_SHARE := 0.9   # at least this share of the board's spaces stays on screen

var cam := IsoCam.new()
var _cam_goal := IsoCam.new()   # the overview: the whole ring
var _bounds: Array = []
var cam_overview := false       # show the whole ring (placing rewards, picking a forge upgrade)
var cam_focus: Array = []       # world points to keep in view besides the knight (dice targets)
var fit_rect := FIT_RECT        # the open part of the screen now (narrower while reward cards show)
## The player's own camera moves, on top of the automatic view: pan (world units, along the view
## plane) and zoom (a factor on the view size). reset_view() clears them.
var user_pan := Vector3.ZERO
## The camera turns round the board to follow the knight: it stands behind and outside the knight,
## so the knight walks up the screen with the courtyard ahead, and the ring stays a diamond (the
## turn is always IsoCam.yaw_deg plus quarter turns). cam_yaw eases to cam_yaw_goal.
var auto_turn := true
const TURN_RATE := 3.0
var cam_yaw := IsoCam.yaw_deg
var cam_yaw_goal := IsoCam.yaw_deg
var user_zoom := 1.0
const USER_ZOOM_MIN := 0.5
const USER_ZOOM_MAX := 1.6
var camera: Camera3D
var lay: Dictionary = {}
var board: Board
var _sig := ""
var ring: Node3D
var deco: Node3D            # hazards and locks (kept when the ring is rebuilt)
var spaces: Array = []      # MeshInstance3D per board index
var icons: Dictionary = {}  # board index -> icon node (cannon, shield, crystal)
var _fillers: Array = []
var hover := -1
var hz: Dictionary = {}     # entry id -> {node, kind, level}
var locks: Dictionary = {}  # entry id -> node
var banner: Node3D
var banner_id := -1
var ice: Node3D = null
var knight: Node3D
var knight_mesh: MeshInstance3D
var knight_i := 0
var hero := "knight"         # whose model walks the wall (see Heroes); set it before the board is added
var winter := false       # the Frozen Keep: snow on the land. Set it before the first sync
var kegs := {}               # the witch's: entry id -> node
var enemy: Node3D
var enemy_mesh: MeshInstance3D
var enemy_name := ""
var _enemy_size := Vector3i.ZERO   # of its model, in cubes
var _enemy_scale := ENEMY_SCALE
var enemy_alive := true
var dice: Array = []        # 2 pivots
var dice_values: Array = []
var frames: Node3D          # target frames (dice targets, places)
var intent_frame: MeshInstance3D
var intent_id := -1
var flag: Node3D
var _bits: Array = []       # flying cubes: [node, vel, life, max]
var _shake := 0.0
var _t := 0.0
var _flag_boost := 0.0
var _ground: Node3D
var _glints: Array = []
var here: MeshInstance3D    # the arrow over the player's figure
var show_here := true
var _face_target := Vector3.ZERO
var _knight_face_enemy := true
var reduce_shake := false
var instant := false        # shots / smoke test: no tweens on sync

static var _bit_mesh: BoxMesh = null
static var _bit_mats: Dictionary = {}
static var _frame_mats: Dictionary = {}

func _ready() -> void:
	Daylight.light(self, 40.0)
	camera = Camera3D.new()
	camera.current = true
	add_child(camera)
	_ground = Node3D.new()
	add_child(_ground)
	ring = Node3D.new()
	add_child(ring)
	deco = Node3D.new()
	add_child(deco)
	frames = Node3D.new()
	add_child(frames)
	knight = Node3D.new()
	knight_mesh = MeshInstance3D.new()
	var hm: String = Heroes.DATA[hero]["model"]
	var hs := Vox.size_of(hm)
	knight_mesh.mesh = VoxelMesh.model(hm)
	_tag(knight_mesh, Vox.grid(hm), Vector3(hs.x / 2.0, 0, hs.z / 2.0))
	knight.add_child(knight_mesh)
	add_child(knight)
	here = MeshInstance3D.new()
	here.mesh = VoxelMesh.build("here", _arrow_grid(), Vector3(0.5, 0, 0.5))
	here.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(here)
	enemy = Node3D.new()
	enemy_mesh = MeshInstance3D.new()
	enemy.add_child(enemy_mesh)
	enemy.scale = Vector3.ONE * _enemy_scale
	add_child(enemy)
	for k in 2:
		var piv := Node3D.new()
		var m := MeshInstance3D.new()
		m.mesh = VoxelMesh.model("die")
		m.position = Vector3(0, -3.5 * Vox.UNIT, 0)
		_tag(m, Vox.grid("die"), Vector3(3.5, 0, 3.5))
		piv.add_child(m)
		piv.scale = Vector3.ONE * DIE_SCALE
		piv.visible = false
		add_child(piv)
		dice.append(piv)
	banner = Node3D.new()
	var bm := MeshInstance3D.new()
	bm.mesh = VoxelMesh.model("event_banner")
	_tag(bm, Vox.grid("event_banner"), Vector3(4, 0, 4))
	banner.add_child(bm)
	banner.visible = false
	add_child(banner)
	intent_frame = _frame_node(Color.WHITE)
	intent_frame.visible = false
	add_child(intent_frame)

## Keep the voxel grid on a mesh node, so the CPU preview can paint the same thing.
func _tag(n: MeshInstance3D, g: Dictionary, origin: Vector3) -> void:
	n.set_meta("grid", g)
	n.set_meta("origin", origin)

# ---------------------------------------------------------------- board

## Everything about the ring that the models show: when it changes they are built again.
func board_sig(b: Board) -> String:
	var sig := str(b.size())
	for i in b.size():
		var e: Dictionary = b.entries[i]
		sig += "|%d%s%s%s%s%s%s" % [e["id"], e["type"], b.up_at(i), b.primed(i), b.jam.has(e["id"]), "".join(b.sets_at(i)), b.is_icy(i)]
	return sig

func set_board(b: Board, animate: bool = false) -> void:
	board = b
	var sig := board_sig(b)
	if sig == _sig:
		return
	var first := _sig == ""
	_sig = sig
	lay = BoardLayout.make(b)
	for n in ring.get_children():
		n.queue_free()
	spaces.clear()
	icons.clear()
	_fillers.clear()
	for i in b.size():
		var c: Dictionary = lay["cells"][i]
		var p := BoardLayout.entry_parts(b, i, BoardLayout.variant_of(b.entries[i]["id"]))
		var sn := _cell_node(p, c["pos"], c["q"])
		spaces.append(sn)
		var icon := BoardLayout.icon_of(b, i)
		if icon != "":
			var im := MeshInstance3D.new()
			var gun: bool = GUNS.has(icon)
			var isz := Vox.size_of(icon)
			var io: Vector3 = GUNS[icon]["pivot"] if gun else Vector3(isz.x / 2.0, 0, isz.z / 2.0)
			im.mesh = VoxelMesh.build("icon|" + icon, Vox.grid(icon), io)
			_tag(im, Vox.grid(icon), io)
			var inw := BoardLayout.inward(c["side"])
			var world_yaw := 0.0   # faces +z (the camera side at the base turn); _process keeps it facing the camera
			if b.entries[i]["type"] == "A":   # a cannon aims at the enemy
				var d: Vector3 = (lay["center"] - c["pos"]) * Vector3(1, 0, 1)
				world_yaw = atan2(d.x, d.z)
			im.position = Basis(Vector3.UP, -sn.rotation.y) * (inw * BoardLayout.ICON_IN) \
				+ Vector3(0, BoardLayout.TOP + Vox.UNIT * (2 if b.up_at(i) else 1), 0)
			im.rotation.y = world_yaw - sn.rotation.y
			im.scale = Vector3.ONE * (GUN_SCALE if gun else ICON_SCALE)
			im.set_meta("model", icon)
			im.set_meta("yaw", world_yaw)
			im.set_meta("home", im.position)
			sn.add_child(im)
			icons[i] = im
	for f in lay["fillers"]:
		var p := BoardLayout.filler_parts(1 + posmod(f["cell"].x * 3 + f["cell"].y, 4))
		_fillers.append(_cell_node(p, f["pos"], f["q"]))
	for k in lay["piers"].size():
		var pr: Dictionary = lay["piers"][k]
		var v: int = 1 + k % 4
		var g := BoardLayout.pier_grid(v)
		var o := Vector3(BoardLayout.GAP_CUBES / 2.0, 0, 4)
		var pn := MeshInstance3D.new()
		pn.mesh = VoxelMesh.build("pier|%d" % v, g, o)
		_tag(pn, g, o)
		pn.position = pr["pos"]
		pn.rotation.y = BoardLayout.yaw(pr["q"])
		ring.add_child(pn)
	# the gatehouse flag
	flag = Node3D.new()
	var fm := MeshInstance3D.new()
	fm.mesh = VoxelMesh.model("flag_big")
	fm.position = Vector3(3 * Vox.UNIT, 0, 0)
	_tag(fm, Vox.grid("flag_big"), Vector3(3, 0, 0.5))
	flag.add_child(fm)
	var start_at: Vector3 = lay["cells"][0]["pos"]
	# the pole is the tower's cube (1, 12..22, 1), the tower sits at (-3, 6, -3) in the cell
	# (cell centre = cube 4, 4): pole centre at -5.5 cubes; the flag hangs off its +x face
	flag.position = start_at + Vector3(-5.0, 22.0, -5.5) * Vox.UNIT
	ring.add_child(flag)
	_build_ground()
	_bounds = BoardLayout.bounds(lay)
	_set_yaw(cam_yaw)
	if first or not animate:
		cam.copy_from(view_goal())
	enemy.position = lay["center"]
	for id in hz.keys():
		_place_on(hz[id]["node"], id, _hazard_height(id, hz[id]["kind"]))
	for id in locks.keys():
		_place_on(locks[id], id, 8)
	if banner_id >= 0:
		_place_banner(banner_id)

func _cell_node(p: Dictionary, at: Vector3, q: int) -> MeshInstance3D:
	var g := Vox.compose(p["parts"])
	var n := MeshInstance3D.new()
	n.mesh = VoxelMesh.build(p["key"], g, Vector3(4, 0, 4))
	_tag(n, g, Vector3(4, 0, 4))
	n.position = at
	n.rotation.y = BoardLayout.yaw(q)
	ring.add_child(n)
	return n

## The land as this world shows it.
func _season(g: Dictionary) -> Dictionary:
	return Winter.grid(g) if winter else g

func _build_ground() -> void:
	for n in _ground.get_children():
		n.queue_free()
	var w: float = lay["w"] + 2
	var d: float = lay["d"] + 2
	_build_island(w, d)
	_build_court(w, d)

## The courtyard floor, flat: sand, darker along the foot of the walls, and a round paved yard in the middle, where the
## monster stands.
const COURT_CUBE := 0.25

func _build_court(w: float, d: float) -> void:
	var nx := roundi((w - 2.0) / COURT_CUBE)
	var nz := roundi((d - 2.0) / COURT_CUBE)
	var mid := Vector2(nx, nz) / 2.0
	var yard := minf(mid.x, mid.y) * 0.62
	var cells := {}
	for x in nx:
		for z in nz:
			var at := Vector2(x + 0.5, z + 0.5) - mid
			var far := at.length()
			var wall := mini(mini(x, nx - 1 - x), mini(z, nz - 1 - z))
			var n := _hash(x, z, 5)
			var col := Color("#ecdcb0") if n > 0.3 else Color("#e6d4a4")
			if n > 0.985:
				col = Color("#b9ad92")   # a pebble trodden in
			if far < yard + 0.4 * sin(5.0 * at.angle()):
				var ring := int(far / 2.0)
				var stone := int(floorf((at.angle() / TAU + 0.5) * (4 + 6 * ring) + 0.5 * (ring % 2)))
				col = Color("#d3c6a6").lerp(Color("#c3b592"), _hash(ring, stone, 6))
				if n > 0.93:
					col = Color("#e6d4a4")   # sand blown over the stones
			elif wall == 0:
				col = Color("#c9b98f") if n > 0.4 else (Color("#b3a580") if n > 0.12 else Color("#86a85a"))
			elif wall == 1 and n > 0.6:
				col = Color("#dac99c")
			cells[Vector3i(x, 0, z)] = col
	var g := {"cells": cells, "glow": {}}
	var origin := Vector3(0, 1, 0)
	var m := MeshInstance3D.new()
	m.mesh = VoxelMesh.build("court|%d|%d" % [nx, nz], g, origin)
	_tag(m, g, origin)
	m.set_meta("under", true)
	m.scale = Vector3.ONE * (COURT_CUBE / Vox.UNIT)
	m.position = Vector3(1, 0, 1)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.name = "court"
	_ground.add_child(m)

## The keep stands on a rounded voxel island floating in the sky: big grass cubes on top with a
## wobbly edge, dirt and then stone below, tapering to a point. Trees and rocks stand on the grass
## well outside the moat (the camera turns, so they keep clear of the walls on every side), and a
## few clouds drift around and below it. All of it is seeded by the board's size, so it is the
## same every time for the same board.
const ISLAND_CUBE := 0.5    # world size of one island cube (4 model cubes)

func _build_island(w: float, d: float) -> void:
	var k := ISLAND_CUBE / Vox.UNIT
	var ctr := Vector3(w / 2.0, 0, d / 2.0)
	var reach := sqrt(2.0) * (maxf(w, d) / 2.0 + 1.35) + 1.8   # past the moat's corners
	var rc := reach / ISLAND_CUBE
	var rng := RandomNumberGenerator.new()
	rng.seed = int(w * 131 + d * 7)
	var ph := rng.randf() * TAU
	var cells := {}
	var span := int(ceil(rc + 2))
	var top := 9
	for x in range(-span, span + 1):
		for z in range(-span, span + 1):
			var dist := Vector2(x, z).length()
			var a := atan2(z, x)
			var edge := rc + 0.9 * sin(3.0 * a + ph) + 0.6 * sin(5.0 * a + 2.0 * ph) + 0.35 * sin(9.0 * a)
			if dist > edge:
				continue
			var inner := edge - dist
			var depth := 2 + int(inner * 0.75 + 0.8 * sin(x * 1.7 + z * 0.9))
			depth = clampi(depth, 2, top)
			for y in range(top - depth, top + 1):
				var col: Color
				var h := sin(x * 12.9898 + z * 78.233 + y * 3.1) * 43758.5453
				var n := h - floorf(h)   # 0..1, fixed per cube
				if y == top:
					col = Color("#8fcd63") if n > 0.35 else Color("#82c257")
					if inner < 1.0:
						col = Color("#79b852")
				elif y == top - 1:
					col = Color("#6fae4a") if inner < 1.2 else Color("#9a6b3f")
				elif y >= top - 3:
					col = Color("#9a6b3f") if n > 0.4 else Color("#8a5d35")
				else:
					col = Color("#8d877c") if n > 0.5 else (Color("#7c766c") if n > 0.15 else Color("#6e695f"))
				cells[Vector3i(x + span, y, z + span)] = col
	var g := _season({"cells": cells, "glow": {}})
	var origin := Vector3(span + 0.5, top + 1, span + 0.5)
	var isl := MeshInstance3D.new()
	isl.mesh = VoxelMesh.build("island|%d|%d|%s" % [int(w * 10), int(d * 10), winter], g, origin)
	_tag(isl, g, origin)
	isl.set_meta("under", true)
	isl.scale = Vector3.ONE * k
	isl.position = ctr + Vector3(0, -0.04, 0)
	isl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	isl.name = "island"
	_ground.add_child(isl)
	var wet := _build_water(w, d, ctr, cells, span, top, ph)
	# trees and rocks on the grass between the moat and the edge, away from the camera side
	var placed: Array = []
	var tries := 0
	while placed.size() < 14 and tries < 400:
		tries += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.0, reach - 0.7)
		var off := Vector3(cos(a), 0, sin(a)) * r
		var pos := ctr + off
		if absf(pos.x - ctr.x) < w / 2.0 + 2.6 and absf(pos.z - ctr.z) < d / 2.0 + 2.6:
			continue   # inside the moat, or so close to it that a tree could hide the walls
		if _near_water(wet, pos, 0.75):
			continue   # on the stream or its banks
		var free := true
		for q in placed:
			if q.distance_to(pos) < 1.1:
				free = false
		if not free:
			continue
		placed.append(pos)
		var tree := placed.size() % 3 != 0
		var key := ("tree%d" if tree else "rock%d") % (placed.size() % 3)
		var mg := _season(_tree_grid(placed.size() % 3) if tree else _rock_grid(placed.size()))
		var mo := Vector3(3.5, 0, 3.5)
		var m := MeshInstance3D.new()
		m.mesh = VoxelMesh.build("%s|%s" % [key, winter], mg, mo)
		_tag(m, mg, mo)
		m.scale = Vector3.ONE * (rng.randf_range(1.2, 1.5) if tree else 1.3)
		m.position = pos + Vector3(0, -0.04, 0)
		m.rotation.y = round(rng.randf() * 4.0) * PI / 2.0
		_ground.add_child(m)
	var spots: Array = []
	for i in 150:
		var a := rng.randf() * TAU
		var pos := ctr + Vector3(cos(a), 0, sin(a)) * (reach - 0.6) * sqrt(rng.randf())
		var clear := absf(pos.x - ctr.x) > w / 2.0 + 0.6 or absf(pos.z - ctr.z) > d / 2.0 + 0.6
		if clear and not _near_water(wet, pos, 0.3):
			spots.append(pos)
	if not winter:
		_ground.add_child(meadow(spots, "%d|%d" % [int(w * 10), int(d * 10)]))
	_build_glints(wet)
	# clouds around and below the island
	for i in 5:
		var a := ph + TAU * i / 5.0 + rng.randf_range(-0.3, 0.3)
		var cg := _cloud_grid(i)
		var co := Vector3(5, 0, 4)
		var cl := MeshInstance3D.new()
		cl.mesh = VoxelMesh.build("cloud%d" % i, cg, co)
		_tag(cl, cg, co)
		cl.set_meta("under", true)
		cl.set_meta("cloud", true)
		cl.scale = Vector3.ONE * 3.0
		cl.position = ctr + Vector3(cos(a), 0, sin(a)) * (reach + rng.randf_range(1.5, 4.0)) + Vector3(0, rng.randf_range(-4.0, -2.0), 0)
		cl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ground.add_child(cl)

## The moat and its stream, as one voxel mesh of small cubes (WATER_CUBE) laid over the grass.
## The moat follows the walls with rounded corners and wobbly banks: a thin, uneven strip of sand
## and pebbles at the foot of the walls, water that is pale in the shallows and deeper blue in the
## middle (with a few lily pads and glints), then a broken rim of sand, pebbles and reeds on the
## grass side. A stream leaves the moat on the +x side, meanders to the island's edge and falls off
## it as a waterfall. Returns the wet cells ({Vector2i: true}, WATER_CUBE grid from WATER_O) so
## trees keep off them.
const WATER_CUBE := 0.25
const WATER_O := Vector2(-3.0, -3.0)   # world x, z of grid cell (0, 0), relative to the ring's corner

func _build_water(w: float, d: float, ctr: Vector3, isl: Dictionary, span: int, top: int, ph: float) -> Dictionary:
	var cs := WATER_CUBE
	var nx := int(ceil((w - 2.0 * WATER_O.x) / cs))
	var nz := int(ceil((d - 2.0 * WATER_O.y) / cs))
	var on_island := func(px: float, pz: float) -> bool:
		var ix := roundi((px - ctr.x) / ISLAND_CUBE)
		var iz := roundi((pz - ctr.z) / ISLAND_CUBE)
		return isl.has(Vector3i(ix + span, top, iz + span))
	var cells := {}   # Vector3i -> Color
	var wet := {}
	# the stream: leaves the moat at the middle of the +x side, meanders off toward +x
	var sz0 := d * 0.55
	var stream_c := func(px: float) -> float:
		var t := px - w
		return sz0 + 0.45 * sin(1.3 * t + ph) * minf(t * 0.6, 1.0)
	var stream_hw := func(px: float) -> float:
		return 0.34 + 0.07 * sin(2.7 * (px - w) + 1.3 * ph)
	var ends := {}   # grid row gz -> the stream's last water cell gx in it (for the waterfall)
	var far := nx + int(ceil(10.0 / cs))   # the stream runs on past the grid until the island ends
	for gx in range(0, far):
		for gz in range(0, nz):
			var px := WATER_O.x + (gx + 0.5) * cs
			var pz := WATER_O.y + (gz + 0.5) * cs
			if not on_island.call(px, pz):
				continue
			var dx := maxf(maxf(-px, px - w), 0.0)
			var dz := maxf(maxf(-pz, pz - d), 0.0)
			var dd := Vector2(dx, dz).length()   # distance out from the walls (round at the corners)
			if dd <= 0.0:
				continue   # under the walls / the courtyard
			var a := atan2(pz - ctr.z, px - ctr.x)
			var bank := 0.22 + 0.1 * sin(5.0 * a + ph) + 0.07 * sin(11.0 * a + 2.0 * ph)
			var outer := 1.3 + 0.3 * sin(3.0 * a + 2.0 * ph) + 0.18 * sin(7.0 * a + ph) + 0.08 * sin(13.0 * a)
			var rim := 0.25 if sin(9.0 * a + ph) + 0.6 * sin(17.0 * a) > -0.4 else 0.0
			var n := _hash(gx, gz, 1)
			var n2 := _hash(gx, gz, 2)
			var kind := ""      # "bank", "water", "shore"
			var shore_d := 0.0  # water: distance to the nearest bank
			if dd < bank:
				kind = "bank"
			elif dd < outer:
				kind = "water"
				shore_d = minf(dd - bank, outer - dd)
			elif dd < outer + rim:
				kind = "shore"
			# the stream
			if px > w:
				var off := absf(pz - stream_c.call(px))
				var hw: float = stream_hw.call(px)
				if off < hw and kind != "bank":
					if kind != "water" or shore_d < hw - off:
						kind = "water"
						shore_d = hw - off
					if px > w + 0.5:
						ends[gz] = maxi(ends.get(gz, -1), gx)
				elif off < hw + 0.22 and kind == "" and n2 > 0.25:
					kind = "shore"
			if kind == "":
				continue
			var p := Vector3i(gx, 0, gz)
			wet[Vector2i(gx, gz)] = true
			match kind:
				"bank":
					cells[p] = Color("#cdbf98") if n > 0.45 else (Color("#bdb08b") if n > 0.15 else Color("#a29b8c"))
				"shore":
					if n > 0.8:
						cells[p] = Color("#9b958a")   # a pebble
					elif n > 0.35:
						cells[p] = Color("#d6c79c")
					else:
						cells[p] = Color("#6fae4a")   # damp grass
					if n2 > 0.9:   # a tuft of reeds
						cells[Vector3i(gx, 1, gz)] = Color("#5fa843") if n2 > 0.95 else Color("#4f9a3a")
				"water":
					# depth bands, their edges softened by a slow ripple (not per-cube noise)
					var dep := shore_d + 0.07 * sin(px * 3.1 + pz * 1.7 + ph) + 0.05 * sin(pz * 4.3 - px * 2.2)
					var c: Color
					if dep < 0.16:
						c = Color("#8fd8f2")
					elif dep < 0.38:
						c = Color("#6cc2ec")
					elif dep < 0.58:
						c = Color("#52aee3")
					else:
						c = Color("#3f9bd8")
					if shore_d > 0.3 and n2 > 0.975:
						c = Color("#5aa03c") if n > 0.2 else Color("#f3a4c6")   # a lily pad (sometimes in flower)
					elif shore_d > 0.25 and n2 < 0.015:
						c = Color("#d4f2ff")   # a glint
					cells[p] = c
	# the waterfall: where a stream row runs off the island, water pours down its side
	for gz in ends:
		var gx: int = ends[gz] + 1
		if on_island.call(WATER_O.x + (gx + 0.5) * cs, WATER_O.y + (gz + 0.5) * cs):
			continue   # the row stops at the stream's side, not at the edge
		var drop := 14 + int(6.0 * _hash(gx, gz, 3))
		for k in drop:
			var y := -k
			var n := _hash(gx * 3 + k, gz, 4)
			if k > drop - 4 and n < 0.45:
				continue   # the fall breaks up into spray at the bottom
			var foam := n > (0.75 - 0.03 * k)
			cells[Vector3i(gx, y, gz)] = Color("#eef9ff") if foam else (Color("#7fcdef") if n > 0.3 else Color("#68bfe9"))
			wet[Vector2i(gx, gz)] = true
	var g := _season({"cells": cells, "glow": {}})
	var origin := Vector3(0, 1, 0)
	var m := MeshInstance3D.new()
	m.mesh = VoxelMesh.build("water|%d|%d|%s" % [int(w * 10), int(d * 10), winter], g, origin)
	_tag(m, g, origin)
	m.set_meta("under", true)
	m.scale = Vector3.ONE * (cs / Vox.UNIT)
	m.position = Vector3(WATER_O.x, -0.005, WATER_O.y)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.name = "water"
	_ground.add_child(m)
	return wet

## Tufts of grass and small flowers at the given points of the lawn, as one mesh.
const PETALS := ["#fff8ea", "#f7d54a", "#f08bb0", "#fff8ea", "#b48ae8"]

static func meadow(spots: Array, key: String) -> MeshInstance3D:
	var cells := {}
	for i in spots.size():
		var p := Vector3i((spots[i] / Vox.UNIT).round())
		if i % 3 == 0:   # a flower, a pair of them now and then
			for k in 1 + int(i % 9 == 0):
				var q := p + Vector3i(2 * k, 0, k)
				cells[q] = Color("#4f9a3a")
				cells[q + Vector3i(0, 1, 0)] = Color(PETALS[(i / 3) % PETALS.size()])
		else:
			for o in [Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 1)]:
				cells[p + o] = Color("#5fa843") if o.y == 0 else Color("#78c054")
	var g := {"cells": cells, "glow": {}}
	var m := MeshInstance3D.new()
	m.mesh = VoxelMesh.build("meadow|" + key, g, Vector3.ZERO)
	m.set_meta("grid", g)
	m.set_meta("origin", Vector3.ZERO)
	m.position.y = -0.04
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

## Glints that come and go on the water, each at its own pace.
func _build_glints(wet: Dictionary) -> void:
	_glints.clear()
	var at := wet.keys().filter(func(p): return [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].all(
		func(o): return wet.has(p + o)) and _hash(p.x, p.y, 7) > 0.95)
	for p in at:
		var n := MeshInstance3D.new()
		n.mesh = VoxelMesh.build("glint", {"cells": {Vector3i.ZERO: Color("#e6f8ff")}, "glow": {Vector3i.ZERO: true}}, Vector3(0.5, 0.5, 0.5))
		n.position = Vector3(WATER_O.x + (p.x + 0.5) * WATER_CUBE, 0.0, WATER_O.y + (p.y + 0.5) * WATER_CUBE)
		n.scale = Vector3.ZERO
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ground.add_child(n)
		_glints.append(n)

## Is a wet cell within r of world point pos?
static func _near_water(wet: Dictionary, pos: Vector3, r: float) -> bool:
	var gx := int(floor((pos.x - WATER_O.x) / WATER_CUBE))
	var gz := int(floor((pos.z - WATER_O.y) / WATER_CUBE))
	var k := int(ceil(r / WATER_CUBE))
	for x in range(gx - k, gx + k + 1):
		for z in range(gz - k, gz + k + 1):
			if wet.has(Vector2i(x, z)):
				return true
	return false

## A fixed 0..1 value per grid cell (and salt).
static func _hash(x: int, z: int, salt: int) -> float:
	var h := sin(x * 12.9898 + z * 78.233 + salt * 37.719) * 43758.5453
	return h - floorf(h)

## A round-topped tree, 7 x 7 cubes: a trunk and a blobby crown (three shapes).
static func _tree_grid(v: int) -> Dictionary:
	var cells := {}
	var trunk := 3 + v
	for y in trunk:
		cells[Vector3i(3, y, 3)] = Color("#7a5233")
	cells[Vector3i(2, 0, 3)] = Color("#5e3f22")
	cells[Vector3i(3, 0, 4)] = Color("#5e3f22")
	var cy := trunk + 2.0
	var rr := 2.6 + 0.3 * v
	for x in 7:
		for z in 7:
			for y in range(trunk, trunk + 6):
				var p := Vector3(x - 3, (y - cy) * 1.15, z - 3)
				if p.length() <= rr:
					var lit := p.y > 0.6 or (p.x + p.z) > 2.0
					cells[Vector3i(x, y, z)] = Color("#67b84a") if lit else (Color("#4f9a3a") if p.y > -1.2 else Color("#3f7f2f"))
	return {"cells": cells, "glow": {}}

## A grey boulder.
static func _rock_grid(v: int) -> Dictionary:
	var cells := {}
	for x in 7:
		for z in 7:
			for y in 4:
				var p := Vector3(x - 3, y * 1.4, z - 3 + 0.5 * (v % 2))
				if p.length() <= 2.9:
					cells[Vector3i(x, y, z)] = Color("#a9a49a") if y >= 2 else Color("#8d877c")
	return {"cells": cells, "glow": {}}

## A flat, puffy cloud.
static func _cloud_grid(v: int) -> Dictionary:
	var cells := {}
	var puffs := [Vector3(3, 0, 4), Vector3(6, 0.5, 4), Vector3(4.5, 1, 3)]
	for x in 10:
		for z in 8:
			for y in 3:
				for c0 in puffs:
					var p: Vector3 = Vector3(x, y * 1.6, z) - c0 - Vector3(0.5 * (v % 3), 0, 0)
					if Vector3(p.x, p.y, p.z * 1.3).length() <= 2.8 - 0.2 * (v % 2):
						cells[Vector3i(x, y, z)] = Color("#ffffff") if y >= 1 else Color("#e6f1f8")
	return {"cells": cells, "glow": {}}

# ---------------------------------------------------------------- points for the HUD

func space_top(i: int) -> Vector3:
	var c: Dictionary = lay["cells"][i]
	var y := BoardLayout.TOP
	if i < spaces.size():
		y += spaces[i].position.y
	return c["pos"] + Vector3(0, y, 0)

## The projected top face of entry i, with half the gap on each side (for clicking).
func space_quad(i: int) -> PackedVector2Array:
	var p := space_top(i)
	var out := PackedVector2Array()
	for o in [Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(0.5, 0, 0.5), Vector3(-0.5, 0, 0.5)]:
		out.append(cam.project(p + o * (1.0 + BoardLayout.GAP)))
	return out

## Entry index under a screen point (nearest to the camera first), or -1.
func pick_space(s: Vector2) -> int:
	if lay.is_empty():
		return -1
	var best := -1
	var bd := -INF
	for i in spaces.size():
		if Geometry2D.is_point_in_polygon(s, space_quad(i)):
			var d := cam.depth(space_top(i))
			if d > bd:
				bd = d
				best = i
	return best

func die_screen(k: int) -> Vector2:
	return cam.project(dice[k].position)

func pick_die(s: Vector2) -> int:
	for k in dice.size():
		if dice[k].visible and k < dice_values.size() and s.distance_to(die_screen(k)) < 0.55 * cam.scale() * DIE_SCALE:
			return k
	return -1

func knight_head() -> Vector3:
	return knight.position + Vector3(0, _hero_top() * Vox.UNIT, 0)

## Just over the player's head, in cubes.
func _hero_top() -> float:
	return 13.0 if hero == "knight" else Vox.size_of(Heroes.DATA[hero]["model"]).y + 1.0

func enemy_head() -> Vector3:
	return enemy.position + Vector3(0, (_enemy_size.y + 0.5) * Vox.UNIT * _enemy_scale, 0)

func enemy_mid() -> Vector3:
	return enemy.position + Vector3(0, _enemy_size.y * 0.45 * Vox.UNIT * _enemy_scale, 0)

func hazard_top(id: int) -> Vector3:
	var i := board.index_of(id)
	return space_top(i) + Vector3(0, 0.55, 0)

# ---------------------------------------------------------------- state

## The model of a monster; the tinted "enemy" figure stands in for one that has none yet.
static func enemy_model(nm: String) -> String:
	var key := "enemy_" + nm.to_lower().replace(" ", "_")
	return key if Vox.has(key) else "enemy"

func set_enemy(nm: String) -> void:
	enemy_name = nm
	var col: Color = ENEMY_COL.get(nm, Color("#59c46b"))
	var key := enemy_model(nm)
	_enemy_size = Vox.size_of(key)
	_enemy_scale = ENEMY_SCALE * minf(1.0, ENEMY_DEPTH / _enemy_size.z)
	enemy.scale = Vector3.ONE * _enemy_scale
	enemy_mesh.mesh = VoxelMesh.model(key, col)
	_tag(enemy_mesh, Vox.grid(key, col), Vector3(_enemy_size.x / 2.0, 0, _enemy_size.z / 2.0))
	enemy_alive = true
	enemy.visible = true
	enemy_mesh.position = Vector3.ZERO
	enemy_mesh.rotation = Vector3.ZERO
	enemy_mesh.scale = Vector3.ONE

func enemy_colour() -> Color:
	return ENEMY_COL.get(enemy_name, Color("#59c46b"))

## Ice round the monster's feet while it is frozen.
func set_frozen(on: bool) -> void:
	if ice == null and on:
		ice = Node3D.new()
		var m := MeshInstance3D.new()
		m.mesh = VoxelMesh.model("ice")
		_tag(m, Vox.grid("ice"), Vector3(6, 0, 5))
		ice.add_child(m)
		add_child(ice)
	if ice != null:
		ice.visible = on
		ice.position = enemy.position
		ice.scale = Vector3.ONE * _enemy_scale * maxf(_enemy_size.x / 13.0, _enemy_size.z / 10.0)

## Show the Combat state as it is now (no animation, except a short hop if the knight is off).
func sync(c: Combat) -> void:
	set_board(c.run.board, true)
	if enemy_name != c.enemy_name:
		set_enemy(c.enemy_name)
	set_frozen(c.frozen > 0)
	var over: bool = c.phase in ["won", "lost", "win_pick", "reward"]
	if c.phase in ["won", "win_pick", "reward"]:
		if enemy_alive:
			enemy_alive = false
			enemy.visible = false
	# hazards
	for id in hz.keys():
		if not c.hazards.has(id):
			hz[id]["node"].queue_free()
			hz.erase(id)
	for id in c.hazards:
		var h: Dictionary = c.hazards[id]
		var lvl := h["level"] as int
		if not hz.has(id) or hz[id]["kind"] != h["kind"]:
			if hz.has(id):
				hz[id]["node"].queue_free()
			add_hazard(id, h["kind"], lvl, false)
		elif hz[id]["level"] != lvl:
			hz[id]["level"] = lvl
			hz[id]["node"].scale = _hz_scale(lvl)
	for id in kegs.keys():
		if not c.kegs.has(id):
			remove_keg(id, false)
	for id in c.kegs:
		if not kegs.has(id):
			add_keg(id)
	for id in locks.keys():
		if not c.lock.has(id):
			locks[id].queue_free()
			locks.erase(id)
	for id in c.lock:
		if not locks.has(id):
			add_lock(id, false)
	set_banner(c.event_id, false)
	set_intent(-1 if over else c.target_id)
	var pi := c.run.board.player_index()
	if pi != knight_i or knight.position.distance_to(BoardLayout.stand(lay, pi)) > 0.01:
		if not instant and knight.is_inside_tree() and knight.position != Vector3.ZERO and knight.rotation.x == 0.0:
			hop_knight(pi, 0.22)
		else:
			place_knight(pi)
	if c.phase == "lost":
		knight.rotation.x = -PI / 2.0
	show_dice(c.dice if c.phase == "pick" else [])

func _hz_scale(lvl: int) -> Vector3:
	var s := 1.0 + 0.12 * mini(lvl, 4)
	return Vector3(1.0 + 0.04 * mini(lvl, 4), s, 1.0 + 0.04 * mini(lvl, 4))

## Height, in cubes, of Ooze that spread to a space: on top of its gun or shield, so that both show.
const OOZE_ON_TOP := 9

func _hazard_height(id: int, kind: String = "") -> int:
	if kind in ["web", "snow_wall", "crack"] and not board.is_plot(board.index_of(id)):
		return 7   # round the gun, not over it
	return 4 if board.is_plot(board.index_of(id)) else OOZE_ON_TOP

func _place_on(n: Node3D, id: int, y_cubes: int) -> void:
	var i := board.index_of(id)
	if i < 0:
		n.visible = false
		return
	var c: Dictionary = lay["cells"][i]
	n.position = c["pos"] + Vector3(0, y_cubes * Vox.UNIT, 0)
	n.rotation.y = BoardLayout.yaw(c["q"])

func add_hazard(id: int, kind: String, lvl: int, animate: bool, speed: float = 1.0) -> void:
	var n := MeshInstance3D.new()
	n.mesh = VoxelMesh.model(kind)
	var sz := Vox.size_of(kind)
	_tag(n, Vox.grid(kind), Vector3(sz.x / 2.0, 0, sz.z / 2.0))
	deco.add_child(n)
	_place_on(n, id, _hazard_height(id, kind))
	var target_scale := _hz_scale(lvl)
	hz[id] = {"node": n, "kind": kind, "level": lvl}
	if not animate:
		n.scale = target_scale
		return
	var tw := create_tween().set_speed_scale(speed)
	match kind:
		"wall", "snow_wall", "crack":   # a Wall rises
			n.scale = Vector3(1, 0.02, 1)
			tw.tween_property(n, "scale", target_scale, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		"rot", "ooze", "web":   # spreads over the space
			n.scale = Vector3(0.05, 1, 0.05)
			tw.tween_property(n, "scale", target_scale, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_:   # drops in from above
			var end := n.position
			n.position = end + Vector3(0, 1.4, 0)
			n.scale = target_scale
			tw.tween_property(n, "position", end, 0.32).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var p := space_top(board.index_of(id))
	tw.tween_callback(func(): burst(p, [Color("#8d877c"), Color("#c8c0ae")], 6, 1.2))

func strengthen_hazard(id: int, lvl: int, speed: float = 1.0) -> void:
	if not hz.has(id):
		return
	hz[id]["level"] = lvl
	var n: Node3D = hz[id]["node"]
	var goal := _hz_scale(lvl)
	var tw := create_tween().set_speed_scale(speed)
	tw.tween_property(n, "scale", goal * Vector3(1.15, 1.35, 1.15), 0.18)
	tw.tween_property(n, "scale", goal, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func jab_hazard(id: int, speed: float = 1.0) -> void:
	if not hz.has(id):
		return
	var n: Node3D = hz[id]["node"]
	var goal: Vector3 = _hz_scale(hz[id]["level"])
	var tw := create_tween().set_speed_scale(speed)
	tw.tween_property(n, "scale", goal * Vector3(1, 1.45, 1), 0.07)
	tw.tween_property(n, "scale", goal, 0.15)

func remove_hazard(id: int, with_burst: bool) -> void:
	if not hz.has(id):
		return
	var n: Node3D = hz[id]["node"]
	if with_burst:
		var cols: Array = []
		var g: Dictionary = n.get_meta("grid")
		for p in g["cells"]:
			if cols.size() < 4 and not g["cells"][p] in cols:
				cols.append(g["cells"][p])
		burst(n.position + Vector3(0, 0.4, 0), cols, 14, 2.0)
	n.queue_free()
	hz.erase(id)

## The witch's keg on a space, beside its gun. With `fly` she throws it there; returns the flight time at speed 1.
func add_keg(id: int, fly: bool = false, speed: float = 1.0) -> float:
	var i := board.index_of(id)
	if i < 0:
		return 0.0
	var n := MeshInstance3D.new()
	var sz := Vox.size_of("keg")
	n.mesh = VoxelMesh.model("keg")
	_tag(n, Vox.grid("keg"), Vector3(sz.x / 2.0, 0, sz.z / 2.0))
	n.scale = Vector3.ONE * KEG_SCALE
	deco.add_child(n)
	kegs[id] = n
	var end := keg_spot(i)
	n.position = end
	if not fly:
		return 0.0
	var start := knight_head()
	var dur := 0.42
	var tw := create_tween().set_speed_scale(speed)
	tw.tween_method(func(t: float):
		n.position = start.lerp(end, t) + Vector3(0, sin(t * PI) * 1.1, 0)
		n.rotation.x = t * TAU, 0.0, 1.0, dur)
	tw.tween_callback(func():
		n.rotation.x = 0.0
		dust(end))
	return dur

const KEG_SCALE := 0.75

func keg_spot(i: int) -> Vector3:
	var p := BoardLayout.stand(lay, i)
	return p + Vector3(0, 3 * Vox.UNIT, 0) if hz.has(board.id_at(i)) else p

func remove_keg(id: int, boom: bool) -> void:
	if not kegs.has(id):
		return
	var n: Node3D = kegs[id]
	kegs.erase(id)
	if boom:
		var at := n.position + Vector3(0, 0.25, 0)
		burst(at, [Color("#ff8a2a"), Color("#ffd45e"), Color("#fff3c4")], 18, 2.2)
		burst(at, [Color("#6b6570"), Color("#c9c4ba"), Color("#b5773c")], 12, 1.5)
	n.queue_free()

## Every keg swells a little: it does more damage now.
func grow_kegs(speed: float = 1.0) -> void:
	for id in kegs:
		var tw := create_tween().set_speed_scale(speed)
		tw.tween_property(kegs[id], "scale", Vector3.ONE * KEG_SCALE * 1.3, 0.1)
		tw.tween_property(kegs[id], "scale", Vector3.ONE * KEG_SCALE, 0.2)

func add_lock(id: int, animate: bool, speed: float = 1.0) -> void:
	var n := MeshInstance3D.new()
	n.mesh = VoxelMesh.model("lock")
	_tag(n, Vox.grid("lock"), Vector3(4, 0, 4))
	deco.add_child(n)
	_place_on(n, id, 8)
	locks[id] = n
	if animate:
		var end := n.position
		n.position = end + Vector3(0, 0.9, 0)
		create_tween().set_speed_scale(speed).tween_property(n, "position", end, 0.3) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

func remove_lock(id: int) -> void:
	if locks.has(id):
		locks[id].queue_free()
		locks.erase(id)

func _place_banner(id: int) -> void:
	var i := board.index_of(id)
	if i < 0:
		banner.visible = false
		return
	banner.position = space_top(i) - Vector3(0, spaces[i].position.y, 0)
	banner.visible = true

func set_banner(id: int, animate: bool, speed: float = 1.0) -> void:
	var was := banner_id
	banner_id = id
	if id < 0 or board.index_of(id) < 0:
		banner.visible = false
		return
	if not animate or was < 0 or not banner.visible:
		_place_banner(id)
		return
	var end := space_top(board.index_of(id))
	var start := banner.position
	var tw := create_tween().set_speed_scale(speed)
	tw.tween_method(func(t: float):
		banner.position = start.lerp(end, t) + Vector3(0, sin(t * PI) * 0.8, 0)
		banner.rotation.y = t * TAU, 0.0, 1.0, 0.4)
	tw.tween_callback(func(): banner.rotation.y = 0.0)

func set_intent(id: int) -> void:
	intent_id = id
	if id < 0 or board == null or board.index_of(id) < 0:
		intent_frame.visible = false
		return
	intent_frame.visible = true
	intent_frame.material_override = _frame_mat(enemy_colour(), 0.9)
	_seat_frame(intent_frame, board.index_of(id), _intent_size())

## Frames on spaces: [{i, col}] (dice targets, reward places). A frame stays inside its own space,
## so frames on neighbouring spaces never touch.
func set_frames(list: Array) -> void:
	for n in frames.get_children():
		frames.remove_child(n)
		n.queue_free()
	for f in list:
		var n := _frame_node(f["col"])
		n.set_meta("i", f["i"])
		frames.add_child(n)
		_seat_frame(n, f["i"], FRAME_SIZE)

const FRAME_SIZE := 0.91    # share of the space's walkway; with the pulse it stays under 1
const FRAME_PULSE := 0.03
const FRAME_INNER := 0.66   # the intent frame on a space that has a frame of its own: inside it

func _intent_size() -> float:
	for f in frames.get_children():
		if board != null and f.get_meta("i") == board.index_of(intent_id):
			return FRAME_INNER
	return FRAME_SIZE

## Puts a frame on the walkway of entry i, inside the parapet.
func _seat_frame(n: MeshInstance3D, i: int, size: float) -> void:
	var c: Dictionary = lay["cells"][i]
	var corner: bool = c["corner"]
	var turn := Basis(Vector3.UP, BoardLayout.yaw(c["q"]))
	n.mesh = _frame_mesh(corner)
	n.set_meta("half", Vector2(3.0 if corner else 3.5, 3.0))
	n.rotation.y = BoardLayout.yaw(c["q"])
	n.position = space_top(i) + turn * Vector3(0.5 if corner else 0.0, 0.16, 0.5) * Vox.UNIT
	n.scale = Vector3(size, 1, size)

func _frame_node(col: Color) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = _frame_mesh(false)
	n.material_override = _frame_mat(col, 0.95)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.set_meta("col", col)
	return n

## A ring one cube wide round the edge of a space's walkway: 8 x 7 cubes behind the parapet (row 0),
## 7 x 7 on a corner, which has a parapet on two sides. Two cubes high, to stand clear
## of the inlay; the lower one is dark, so a dark line parts frames that lie next to each other.
static func _frame_mesh(corner: bool) -> ArrayMesh:
	var cells := {}
	var x0 := 1 if corner else 0
	for x in range(x0, 8):
		for z in range(1, 8):
			if x in [x0, 7] or z in [1, 7]:
				for y in 2:
					cells[Vector3i(x, y, z)] = Color.WHITE if y == 1 else Color(0.4, 0.4, 0.4)
	return VoxelMesh.build("frame|%s" % corner, {"cells": cells, "glow": {}}, Vector3(4.5 if corner else 4.0, 0, 4.5))

static func _frame_mat(col: Color, a: float) -> StandardMaterial3D:
	var key := col.to_html() + str(a)
	if not _frame_mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(col, a)
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test = false
		_frame_mats[key] = m
	return _frame_mats[key]

# ---------------------------------------------------------------- the knight

## A small gold arrow that points down, with a dark rim behind it.
static func _arrow_grid() -> Dictionary:
	var cells := {}
	var half := [0, 1, 2, 3, 1, 1]
	for y in half.size():
		for x in range(-half[y], half[y] + 1):
			cells[Vector3i(x, y, 0)] = Color("#ffd23f") if y < 4 else Color("#f2a31c")
	for p in cells.keys():
		for o in [Vector3i(1, 0, -1), Vector3i(-1, 0, -1), Vector3i(0, 1, -1), Vector3i(0, -1, -1), Vector3i(0, 0, -1)]:
			cells[p + o] = UI.EDGE
	return {"cells": cells, "glow": cells.duplicate()}

func place_knight(i: int) -> void:
	knight_i = i
	knight.position = BoardLayout.stand(lay, i)
	knight.rotation = Vector3.ZERO
	knight_mesh.position = Vector3.ZERO
	_knight_face_enemy = true
	if lay["cells"].size() > 1:
		_turn_to(BoardLayout.stand(lay, (i + 1) % lay["cells"].size()) - knight.position, knight.position)

## One stomping step onto entry i: a short hop with a bob and a little dust.
func hop_knight(i: int, dur: float, speed: float = 1.0) -> void:
	var start := knight.position
	var end := BoardLayout.stand(lay, i)
	knight_i = i
	_knight_face_enemy = false
	_face_dir(end - start)
	_turn_to(end - start, end)
	var tw := create_tween().set_speed_scale(speed)
	tw.tween_method(func(t: float):
		knight.position = start.lerp(end, t) + Vector3(0, sin(t * PI) * 0.22, 0)
		knight_mesh.scale = Vector3(1, 1.0 + 0.08 * sin(t * PI), 1), 0.0, 1.0, dur)
	tw.tween_callback(func():
		knight_mesh.scale = Vector3.ONE
		dust(end))

## A shove backwards, or a slide on ice: no hop.
func slide_knight(i: int, dur: float, speed: float = 1.0) -> void:
	var end := BoardLayout.stand(lay, i)
	knight_i = i
	create_tween().set_speed_scale(speed).tween_property(knight, "position", end, dur) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func poof_knight(i: int, speed: float = 1.0) -> void:
	burst(knight.position + Vector3(0, 0.6, 0), [Color("#f3c13a"), Color("#ffffff")], 12, 1.6)
	var tw := create_tween().set_speed_scale(speed)
	tw.tween_property(knight, "scale", Vector3(0.01, 1.6, 0.01), 0.12)
	tw.tween_callback(func():
		knight_i = i
		knight.position = BoardLayout.stand(lay, i)
		burst(knight.position + Vector3(0, 0.6, 0), [Color("#f3c13a"), Color("#ffffff")], 12, 1.6))
	tw.tween_property(knight, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## A swing towards the enemy (landing on an Attack).
func lunge_knight(speed: float = 1.0) -> void:
	_knight_face_enemy = true
	var start := knight.position
	var dir := (enemy.position - start) * Vector3(1, 0, 1)
	var tw := create_tween().set_speed_scale(speed)
	tw.tween_property(knight, "position", start + dir.normalized() * 0.18 + Vector3(0, 0.12, 0), 0.08)
	tw.tween_property(knight, "position", start, 0.14)

## The cannon (or Ballista) on space i fires at the enemy: recoil, a puff of smoke, a cannonball in an arc.
## Each gunpowder keg loaded into it (kegs) makes the blast and the ball bigger.
## Returns the flight time (at speed 1), or 0 if there is no cannon there.
func fire_cannon(i: int, big: bool, speed: float = 1.0, kegs: int = 0) -> float:
	if not icons.has(i) or board == null or not board.entries[i]["type"] in ["A", "L"]:
		return 0.0
	var n: Node3D = icons[i]
	var home: Vector3 = n.get_meta("home")
	var aim: Vector3 = n.global_transform.basis.z.normalized()
	var muzzle: Vector3 = n.global_transform * ((GUNS[n.get_meta("model")]["muzzle"] - n.get_meta("origin")) * Vox.UNIT)
	var pb: Basis = (n.get_parent() as Node3D).global_transform.basis
	var back: Vector3 = pb.inverse() * (-aim * 0.12)
	var tw := create_tween().set_speed_scale(speed)
	tw.tween_property(n, "position", home + back * (1.0 + 0.35 * kegs), 0.05)
	tw.tween_property(n, "position", home, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	burst(muzzle, [Color("#f4f1ea"), Color("#c9c4ba"), Color("#ffb347")], (8 if big else 5) + 5 * kegs, 0.9 + 0.3 * kegs)
	if kegs > 0:   # a flash of burning powder
		burst(muzzle, [Color("#ff8a2a"), Color("#ffd45e"), Color("#fff3c4")], 4 * kegs, 1.2 + 0.2 * kegs)
	return _throw(muzzle, Color("#2d3038"), big, speed, (0.16 if big else 0.11) + 0.035 * kegs)

## A tower throws something in its colour at the enemy (a spell, oil, fire). Returns the flight time.
func throw_from(from: Vector3, col: Color, big: bool, speed: float = 1.0) -> float:
	burst(from, [col, Color.WHITE], 10 if big else 5, 1.2)
	return _throw(from, col, big, speed, 0.24 if big else 0.13)

func _throw(from: Vector3, col: Color, big: bool, speed: float, size: float) -> float:
	var ball := _bit(from, col, Vector3.ZERO, 10.0, size)
	var node: Node3D = ball[0]
	var to := enemy_mid()
	var dur := 0.34 if big else 0.26
	var bt := create_tween().set_speed_scale(speed)
	bt.tween_method(func(t: float):
		node.position = from.lerp(to, t) + Vector3(0, sin(t * PI) * (0.9 if big else 0.6), 0), 0.0, 1.0, dur)
	bt.tween_callback(func(): ball[2] = 0.0)
	return dur

func stomp_knight(speed: float = 1.0) -> void:
	var tw := create_tween().set_speed_scale(speed)
	tw.tween_property(knight_mesh, "scale", Vector3(1.15, 0.82, 1.15), 0.06)
	tw.tween_property(knight_mesh, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func hurt_knight(big: bool, speed: float = 1.0) -> void:
	burst(knight.position + Vector3(0, 0.6, 0), [Color("#2f63b8"), Color("#dde2ea"), Color("#e0523f")], 14 if big else 7, 2.0 if big else 1.4)
	var tw := create_tween().set_speed_scale(speed)
	tw.tween_property(knight_mesh, "position", Vector3(0.06, 0, -0.06), 0.04)
	tw.tween_property(knight_mesh, "position", Vector3(-0.05, 0, 0.05), 0.05)
	tw.tween_property(knight_mesh, "position", Vector3.ZERO, 0.06)

## Death: the knight topples over.
func topple_knight(speed: float = 1.0) -> void:
	_knight_face_enemy = false
	create_tween().set_speed_scale(speed).tween_property(knight, "rotation:x", -PI / 2.0, 0.6) \
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

func _face_dir(d: Vector3) -> void:
	if Vector2(d.x, d.z).length() > 0.001:
		knight.rotation.y = atan2(d.x, d.z)

# ---------------------------------------------------------------- the enemy

func windup_enemy(long: bool, speed: float = 1.0) -> void:
	var tw := create_tween().set_speed_scale(speed)
	tw.tween_property(enemy_mesh, "scale", Vector3(1.12, 0.84, 1.12), 0.16 if long else 0.1)
	tw.tween_property(enemy_mesh, "scale", Vector3(0.92, 1.12, 0.92), 0.08)
	tw.tween_property(enemy_mesh, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func flinch_enemy(big: bool, speed: float = 1.0) -> void:
	var col := enemy_colour()
	burst(enemy_mid(), [col, col.lightened(0.3), col.darkened(0.3)], 16 if big else 8, 2.4 if big else 1.6)
	var away := (enemy.position - knight.position) * Vector3(1, 0, 1)
	away = away.normalized() * 0.12 / _enemy_scale
	var tw := create_tween().set_speed_scale(speed)
	tw.tween_property(enemy_mesh, "position", away, 0.05)
	tw.tween_property(enemy_mesh, "position", Vector3.ZERO, 0.2).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

## Fight won: the enemy breaks into falling cubes.
func break_enemy() -> void:
	if not enemy_alive:
		return
	enemy_alive = false
	var g: Dictionary = enemy_mesh.get_meta("grid")
	var origin: Vector3 = enemy_mesh.get_meta("origin")
	var every: int = maxi(9, g["cells"].size() / 70)   # about 70 cubes, however big the monster
	var n := 0
	for p in g["cells"]:
		n += 1
		if n % every != 0:
			continue
		var w := enemy_mesh.global_transform * ((Vector3(p) - origin) * Vox.UNIT)
		_bit(w, g["cells"][p], Vector3(randf_range(-1.5, 1.5), randf_range(1.0, 3.2), randf_range(-1.5, 1.5)), 1.4, 0.11)
	enemy.visible = false

# ---------------------------------------------------------------- dice

## Throw the dice into the courtyard in front of the enemy; tweened, not physics, and the spin
## comes from the values and the turn, so a seed always looks the same. The first `keep` dice are
## already on the table (a reroll): they only slide aside to make room.
func throw_dice(values: Array, turn: int, speed: float = 1.0, keep: int = 0) -> float:
	dice_values = values.duplicate()
	var dur := 0.8
	for k in dice.size():
		var piv: Node3D = dice[k]
		if k >= values.size():
			piv.visible = false
			continue
		piv.visible = true
		var end := _die_rest(k, values.size())
		if k < keep:
			create_tween().set_speed_scale(speed).tween_property(piv, "position", end, 0.25) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			continue
		var start := end + Vector3(-1.6, 1.8, -0.4 + 0.6 * k)
		var spin := Vector3(2 + (values[k] + turn) % 3, 1 + (values[k] * 3 + k) % 3, 1 + turn % 2) * TAU
		var final := _die_basis(values[k], k + turn)
		var tw := create_tween().set_speed_scale(speed)
		tw.tween_method(func(t: float):
			var e := 1.0 - pow(1.0 - t, 2.0)
			var x := start.lerp(end, e)
			var hop := absf(sin(e * PI * 2.0)) * (1.0 - e) * 1.3
			piv.position = Vector3(x.x, end.y + hop + (start.y - end.y) * (1.0 - t) * (1.0 - t) * 0.6, x.z)
			var r := spin * (1.0 - e)
			piv.basis = Basis.from_euler(r) * final
			piv.scale = Vector3.ONE * DIE_SCALE, 0.0, 1.0, dur + 0.08 * k)
	return dur + 0.1

func show_dice(values: Array) -> void:
	dice_values = values.duplicate()
	for k in dice.size():
		var piv: Node3D = dice[k]
		piv.visible = k < values.size()
		if piv.visible:
			piv.position = _die_rest(k, values.size())
			piv.basis = _die_basis(values[k], k)
			piv.scale = Vector3.ONE * DIE_SCALE

func _die_rest(k: int, n: int) -> Vector3:
	var yaw := deg_to_rad(cam_yaw_goal)
	var front := Vector3(sin(yaw), 0, cos(yaw))   # towards the camera
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	var c: Vector3 = lay.get("center", Vector3.ZERO)
	var off := 0.0 if n == 1 else (-0.42 if k == 0 else 0.42)
	# clear of the monster, which usually faces this way
	var out := maxf(1.15, _enemy_size.z / 2.0 * Vox.UNIT * _enemy_scale + 0.35)
	return c + front * out + side * off + Vector3(0, 3.5 * Vox.UNIT * DIE_SCALE, 0)

func _die_basis(v: int, salt: int) -> Basis:
	var normal: Vector3 = {1: Vector3.UP, 6: Vector3.DOWN, 2: Vector3.BACK, 5: Vector3.FORWARD,
		3: Vector3.RIGHT, 4: Vector3.LEFT}[v]
	var q := Quaternion(normal, Vector3.UP) if normal != Vector3.DOWN else Quaternion(Vector3.RIGHT, PI)
	return Basis(Vector3.UP, 0.35 + 0.5 * (salt % 3)) * Basis(q)

# ---------------------------------------------------------------- effects

func burst(at: Vector3, cols: Array, n: int, power: float) -> void:
	for k in n:
		var a := TAU * k / n + randf() * 0.6
		var v := Vector3(cos(a), 0, sin(a)) * power * randf_range(0.4, 1.0) + Vector3(0, power * randf_range(0.8, 1.6), 0)
		_bit(at, cols[k % cols.size()], v, randf_range(0.5, 0.9), randf_range(0.05, 0.09))

func dust(at: Vector3) -> void:
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		_bit(at + Vector3(cos(a), 0, sin(a)) * 0.15, Color("#e6dfcf"), Vector3(cos(a) * 0.5, 0.5, sin(a) * 0.5), 0.35, 0.05)

## Cubes flying from the enemy to a plot (it builds there).
func fly_cubes(to_id: int, speed: float = 1.0) -> void:
	var to := space_top(board.index_of(to_id)) + Vector3(0, 0.1, 0)
	var from := enemy_mid()
	var col := enemy_colour()
	for k in 6:
		var b := _bit(from, col if k % 2 == 0 else Color("#8d877c"), Vector3.ZERO, 10.0, 0.09)
		var node: Node3D = b[0]
		var tw := create_tween().set_speed_scale(speed)
		tw.tween_interval(0.04 * k)
		tw.tween_method(func(t: float):
			node.position = from.lerp(to, t) + Vector3(0, sin(t * PI) * 1.4, 0), 0.0, 1.0, 0.36)
		tw.tween_callback(func(): b[2] = 0.0)

func shake(amount: float) -> void:
	if reduce_shake:
		return
	_shake = maxf(_shake, amount)

func wave_flag() -> void:
	_flag_boost = 1.4

func _bit(at: Vector3, col: Color, vel: Vector3, life: float, size: float) -> Array:
	if _bit_mesh == null:
		_bit_mesh = BoxMesh.new()
		_bit_mesh.size = Vector3.ONE
	var key := col.to_html()
	if not _bit_mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 1.0
		_bit_mats[key] = m
	var n := MeshInstance3D.new()
	n.mesh = _bit_mesh
	n.material_override = _bit_mats[key]
	n.position = at
	n.scale = Vector3.ONE * size
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	var b := [n, vel, life, life, size]
	_bits.append(b)
	if _bits.size() > 160:
		var old: Array = _bits.pop_front()
		old[0].queue_free()
	return b

func _process(dt: float) -> void:
	_t += dt
	# flying cubes
	var keep: Array = []
	for b in _bits:
		b[2] -= dt
		var n: Node3D = b[0]
		if b[2] <= 0.0 or not is_instance_valid(n):
			if is_instance_valid(n):
				n.queue_free()
			continue
		if b[3] < 5.0:
			var v: Vector3 = b[1]
			v.y -= 7.0 * dt
			b[1] = v
			n.position += v * dt
			if n.position.y < 0.03:
				n.position.y = 0.03
				b[1] = Vector3(v.x * 0.5, -v.y * 0.3, v.z * 0.5)
			n.scale = Vector3.ONE * b[4] * clampf(b[2] / (b[3] * 0.5), 0.0, 1.0)
		keep.append(b)
	_bits = keep
	# hover lift
	for i in spaces.size():
		var goal := 0.07 if i == hover else 0.0
		spaces[i].position.y = lerpf(spaces[i].position.y, goal, minf(1.0, dt * 14.0))
	for f in frames.get_children():
		var i: int = f.get_meta("i")
		if i < spaces.size():
			_seat_frame(f, i, FRAME_SIZE + FRAME_PULSE * sin(_t * 6.0))
	# the intent frame pulses
	if intent_frame.visible and intent_id >= 0 and board != null and board.index_of(intent_id) >= 0:
		_seat_frame(intent_frame, board.index_of(intent_id), _intent_size() + FRAME_PULSE * sin(_t * 5.0))
		intent_frame.scale.y = 1.0 + 0.5 * (0.5 + 0.5 * sin(_t * 5.0))
	# the enemy always faces the knight; the knight faces the enemy when standing
	if enemy.visible:
		var d := (knight.position - enemy.position) * Vector3(1, 0, 1)
		if d.length() > 0.01:
			enemy.rotation.y = lerp_angle(enemy.rotation.y, atan2(d.x, d.z), minf(1.0, dt * 8.0))
		enemy_mesh.position.y = maxf(enemy_mesh.position.y, 0.0)
	if _knight_face_enemy and knight.rotation.x == 0.0:
		var d2 := (enemy.position - knight.position) * Vector3(1, 0, 1)
		if d2.length() > 0.01:
			knight.rotation.y = lerp_angle(knight.rotation.y, atan2(d2.x, d2.z), minf(1.0, dt * 6.0))
	# standing figures breathe
	enemy.scale = Vector3(1, 1.0 + 0.022 * sin(_t * 2.6), 1) * _enemy_scale
	if knight.scale.x == 1.0:   # not in the middle of a teleport
		knight.scale.y = 1.0 + 0.02 * sin(_t * 3.1)
	# the arrow bobs over the player's figure, facing the camera, while it stands
	here.visible = show_here and enemy_alive and knight.visible and knight.rotation.x == 0.0 and lay.size() > 0 \
		and knight.position.distance_to(BoardLayout.stand(lay, knight_i)) < 0.02
	here.basis = cam.basis.scaled(Vector3.ONE * 0.6)
	here.position = knight.position + Vector3(0, _hero_top() * Vox.UNIT + 0.05 * sin(_t * 4.0), 0)
	for k in _glints.size():
		var glow := maxf(0.0, sin(_t * (0.9 + 0.13 * (k % 5)) + k * 1.7) - 0.55) / 0.45
		_glints[k].scale = Vector3(1.5 * glow, 0.2, 1.5 * glow)
	# clouds drift slowly
	for cl in _ground.get_children():
		if cl.has_meta("cloud"):
			cl.position.x += dt * 0.12
	# flag
	if flag != null and is_instance_valid(flag):
		_flag_boost = maxf(0.0, _flag_boost - dt)
		var amp := 0.18 + 0.5 * _flag_boost
		flag.rotation.y = sin(_t * (3.0 + 8.0 * _flag_boost)) * amp
	# camera: turn to follow the knight, zoom to fit, shake
	var dy := angle_difference(deg_to_rad(cam_yaw), deg_to_rad(cam_yaw_goal))
	if absf(dy) > 0.0001:
		var step := dy if instant else dy * minf(1.0, dt * TURN_RATE)
		if absf(dy - step) < 0.002:
			step = dy
		_set_yaw(cam_yaw + rad_to_deg(step))
	var goal := view_goal()
	if instant:
		cam.copy_from(goal)
	else:
		cam.basis = goal.basis
		cam.yaw = goal.yaw
		cam.size = lerpf(cam.size, goal.size, minf(1.0, dt * 3.0))
		cam.target = cam.target.lerp(goal.target, minf(1.0, dt * 5.0))
	_shake = maxf(0.0, _shake - dt * 30.0)
	var sh := Vector2.ZERO
	if _shake > 0.0:
		sh = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	cam.apply(camera, sh)

## Where the camera wants to be: zoomed in on the knight (and the dice targets, if any), pulled a
## little toward the courtyard so the enemy stays near, never showing past the ring's edge, and
## never so close that less than 90% of the board's spaces are on screen.
## In overview mode, the whole ring.
func follow_goal() -> IsoCam:
	var g := IsoCam.new()
	g.copy_from(_cam_goal)
	if cam_overview or knight == null or lay.is_empty():
		return g
	var pts: Array = []
	for p in [knight.position] + cam_focus:
		for o in [Vector3(-FOCUS_PAD, 0, -FOCUS_PAD), Vector3(FOCUS_PAD, 0, FOCUS_PAD),
				Vector3(-FOCUS_PAD, 0, FOCUS_PAD), Vector3(FOCUS_PAD, 0, -FOCUS_PAD)]:
			pts.append(p + o)
			pts.append(p + o + Vector3(0, 1.4, 0))
	var f := IsoCam.new()
	f.copy_from(_cam_goal)
	f.fit(pts, fit_rect)
	var c := f.target - f.basis.z * f.target.dot(f.basis.z)
	var oc := _cam_goal.target - g.basis.z * _cam_goal.target.dot(g.basis.z)
	# the closest zoom that still shows at least SHOW_SHARE of the board's spaces
	var tops: Array = []
	for cell in lay["cells"]:
		tops.append(cell["pos"] + Vector3(0, BoardLayout.TOP, 0))
	var size := clampf(f.size, _cam_goal.size * ZOOM, _cam_goal.size)
	while true:
		g.size = size
		_aim(g, c.lerp(oc, PULL))
		if size >= _cam_goal.size or shown_share(g, tops) >= SHOW_SHARE:
			break
		size = minf(size * 1.03, _cam_goal.size)
	return g

## The automatic view with the player's pan and zoom on top.
func view_goal() -> IsoCam:
	var g := follow_goal()
	if user_zoom != 1.0 or user_pan != Vector3.ZERO:
		g.size *= user_zoom
		g.target += user_pan
	return g

## Pan by a screen-space drag (pixels): the board follows the mouse.
func pan_by(d: Vector2) -> void:
	var k := cam.scale()
	user_pan += -cam.basis.x * d.x / k + cam.basis.y * d.y / k
	var lim := _cam_goal.size * 0.6
	if user_pan.length() > lim:
		user_pan = user_pan.normalized() * lim
	cam.target += -cam.basis.x * d.x / k + cam.basis.y * d.y / k   # no lag while dragging

func zoom_by(f: float) -> void:
	user_zoom = clampf(user_zoom * f, USER_ZOOM_MIN, USER_ZOOM_MAX)

func reset_view() -> void:
	user_pan = Vector3.ZERO
	user_zoom = 1.0

## Turn the view to follow a knight heading along d, standing at p: the camera goes behind and
## outside the knight (the courtyard ahead), snapped to the diamond turns.
func _turn_to(d: Vector3, p: Vector3) -> void:
	if not auto_turn or lay.is_empty():
		return
	d = d * Vector3(1, 0, 1)
	if d.length() < 0.001:
		return
	d = d.normalized()
	var inw: Vector3 = (lay["center"] - p) * Vector3(1, 0, 1)
	inw -= d * inw.dot(d)
	if inw.length() < 0.001:
		return
	var ahead := d + inw.normalized()   # where the camera looks
	var y := rad_to_deg(atan2(-ahead.x, -ahead.z))
	y = IsoCam.yaw_deg + snappedf(y - IsoCam.yaw_deg, 90.0)
	cam_yaw_goal = cam_yaw + rad_to_deg(angle_difference(deg_to_rad(cam_yaw), deg_to_rad(y)))

## Set the camera's turn now: the overview refits, and the icons turn to keep facing the camera.
func _set_yaw(y: float) -> void:
	cam_yaw = fposmod(y, 360.0)
	if absf(angle_difference(deg_to_rad(cam_yaw), deg_to_rad(cam_yaw_goal))) < 0.0001:
		cam_yaw = fposmod(cam_yaw_goal, 360.0)
	_cam_goal.yaw = cam_yaw
	if not _bounds.is_empty():
		_cam_goal.fit(_bounds, fit_rect)
	var turn := deg_to_rad(cam_yaw - IsoCam.yaw_deg)
	for i in icons:
		var n: Node3D = icons[i]
		if board != null and i < board.size() and board.entries[i]["type"] == "A":
			continue   # a cannon keeps aiming at the enemy
		n.rotation.y = n.get_meta("yaw") + turn - spaces[i].rotation.y

## Change the open part of the screen; the camera eases to the new view.
func set_fit_rect(r: Rect2) -> void:
	if r == fit_rect:
		return
	fit_rect = r
	if not _bounds.is_empty():
		_cam_goal.fit(_bounds, fit_rect)

## Share of the points that land inside the open part of the screen (not under the HUD).
func shown_share(g: IsoCam, pts: Array) -> float:
	var r := fit_rect.grow(-8)
	var n := 0
	for p in pts:
		if r.has_point(g.project(p)):
			n += 1
	return float(n) / maxf(1.0, pts.size())

## Aim g at `at`, then keep the ring filling the view: no empty sky on a side the ring is wider
## than.
func _aim(g: IsoCam, at: Vector3) -> void:
	var k := g.scale()
	g.target = at
	var r := Rect2(g.project(_bounds[0]), Vector2.ZERO)
	for p in _bounds:
		r = r.expand(g.project(p))
	var d := Vector2.ZERO
	for ax in 2:
		var lo: float = r.position[ax]
		var hi: float = r.end[ax]
		var flo: float = fit_rect.position[ax]
		var fhi: float = fit_rect.end[ax]
		if hi - lo <= fhi - flo:
			d[ax] = (flo + fhi) / 2.0 - (lo + hi) / 2.0
		elif lo > flo:
			d[ax] = flo - lo
		elif hi < fhi:
			d[ax] = fhi - hi
	g.target += -g.basis.x * d.x / k + g.basis.y * d.y / k

## The knight stops facing its walk direction and turns back to the enemy.
func idle() -> void:
	_knight_face_enemy = true

# ---------------------------------------------------------------- CPU preview

## Paint this scene with VoxPaint (for shots). The ground, then every other voxel mesh.
func paint(img: Image) -> void:
	cam.copy_from(view_goal())
	# cube sprites can't turn: snap the figures to quarter turns for the preview
	var ky := knight.rotation.y
	var ey := enemy.rotation.y
	knight.rotation.y = snappedf(ky, PI / 2.0)
	enemy.rotation.y = snappedf(ey, PI / 2.0)
	var iy := {}
	for i in icons:
		var n: Node3D = icons[i]
		iy[i] = n.rotation.y
		var turn := 0.0 if board.entries[i]["type"] == "A" else deg_to_rad(cam_yaw - IsoCam.yaw_deg)
		n.rotation.y = snappedf(n.get_meta("yaw") + turn, PI / 2.0) - spaces[i].rotation.y
	var items: Array = []
	_collect(self, items)
	var under: Array = []
	var rest: Array = []
	for it in items:
		(under if it.get("under", false) else rest).append(it)
	VoxPaint.paint(img, cam, under)   # the island, the courtyard and the clouds go under the rest
	VoxPaint.paint(img, cam, rest)
	knight.rotation.y = ky
	enemy.rotation.y = ey
	for i in iy:
		icons[i].rotation.y = iy[i]
	for f in frames.get_children() + [intent_frame]:
		if f.visible:
			_paint_frame(img, f)

func _collect(n: Node, items: Array) -> void:
	for ch in n.get_children():
		if ch is Node3D and not ch.visible:
			continue
		if ch is MeshInstance3D and ch.has_meta("grid"):
			items.append({"grid": ch.get_meta("grid"), "xform": ch.global_transform, "origin": ch.get_meta("origin"),
				"under": ch.get_meta("under", false)})
		_collect(ch, items)

func _paint_frame(img: Image, f: Node3D) -> void:
	var col: Color = f.get_meta("col") if f != intent_frame else enemy_colour()
	var h: Vector2 = f.get_meta("half") * Vox.UNIT
	var pts: Array = []
	for o in [Vector3(-h.x, 0, -h.y), Vector3(h.x, 0, -h.y), Vector3(h.x, 0, h.y), Vector3(-h.x, 0, h.y)]:
		pts.append(cam.project(f.transform * (o + Vector3(0, 2 * Vox.UNIT, 0))))
	Pnt.img = img
	for k in 4:
		Pnt.line(null, pts[k], pts[(k + 1) % 4], col, 4.0)
	Pnt.img = null

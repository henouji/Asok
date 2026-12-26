extends Control
## The map: a branching path from the Entrance (left) to the boss (right), in voxels (Map3D).
## The spaces in the next row that you can reach are lit: click one to march there.
var main
var run: RunState
var vpc: SubViewportContainer
var vp: SubViewport
var b3: Map3D
var marching := false
const STRIP := Rect2(250, 638, 780, 64)
var mouse := Vector2(-100, -100)
static var instant := false   # shots / smoke tests: no march

func _ready() -> void:
	vpc = SubViewportContainer.new()
	vpc.stretch = true
	vpc.size = Vector2(1280, 720)
	vpc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vpc.show_behind_parent = true   # the 3D view goes under this screen's HUD drawing
	add_child(vpc)
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.handle_input_locally = false
	vpc.add_child(vp)
	b3 = Map3D.new()
	b3.instant = instant
	vp.add_child(b3)
	refresh()

func refresh() -> void:
	var t := _lit()
	b3.show_map(run.map, t, _route_links(t))
	queue_redraw()

## The spaces you can move to now, as a set (none while marching).
func _lit() -> Dictionary:
	var t := {}
	if not marching:
		for id in run.map_targets():
			t[id] = true
	return t

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouse:   # a tap has no hover before it
		if UI.HELP.has_point(mouse) != UI.HELP.has_point(ev.position):
			queue_redraw()
		mouse = ev.position
	if marching:
		return
	if ev is InputEventMouseMotion:
		var id := b3.pick(ev.position)
		var h := id if run.map_targets().has(id) else -1
		if h != b3.hover:
			b3.hover = h
			queue_redraw()
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var id := b3.pick(ev.position)
		if run.map_targets().has(id):
			go(id)

## March to a lit space, then start what waits there.
func go(id: int) -> void:
	var route: Array = run.map._route(run.map.pos, id)
	marching = true
	b3.hover = -1
	refresh()
	b3.march(route, func():
		marching = false
		run.map_move(id)
		main.refresh())

## Links on some route from where you stand to one of the lit spaces.
func _route_links(targets: Dictionary) -> Dictionary:
	var m := run.map
	var ahead := {m.pos: true}   # reachable from here
	for r in range(m.row_of(m.pos), m.rows.size()):
		for i in m.rows[r]:
			if ahead.has(i):
				for j in m.nodes[i]["next"]:
					ahead[j] = true
	var leads := targets.duplicate()   # can still reach a lit space
	var links := {}
	for r in range(m.rows.size() - 2, m.row_of(m.pos) - 1, -1):
		for i in m.rows[r]:
			if not ahead.has(i):
				continue
			for j in m.nodes[i]["next"]:
				if leads.has(j):
					leads[i] = true
					links[Vector2i(i, j)] = true
	return links

func _foe_hp(id: int) -> int:
	return Enemies.max_hp(run.map.nodes[id]["enemy"], run.map.depth(id), run.map.nodes[id]["elite"])

## What a Fight offers for winning, e.g. "an Attack space".
func _promise(id: int) -> String:
	var k := WinPick.kind_name(run.map.nodes[id]["kind"])
	return ("an %s space" if k == "Attack" else "a %s space") % k

func _draw() -> void:
	UI.text(self, "PRACTICE" if run.training else "MAP", Vector2(30, 18), 40, UI.GOLD, 4, UI.EDGE)
	if not run.training:
		UI.badge(self, Vector2(1180, 38), "{seed}%d" % run.seed_value, UI.DIM, UI.PANEL, 16)
	var m := run.map
	# names under the two ends
	UI.badge(self, b3.cam.project(b3.tile_top(0)) + Vector2(0, 46), "{start}", UI.GOLD_INK, UI.PANEL, 16)
	UI.badge(self, b3.cam.project(b3.tile_top(m.boss_id())) + Vector2(0, 58), "{crown}", Color("#6a3bb0"), UI.PANEL, 18)
	if b3.hover >= 0:
		var t: String = m.nodes[b3.hover]["type"]
		var e: Dictionary = m.nodes[b3.hover]
		var tip: String = {"rest": "Rest: heal 30% HP", "boss": "The %s: %d HP" % [m.nodes[-1]["enemy"], _foe_hp(m.boss_id())]}.get(t, "")
		if t == "fight":
			tip = "%s%s: %d HP  ·  win: %s" % ["Elite " if e["elite"] else "", e["enemy"], _foe_hp(b3.hover), _promise(b3.hover)]
			if e["elite"]:
				tip += " and a tower"
		if tip != "":
			UI.badge(self, b3.cam.project(b3.tile_top(b3.hover)) + Vector2(0, 40), tip, UI.TEXT, UI.PANEL, 15)
	# the run, in one strip: HP, level, fights won, stops left before the boss
	UI.panel(self, STRIP)
	UI.text(self, "{heart}", Vector2(STRIP.position.x + 24, STRIP.position.y + 14), 26)
	UI.pill(self, Rect2(STRIP.position + Vector2(66, 15), Vector2(330, 34)), float(run.hp) / run.max_hp, UI.COL_A, "%d / %d" % [run.hp, run.max_hp])
	var x := STRIP.position.x + 430
	for s in ["{level}%d" % run.level, "{wins}%d" % run.fights_won, "{token}%d" % run.tokens, "{go}%d{crown}" % m.boss_in()]:
		UI.text(self, s, Vector2(x, STRIP.position.y + 14), 26, UI.TEXT)
		x += UI.text_w(s, 26) + 22
	UI.help(self, mouse, ["Click a lit space in the next row; at a fork you choose the way. Monsters get more HP with every row. The picture beside a monster is a kind of space you can pick for beating it.",
		"A monster on a gold slab is an Elite: %d%% HP and a trap already built, but beating it also gives you a tower." % Balance.ELITE_HP_PCT,
		"A campfire is a Rest: it heals %d%% HP. The number before the crown is how many moves it takes to reach the boss, the Warden." % Balance.REST_HEAL_PCT])

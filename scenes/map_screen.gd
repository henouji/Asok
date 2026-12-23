extends Control
## The map: a branching path from the Entrance (left) to the boss (right), in voxels (Map3D).
## The spaces in the next row that you can reach are lit: click one to march there.
var main
var run: RunState
var vpc: SubViewportContainer
var vp: SubViewport
var b3: Map3D
var marching := false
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

## What a Fight offers for winning, e.g. "an Attack space".
func _promise(id: int) -> String:
	var k := WinPick.kind_name(run.map.nodes[id]["kind"])
	return ("an %s space" if k == "Attack" else "a %s space") % k

func _draw() -> void:
	UI.text(self, "MAP", Vector2(30, 18), 40, UI.GOLD, 4, UI.EDGE)
	UI.badge(self, Vector2(1180, 38), "Seed %d" % run.seed_value, UI.DIM, UI.PANEL, 16)
	var m := run.map
	# names under the two ends
	UI.badge(self, b3.cam.project(b3.tile_top(0)) + Vector2(0, 46), "Entrance", UI.GOLD_INK, UI.PANEL, 14)
	UI.badge(self, b3.cam.project(b3.tile_top(m.boss_id())) + Vector2(0, 58), "Boss: Warden", Color("#6a3bb0"), UI.PANEL, 15)
	if b3.hover >= 0:
		var t: String = m.nodes[b3.hover]["type"]
		var tip: String = {"fight": "Fight: a monster", "rest": "Rest: heal 30% HP", "boss": "The Warden"}.get(t, "")
		if t == "fight":
			tip += "  ·  win: " + _promise(b3.hover)
		if tip != "":
			UI.badge(self, b3.cam.project(b3.tile_top(b3.hover)) + Vector2(0, 40), tip, UI.TEXT, UI.PANEL, 15)
	# the run panel
	var pr := Rect2(30, 440, 640, 250)
	UI.panel(self, pr)
	var left := m.boss_in() - 1   # stops before the boss
	UI.text(self, "Next stop: the boss" if left <= 0 else "%d stop%s before the boss" % [left, "" if left == 1 else "s"], Vector2(54, 460), 32, UI.GOLD_INK)
	UI.text(self, "Level %d   ·   Fights won %d" % [run.level, run.fights_won], Vector2(54, 510), 20, UI.TEXT)
	UI.pill(self, Rect2(54, 548, 592, 34), float(run.hp) / run.max_hp, UI.COL_A, "HP %d / %d" % [run.hp, run.max_hp])
	UI.wrapped(self, run.message, Rect2(54, 598, 592, 80), 17, UI.DIM)
	# what to do
	var pr2 := Rect2(700, 440, 550, 250)
	UI.panel(self, pr2)
	var fights: Array = []
	var nr := 0
	for id in run.map_targets():
		if m.nodes[id]["type"] == "fight": fights.append(WinPick.kind_name(m.nodes[id]["kind"]))
		elif m.nodes[id]["type"] == "rest": nr += 1
	var head := "Marching..." if marching else ("Onward to the Warden!" if m.boss_in() == 1 else "Pick your next stop")
	UI.text(self, head, Vector2(724, 460), 28, UI.GOLD_INK)
	if not marching and m.boss_in() > 1:
		var opts: Array = []
		if fights.size() > 0:
			opts.append(("a fight (%s)" if fights.size() == 1 else "fights (%s)") % ", ".join(fights))
		if nr > 0: opts.append("a rest")
		UI.text(self, "Ahead: " + " or ".join(opts) + ".", Vector2(724, 506), 20, UI.TEXT)
	UI.wrapped(self, "Click a lit space in the next row. Each move goes one row on; at a fork you choose the way. The icon by a monster is a kind of space you can pick for beating it. Rests heal 30% HP.", Rect2(724, 548, 506, 120), 17, UI.DIM)

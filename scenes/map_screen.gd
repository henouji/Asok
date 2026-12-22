extends Control
## The map: a branching path from the Entrance (left) to the boss (right). Roll, then click
## one of the lit spaces; the links you could march along light up. Art comes later.
var main
var run: RunState
var roll_btn: Button
var reroll_btn: Button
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
	roll_btn = UI.button(self, "Roll", Rect2(760, 483, 220, 66), _roll)
	reroll_btn = UI.button(self, "Reroll", Rect2(880, 483, 160, 66), _reroll)
	refresh()

func refresh() -> void:
	roll_btn.visible = run.map_dice.is_empty() and not marching
	reroll_btn.visible = run.can_map_reroll() and not marching
	var t := run.map_targets() if not marching else {}
	b3.show_map(run.map, t, _route_links(t))
	queue_redraw()

func _roll() -> void:
	run.map_roll()
	refresh()

func _reroll() -> void:
	if run.can_map_reroll():
		run.map_reroll()
		refresh()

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

func _draw() -> void:
	UI.text(self, "MAP", Vector2(30, 18), 40, UI.GOLD, 4, UI.EDGE)
	UI.badge(self, Vector2(1180, 38), "Seed %d" % run.seed_value, UI.DIM, UI.PANEL, 16)
	var m := run.map
	var targets := run.map_targets() if not marching else {}
	# names over the ends, the die number over each lit space
	UI.badge(self, b3.cam.project(b3.tile_top(0)) + Vector2(0, 46), "Entrance", UI.GOLD_INK, UI.PANEL, 14)
	UI.badge(self, b3.cam.project(b3.tile_top(m.boss_id())) + Vector2(0, 58), "Boss: Warden", Color("#6a3bb0"), UI.PANEL, 15)
	for id in targets:
		var p := b3.cam.project(b3.tile_top(id) + Vector3(0, 1.25, 0))
		UI.badge(self, p, str(targets[id]), UI.TEXT, Color("#fff1a8"), 18)
	if b3.hover >= 0:
		var t: String = m.nodes[b3.hover]["type"]
		var tip: String = {"fight": "Fight: a monster", "rest": "Rest: heal 30% HP", "boss": "The Warden"}.get(t, "")
		if tip != "":
			UI.badge(self, b3.cam.project(b3.tile_top(b3.hover)) + Vector2(0, 40), tip, UI.TEXT, UI.PANEL, 15)
	# the run panel
	var pr := Rect2(30, 440, 640, 250)
	UI.panel(self, pr)
	var bi := m.boss_in()
	UI.text(self, "Boss in %d space%s" % [bi, "" if bi == 1 else "s"], Vector2(54, 460), 32, UI.GOLD_INK)
	UI.text(self, "Level %d   ·   Fights won %d" % [run.level, run.fights_won], Vector2(54, 510), 20, UI.TEXT)
	UI.pill(self, Rect2(54, 548, 592, 34), float(run.hp) / run.max_hp, UI.COL_A, "HP %d / %d" % [run.hp, run.max_hp])
	UI.wrapped(self, run.message, Rect2(54, 598, 592, 80), 17, UI.DIM)
	# the dice
	if marching:
		pass
	elif run.map_dice.is_empty():
		UI.text(self, "Roll a die. Reroll once if you like, then use either die.", Vector2(700, 580), 18, UI.TEXT)
	else:
		for i in run.map_dice.size():
			var r := Rect2(760 + i * 150, 470, 92, 92)
			UI.panel(self, r, Color("#fbf8f0"), 18)
			UI.text_c(self, str(run.map_dice[i]), r.get_center(), 50, UI.TEXT)
		if run.map_dice.size() == 2:
			UI.text_c(self, "or", Vector2(881, 516), 24, UI.DIM)
		var tip := "Click a lit space, or reroll." if run.can_map_reroll() else "Use either die: click a lit space."
		UI.text(self, tip, Vector2(760, 586), 20, UI.GOLD_INK)
	UI.wrapped(self, "March forward that many spaces; at a fork you choose the way. The spaces you pass are gone, and the boss stops you.", Rect2(700, 626, 540, 60), 15, UI.DIM)

extends Control
## The map: a branching path from the Entrance (left) to the boss (right). Roll, then click
## one of the lit spaces; the links you could march along light up. Art comes later.
var main
var run: RunState
var roll_btn: Button
var reroll_btn: Button
var centers: Array = []   # node id -> Vector2

const X0 := 80.0
const X1 := 1200.0
const MID_Y := 260.0
const LANE := 100.0
const NODE := Vector2(66, 48)
const END_NODE := Vector2(90, 60)

func _ready() -> void:
	var m := run.map
	var last := m.rows.size() - 1
	for id in m.nodes.size():
		var e: Dictionary = m.nodes[id]
		var w: int = m.rows[e["row"]].size()
		centers.append(Vector2(lerpf(X0, X1, float(e["row"]) / last), MID_Y + (e["col"] - (w - 1) / 2.0) * LANE))
	roll_btn = UI.button(self, "Roll", Rect2(760, 483, 220, 66), _roll)
	reroll_btn = UI.button(self, "Reroll", Rect2(880, 483, 160, 66), _reroll)
	refresh()

func refresh() -> void:
	roll_btn.visible = run.map_dice.is_empty()
	reroll_btn.visible = run.can_map_reroll()
	queue_redraw()

func _roll() -> void:
	run.map_roll()
	refresh()

func _reroll() -> void:
	if run.can_map_reroll():
		run.map_reroll()
		refresh()

func _size(id: int) -> Vector2:
	return END_NODE if run.map.nodes[id]["type"] in ["entrance", "boss"] else NODE

func _rect(id: int) -> Rect2:
	return Rect2(centers[id] - _size(id) / 2.0, _size(id))

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		for id in run.map_targets():
			if _rect(id).grow(6).has_point(ev.position):
				run.map_move(id)
				main.refresh()
				return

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
	UI.sky(self)
	UI.text(self, "MAP", Vector2(30, 18), 40, UI.GOLD, 4, UI.EDGE)
	UI.badge(self, Vector2(1180, 38), "Seed %d" % run.seed_value, UI.DIM, UI.PANEL, 16)
	var m := run.map
	var targets := run.map_targets()
	var route := _route_links(targets)
	var here_row := m.row_of(m.pos)
	# links: behind you faded, your walked steps gold, the routes you could take lit
	for i in m.nodes.size():
		for j in m.nodes[i]["next"]:
			var a: Vector2 = centers[i]
			var b: Vector2 = centers[j]
			if route.has(Vector2i(i, j)):
				Pnt.line(self, a, b, UI.EDGE, 10.0)
				Pnt.line(self, a, b, Color("#fff1a8"), 6.0)
			elif m.row_of(i) < here_row:
				Pnt.line(self, a, b, Color("#5f8fb0", 0.3), 4.0)
			else:
				Pnt.line(self, a, b, Color("#5f8fb0"), 5.0)
	# your trail, along the links you marched
	for k in range(1, m.trail.size()):
		Pnt.line(self, centers[m.trail[k - 1]], centers[m.trail[k]], UI.GOLD, 6.0)
	for id in m.nodes.size():
		var e: Dictionary = m.nodes[id]
		var r := _rect(id)
		var gone: bool = e["row"] <= here_row and not m.path.has(id)   # passed or left behind
		var fill := UI.GOLD
		var lab := "ENTRANCE"
		match e["type"]:
			"fight":
				fill = UI.COL_A; lab = "Fight"
			"rest":
				fill = UI.GOOD; lab = "Rest"
			"boss":
				fill = Color("#6a3bb0"); lab = "BOSS"
		if e["cleared"] or gone:
			fill = Color("#d8d4cc")
		if targets.has(id):
			Pnt.rrect(self, r.grow(9), 20, UI.EDGE)
			Pnt.rrect(self, r.grow(6), 18, Color("#fff1a8"))
		if gone:
			Pnt.rrect(self, r, 14, Color(fill, 0.55))
			UI.text_c(self, lab, centers[id], 15, Color(UI.DIM, 0.6))
			continue
		UI.panel(self, r, fill, 14)
		var plain: bool = e["cleared"] or e["type"] == "entrance"
		UI.text_c(self, lab, centers[id], 15 if r.size.x < 80 else 16, UI.TEXT if plain else Color.WHITE, 0 if plain else 2, UI.EDGE)
		if targets.has(id):
			UI.badge(self, r.get_center() + Vector2(0, -r.size.y / 2.0 - 16), str(targets[id]), UI.TEXT, Color("#fbf8f0"), 16)
	# the knight's marker
	var kp: Vector2 = centers[m.pos] + Vector2(0, _size(m.pos).y / 2.0 + 16)
	Pnt.circle(self, kp, 14, UI.EDGE)
	Pnt.circle(self, kp, 11, Color("#2f63b8"))
	Pnt.circle(self, kp + Vector2(0, -4), 5, Color("#e0523f"))
	# the run panel
	var pr := Rect2(30, 440, 640, 250)
	UI.panel(self, pr)
	var bi := m.boss_in()
	UI.text(self, "Boss in %d space%s" % [bi, "" if bi == 1 else "s"], Vector2(54, 460), 32, UI.GOLD_INK)
	UI.text(self, "Level %d   ·   Fights won %d" % [run.level, run.fights_won], Vector2(54, 510), 20, UI.TEXT)
	UI.pill(self, Rect2(54, 548, 592, 34), float(run.hp) / run.max_hp, UI.COL_A, "HP %d / %d" % [run.hp, run.max_hp])
	UI.wrapped(self, run.message, Rect2(54, 598, 592, 80), 17, UI.DIM)
	# the dice
	if run.map_dice.is_empty():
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

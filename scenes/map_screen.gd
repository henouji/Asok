extends Control
## The map: a branching path from the Entrance (left) to the boss (right), in voxels (Map3D).
## The spaces in the next row that you can reach are lit: click one to march there.
var main
var run: RunState
var vp: SubViewport
var b3: Map3D
var marching := false
const STRIP := Rect2(250, 638, 780, 64)
var mouse := Vector2(-100, -100)
static var instant := false   # shots / smoke tests: no march

func _ready() -> void:
	vp = Daylight.view(self, Winter.SKY if run.world == "frozen" else Daylight.SKY)
	b3 = Map3D.new()
	b3.instant = instant
	b3.hero = run.hero
	b3.winter = run.world == "frozen"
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
	if ev is InputEventMouseMotion and not Touch.is_tap(ev):
		var id := b3.pick(ev.position)
		var h := id if run.map_targets().has(id) else -1
		if h != b3.hover:
			b3.hover = h
			queue_redraw()
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var id := b3.pick(ev.position)
		if not run.map_targets().has(id):
			id = -1
		if Touch.is_tap(ev) and id != b3.hover and (id < 0 or run.map_targets().size() > 1):
			b3.hover = id   # a finger can't hover: at a fork the first tap shows what waits there
			queue_redraw()
		elif id >= 0:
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

## The piece each promised kind shows; any buff space is a gold star.
const PRIZE := {"A": "icon_cannon", "D": "icon_shield", "C": "icon_crystal"}
const PRIZE_PX := 30.0

## What a Fight still ahead gives, on a badge on the front edge of its space: in front of the monsters,
## so none of them hides it. An Elite adds a tower.
func _draw_prize(id: int) -> void:
	var e: Dictionary = run.map.nodes[id]
	if e["type"] != "fight" or e["cleared"] or e["row"] <= run.map.row_of(run.map.pos):
		return
	var n := 2 if e["elite"] else 1
	var sz := Vector2(PRIZE_PX * n + 14 + 4 * (n - 1), 34)
	var at := b3.cam.project(b3.tile_top(id)) + Vector2(0, 38)
	var r := Rect2(at - sz / 2.0, sz)
	Pnt.rrect(self, Rect2(r.position + Vector2(0, 3), r.size), 17, Color(0.1, 0.12, 0.25, 0.22))
	Pnt.rrect(self, r, 17, UI.EDGE)
	Pnt.rrect(self, r.grow(-2.5), 14.5, UI.PANEL)
	var c := Vector2(r.position.x + 7 + PRIZE_PX / 2.0, at.y)
	if PRIZE.has(e["kind"]):
		Pnt.icon(self, UI.model_image(PRIZE[e["kind"]], 168), Rect2(c - Vector2.ONE * PRIZE_PX / 2.0, Vector2.ONE * PRIZE_PX))
	else:
		Glyph.draw(self, "star", c, 24)
	if e["elite"]:
		Glyph.draw(self, "tower", c + Vector2(PRIZE_PX + 4, 0), 24)

func _draw() -> void:
	UI.text(self, "PRACTICE" if run.training else "MAP", Vector2(30, 18), 40, UI.GOLD, 4, UI.EDGE)
	if not run.training:
		UI.badge(self, Vector2(1180, 38), "{seed}%d" % run.seed_value, UI.DIM, UI.PANEL, 16)
	var m := run.map
	# names under the two ends
	UI.badge(self, b3.cam.project(b3.tile_top(0)) + Vector2(0, 46), "{start}", UI.GOLD_INK, UI.PANEL, 16)
	UI.badge(self, b3.cam.project(b3.tile_top(m.boss_id())) + Vector2(0, 58), "{crown}", Color("#6a3bb0"), UI.PANEL, 18)
	for id in m.nodes.size():
		if id != b3.hover:   # the words take its place
			_draw_prize(id)
	if b3.hover >= 0:
		var t: String = m.nodes[b3.hover]["type"]
		var e: Dictionary = m.nodes[b3.hover]
		var tip: String = {"rest": "Rest: heal 30% HP", "boss": "The %s: %d HP" % [m.nodes[-1]["enemy"], _foe_hp(m.boss_id())]}.get(t, "")
		if t == "fight":
			tip = "%s%s: %d HP  ·  win: %s" % ["Elite " if e["elite"] else "", e["enemy"], _foe_hp(b3.hover), _promise(b3.hover)]
			if e["elite"]:
				tip += " and a tower"
		if tip != "":
			if Touch.used:
				tip += "  ·  tap again to go"
			var at := b3.cam.project(b3.tile_top(b3.hover)) + Vector2(0, 40)
			var room := UI.text_w(tip, 15) / 2.0 + 20
			UI.badge(self, Vector2(clampf(at.x, room, 1280 - room), at.y), tip, UI.TEXT, UI.PANEL, 15)
	# the run, in one strip: HP, level, fights won, stops left before the boss
	UI.panel(self, STRIP)
	UI.text(self, "{heart}", Vector2(STRIP.position.x + 24, STRIP.position.y + 14), 26)
	UI.pill(self, Rect2(STRIP.position + Vector2(66, 15), Vector2(330, 34)), float(run.hp) / run.max_hp, UI.COL_A, "%d / %d" % [run.hp, run.max_hp])
	var x := STRIP.position.x + 430
	for s in ["{level}%d" % run.level, "{wins}%d" % run.fights_won, "{token}%d" % run.tokens, "{go}%d{crown}" % m.boss_in()]:
		UI.text(self, s, Vector2(x, STRIP.position.y + 14), 26, UI.TEXT)
		x += UI.text_w(s, 26) + 22
	UI.help(self, mouse, ["Click a lit space in the next row; at a fork you choose the way. Monsters get more HP with every row. The picture below a monster is a kind of space you can pick for beating it; a star is any buff space.",
		"A monster on a gold slab is an Elite: %d%% HP and a trap already built, but beating it also gives you a tower, as its badge shows." % Balance.ELITE_HP_PCT,
		"A campfire is a Rest: it heals %d%% HP. The number before the crown is how many moves it takes to reach the boss, the %s." % [Balance.REST_HEAL_PCT, Enemies.BOSSES[run.world]]])

extends Control
## The map: same layout as before (its art comes later), in the toy theme.
var main
var run: RunState
var roll_btn: Button
var reroll_btn: Button
var centers: Array = []

func _ready() -> void:
	var n := run.map.entries.size()
	for i in n:
		var a := -PI / 2.0 + TAU * i / n
		centers.append(Vector2(420, 370) + Vector2(cos(a) * 250, sin(a) * 250))
	roll_btn = UI.button(self, "Roll", Rect2(860, 340, 220, 66), _roll)
	reroll_btn = UI.button(self, "Reroll", Rect2(980, 343, 160, 66), _reroll)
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

func _targets() -> Dictionary:
	var t := {}
	for d in run.map_dice:
		t[run.map.target(d)] = d
	return t

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var t := _targets()
		for i in centers.size():
			if t.has(i) and ev.position.distance_to(centers[i]) < 40:
				run.map_move(t[i])
				main.refresh()
				return

func _draw() -> void:
	UI.sky(self)
	UI.text(self, "MAP", Vector2(30, 18), 40, UI.GOLD, 4, UI.EDGE)
	UI.badge(self, Vector2(1180, 38), "Seed %d" % run.seed_value, UI.DIM, UI.PANEL, 16)
	var m := run.map
	var targets := _targets() if not run.map_dice.is_empty() else {}
	for i in centers.size():
		var nxt: Vector2 = centers[(i + 1) % centers.size()]
		Pnt.line(self, centers[i], nxt, Color("#5f8fb0"), 6.0)
	for i in centers.size():
		var e: Dictionary = m.entries[i]
		var fill := Color("#d8d4cc")
		var lab := "ENTRANCE" if e["type"] == "entrance" else ("FIGHT" if e["type"] == "fight" else "REST")
		if not e["cleared"]:
			fill = UI.GOOD if e["type"] == "rest" else (UI.COL_A if e["type"] == "fight" else UI.GOLD)
		var r := Rect2(centers[i] - Vector2(50, 30), Vector2(100, 60))
		if targets.has(i):
			Pnt.rrect(self, r.grow(9), 22, UI.EDGE)
			Pnt.rrect(self, r.grow(6), 20, Color("#fff1a8"))
		UI.panel(self, r, fill, 16)
		UI.text_c(self, lab, centers[i], 17, Color.WHITE if not e["cleared"] and e["type"] != "entrance" else UI.TEXT,
			2 if not e["cleared"] and e["type"] != "entrance" else 0, UI.EDGE)
		if e["cleared"]:
			UI.badge(self, centers[i] + Vector2(0, 44), "cleared", UI.DIM, UI.PANEL, 13)
	# the knight's marker
	var kp: Vector2 = centers[m.pos] + Vector2(0, -46)
	Pnt.circle(self, kp, 14, UI.EDGE)
	Pnt.circle(self, kp, 11, Color("#2f63b8"))
	Pnt.circle(self, kp + Vector2(0, -4), 5, Color("#e0523f"))
	# side panel
	var pr := Rect2(780, 60, 460, 250)
	UI.panel(self, pr)
	UI.text(self, "Boss in %d clears" % m.boss_in(), Vector2(804, 80), 32, UI.GOLD_INK)
	UI.text(self, "Level %d   ·   Fights won %d" % [run.level, run.fights_won], Vector2(804, 130), 20, UI.TEXT)
	UI.pill(self, Rect2(804, 168, 412, 34), float(run.hp) / run.max_hp, UI.COL_A, "HP %d / %d" % [run.hp, run.max_hp])
	UI.wrapped(self, run.message, Rect2(804, 218, 412, 80), 17, UI.DIM)
	if run.map_dice.is_empty():
		UI.text(self, "Roll a die. Reroll once if you like, then use either die.", Vector2(790, 430), 18, UI.TEXT)
	else:
		for i in run.map_dice.size():
			var r := Rect2(860 + i * 150, 330, 92, 92)
			UI.panel(self, r, Color("#fbf8f0"), 18)
			UI.text_c(self, str(run.map_dice[i]), r.get_center(), 50, UI.TEXT)
		if run.map_dice.size() == 2:
			UI.text_c(self, "or", Vector2(981, 376), 24, UI.DIM)
		var tip := "Click the highlighted space, or reroll." if run.can_map_reroll() else "Use either die: click a highlighted space."
		UI.text(self, tip, Vector2(860, 446), 20, UI.GOLD_INK)
	UI.text(self, "Cleared spaces are skipped when counting moves.", Vector2(790, 640), 17, UI.DIM)

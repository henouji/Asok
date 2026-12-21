extends Control
var main
var run: RunState
var roll_btn: Button
var centers: Array = []

func _ready() -> void:
	var n := run.map.entries.size()
	for i in n:
		var a := -PI / 2.0 + TAU * i / n
		centers.append(Vector2(420, 360) + Vector2(cos(a) * 250, sin(a) * 250))
	roll_btn = UI.button(self, "Roll", Rect2(860, 330, 220, 64), _roll)
	refresh()

func refresh() -> void:
	roll_btn.visible = run.map_dice.is_empty()
	queue_redraw()

func _roll() -> void:
	run.map_roll()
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
			if t.has(i) and ev.position.distance_to(centers[i]) < 34:
				run.map_move(t[i])
				main.refresh()
				return

func _draw() -> void:
	Pnt.rect(self, Rect2(Vector2.ZERO, Vector2(1280, 720)), UI.BG)
	UI.text(self, "MAP", Vector2(30, 20), 28)
	UI.text(self, "Seed %d" % run.seed_value, Vector2(1100, 22), 18, UI.DIM)
	var m := run.map
	var targets := _targets() if not run.map_dice.is_empty() else {}
	for i in centers.size():
		var nxt: Vector2 = centers[(i + 1) % centers.size()]
		Pnt.line(self, centers[i], nxt, UI.DIM, 2.0)
	for i in centers.size():
		var e: Dictionary = m.entries[i]
		var col := Color(0.3, 0.3, 0.33)
		var lab := "ENTRANCE" if e["type"] == "entrance" else ("FIGHT" if e["type"] == "fight" else "REST")
		if not e["cleared"]:
			col = UI.GOOD if e["type"] == "rest" else (UI.COL_A if e["type"] == "fight" else Color(0.5, 0.5, 0.2))
		Pnt.rect(self, Rect2(centers[i] - Vector2(40, 24), Vector2(80, 48)), col)
		UI.text_c(self, lab, centers[i], 14, Color.BLACK if not e["cleared"] else UI.DIM)
		if e["cleared"]:
			UI.text_c(self, "cleared", centers[i] + Vector2(0, 36), 13, UI.DIM)
		if targets.has(i):
			Pnt.rect(self, Rect2(centers[i] - Vector2(46, 30), Vector2(92, 60)), UI.GOLD, false, 4.0)
	Pnt.circle(self, centers[m.pos] + Vector2(0, -34), 11, Color.WHITE)
	Pnt.arc(self, centers[m.pos] + Vector2(0, -34), 11, 0, TAU, 20, Color.BLACK, 2.0)
	# side panel
	Pnt.rect(self, Rect2(780, 60, 460, 240), UI.PANEL)
	UI.text(self, "Boss in %d clears" % m.boss_in(), Vector2(800, 80), 30, UI.GOLD)
	UI.text(self, "Level %d   Fights won %d" % [run.level, run.fights_won], Vector2(800, 130), 20)
	UI.bar(self, Rect2(800, 170, 400, 26), float(run.hp) / run.max_hp, Color(0.7, 0.2, 0.25), "HP %d / %d" % [run.hp, run.max_hp])
	UI.wrapped(self, run.message, Rect2(800, 215, 420, 70), 17, UI.DIM)
	if run.map_dice.is_empty():
		UI.text(self, "Roll two dice, then click a highlighted space.", Vector2(800, 420), 18, UI.DIM)
	else:
		for i in run.map_dice.size():
			var r := Rect2(860 + i * 110, 330, 90, 90)
			Pnt.rect(self, r, Color.WHITE)
			UI.text_c(self, str(run.map_dice[i]), r.get_center(), 48, Color.BLACK)
		UI.text(self, "Click a highlighted space.", Vector2(800, 450), 18, UI.GOLD)
	UI.text(self, "Cleared spaces are skipped when counting moves.", Vector2(800, 640), 16, UI.DIM)

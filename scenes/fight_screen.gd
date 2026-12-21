extends Control
## Fight: board left, status right, dice/roll/feedback/level-up cards at the bottom.
var main
var run: RunState
var c: Combat
var dyn: Array = []
var chosen := ""          # reward picked in the level-up panel, waiting for a space
var pos: Array = []       # Vector2 per board index
var box := 44.0
var last_key := ""

const TL := Vector2(90, 90)
const BR := Vector2(710, 470)

func _ready() -> void:
	refresh()

func refresh() -> void:
	c = run.combat
	var key := "%s|%s|%s" % [c.phase, str(c.offer), chosen]
	if c.phase != "levelup" and c.phase != "forge":
		chosen = ""
	if key != last_key or c.phase == "roll":
		last_key = key
		_rebuild_buttons()
	_layout()
	queue_redraw()

func _rebuild_buttons() -> void:
	for n in dyn:
		n.queue_free()
	dyn.clear()
	match c.phase:
		"roll":
			dyn.append(UI.button(self, "Roll", Rect2(40, 622, 200, 64), _on_roll))
		"won", "lost":
			dyn.append(UI.button(self, "Continue", Rect2(40, 622, 200, 64), _on_continue))
		"levelup":
			for i in c.offer.size():
				var r: String = c.offer[i]
				var b := UI.button(self, LevelUp.label(r), Rect2(40 + i * 250, 622, 235, 64), _on_card.bind(r))
				if r == chosen:
					b.add_theme_color_override("font_color", UI.GOLD)
					b.text = "> " + LevelUp.label(r) + " <"
				dyn.append(b)

func _on_roll() -> void:
	c.roll()
	main.refresh()

func _on_continue() -> void:
	run.finish_fight()
	main.refresh()

func _on_card(r: String) -> void:
	chosen = r
	last_key = ""
	refresh()

func _layout() -> void:
	# sides: list of segments between consecutive corners (entry 0 is Start = a corner)
	var n := run.board.size()
	var corner_idx: Array = []
	for i in n:
		if run.board.entries[i]["corner"]:
			corner_idx.append(i)
	var cpos := [TL, Vector2(BR.x, TL.y), BR, Vector2(TL.x, BR.y)]
	pos.clear()
	pos.resize(n)
	var min_gap := 1e9
	for s in 4:
		var a: int = corner_idx[s]
		var b: int = corner_idx[s + 1] if s < 3 else n
		var k := b - a - 1
		for j in range(a, b):
			var from: Vector2 = cpos[s]
			var to: Vector2 = cpos[(s + 1) % 4]
			pos[j] = from.lerp(to, float(j - a) / float(k + 1))
		min_gap = minf(min_gap, from_gap(cpos[s], cpos[(s + 1) % 4], k))
	box = clampf(min_gap * 0.85, 26.0, 44.0)

func from_gap(a: Vector2, b: Vector2, k: int) -> float:
	return a.distance_to(b) / float(k + 1)

func _targets() -> Dictionary:
	# board index -> option (cheapest)
	var t := {}
	if c.phase == "pick":
		for o in c.options():
			var cur = t.get(o["target"])
			if cur == null or o["cost"] < cur["cost"]:
				t[o["target"]] = o
	return t

func _place_targets() -> Array:
	var ids: Array = []
	if c.phase == "levelup" and chosen != "":
		ids = LevelUp.targets(chosen, run.board, run.board.player_id)
	elif c.phase == "forge":
		ids = LevelUp.targets("upgrade", run.board)
	return ids

func _gui_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	var hit := -1
	var best := box * 0.75
	for i in pos.size():
		var d: float = ev.position.distance_to(pos[i])
		if d < best:
			best = d
			hit = i
	if hit < 0:
		return
	if c.phase == "pick":
		var t := _targets()
		if t.has(hit):
			c.play(t[hit])
			main.refresh()
	elif c.phase == "levelup" and chosen != "":
		if c.choose_reward(chosen, run.board.id_at(hit)):
			chosen = ""
			main.refresh()
	elif c.phase == "forge":
		if c.choose_forge(run.board.id_at(hit)):
			main.refresh()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 720)), UI.BG)
	_draw_board()
	_draw_status()
	_draw_bottom()

func _space_color(e: Dictionary) -> Color:
	if e["corner"]:
		return Color(0.25, 0.6, 0.35) if e["type"] == "start" else Color(0.28, 0.28, 0.32)
	match e["type"]:
		"A": return UI.COL_A
		"D": return UI.COL_D
	return UI.COL_C

func _draw_board() -> void:
	var b := run.board
	# ring line
	for i in pos.size():
		draw_line(pos[i], pos[(i + 1) % pos.size()], Color(0.3, 0.32, 0.38), 3.0)
	var targets := _targets()
	var place := _place_targets()
	for i in pos.size():
		var e: Dictionary = b.entries[i]
		var sz := box + (10.0 if e["corner"] else 0.0)
		var r := Rect2(pos[i] - Vector2(sz, sz) / 2.0, Vector2(sz, sz))
		draw_rect(r, _space_color(e))
		var label := ""
		if e["corner"]:
			label = "START" if e["type"] == "start" else ("-" if e["type"] == "empty" else Board.CORNERS[e["type"]]["name"].substr(0, 5))
		else:
			label = e["type"] + ("+" if e["up"] else "")
		UI.text_c(self, label, pos[i], 20 if not e["corner"] else 13, Color.WHITE)
		if e["up"]:
			draw_rect(r, UI.GOLD, false, 3.0)
		if c.rot.has(e["id"]):
			draw_line(r.position, r.end, Color(1, 0.1, 0.1), 3.0)
			draw_line(Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), Color(1, 0.1, 0.1), 3.0)
		if c.lock.has(e["id"]):
			draw_rect(r, Color(0.5, 0.5, 0.5, 0.75))
			UI.text_c(self, "L%d" % c.lock[e["id"]], pos[i], 20, Color.WHITE)
		if targets.has(i):
			var o: Dictionary = targets[i]
			var col: Color = UI.GOLD if o["cost"] == 0 else UI.NUDGE
			draw_rect(r.grow(5), col, false, 4.0)
			if o["cost"] > 0:
				UI.text_c(self, "-1 Charge", pos[i] + Vector2(0, -sz / 2.0 - 12), 13, UI.NUDGE)
		if e["id"] in place:
			draw_rect(r.grow(5), UI.GOOD, false, 4.0)
	# token
	var pi := b.player_index()
	draw_circle(pos[pi] + Vector2(0, -box / 2.0 - 4), 9, Color.WHITE)
	draw_arc(pos[pi] + Vector2(0, -box / 2.0 - 4), 9, 0, TAU, 20, Color.BLACK, 2.0)
	# centre hint
	var hint := ""
	match c.phase:
		"roll": hint = "Roll the dice to start your turn."
		"pick": hint = "Click a highlighted space.\nYellow = a die. Blue = a die nudged by 1 (costs 1 Charge)."
		"levelup":
			hint = "LEVEL UP: pick a card below." if chosen == "" else _place_hint()
		"forge": hint = "Forge: click a green space to upgrade it."
		"won": hint = "Victory!"
		"lost": hint = "You fell."
	UI.wrapped(self, hint, Rect2(170, 200, 480, 120), 20, UI.GOLD)
	var cnt := b.counts()
	UI.text(self, "Board: %d spaces   A %d  D %d  C %d" % [b.space_count(), cnt["A"], cnt["D"], cnt["C"]],
		Vector2(170, 340), 16, UI.DIM)
	UI.text(self, "Rot (red X): 2 damage.  Lock (L): dead for 2 landings.", Vector2(170, 365), 14, UI.DIM)

func _place_hint() -> String:
	match chosen:
		"remove": return "Click a green space to REMOVE it."
		"upgrade": return "Click a green space to UPGRADE it (+)."
		"corner_shrine", "corner_forge": return "Click a green empty corner to install it.\nShrine: pass heal 2, land heal 25%.\nForge: pass +1 Charge, land = upgrade a space."
	return "Click a green space: the new space goes right after it."

func _draw_status() -> void:
	draw_rect(Rect2(790, 30, 450, 500), UI.PANEL)
	UI.text(self, "Seed %d" % run.seed_value, Vector2(1090, 38), 15, UI.DIM)
	UI.text(self, "YOU   Level %d" % run.level, Vector2(810, 40), 22)
	UI.bar(self, Rect2(810, 76, 410, 26), float(run.hp) / run.max_hp, Color(0.7, 0.2, 0.25), "HP %d / %d" % [run.hp, run.max_hp])
	UI.text(self, "Block %d" % run.block, Vector2(810, 116), 20, UI.COL_D.lightened(0.3))
	UI.text(self, "Charge", Vector2(950, 116), 20, UI.COL_C.lightened(0.3))
	UI.pips(self, Vector2(1030, 114), run.charge, Balance.CHARGE_CAP)
	draw_line(Vector2(810, 160), Vector2(1220, 160), UI.DIM, 1.0)
	UI.text(self, c.enemy_name.to_upper() + (" (BOSS)" if c.is_boss else ""), Vector2(810, 176), 22)
	UI.bar(self, Rect2(810, 212, 410, 26), float(maxi(c.enemy_hp, 0)) / c.enemy_max, Color(0.55, 0.25, 0.6), "HP %d / %d" % [maxi(c.enemy_hp, 0), c.enemy_max])
	UI.text(self, "Block %d" % c.enemy_block, Vector2(810, 252), 20, UI.COL_D.lightened(0.3))
	if c.phase != "won" and c.phase != "lost":
		UI.text(self, "Next: " + Enemies.describe(c.intent()), Vector2(810, 292), 22, UI.GOLD)
	UI.text(self, "Turn %d   Fights won %d" % [c.turns + 1, run.fights_won], Vector2(810, 340), 16, UI.DIM)
	var rem := ""
	if c.rot.size() > 0:
		rem += "Rot spaces: %d  " % c.rot.size()
	if c.lock.size() > 0:
		rem += "Locked: %d" % c.lock.size()
	UI.text(self, rem, Vector2(810, 366), 16, UI.DIM)

func _draw_bottom() -> void:
	draw_rect(Rect2(Vector2(0, 545), Vector2(1280, 175)), Color(0.08, 0.08, 0.1))
	if c.phase == "pick":
		for i in c.dice.size():
			var r := Rect2(40 + i * 90, 612, 74, 74)
			draw_rect(r, Color.WHITE)
			UI.text_c(self, str(c.dice[i]), r.get_center(), 44, Color.BLACK)
		UI.text(self, "Pick a die by clicking its target on the board.", Vector2(230, 640), 17, UI.DIM)
	elif c.phase == "roll":
		UI.text(self, "Your turn.", Vector2(260, 640), 20, UI.DIM)
	UI.wrapped(self, c.log, Rect2(40, 553, 1200, 50), 19, UI.TEXT)

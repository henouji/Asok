extends Control
## Fight: board left, status right, dice/roll/log/reward cards at the bottom.
var main
var run: RunState
var c: Combat
var dyn: Array = []
var chosen := ""          # reward picked in the reward panel, waiting for a space
var pos: Array = []       # Vector2 per board index
var out_dir: Array = []   # Vector2 per board index: which way is "outside the ring"
var box := 44.0
var last_key := ""

const TL := Vector2(100, 90)
const BR := Vector2(680, 470)
const ENEMY := Color(0.88, 0.35, 0.95)

func _ready() -> void:
	refresh()

func refresh() -> void:
	c = run.combat
	if c == null:
		return
	if c.phase != "reward" and c.phase != "forge":
		chosen = ""
	var key := "%s|%s|%s|%d" % [c.phase, str(c.offer), chosen, c.banked]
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
			var lab := "Continue"
			if c.phase == "won" and c.banked > 0 and not c.is_boss:
				lab = "Rewards (%d)" % c.banked
			dyn.append(UI.button(self, lab, Rect2(40, 622, 200, 64), _on_continue))
		"reward":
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
	var n := run.board.size()
	var corner_idx: Array = []
	for i in n:
		if run.board.entries[i]["corner"]:
			corner_idx.append(i)
	var cpos := [TL, Vector2(BR.x, TL.y), BR, Vector2(TL.x, BR.y)]
	var outs := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
	pos.clear()
	pos.resize(n)
	out_dir.clear()
	out_dir.resize(n)
	var min_gap := 1e9
	for s in 4:
		var a: int = corner_idx[s]
		var b: int = corner_idx[s + 1] if s < 3 else n
		var k := b - a - 1
		for j in range(a, b):
			var from: Vector2 = cpos[s]
			var to: Vector2 = cpos[(s + 1) % 4]
			pos[j] = from.lerp(to, float(j - a) / float(k + 1))
			out_dir[j] = outs[s]
		min_gap = minf(min_gap, cpos[s].distance_to(cpos[(s + 1) % 4]) / float(k + 1))
	# corners point diagonally out; use the side they start
	box = clampf(min_gap * 0.8, 26.0, 44.0)

func _targets() -> Dictionary:
	# board index where the move really stops (a Wall can stop it early) -> option (cheapest)
	var t := {}
	if c.phase == "pick":
		for o in c.options():
			var land: int = c.preview(o["steps"])["landed"]
			var cur = t.get(land)
			if cur == null or o["cost"] < cur["cost"]:
				t[land] = o
	return t

func _place_targets() -> Array:
	var ids: Array = []
	if c.phase == "reward" and chosen != "":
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
	elif c.phase == "reward" and chosen != "":
		if c.choose_reward(chosen, run.board.id_at(hit)):
			chosen = ""
			if c.phase == "won" and c.banked == 0:
				run.finish_fight()   # last reward picked: on to the map
			main.refresh()
	elif c.phase == "forge":
		if c.choose_forge(run.board.id_at(hit)):
			main.refresh()

func _draw() -> void:
	c = run.combat
	if c == null:
		return
	if pos.size() != run.board.size():
		_layout()
	Pnt.rect(self, Rect2(Vector2.ZERO, Vector2(1280, 720)), UI.BG)
	_draw_board()
	_draw_status()
	_draw_bottom()

func _space_color(e: Dictionary) -> Color:
	if e["corner"]:
		return Color(0.25, 0.6, 0.35) if e["type"] == "start" else Color(0.28, 0.28, 0.32)
	match e["type"]:
		"A": return UI.COL_A
		"D": return UI.COL_D
		"C": return UI.COL_C
	return UI.BG

const HZ_COL := {
	"spikes": Color(0.55, 0.12, 0.12), "big_spikes": Color(0.38, 0.05, 0.05),
	"rot": Color(0.4, 0.42, 0.12), "ooze": Color(0.1, 0.45, 0.42), "wall": Color(0.45, 0.42, 0.38),
}
const HZ_SHORT := {"spikes": "SPIKES", "big_spikes": "BIG SP", "rot": "ROT", "ooze": "OOZE", "wall": "WALL"}

func _hz_numbers(h: Dictionary) -> String:
	match h["kind"]:
		"wall": return "stop" if h["land"] == 0 else "stop %d" % h["land"]
		"ooze": return "no nudge" if h["land"] == 0 else "%d/%d" % [h["pass"], h["land"]]
	return "%d/%d" % [h["pass"], h["land"]]

## Text placed just outside the ring next to entry i (lines stacked away from the board).
func _outside_text(i: int, lines: Array, cols: Array) -> void:
	var f := ThemeDB.fallback_font
	var fs := 14
	var lh := 16.0
	var d: Vector2 = out_dir[i]
	var half := box / 2.0 + 12.0
	for k in lines.size():
		var s: String = lines[k]
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p: Vector2
		var total := lh * lines.size()
		if d == Vector2.UP:
			p = pos[i] + Vector2(-w / 2.0, -half - total + k * lh)
		elif d == Vector2.DOWN:
			p = pos[i] + Vector2(-w / 2.0, half + k * lh)
		elif d == Vector2.LEFT:
			p = pos[i] + Vector2(-half - w, -total / 2.0 + k * lh)
		else:
			p = pos[i] + Vector2(half, -total / 2.0 + k * lh)
		UI.text(self, s, p, fs, cols[k])

func _draw_board() -> void:
	var b := run.board
	for i in pos.size():
		Pnt.line(self, pos[i], pos[(i + 1) % pos.size()], Color(0.3, 0.32, 0.38), 3.0)
	var targets := _targets()
	var place := _place_targets()
	for i in pos.size():
		var e: Dictionary = b.entries[i]
		var id: int = e["id"]
		var sz := box + (10.0 if e["corner"] else 0.0)
		var r := Rect2(pos[i] - Vector2(sz, sz) / 2.0, Vector2(sz, sz))
		var h = c.hazards.get(id)
		if not e["corner"] and e["type"] == "P":
			if h != null:
				Pnt.rect(self, r, HZ_COL[h["kind"]])
				UI.text_c(self, HZ_SHORT[h["kind"]], pos[i] + Vector2(0, -8), 11, Color.WHITE)
				UI.text_c(self, _hz_numbers(h), pos[i] + Vector2(0, 9), 13 if h["kind"] != "ooze" else 9, UI.GOLD)
			else:
				Pnt.rect(self, r, UI.BG)
			Pnt.rect(self, r, Color(0.65, 0.67, 0.72), false, 2.0)
		else:
			Pnt.rect(self, r, _space_color(e))
			var label := ""
			if e["corner"]:
				label = "START" if e["type"] == "start" else ("-" if e["type"] == "empty" else Board.CORNERS[e["type"]]["name"].to_upper())
			else:
				label = e["type"] + ("+" if e["up"] else "")
			UI.text_c(self, label, pos[i], 20 if not e["corner"] else 12, Color.WHITE)
			if e["up"]:
				Pnt.rect(self, r, UI.GOLD, false, 3.0)
			if b.primed(i):
				# primed Attack: a small Charge-coloured triangle in the top-left corner
				var p0 := r.position
				Pnt.poly(self, PackedVector2Array([p0, p0 + Vector2(14, 0), p0 + Vector2(0, 14)]), UI.COL_C.lightened(0.35))
		if c.lock.has(id):
			Pnt.rect(self, r, Color(0.5, 0.5, 0.5, 0.95))
			UI.text_c(self, "L%d" % c.lock[id], pos[i], 20, Color.WHITE)
		if id == c.target_id and c.phase != "won" and c.phase != "lost":
			Pnt.rect(self, r.grow(9), ENEMY, false, 3.0)
		if id == c.event_id:
			var ec := r.position + Vector2(sz, 0)
			Pnt.circle(self, ec, 12, UI.GOLD)
			Pnt.arc(self, ec, 12, 0, TAU, 20, Color.BLACK, 2.0)
			UI.text_c(self, "?", ec, 18, Color.BLACK)
		if targets.has(i):
			var o: Dictionary = targets[i]
			var col: Color = UI.GOLD if o["cost"] == 0 else UI.NUDGE
			Pnt.rect(self, r.grow(5), col, false, 4.0)
			var pv := c.preview(o["steps"])
			var lines: Array = []
			var cols: Array = []
			if pv["wall"]:
				lines.append("Wall: stop")
				cols.append(UI.TEXT)
			if pv["total"] > 0:
				lines.append("-%d HP" % pv["total"])
				cols.append(Color(1.0, 0.45, 0.45))
			else:
				lines.append("safe")
				cols.append(UI.GOOD)
			if o["cost"] > 0:
				lines.append("-1 Charge")
				cols.append(UI.NUDGE)
			_outside_text(i, lines, cols)
		if id in place:
			Pnt.rect(self, r.grow(5), UI.GOOD, false, 4.0)
	# token: on the inner side of the space
	var pi := b.player_index()
	var tp: Vector2 = pos[pi] - out_dir[pi] * (box / 2.0 + 12.0)
	Pnt.circle(self, tp, 9, Color.WHITE)
	Pnt.arc(self, tp, 9, 0, TAU, 20, Color.BLACK, 2.0)
	# centre: hint, board counts, legend
	var hint := ""
	match c.phase:
		"roll": hint = "Roll the dice to start your turn."
		"pick":
			hint = "Click a highlighted space. Yellow = a die. Blue = nudged by 1 (costs 1 Charge). The red number is the damage that move takes."
			if c.double_now:
				hint = "DOUBLE STEP: " + ("move by one die, then the other." if c.dice.size() == 2 else "now move by the other die.")
		"reward":
			hint = "LEVEL REWARD: pick a card below." if chosen == "" else _place_hint()
		"forge": hint = "Forge: click a green space to upgrade it."
		"won": hint = "Victory!" + (" Pick your rewards." if c.banked > 0 and not c.is_boss else "")
		"lost": hint = "You fell."
	UI.wrapped(self, hint, Rect2(150, 150, 480, 110), 19, UI.GOLD)
	var cnt := b.counts()
	UI.text(self, "Board: %d spaces   A %d  D %d  C %d  plots %d" % [b.space_count(), cnt["A"], cnt["D"], cnt["C"], cnt["P"]],
		Vector2(150, 285), 16, UI.DIM)
	var legend := [
		"Outline = empty plot. Enemies build hazards on plots.",
		"Hazard numbers: pass / land damage.",
		"Purple frame = where the enemy builds next.",
		"? = event space: land on it to draw a card.",
		"Triangle = primed Attack (keeps 1 Charge).",
	]
	for k in legend.size():
		UI.text(self, legend[k], Vector2(150, 312 + k * 19), 14, UI.DIM)

func _place_hint() -> String:
	match chosen:
		"demolish": return "Click a green space or plot to DEMOLISH it."
		"upgrade": return "Click a green space to UPGRADE it (+)."
		"expand": return "Click a green space: a new empty plot goes right after it."
		"corner_shrine", "corner_forge": return "Click a green empty corner to install it.\nShrine: pass heal 2, land heal 25%.\nForge: pass +1 Charge, land = upgrade a space."
	return "Click a green plot to fill it."

func _draw_status() -> void:
	Pnt.rect(self, Rect2(790, 30, 450, 500), UI.PANEL)
	UI.text(self, "Seed %d" % run.seed_value, Vector2(1100, 38), 15, UI.DIM)
	UI.text(self, "YOU   Level %d" % run.level, Vector2(810, 40), 22)
	UI.bar(self, Rect2(810, 76, 410, 26), float(run.hp) / run.max_hp, Color(0.7, 0.2, 0.25), "HP %d / %d" % [run.hp, run.max_hp])
	UI.text(self, "Block %d" % run.block, Vector2(810, 112), 20, UI.COL_D.lightened(0.3))
	UI.text(self, "Charge", Vector2(950, 112), 20, UI.COL_C.lightened(0.3))
	UI.pips(self, Vector2(1030, 110), run.charge, Balance.CHARGE_CAP)
	UI.text(self, "Levels banked: %d" % c.banked, Vector2(810, 140), 18, UI.GOLD if c.banked > 0 else UI.DIM)
	var flags := ""
	if c.no_nudge and c.phase == "pick": flags += "Ooze: no nudge this turn.  "
	if c.ooze_next: flags += "Ooze: no nudge next turn.  "
	if c.double_next: flags += "Double Step next turn."
	UI.text(self, flags, Vector2(1000, 142), 14, UI.NUDGE)
	Pnt.line(self, Vector2(810, 170), Vector2(1220, 170), UI.DIM, 1.0)
	UI.text(self, c.enemy_name.to_upper() + (" (BOSS)" if c.is_boss else ""), Vector2(810, 180), 22, ENEMY.lightened(0.2))
	UI.bar(self, Rect2(810, 214, 410, 26), float(maxi(c.enemy_hp, 0)) / c.enemy_max, Color(0.55, 0.25, 0.6), "HP %d / %d" % [maxi(c.enemy_hp, 0), c.enemy_max])
	if c.phase != "won" and c.phase != "lost" and c.phase != "reward":
		UI.text(self, "Next: " + c.intent_text(), Vector2(810, 250), 22, ENEMY.lightened(0.3))
		if c.target_id >= 0:
			UI.text(self, "on the plot in the purple frame", Vector2(810, 280), 15, UI.DIM)
	UI.text(self, "Turn %d   Fights won %d   Hazards %d" % [c.turns + 1, run.fights_won, c.hazards.size()],
		Vector2(810, 306), 16, UI.DIM)
	# event cards drawn this turn
	if not c.cards_this_turn.is_empty():
		var top := 340.0
		Pnt.rect(self, Rect2(806, top, 418, 180), Color(0.26, 0.23, 0.12))
		Pnt.rect(self, Rect2(806, top, 418, 180), UI.GOLD, false, 2.0)
		UI.text(self, "EVENT CARD" + ("S" if c.cards_this_turn.size() > 1 else ""), Vector2(820, top + 8), 16, UI.GOLD)
		var y := top + 34
		for card in c.cards_this_turn:
			UI.text(self, EventCards.title(card), Vector2(820, y), 20, UI.TEXT)
			UI.wrapped(self, EventCards.text(card), Rect2(820, y + 24, 395, 40), 15, UI.DIM)
			y += 46 if c.cards_this_turn.size() > 2 else 62
	elif c.lock.size() > 0:
		UI.text(self, "Locked spaces: %d (L = landings left)" % c.lock.size(), Vector2(810, 340), 16, UI.DIM)

func _draw_bottom() -> void:
	Pnt.rect(self, Rect2(Vector2(0, 545), Vector2(1280, 175)), Color(0.08, 0.08, 0.1))
	if c.phase == "pick":
		for i in c.dice.size():
			var r := Rect2(40 + i * 90, 612, 74, 74)
			Pnt.rect(self, r, Color.WHITE)
			UI.text_c(self, str(c.dice[i]), r.get_center(), 44, Color.BLACK)
		UI.text(self, "Pick a die by clicking its target on the board.", Vector2(230, 640), 17, UI.DIM)
	elif c.phase == "roll":
		UI.text(self, "Your turn.", Vector2(260, 640), 20, UI.DIM)
	elif c.phase == "reward":
		UI.text(self, "Level reward: %d left" % c.banked, Vector2(800, 640), 18, UI.GOLD)
	UI.wrapped(self, c.log, Rect2(40, 551, 1200, 60), 16, UI.TEXT)

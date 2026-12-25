class_name Tutorial
extends Control
## The tutorial of a new run: the knight says one short thing at a time, when it first matters, with an
## arrow at what it is about. It lies over the run screens and changes no rules. (The first dice of a
## tutorial run are set, see RunState.begin_tutorial, so that the first turns show Charge, a reroll and
## a big shot.)
##
## LESSONS, first to last: the first one not learned yet whose time has come is shown. An "info" lesson
## waits for a click; the others ask for something and go once it is done. What is learned is kept in
## run.lessons, so it is saved with the run.

const LESSONS := [
	["path", ""], ["goal", "info"], ["roll", ""], ["move", ""], ["trap", "info"], ["keg", "info"], ["reroll", ""],
	["either", ""], ["intent", "info"], ["lap", "info"], ["block", "info"], ["nudge", ""], ["event", ""],
	["card", ""], ["place", ""], ["level", ""], ["elite", "info"], ["end", "info"]]

const FightScreen := preload("res://scenes/fight_screen.gd")
const W := 384.0
const TEXT_SIZE := 18
const LINE_H := 27.0
const FACE := 60.0
## Where the bubble may lie, best first: beside the ring, clear of the plates, the cards and the buttons.
const DOCKS := {
	"map": [Vector2(880, 486)],
	"fight": [Vector2(880, 540), Vector2(16, 500), Vector2(16, 130)],
	"cards": [Vector2(16, 124)],
}
## A click that was meant to speed up the playback must not close a bubble that just came.
const DEAF := 0.45

var main
var shown := ""           # the lesson on screen, "" = none
var said := ""
var _asked := ""           # the last lesson shown, learned once its moment is over
var _run: RunState = null
var _lines: Array = []
var _at := Vector2.ZERO   # what the arrow points at
var _dock := 0
var _age := 0.0
var _skip: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_skip = UI.button(self, "Skip tutorial", Rect2(0, 0, 126, 32), skip)
	_skip.add_theme_font_size_override("font_size", 15)
	ToyTheme.plain(_skip)
	_skip.focus_mode = Control.FOCUS_NONE
	_hide()

func _process(dt: float) -> void:
	_age += dt
	if main.run != _run:   # another run, or none
		_run = main.run
		_asked = ""
	if _busy():
		if shown != "":
			_hide()
		return
	if _asked != "" and not _is_due(_asked):   # done as asked
		_learn(_asked)
		_asked = ""
	var now := _next()
	if now == "":
		_hide()
		return
	if now != shown:
		_show(now)
	_say_now()
	queue_redraw()

## No run, no tutorial, or something is still moving.
func _busy() -> bool:
	if main.run == null or not main.run.tutorial:
		return true
	match main.kind:
		"map": return main.screen.marching
		"fight": return main.screen.playing or main.run.combat == null
	return true

func _next() -> String:
	for l in LESSONS:
		if not main.run.lessons.has(l[0]) and _is_due(l[0]):
			return l[0]
	return ""

func _learn(id: String) -> void:
	if not main.run.lessons.has(id):
		main.run.lessons.append(id)

func _is_info(id: String) -> bool:
	for l in LESSONS:
		if l[0] == id:
			return l[1] == "info"
	return false

func _show(id: String) -> void:
	shown = id
	_asked = id
	_age = 0.0
	_dock = 0
	visible = true
	# an info lesson takes the next click, wherever it is; the others let clicks through
	mouse_filter = Control.MOUSE_FILTER_STOP if _is_info(id) else Control.MOUSE_FILTER_IGNORE

func _hide() -> void:
	shown = ""
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## The click on an info lesson.
func _next_click() -> void:
	if _age < DEAF:
		return
	_learn(shown)
	if shown == "end":   # the next run starts without it; what comes up later in this one is still told
		Settings.tutorial = false
		Settings.save()
	SaveFile.write(main.run)
	_hide()

func skip() -> void:
	set_on(main, false)
	_hide()

## The switch in the options, and Skip. Switched on during a run, it starts over.
static func set_on(m, on: bool) -> void:
	Settings.tutorial = on
	Settings.save()
	if m.run != null and m.run.phase in m.IN_RUN:
		m.run.tutorial = on
		m.run.lessons = []
		SaveFile.write(m.run)

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		_next_click()
		accept_event()

func _unhandled_input(ev: InputEvent) -> void:
	if shown != "" and _is_info(shown) and ev.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_next_click()

# ---------------------------------------------------------------- when, what and where

## Whether the moment for a lesson is here.
func _is_due(id: String) -> bool:
	var r: RunState = main.run
	var c := r.combat
	if main.kind == "map":
		match id:
			"path": return r.fights_won == 0 and r.map.pos == 0
			"elite": return r.fights_won > 0 and _elite() >= 0
			"end": return r.fights_won > 0
		return false
	if main.kind != "fight" or c == null:
		return false
	match c.phase:
		"roll":
			match id:
				"goal": return c.turns == 0
				"roll": return true
				"trap": return _trap() >= 0
				"keg": return r.charge > 0
				"intent": return c.turns >= 2 and c.target_id >= 0
				"lap": return c.banked > 0
				"block": return r.block > 0
		"pick":
			match id:
				"move": return true
				"reroll": return c.can_reroll() and _is_dud(_free_target())
				"either": return c.rerolled
				"nudge": return _nudge_target() >= 0
				"event": return _targets().has(r.board.index_of(c.event_id))
		"win_pick":
			match id:
				"card": return main.screen.chosen == ""
				"place": return main.screen.chosen != ""
		"reward":
			return id == "level" and not c.tower_due and main.screen.chosen == ""
	return false

func _targets() -> Dictionary:
	return main.screen._targets()

## The space the first die leads to without a nudge.
func _free_target() -> int:
	for i in _targets():
		if _targets()[i]["cost"] == 0:
			return i
	return -1

func _nudge_target() -> int:
	for i in _targets():
		if _targets()[i]["cost"] > 0:
			return i
	return -1

## An Attack in reach without a nudge, or -1.
func _shot() -> int:
	for i in _targets():
		if _targets()[i]["cost"] == 0 and main.run.board.entry(i)["type"] == "A":
			return i
	return -1

## Landing there gives nothing.
func _is_dud(i: int) -> bool:
	return i >= 0 and main.run.board.entry(i)["type"] in ["P", "empty"] and main.run.board.id_at(i) != main.run.combat.event_id

## A trap with damage, or -1. Returns its board index.
func _trap() -> int:
	var c: Combat = main.run.combat
	for id in c.hazards:
		if c.hazards[id]["pass"] > 0:
			return main.run.board.index_of(id)
	return -1

func _elite() -> int:
	for i in main.run.map.nodes.size():
		if main.run.map.nodes[i]["elite"] and main.run.map.row_of(i) > main.run.map.row_of(main.run.map.pos):
			return i
	return -1

func _on_wall(i: int) -> Vector2:
	return main.screen.screen_pos_of(i) + Vector2(0, -16)

## What landing on space i gives, e.g. "a {keg} of powder" ("" = nothing to tell).
func _gift(i: int) -> String:
	match main.run.board.entry(i)["type"]:
		"A": return "a cannon shot for %d{hit}" % (Balance.ATTACK_BASE + Balance.ATTACK_PER_CHARGE * main.run.charge)
		"D": return "cover, +%d{shield}" % Balance.DEFEND_BLOCK
		"C": return "a {keg} of powder"
	return ""

## The words and the arrow of the lesson on screen; the numbers follow the game.
func _say_now() -> void:
	var r: RunState = main.run
	var c := r.combat
	var s = main.screen
	var t := ""
	var at := Vector2.ZERO
	match shown:
		"path":
			t = "Click a lit space to fight the monster on it. The picture beside it is what you win."
			at = s.b3.cam.project(s.b3.tile_top(r.map_targets()[0])) + Vector2(0, -52)
		"goal":
			t = "The %s is inside your castle! March along the wall and fire at it until it falls." % c.enemy_name
			at = FightScreen.FOE.get_center() + Vector2(-20, FightScreen.FOE.size.y / 2.0)
		"roll":
			t = "Your turn: click the {die} to roll."
			at = Vector2(FightScreen.ROLL.get_center().x, FightScreen.ROLL.position.y)
		"move":
			var i := _free_target()
			t = "Now click the glowing space to march there. You get what you land on" + (": here, %s." % _gift(i) if _gift(i) != "" else ".")
			at = _on_wall(i)
		"trap":
			var h: Dictionary = c.hazards[r.board.id_at(_trap())]
			t = "The monster built a trap: -%d{heart} if you march past it, -%d{heart} if you land on it." % [h["pass"], h["land"]]
			at = _on_wall(_trap())
		"keg":
			t = "You have powder. Each {keg} adds %d{hit} to your next cannon shot." % Balance.ATTACK_PER_CHARGE
			at = Vector2(FightScreen.KEG_X, FightScreen.HERO.end.y)
		"reroll":
			t = "That space is empty and does nothing. Spend a {token} to roll again."
			at = Vector2(FightScreen.ROLL.get_center().x, FightScreen.ROLL.position.y)
		"either":
			t = "Use either die: click the space you like better."
			at = _on_wall(_shot() if _shot() >= 0 else _free_target())
			if _shot() >= 0:
				t = "Use either die. This one is %s%s!" % [_gift(_shot()), ", powder included" if r.charge > 0 else ""]
		"intent":
			t = "This is the monster's next move. The dashed line shows where."
			at = Vector2(s.intent_rect.get_center().x, s.intent_rect.position.y)
		"lap":
			t = "You passed Start! Each lap gives +%d max {heart} and a {token} now, and a {star} to spend after the fight." % Balance.LEVEL_MAX_HP
			at = Vector2(FightScreen.FACE.end.x, FightScreen.HERO.end.y)
		"block":
			t = "Block {shield} takes trap damage for you. Half of it stays after each move."
			at = Vector2(FightScreen.BAR.end.x - 40, FightScreen.HERO.end.y)
		"nudge":
			t = "Blue spaces are one step off your roll. Going there costs a {keg} of powder."
			at = _on_wall(_nudge_target())
		"event":
			t = "The gold sign moves every turn. Land on it to draw a random card."
			at = _on_wall(r.board.index_of(c.event_id))
		"card":
			t = "You won! Your board is your deck, so take a new space for it."
		"place":
			t = "Click a green space to place it."
			if "Gold" in s._place_hint():
				t = "Click a green or gold space to place it. Gold makes three of a kind {set} with a bonus for landing on any of them."
		"level":
			t = "This one is for your lap. A level-up changes the ring you have."
		"elite":
			t = "A gold slab is an Elite: harder, but it also pays a tower {tower} for the wall. A campfire heals."
			at = s.b3.cam.project(s.b3.tile_top(_elite())) + Vector2(0, -62)
		"end":
			t = "Those are the basics. Now reach the boss and beat it! For help, point at anything, or at the ? here."
			at = UI.HELP.get_center() + Vector2(0, -UI.HELP.size.y / 2.0)
	_at = at
	if t != said:
		said = t
		_lines = _wrap(t, W - FACE - 44)
	_place()

## Text with glyphs in it, cut into lines.
static func _wrap(t: String, w: float) -> Array:
	var out: Array = [""]
	for word in t.split(" "):
		var longer: String = word if out[-1] == "" else out[-1] + " " + word
		if UI.text_w(longer, TEXT_SIZE) > w and out[-1] != "":
			out.append(word)
		else:
			out[-1] = longer
	return out

# ---------------------------------------------------------------- the bubble

func _docks() -> Array:
	if main.kind == "map":
		return DOCKS["map"]
	return DOCKS["cards"] if main.run.combat.phase in ["win_pick", "reward"] else DOCKS["fight"]

func _box(k: int) -> Rect2:
	return Rect2(_docks()[k], Vector2(W, maxf(_lines.size() * LINE_H, FACE) + 66))

func _place() -> void:
	var n := _docks().size()
	_dock = mini(_dock, n - 1)
	if not _is_clear(_box(_dock)):   # it stays where it is unless it is in the way
		for k in n:
			if _is_clear(_box(k)):
				_dock = k
				break
	var b := _box(_dock)
	_skip.position = Vector2(b.position.x + 16, b.end.y - 44)

## Nothing you need is under it: the arrow's place and the spaces you can go to.
func _is_clear(b: Rect2) -> bool:
	var spots: Array = [_at]
	if main.kind == "fight" and main.run.combat.phase == "pick":
		for i in _targets():
			spots.append(main.screen.screen_pos_of(i))
	return not spots.any(func(p): return b.grow(44).has_point(p))

func _draw() -> void:
	if shown == "" or _lines.is_empty():
		return
	var b := _box(_dock)
	if _at != Vector2.ZERO:
		_draw_arrow()
	UI.panel(self, b, Color("#fffdf6"), 20)
	var f := Rect2(b.position + Vector2(14, 16), Vector2(FACE, FACE))
	Pnt.rrect(self, f, 14, UI.EDGE)
	Pnt.rrect(self, f.grow(-3), 11, Color("#bfe6fb"))
	Pnt.icon(self, UI.portrait(72), f.grow(-3))
	for k in _lines.size():
		UI.text(self, _lines[k], b.position + Vector2(FACE + 28, 14 + k * LINE_H), TEXT_SIZE, UI.TEXT)
	if _is_info(shown):
		var s := "Click to go on"
		var a := 0.82 + 0.18 * sin(Time.get_ticks_msec() * 0.005)
		UI.text(self, s, Vector2(b.end.x - 18 - UI.text_w(s, 16), b.end.y - 40), 16, Color(UI.GOLD_INK, a))

## A bouncing gold arrow with its tip at _at: from above, or from below for the plates at the top.
func _draw_arrow() -> void:
	var up := 1.0 if _at.y > 130 else -1.0
	var tip := _at - Vector2(0, up * (6.0 + 6.0 * absf(sin(Time.get_ticks_msec() * 0.005))))
	var shape := func(grow: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for p in [Vector2(0, grow * 1.4), Vector2(-17 - grow * 1.6, -19 - grow * 0.4), Vector2(-7 - grow, -19 - grow * 0.4), Vector2(-7 - grow, -40 - grow),
				Vector2(7 + grow, -40 - grow), Vector2(7 + grow, -19 - grow * 0.4), Vector2(17 + grow * 1.6, -19 - grow * 0.4)]:
			pts.append(tip + p * Vector2(1, up))
		return pts
	Pnt.poly(self, shape.call(3.5), UI.EDGE)
	Pnt.poly(self, shape.call(0.0), UI.GOLD)

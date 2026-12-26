extends Control
## The main menu, over a siege that plays by itself: the knight walks the wall, the cannons fire, and
## a new monster comes in when one falls. Continue and the saved run's numbers show only when there is
## a run to go on with. The seed for the next run is typed at the bottom right (empty = random).
var main
var field: LineEdit
var vp: SubViewport
var b3: Board3D
var saved: RunState = null   # the run Continue goes on with, or null

const COL_X := 72.0
const COL_W := 300.0
const SCENE_RECT := Rect2(440, 60, 820, 600)   # where the ring goes
const SEED_AT := Vector2(1062, 660)
const FOES := ["Warden", "Slime", "Shover", "Hexer", "Brute"]
const VOLLEYS := 3            # that a monster stands before it falls
## The ring in the scene: what each index holds (the rest stays as in a new run).
const SPACES := {2: "A", 4: "C", 8: "A", 10: "L", 14: "A", 16: "D", 20: "A", 22: "R"}
const TOWERS := ["wizard", "battery", "roost"]
const STEP := 0.45            # seconds between the knight's steps
const VOLLEY_EVERY := 5       # steps

var _wait := 1.0
var _steps := 0
var _volleys := 0
var _foe := 0
var _hit_in := -1.0           # until the cannonballs land

func _ready() -> void:
	saved = SaveFile.read()
	_make_scene()
	var y := 236.0
	var first: Button
	if saved != null:
		first = UI.button(self, "Continue", Rect2(COL_X, y, COL_W, 68), main.continue_run)
		first.add_theme_font_size_override("font_size", 28)
		y += 118
		ToyTheme.plain(UI.button(self, "New run", Rect2(COL_X, y, COL_W, 58), _confirm_new))
	else:
		first = UI.button(self, "New run", Rect2(COL_X, y, COL_W, 68), _go)
		first.add_theme_font_size_override("font_size", 28)
		y += 12
	y += 72
	ToyTheme.plain(UI.button(self, "How to play", Rect2(COL_X, y, COL_W, 58), _how_to_play))
	y += 72
	ToyTheme.plain(UI.button(self, "Options", Rect2(COL_X, y, COL_W, 58), main.open_options.bind(self)))
	y += 72
	if not OS.has_feature("web"):   # a browser tab has no way out of its own
		ToyTheme.plain(UI.button(self, "Quit", Rect2(COL_X, y, COL_W, 58), func(): get_tree().quit()))
	field = LineEdit.new()
	field.placeholder_text = "random"
	field.tooltip_text = "Seed for a new run: the same number gives the same run"
	field.text = main.launch_seed
	field.position = SEED_AT
	field.size = Vector2(196, 44)
	field.max_length = 18
	field.add_theme_font_size_override("font_size", 20)
	field.text_submitted.connect(func(_t): _new_run())
	add_child(field)

# ---------------------------------------------------------------- the siege behind the menu

func _make_scene() -> void:
	var vpc := SubViewportContainer.new()
	vpc.stretch = true
	vpc.size = Vector2(1280, 720)
	vpc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vpc.show_behind_parent = true   # the title is drawn over it
	add_child(vpc)
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vpc.add_child(vp)
	b3 = Board3D.new()
	b3.auto_turn = false
	b3.cam_overview = true
	b3.fit_rect = SCENE_RECT
	vp.add_child(b3)
	var b := Board.new()
	for i in SPACES:
		if not b.entry(i)["corner"]:
			b.set_space(b.id_at(i), SPACES[i])
	var corners := range(1, b.size()).filter(func(i): return b.entries[i]["corner"])
	for k in corners.size():
		b.build_tower(b.id_at(corners[k]), TOWERS[k % TOWERS.size()])
	b3.set_enemy(FOES[0])
	b3.set_board(b)
	b3.place_knight(0)
	var kinds := ["spikes", "rot", "big_spikes", "ooze"]
	var plots := b.plot_ids()
	for k in mini(plots.size(), kinds.size()):
		b3.add_hazard(plots[k], kinds[k], 0, false)

func _process(dt: float) -> void:
	if _hit_in > 0.0:
		_hit_in -= dt
		if _hit_in <= 0.0:
			_land_volley()
	_wait -= dt
	if _wait > 0.0:
		return
	_wait = STEP
	if not b3.enemy_alive:
		_next_foe()
		return
	_steps += 1
	if _steps % VOLLEY_EVERY == 0:
		b3.idle()
		_volley()
		_wait = 1.1
	else:
		b3.hop_knight((b3.knight_i + 1) % b3.board.size(), 0.26)

func _volley() -> void:
	for i in b3.board.size():
		_hit_in = maxf(_hit_in, b3.fire_cannon(i, true))
	_volleys += 1

func _land_volley() -> void:
	if _volleys % VOLLEYS == 0:
		b3.break_enemy()
		_wait = 1.6
	else:
		b3.flinch_enemy(true)

func _next_foe() -> void:
	_foe = (_foe + 1) % FOES.size()
	b3.set_enemy(FOES[_foe])
	b3.enemy_mesh.scale = Vector3.ONE * 0.01
	b3.create_tween().tween_property(b3.enemy_mesh, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	b3.dust(b3.enemy.position)
	_wait = 0.8

# ---------------------------------------------------------------- the menu

func _how_to_play() -> void:
	var h := HowToPlay.new()
	h.main = main
	add_child(h)

func _go() -> void:
	main.start_run(field.text)

func _new_run() -> void:
	if saved != null:
		_confirm_new()
	else:
		_go()

## A new run ends the saved one, so ask first.
func _confirm_new() -> void:
	var o := Overlay.new()
	o.title = "New run?"
	o.box = Rect2(400, 230, 480, 250)
	add_child(o)
	var lb := Label.new()
	lb.text = "The run you have going will be lost."
	lb.position = Vector2(400, 318)
	lb.size = Vector2(480, 40)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	o.add_child(lb)
	ToyTheme.plain(UI.button(o, "New run", Rect2(430, 390, 200, 60), _go))
	UI.button(o, "Keep it", Rect2(650, 390, 200, 60), o.close)

func _unhandled_input(ev: InputEvent) -> void:
	Overlay.start_keys(self, ev)

func refresh() -> void:
	queue_redraw()

func _draw() -> void:
	UI.text(self, "ASOK", Vector2(COL_X - 6, 28), 124, UI.GOLD, 7, UI.EDGE)
	UI.text(self, "your board is your deck", Vector2(COL_X, 172), 25, UI.TEXT, 4, Color("#fffdf6"))
	if saved != null:
		UI.badge(self, Vector2(COL_X + COL_W / 2.0, 326), "{heart}%d/%d   {level}%d   {wins}%d" % [
			saved.hp, saved.max_hp, saved.level, saved.fights_won], UI.TEXT, UI.PANEL, 18)
	Glyph.draw(self, "seed", SEED_AT + Vector2(-24, 22), 32)

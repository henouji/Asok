extends Control
## Router: main menu -> run screens chosen by RunState.phase. Esc or the menu button pauses a run.

var run: RunState = null
var screen: Control = null
var kind := ""
var launch_seed := ""   # from the web address or the command line, for the first run
var dimmer: ColorRect
var menu_button: Button
var tutorial: Tutorial

const MENU := Rect2(70, 660, 44, 44)   # beside the "?"
const IN_RUN := ["map", "fight", "rest"]

## Black veil over everything; its alpha is the brightness setting.
func apply_brightness() -> void:
	dimmer.color = Color(0, 0, 0, 1.0 - Settings.brightness)


func _ready() -> void:
	theme = ToyTheme.make()
	Settings.load_saved()
	Unlocks.load_saved()
	Sfx.start(self)
	Music.start(self)
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	dimmer = ColorRect.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dimmer)
	apply_brightness()
	launch_seed = _seed_from_launch()
	tutorial = Tutorial.new()
	tutorial.main = self
	add_child(tutorial)
	menu_button = UI.button(self, "{menu}", MENU, open_pause, "Menu (Esc)")
	ToyTheme.plain(menu_button)
	menu_button.focus_mode = Control.FOCUS_NONE   # Space speeds up a fight, it must not open this
	show_start()

func _seed_from_launch() -> String:
	if OS.has_feature("web"):
		var v = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('seed') || ''")
		if v != null and str(v).is_valid_int():
			return str(v)
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--seed" and i + 1 < args.size() and args[i + 1].is_valid_int():
			return args[i + 1]
		if args[i].begins_with("--seed=") and args[i].substr(7).is_valid_int():
			return args[i].substr(7)
	return ""

func _swap(new_screen: Control, k: String) -> void:
	if screen != null:
		screen.queue_free()
	screen = new_screen
	kind = k
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(screen)
	menu_button.visible = k in IN_RUN
	tutorial.move_to_front()
	menu_button.move_to_front()

func open_pause() -> void:
	var p := PauseMenu.new()
	p.main = self
	add_child(p)

func open_options(over: Node) -> void:
	var o := OptionsPanel.new()
	o.main = self
	over.add_child(o)

## Reduce shake can change in the middle of a fight.
func apply_reduce_shake() -> void:
	if kind == "fight":
		screen.b3.reduce_shake = Settings.reduce_shake

func _input(ev: InputEvent) -> void:
	Touch.note(ev)

func _unhandled_input(ev: InputEvent) -> void:
	if kind in IN_RUN and ev.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		open_pause()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back.call_deferred()   # no panel can open while the notification goes round

## Android's back button or back swipe. It does what Esc does; with nothing to close or pause it goes to the main menu, and
## from there out of the game.
func go_back() -> void:
	for down in [true, false]:
		var ev := InputEventAction.new()
		ev.action = "ui_cancel"
		ev.pressed = down
		get_viewport().push_input(ev, true)
		if down and not get_viewport().is_input_handled():
			if kind == "start":
				get_tree().quit()
			else:
				show_start()
			return

func show_start() -> void:
	run = null
	var s = preload("res://scenes/start_screen.gd").new()
	s.main = self
	_swap(s, "start")
	Music.play("menu")

## New run, from the menu or an end screen (`over`): the panel asks for what there is to choose or lose. Without
## either it starts right away.
func new_run(over: Control, seed_text: String = "") -> void:
	if SaveFile.exists() or Heroes.available().size() > 1 or Worlds.available().size() > 1:
		var p := NewRunPanel.new()
		p.main = self
		p.seed_text = seed_text
		over.add_child(p)
	else:
		start_run(seed_text)

## seed_text blank or invalid = random. A newcomer gets the practice game first.
func start_run(seed_text: String, hero: String = "knight", world: String = "rampart") -> void:
	var typed := seed_text.strip_edges().is_valid_int()
	if Settings.tutorial and not typed:
		start_training()
		return
	var sd := int(seed_text) if typed else RunState.random_seed()
	launch_seed = ""
	run = RunState.new(sd, hero, world)
	run.unlocks_at_start = Unlocks.all()
	kind = ""   # a new screen, also when it is of the same kind (Skip on the practice map)
	refresh()

## The practice game. It leaves a saved run alone.
func start_training() -> void:
	run = Training.make()
	refresh()

## Skip: a newcomer goes on to the run they asked for, anyone else came from the menu.
func skip_training() -> void:
	var newcomer := Settings.tutorial
	_not_new()
	if newcomer:
		start_run("")
	else:
		show_start()

func _not_new() -> void:
	if Settings.tutorial:
		Settings.tutorial = false
		Settings.save()

## Goes on with the saved run. If it can't be read, it is dropped.
func continue_run() -> void:
	run = SaveFile.read()
	if run == null:
		SaveFile.clear()
		show_start()
		return
	refresh()

func refresh() -> void:
	if run == null:
		return
	if run.phase == "victory" or not run.training and (run.fights_won > 0 or run.phase == "defeat"):
		_not_new()
	for id in run.milestones:   # a tower milestone counts at once, whatever becomes of the run
		if Unlocks.grant(id):
			run.unlocked.append(id)
	if run.training:
		pass   # never saved
	elif run.phase in ["victory", "defeat"]:
		SaveFile.clear()
		run.unlocked += Unlocks.record(run)
	else:
		SaveFile.write(run)
	var k: String = run.phase
	if k == "defeat":
		k = "end"
	if k == "victory" and run.training:
		k = "trained"
	var over := k in ["victory", "end"] and k != kind   # the end screen comes up now
	if k != kind:
		var s
		match k:
			"map": s = preload("res://scenes/map_screen.gd").new()
			"fight": s = preload("res://scenes/fight_screen.gd").new()
			"rest": s = preload("res://scenes/rest_screen.gd").new()
			"trained": s = preload("res://scenes/trained_screen.gd").new()
			"victory": s = preload("res://scenes/victory_screen.gd").new()
			_: s = preload("res://scenes/end_screen.gd").new()
		s.main = self
		s.run = run
		_swap(s, k)
		Music.play(Music.for_run(run))
	else:
		screen.refresh()
	if over and not run.unlocked.is_empty():
		_show_unlocks(run.unlocked)

## What this run unlocked, over the end screen, once the player has seen how the run went.
func _show_unlocks(ids: Array) -> void:
	var on := screen
	await get_tree().create_timer(1.6).timeout
	if is_instance_valid(on) and screen == on:
		var p := UnlockPanel.new()
		p.ids = ids
		on.add_child(p)

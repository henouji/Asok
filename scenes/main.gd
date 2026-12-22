extends Control
## Router: start screen -> run screens chosen by RunState.phase.

var run: RunState = null
var screen: Control = null
var kind := ""
var last_seed_text := ""

func _ready() -> void:
	theme = ToyTheme.make()
	last_seed_text = _seed_from_launch()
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

func show_start() -> void:
	run = null
	var s = preload("res://scenes/start_screen.gd").new()
	s.main = self
	_swap(s, "start")

## seed_text blank or invalid = random.
func start_run(seed_text: String) -> void:
	var sd := int(seed_text) if seed_text.strip_edges().is_valid_int() else RunState.random_seed()
	last_seed_text = str(sd)
	run = RunState.new(sd)
	refresh()

func refresh() -> void:
	if run == null:
		return
	var k: String = run.phase
	if k == "defeat":
		k = "end"
	if k != kind:
		var s
		match k:
			"map": s = preload("res://scenes/map_screen.gd").new()
			"fight": s = preload("res://scenes/fight_screen.gd").new()
			"rest": s = preload("res://scenes/rest_screen.gd").new()
			"victory": s = preload("res://scenes/victory_screen.gd").new()
			_: s = preload("res://scenes/end_screen.gd").new()
		s.main = self
		s.run = run
		_swap(s, k)
	else:
		screen.refresh()

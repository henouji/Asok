class_name SaveFile
extends RefCounted
## The run in progress, kept on disk after every action, so closing the game loses nothing. One run at a
## time; it goes when the run ends. Every variable of the run, its board, map and fight is stored as it
## is, so a new variable is saved without any work here. Raise VERSION when a change to the rules or
## the variables makes older runs unplayable: they are then dropped.

const VERSION := 1
const PARTS := ["board", "map", "combat"]
## Tests and scripts save nothing unless they turn it on, and then to a file of their own, so that they
## never touch a player's run or each other's.
static var in_script := "--script" in OS.get_cmdline_args() or "-s" in OS.get_cmdline_args()
static var on := not in_script
static var path := "user://script_run_%d.save" % OS.get_process_id() if in_script else "user://run.save"

static func exists() -> bool:
	return FileAccess.file_exists(path)

static func clear() -> void:
	if exists():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

static func write(run: RunState) -> void:
	if not on:
		return
	var d := {"version": VERSION, "rng_seed": run.rng.seed, "rng_state": run.rng.state, "run": _vars(run)}
	for p in PARTS:
		d[p] = null if run.get(p) == null else _vars(run.get(p))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("The run could not be saved: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_var(d)

## The saved run, or null if there is none or it can't be read.
static func read() -> RunState:
	if not exists():
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var d = f.get_var() if f.get_length() > 4 else null
	if not d is Dictionary or d.get("version") != VERSION:
		return null
	var run := RunState.new(d["run"]["seed_value"])
	_fill(run, d["run"])
	_fill(run.board, d["board"])
	_fill(run.map, d["map"])
	if d["combat"] != null:
		run.combat = Combat.new(run, d["combat"]["enemy_name"], 0)
		_fill(run.combat, d["combat"])
		_fill(run, d["run"])   # a new fight sets things in the run, such as the witch's Charge
		run.combat.events = []   # what was still to be played back is over
	run.rng.seed = d["rng_seed"]
	run.rng.state = d["rng_state"]
	return run

## The script variables of an object, leaving out other objects.
static func _vars(o: Object) -> Dictionary:
	var out := {}
	for p in o.get_property_list():
		if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and not o.get(p["name"]) is Object:
			out[p["name"]] = o.get(p["name"])
	return out

static func _fill(o: Object, vars: Dictionary) -> void:
	for k in vars:
		o.set(k, vars[k])

class_name Sfx
extends Node
## Every sound effect: Sfx.play("cannon_big"). The sounds are art/sfx/*.wav, made by scripts/make_sfx.py,
## where their loudness against each other is set too.
## main.gd starts it; until then (tests, tools) play() does nothing.

const DIR := "res://art/sfx/"
const VOICES := 16              # sounds at once; past that the oldest one stops
const GAP_MS := 45              # the same sound again sooner than this is dropped (playback at 4x speed)
const TAKES := {"dice": 6, "step": 3, "growl": 2}   # sounds with more than one recording: step_1, step_2...
## How much the pitch varies, so that a sound heard often doesn't get dull. Tunes keep their pitch.
const VARY := {"step": 0.08, "growl": 0.1, "click": 0.05, "dice": 0.06, "cannon": 0.08, "cannon_big": 0.04, "impact": 0.1,
	"impact_big": 0.05, "arrow": 0.08, "hurt": 0.08, "hurt_big": 0.05, "blocked": 0.05, "shield": 0.05, "keg": 0.08,
	"spikes": 0.06, "trap_break": 0.08, "trap_build": 0.06, "goo": 0.1, "card": 0.06, "fire": 0.08, "oil": 0.06}

static var _it: Sfx = null

var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _streams := {}
var _last := {}                 # sound -> when it last played (ms)
var _take := {}                 # sound -> the file it last played

static func start(parent: Node) -> void:
	_it = Sfx.new()
	_it.process_mode = Node.PROCESS_MODE_ALWAYS   # menus over a paused game sound too
	for k in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = &"Sound"
		_it.add_child(p)
		_it._voices.append(p)
	parent.add_child(_it)
	apply_volume()

static func play(sound: String) -> void:
	if is_instance_valid(_it) and _it.is_inside_tree():
		_it._play(sound)

static func apply_volume() -> void:
	set_bus("Sound", Settings.sound_volume)

## A volume setting (0 to 1) onto its bus in default_bus_layout.tres. Squared, so that half way sounds about half as loud.
static func set_bus(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(i, v <= 0.0)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v * v, 0.0001)))

## The files a sound can play.
static func files(sound: String) -> Array:
	if not TAKES.has(sound):
		return [DIR + sound + ".wav"]
	return range(1, TAKES[sound] + 1).map(func(k): return "%s%s_%d.wav" % [DIR, sound, k])

func _play(sound: String) -> void:
	var now := Time.get_ticks_msec()
	if now - _last.get(sound, -GAP_MS) < GAP_MS:
		return
	_last[sound] = now
	# the global random functions, never the run's: sounds must not change a seed
	var takes := files(sound)
	if takes.size() > 1:
		takes.erase(_take.get(sound, ""))   # never the same take twice in a row
	var file: String = takes.pick_random()
	_take[sound] = file
	if not _streams.has(file):
		_streams[file] = load(file)
	var p := _voices[_next]
	_next = (_next + 1) % VOICES
	p.stream = _streams[file]
	var vary: float = VARY.get(sound, 0.0)
	p.pitch_scale = randf_range(1.0 - vary, 1.0 + vary)
	p.play()

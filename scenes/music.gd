class_name Music
extends Node
## The music: Music.play("map"), Music.play("") for none. One track at a time: the old one fades out, then the new one
## fades in. The tracks are art/music/*.ogg, loops made by scripts/make_music.py, where their loudness is set too.
## They are kept as they are (importer "keep"), because the web version hands them to the browser: see MusicWeb.
## main.gd starts it; until then (tests, tools) play() does nothing.

const DIR := "res://art/music/"
const TAKES := {"fight": 2, "frozen_fight": 2}     # tracks with more than one version: fight_1, fight_2. They take turns.
const FADE_OUT := 0.7           # seconds
const FADE_IN := 1.2
const GOES_ON := ["map", "frozen_map"]        # after a fight this one goes on where it was, so that you hear all of it

static var _it: Music = null

var _player := AudioStreamPlayer.new()
var _web: MusicWeb = null       # plays instead of _player in the web version
var _want := ""                 # the track asked for
var _track := ""                # the track that plays now
var _level := 0.0               # how far it is faded in, 0 to 1
var _take := {}                 # track -> the version it last played
var _away := false              # the player is in another window
var _at := {}                   # track -> where it was when it stopped (seconds)

static func start(parent: Node) -> void:
	_it = Music.new()
	_it.process_mode = Node.PROCESS_MODE_ALWAYS   # it goes on under the pause menu
	if OS.has_feature("web"):
		_it._web = MusicWeb.new()
	_it._player.bus = &"Music"
	_it.add_child(_it._player)
	parent.add_child(_it)
	apply_volume()

static func play(track: String) -> void:
	if is_instance_valid(_it):
		_it._want = track

## What a run should sound like now: the fight's track only while there is a monster to fight, and nothing under
## the tunes for the end of a run. Each world has its own set.
static func for_run(run: RunState) -> String:
	var own: String = Worlds.DATA[run.world]["music"]
	match run.phase:
		"map", "rest":
			return own + "map"
		"fight":
			if run.combat.phase == "lost" or run.hp <= 0:
				return ""
			if run.combat.phase in ["won", "win_pick", "reward"]:
				return "" if run.combat.is_boss else own + "map"
			return own + ("boss" if run.combat.is_boss else "fight")
	return ""

static func apply_volume() -> void:
	Sfx.set_bus("Music", Settings.music_volume)
	if is_instance_valid(_it):
		_it._fade(_it._level)

## The files a track can play.
static func files(track: String) -> Array:
	if not TAKES.has(track):
		return [DIR + track + ".ogg"]
	return range(1, TAKES[track] + 1).map(func(k): return "%s%s_%d.ogg" % [DIR, track, k])

## A track, as a loop.
static func stream(file: String) -> AudioStreamOggVorbis:
	var s := AudioStreamOggVorbis.load_from_file(file)
	s.loop = true
	return s

func _process(dt: float) -> void:
	if _away:
		return
	if _track == _want:
		if _track != "" and _level < 1.0 and (_web == null or _web.started()):
			_fade(_level + dt / FADE_IN)
	elif _track != "" and _level > 0.0:
		_fade(_level - dt / FADE_OUT)
	else:
		_change()

func _fade(level: float) -> void:
	_level = clampf(level, 0.0, 1.0)
	if _web != null:
		_web.volume(pow(_level * Settings.music_volume, 2))
	else:
		_player.volume_db = linear_to_db(maxf(_level * _level, 0.0001))

func _change() -> void:
	if _track in GOES_ON:
		_at[_track] = _web.position() if _web != null else _player.get_playback_position()
	if _web != null:
		_web.stop()
	_player.stop()
	_track = _want
	_fade(0.0)
	if _track == "":
		return
	# the global random functions, never the run's: music must not change a seed
	var takes := files(_track)
	if takes.size() > 1:
		takes.erase(_take.get(_track, ""))
	var file: String = takes.pick_random()
	_take[_track] = file
	if _web != null:
		_web.play(file, _at.get(_track, 0.0))
	elif _player.is_inside_tree():
		_player.stream = stream(file)
		_player.play(_at.get(_track, 0.0))

## Silent while the player is in another window. In a browser MusicWeb does this, for a hidden tab.
func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_IN]:
		_away = what == NOTIFICATION_APPLICATION_FOCUS_OUT
		_player.stream_paused = _away

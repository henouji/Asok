class_name Settings
extends RefCounted
## Player options for this session.

## Start screen toggle: no camera shake and no hit freezes.
static var reduce_shake := false

## New run starts the practice game first: for newcomers only. It is off for good once that is played or
## skipped, or a real fight is over. "How to play" can start it at any time. Scripts play without it unless they turn it on.
static var tutorial := not SaveFile.in_script

## The character of the last run, picked again on the next New run.
static var hero := "knight"
## The world of the last run, the same way.
static var world := "rampart"

const PATH := "user://settings.cfg"

## 1.0 = as drawn; lower dims the whole game (0.5 is the floor).
static var brightness := 1.0
## 0.0 = silent, 1.0 = full. Sfx.apply_volume() puts a change into effect.
static var sound_volume := 0.8
## The same for the music, with Music.apply_volume().
static var music_volume := 0.8
static var _loaded := false

static func load_saved() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	var found := cf.load(PATH) == OK
	if not SaveFile.in_script:
		tutorial = is_newcomer(cf, found, SaveFile.exists())
	if found:
		hero = str(cf.get_value("game", "hero", "knight"))
		world = str(cf.get_value("game", "world", "rampart"))
		brightness = clampf(float(cf.get_value("display", "brightness", 1.0)), 0.5, 1.0)
		reduce_shake = bool(cf.get_value("display", "reduce_shake", false))
		sound_volume = clampf(float(cf.get_value("audio", "volume", 0.8)), 0.0, 1.0)
		music_volume = clampf(float(cf.get_value("audio", "music", 0.8)), 0.0, 1.0)
	if not cf.has_section_key("game", "tutorial"):
		save()   # so that a newcomer who quits in the middle is still one

## Someone with settings or a run from before there was a tutorial has played already.
static func is_newcomer(cf: ConfigFile, has_settings: bool, has_run: bool) -> bool:
	if cf.has_section_key("game", "tutorial"):
		return bool(cf.get_value("game", "tutorial"))
	return not has_settings and not has_run

static func save() -> void:
	if SaveFile.in_script:   # never the player's own file
		return
	var cf := ConfigFile.new()
	cf.set_value("game", "tutorial", tutorial)
	cf.set_value("game", "hero", hero)
	cf.set_value("game", "world", world)
	cf.set_value("display", "brightness", brightness)
	cf.set_value("display", "reduce_shake", reduce_shake)
	cf.set_value("audio", "volume", sound_volume)
	cf.set_value("audio", "music", music_volume)
	cf.save(PATH)

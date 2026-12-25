class_name Settings
extends RefCounted
## Player options for this session.

## Start screen toggle: no camera shake and no hit freezes.
static var reduce_shake := false

## The next new run starts with the tutorial. It turns itself off once it has been seen or skipped.
## Scripts play without it unless they turn it on.
static var tutorial := not SaveFile.in_script

const PATH := "user://settings.cfg"

## 1.0 = as drawn; lower dims the whole game (0.5 is the floor).
static var brightness := 1.0
static var _loaded := false

static func load_saved() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		brightness = clampf(float(cf.get_value("display", "brightness", 1.0)), 0.5, 1.0)
		tutorial = not SaveFile.in_script and bool(cf.get_value("game", "tutorial", true))
		reduce_shake = bool(cf.get_value("display", "reduce_shake", false))

static func save() -> void:
	if SaveFile.in_script:   # never the player's own file
		return
	var cf := ConfigFile.new()
	cf.set_value("game", "tutorial", tutorial)
	cf.set_value("display", "brightness", brightness)
	cf.set_value("display", "reduce_shake", reduce_shake)
	cf.save(PATH)

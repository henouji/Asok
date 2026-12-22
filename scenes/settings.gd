class_name Settings
extends RefCounted
## Player options for this session.

## Start screen toggle: no camera shake and no hit freezes.
static var reduce_shake := false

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
		reduce_shake = bool(cf.get_value("display", "reduce_shake", false))

static func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("display", "brightness", brightness)
	cf.set_value("display", "reduce_shake", reduce_shake)
	cf.save(PATH)

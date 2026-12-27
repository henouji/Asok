extends RefCounted
var t

func _over(phase: String) -> RunState:
	var r := RunState.new(1)
	r.phase = phase
	return r

func _wipe() -> void:
	Unlocks._have = {}
	if FileAccess.file_exists(Unlocks.path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Unlocks.path))

func test_the_first_win_unlocks_the_witch_once() -> bool:
	_wipe()
	t.check(Unlocks.record(_over("defeat")) == [] and not Unlocks.has("witch"), "a defeat unlocks nothing")
	var practice := _over("victory")
	practice.training = true
	t.check(Unlocks.record(practice) == [] and not Unlocks.has("witch"), "nor does the practice game")
	t.check("witch" in Unlocks.record(_over("victory")) and Unlocks.has("witch"), "the first win does")
	t.check(Unlocks.record(_over("victory")) == [], "the second has nothing new")
	_wipe()
	return true

func test_unlocks_are_kept() -> bool:
	_wipe()
	Unlocks.on = true
	Unlocks.grant("witch")
	Unlocks.grant("from_a_newer_version")
	Unlocks._have = {}
	Unlocks.load_saved()
	t.check(Unlocks.has("witch") and Unlocks.has("from_a_newer_version"), "both read back")
	Unlocks.on = false
	_wipe()
	return true

func test_scripts_never_touch_a_players_unlocks() -> bool:
	t.check(not Unlocks.on and Unlocks.path != "user://unlocks.cfg", "off, and their own file: %s" % Unlocks.path)
	return true

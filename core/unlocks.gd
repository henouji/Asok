class_name Unlocks
extends RefCounted
## What the player has unlocked, kept between runs. Unlocks are new ways to play, never extra power.
## To add one: a line in LIST (model: the voxel model that stands for it, text: what to do with it, shown when it is new) and its condition in _earned(). Then ask Unlocks.has(id) where it matters.
## A run that ends calls record(), and run.unlocked holds what was new, for the screen to show.

const LIST := {
	"witch": {"name": "The Witch", "how": "Beat the Warden", "model": "witch",
		"text": "Pick her when you start a new run."},
	"frozen": {"name": "The Frozen Keep", "how": "Beat the Warden", "model": "ice_block",
		"text": "Pick it when you start a new run."},
	# towers: their conditions are in Milestones, and card is the card they add to LevelUp.TOWERS
	"tower_frost": {"name": "Frost Tower", "how": "Win a fight without losing any HP", "model": "tower_frost", "card": "corner_frost",
		"text": "A new card from your next run on."},
	"tower_storm": {"name": "Storm Spire", "how": "Win a fight with %d traps on the ring" % Balance.MILESTONE_TRAPS, "model": "tower_storm", "card": "corner_storm",
		"text": "A new card from your next run on."},
	"tower_catapult": {"name": "Catapult", "how": "Beat an Elite", "model": "tower_catapult", "card": "corner_catapult",
		"text": "A new card from your next run on."},
	"tower_portal": {"name": "Portal", "how": "Beat a boss with three towers built", "model": "tower_portal", "card": "corner_portal",
		"text": "A new card from your next run on."},
}

## Scripts and tests start with nothing unlocked and save nothing, unless they set `path` and `on`.
## (Worked out here, since SaveFile may not be set up yet when this class loads.)
static var _script := "--script" in OS.get_cmdline_args() or "-s" in OS.get_cmdline_args()
static var on := not _script
static var path := "user://script_unlocks_%d.cfg" % OS.get_process_id() if _script else "user://unlocks.cfg"
static var _have := {}   # id -> true

static func has(id: String) -> bool:
	return _have.has(id)

## Everything unlocked so far, as ids.
static func all() -> Array:
	return _have.keys()

## Unlocks id for good. True if it was new.
static func grant(id: String) -> bool:
	if has(id):
		return false
	_have[id] = true
	_save()
	return true

## A run is over: unlocks what it earned and returns the ids that were new. Calling it again is harmless.
static func record(run: RunState) -> Array:
	if run.training:
		return []
	return LIST.keys().filter(func(id): return _earned(id, run) and grant(id))

static func _earned(id: String, run: RunState) -> bool:
	match id:
		"witch": return run.phase == "victory"
		"frozen": return run.phase == "victory" and run.world == "rampart"
	return false

static func load_saved() -> void:
	if not on:
		return
	_have = {}
	var cf := ConfigFile.new()
	if cf.load(path) == OK and cf.has_section("unlocked"):
		for id in cf.get_section_keys("unlocked"):   # ids this version doesn't know are kept
			_have[id] = true

static func _save() -> void:
	if not on:
		return
	var cf := ConfigFile.new()
	for id in _have:
		cf.set_value("unlocked", id, true)
	var err := cf.save(path)
	if err != OK:
		push_warning("Unlocks could not be saved: %s" % error_string(err))

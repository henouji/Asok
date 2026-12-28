extends SceneTree
## Run: godot --headless --path . --script res://tests/run_tests.gd

var failed_checks := 0
var current := ""

func check(cond: bool, what: String) -> void:
	if not cond:
		failed_checks += 1
		printerr("    FAIL [%s]: %s" % [current, what])

func _init() -> void:
	var suites := ["test_board", "test_map", "test_combat", "test_hazards", "test_events", "test_level_up", "test_seed", "test_event_log", "test_buffs", "test_models", "test_win_pick", "test_sets", "test_glyphs", "test_towers", "test_save", "test_tutorial", "test_sfx", "test_music", "test_ice", "test_frozen_monsters", "test_unlocks", "test_milestones", "test_witch", "test_touch"]
	var total := 0
	var bad := 0
	for s in suites:
		var script = load("res://tests/%s.gd" % s)
		if script == null:
			printerr("cannot load suite ", s)
			bad += 1
			continue
		var suite = script.new()
		for m in suite.get_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			total += 1
			current = s + "." + name
			failed_checks = 0
			suite.t = self
			var res = suite.call(name)
			if res != true or failed_checks > 0:
				bad += 1
				printerr("FAIL ", current)
			else:
				print("ok   ", current)
	print("%d tests, %d failed" % [total, bad])
	quit(1 if bad > 0 else 0)

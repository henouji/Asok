extends RefCounted
var t

## One step of a run with fixed, simple choices.
func _step(r: RunState) -> void:
	match r.phase:
		"map": r.map_move(r.map_targets()[0])
		"rest": r.continue_after_rest()
		"fight":
			var c := r.combat
			match c.phase:
				"roll": c.roll()
				"pick":
					if c.can_reroll() and r.tokens > 1:
						c.reroll()
					else:
						c.play(c.options()[-1])
				"forge": c.choose_forge(LevelUp.targets("upgrade", r.board)[0])
				"win_pick": c.choose_win_card(c.offer[0], WinPick.targets(r.board)[0])
				"reward":
					var pick: String = c.offer[-1]
					var id: int = LevelUp.targets(pick, r.board, r.board.player_id)[0]
					c.choose_reward(pick, id, LevelUp.swap_partners(r.board, id)[0] if pick == "swap" else -1)
				_: r.finish_fight()

func _state(r: RunState) -> String:
	var out := str(SaveFile._vars(r)) + str(r.rng.state) + str(SaveFile._vars(r.board)) + str(SaveFile._vars(r.map))
	if r.combat != null:
		var c := SaveFile._vars(r.combat)
		c.erase("events")   # playback only
		out += str(c)
	return out

## Saved and read back after every step, a run goes exactly as it does without.
func test_a_run_goes_on_the_same_after_every_step() -> bool:
	SaveFile.on = true
	for sd in [3, 4, 5]:
		var plain := RunState.new(sd)
		var saved := RunState.new(sd)
		for r in [plain, saved]:
			r.max_hp = 300   # so that it gets far
			r.hp = 300
		var seen := {}
		for k in 400:
			if plain.phase in ["victory", "defeat"]:
				break
			seen[plain.phase if plain.phase != "fight" else plain.combat.phase] = true
			SaveFile.write(saved)
			saved = SaveFile.read()
			_step(plain)
			_step(saved)
			if _state(plain) != _state(saved):
				t.check(false, "seed %d differs after step %d" % [sd, k])
				break
		t.check(seen.has("win_pick") and seen.has("reward") and seen.has("pick"), "it covered fights and rewards: %s" % str(seen.keys()))
	SaveFile.clear()
	SaveFile.on = false
	return true

func test_a_bad_file_is_no_run() -> bool:
	SaveFile.clear()
	t.check(not SaveFile.exists() and SaveFile.read() == null, "nothing saved")
	var f := FileAccess.open(SaveFile.path, FileAccess.WRITE)
	f.store_var({"version": -1})
	f.close()
	t.check(SaveFile.exists() and SaveFile.read() == null, "another version")
	f = FileAccess.open(SaveFile.path, FileAccess.WRITE)
	f.store_string("no")
	f.close()
	t.check(SaveFile.read() == null, "too short")
	SaveFile.clear()
	t.check(not SaveFile.exists(), "cleared")
	return true

func test_scripts_never_touch_a_players_run() -> bool:
	t.check(not SaveFile.on and SaveFile.path != "user://run.save", "off, and their own file: %s" % SaveFile.path)
	return true

func test_the_defeat_knows_what_did_it() -> bool:
	var c: Combat = preload("res://tests/helpers.gd").fight()
	preload("res://tests/helpers.gd").put(c, 2, "big_spikes")
	c.run.hp = 5
	preload("res://tests/helpers.gd").go(t, c, 2)
	t.check(c.phase == "lost" and c.run.death_by == "Big Spikes" and c.run.death_landed, "got %s" % c.run.death_by)
	return true

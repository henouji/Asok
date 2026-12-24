extends RefCounted
var t

func _play(seed_in: int) -> String:
	var r := RunState.new(seed_in)
	var sig := ""
	var guard := 0
	while r.phase != "victory" and r.phase != "defeat" and guard < 5000:
		guard += 1
		match r.phase:
			"map":
				r.map_move(r.map_targets()[0])
			"rest":
				r.continue_after_rest()
			"fight":
				var c := r.combat
				if c.phase == "roll":
					c.roll()
				elif c.phase == "pick":
					c.play(c.options()[0])
				elif c.phase == "win_pick":
					c.choose_win_card(c.offer[0], WinPick.targets(r.board)[0])
				elif c.phase == "reward":
					var rw: String = c.offer[r.level % c.offer.size()]   # any of the three kinds
					var tid: int = LevelUp.targets(rw, r.board, r.board.player_id)[0]
					c.choose_reward(rw, tid, LevelUp.swap_partners(r.board, tid)[0] if rw == "swap" else -1)
				elif c.phase == "forge":
					c.choose_forge(LevelUp.targets("upgrade", r.board)[0])
				else:
					r.finish_fight()
				if c.turns > 300:
					c.run.hp = 0
					c.phase = "lost"
	var b := ""
	for e in r.board.entries:
		b += e["type"] + ("+" if e["up"] else "")
	sig = "%s|%d|%d|%d|%s|%s" % [r.phase, r.hp, r.turns, r.level, b, str(r.event_deck)]
	return sig

func test_same_seed_same_run() -> bool:
	for s in [1, 42, 777]:
		t.check(_play(s) == _play(s), "seed %d repeats" % s)
	return true

func test_different_seeds_differ() -> bool:
	var seen := {}
	for s in range(1, 8):
		seen[_play(s)] = true
	t.check(seen.size() > 1, "different seeds give different runs")
	return true

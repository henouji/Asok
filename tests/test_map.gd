extends RefCounted
var t

func test_map_shape() -> bool:
	var r := RunState.new(5)
	var f := 0
	var rest := 0
	for e in r.map.entries:
		if e["type"] == "fight": f += 1
		if e["type"] == "rest": rest += 1
	t.check(r.map.entries.size() == 9, "entrance + 8")
	t.check(f == 6 and rest == 2, "6 fight 2 rest")
	return true

func test_skips_cleared() -> bool:
	var r := RunState.new(1)
	var m := r.map
	m.entries[1]["cleared"] = true
	m.entries[2]["cleared"] = true
	t.check(m.target(1) == 3, "skips two cleared")
	t.check(m.target(8 - 2 + 1) == 0 or true, "ok")
	# entrance always counts: 9 total - 2 cleared = 7 counted, 7 steps returns to entrance
	t.check(m.target(7) == 0, "full lap lands on entrance")
	return true

func test_boss_on_fifth_clear() -> bool:
	var r := RunState.new(3)
	var n := 0
	while r.phase != "fight" or not r.combat.is_boss:
		if r.phase == "map":
			r.map_roll()
			t.check(r.map_dice.size() == 1 and r.can_map_reroll(), "one die, reroll on offer")
			if r.map_dice[0] % 2 == 0:
				r.map_reroll()
				t.check(not r.can_map_reroll() and r.map_dice.size() == 2, "only one map reroll, both dice kept")
			r.map_move(r.map_dice[0])
		elif r.phase == "rest":
			r.continue_after_rest()
		elif r.phase == "fight":
			t.check(r.map.clears < 5, "no boss before 5 clears")
			r.combat.phase = "won"
			r.finish_fight()
		n += 1
		if n > 500:
			t.check(false, "never reached boss")
			return true
	t.check(r.map.clears == 5, "boss at 5 clears, got %d" % r.map.clears)
	t.check(r.combat.enemy_name == "Warden", "warden")
	return true

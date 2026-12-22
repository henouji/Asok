extends RefCounted
var t

func test_map_shape() -> bool:
	for s in [1, 5, 9]:
		var m := RunState.new(s).map
		t.check(m.rows.size() == Balance.MAP_ROWS + 2, "entrance + rows + boss")
		t.check(m.nodes[0]["type"] == "entrance" and m.nodes[m.boss_id()]["type"] == "boss", "entrance first, boss last")
		for r in range(1, m.rows.size() - 1):
			t.check(m.rows[r].size() == (2 if r % 2 == 1 else 3), "rows 2 and 3 wide in turn")
			var rests := 0
			for id in m.rows[r]:
				if m.nodes[id]["type"] == "rest": rests += 1
			t.check(rests <= 1, "at most one Rest a row")
			t.check(r >= Balance.MAP_REST_FROM_ROW or rests == 0, "no Rest before row %d" % Balance.MAP_REST_FROM_ROW)
	return true

func test_links_go_one_row_forward_and_rejoin() -> bool:
	for s in range(1, 30):
		var m := RunState.new(s).map
		var into := {}
		for id in m.nodes.size():
			var nx: Array = m.nodes[id]["next"]
			t.check(id == m.boss_id() or nx.size() >= 1, "every space leads on")
			t.check(nx.size() <= 2 or id == 0, "one or two ways on")
			for j in nx:
				t.check(m.row_of(j) == m.row_of(id) + 1, "links go one row forward")
				into[j] = into.get(j, 0) + 1
		for id in range(1, m.nodes.size()):
			t.check(into.get(id, 0) >= 1, "every space can be reached")
	# some spaces fork and some paths rejoin
	var m := RunState.new(3).map
	var forks := 0
	var joins := 0
	var into2 := {}
	for id in range(1, m.boss_id()):
		if m.nodes[id]["next"].size() == 2: forks += 1
		for j in m.nodes[id]["next"]:
			into2[j] = into2.get(j, 0) + 1
	for id in range(1, m.boss_id()):
		if into2.get(id, 0) == 2: joins += 1
	t.check(forks > 0 and joins > 0, "forks %d, rejoins %d" % [forks, joins])
	return true

func test_targets_follow_the_branches() -> bool:
	var m := RunState.new(4).map
	t.check(m.targets(1) == m.rows[1], "one step from the Entrance: either space of row 1")
	m.move_to(m.rows[1][0])
	var two: Array = m.targets(2)
	for id in two:
		t.check(m.row_of(id) == 3, "two steps: row 3")
	var by_hand := {}
	for a in m.nodes[m.pos]["next"]:
		for b in m.nodes[a]["next"]:
			by_hand[b] = true
	var keys := by_hand.keys()
	keys.sort()
	t.check(two == keys, "targets are every space two links on")
	return true

func test_boss_stops_you() -> bool:
	var m := RunState.new(2).map
	m.move_to(m.rows[Balance.MAP_ROWS][0])
	t.check(m.boss_in() == 1, "boss in 1")
	t.check(m.targets(6) == [m.boss_id()], "an overshoot ends on the boss")
	return true

func test_run_reaches_boss() -> bool:
	var r := RunState.new(3)
	var n := 0
	while r.phase != "fight" or not r.combat.is_boss:
		if r.phase == "map":
			r.map_roll()
			t.check(r.map_dice.size() == 1 and r.can_map_reroll(), "one die, reroll on offer")
			if r.map_dice[0] % 2 == 0:
				r.map_reroll()
				t.check(not r.can_map_reroll() and r.map_dice.size() == 2, "only one map reroll, both dice kept")
				t.check(r.map_targets().size() >= 1, "either die can be used")
			var before := r.map.row_of(r.map.pos)
			var pick: int = r.map_targets().keys()[-1]
			r.map_move(pick)
			t.check(r.map.row_of(r.map.pos) > before, "always moves forward")
		elif r.phase == "rest":
			r.continue_after_rest()
		elif r.phase == "fight":
			r.combat.phase = "won"
			r.finish_fight()
		n += 1
		if n > 100:
			t.check(false, "never reached boss")
			return true
	t.check(r.map.pos == r.map.boss_id(), "boss fight on the boss space")
	t.check(r.combat.enemy_name == "Warden", "warden")
	return true

func test_trail_follows_the_links() -> bool:
	var m := RunState.new(6).map
	for d in [3, 5, 2]:
		m.move_to(m.targets(d)[-1])
	t.check(m.trail.size() == m.row_of(m.pos) + 1, "one trail space per row marched")
	for k in range(1, m.trail.size()):
		t.check(m.nodes[m.trail[k - 1]]["next"].has(m.trail[k]), "each trail step is a link")
	for id in m.path:
		t.check(m.trail.has(id), "every stop is on the trail")
	return true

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

func test_moves_follow_the_links() -> bool:
	var r := RunState.new(4)
	t.check(r.map_targets() == r.map.rows[1], "from the Entrance: either space of row 1")
	r.map.move_to(r.map.rows[1][0])
	r.map.clear_here()
	t.check(r.map_targets() == r.map.nodes[r.map.pos]["next"], "then only the linked spaces")
	for id in r.map_targets():
		t.check(r.map.row_of(id) == 2, "one row on")
	return true

func test_five_stops_then_the_boss() -> bool:
	for s in [3, 8, 21]:
		var r := RunState.new(s)
		var stops := 0
		var n := 0
		while r.phase != "fight" or not r.combat.is_boss:
			if r.phase == "map":
				var before := r.map.row_of(r.map.pos)
				r.map_move(r.map_targets()[-1])
				t.check(r.map.row_of(r.map.pos) == before + 1, "each move goes one row on")
				if not (r.phase == "fight" and r.combat.is_boss):
					stops += 1
			elif r.phase == "rest":
				r.continue_after_rest()
			elif r.phase == "fight":
				r.combat.phase = "won"
				r.finish_fight()
			n += 1
			if n > 100:
				t.check(false, "never reached boss")
				return true
		t.check(stops == Balance.MAP_ROWS, "%d stops before the boss, got %d" % [Balance.MAP_ROWS, stops])
		t.check(r.map.pos == r.map.boss_id(), "boss fight on the boss space")
		t.check(r.combat.enemy_name == "Warden", "warden")
	return true

func test_trail_follows_the_links() -> bool:
	var m := RunState.new(6).map
	for k in 3:
		m.move_to(m.nodes[m.pos]["next"][-1])
	t.check(m.trail == m.path, "one row a move: the trail is the stops")
	for k in range(1, m.trail.size()):
		t.check(m.nodes[m.trail[k - 1]]["next"].has(m.trail[k]), "each trail step is a link")
	return true

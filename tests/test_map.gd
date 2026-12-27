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
				r.combat.tower_due = false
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

func test_monsters_are_on_the_map() -> bool:
	for s in range(1, 40):
		var m := RunState.new(s).map
		for r in range(1, m.rows.size() - 1):
			var seen := {}
			for id in m.rows[r]:
				var e: Dictionary = m.nodes[id]
				if e["type"] == "rest":
					t.check(e["enemy"] == "" and not e["elite"], "a Rest has no monster")
					continue
				t.check(e["enemy"] in Enemies.NORMAL["rampart"] and not seen.has(e["enemy"]), "a different monster on each Fight of a row")
				t.check(r > 1 or not e["enemy"] in Enemies.NOT_FIRST, "no Brute in the first row")
				seen[e["enemy"]] = true
	var r := RunState.new(5)
	var id: int = r.map_targets()[0]
	var shown: String = r.map.nodes[id]["enemy"]
	r.map_move(id)
	t.check(r.combat.enemy_name == shown, "the monster on the map is the one you fight")
	return true

func test_elites_have_a_way_around() -> bool:
	for s in range(1, 200):
		var m := RunState.new(s).map
		var n := 0
		for r in m.rows.size():
			var here := 0
			for id in m.rows[r]:
				if m.nodes[id]["elite"]:
					here += 1
					t.check(m.nodes[id]["type"] == "fight", "an Elite is a Fight")
			t.check(here <= 1 and (here == 0 or r >= Balance.MAP_ELITE_FROM_ROW), "one a row at most, none early")
			n += here
		t.check(n >= 1, "seed %d has an Elite" % s)
		t.check(m.way_around(0), "and a way around")
	return true

func test_hp_grows_by_row_not_by_wins() -> bool:
	var hp := []
	for wins in [0, 4]:
		var r := RunState.new(2)
		r.map.pos = r.map.rows[4][0]
		r.fights_won = wins
		r._start_fight("Slime")
		hp.append(r.combat.enemy_max)
	t.check(hp[0] == hp[1] and hp[0] == Enemies.max_hp("Slime", 3), "row 4 is three rows deep, got %s" % str(hp))
	return true

func _beaten_elite() -> Combat:
	var r := RunState.new(7)
	r.map.pos = r.map.rows[3][0]
	r._start_fight("Slime", true)
	r.combat.banked = 1
	r.combat.phase = "won"
	r.finish_fight()
	r.combat.skip_win_pick()
	r.finish_fight()
	return r.combat

func test_elite_fight_and_reward() -> bool:
	var r := RunState.new(7)
	r._start_fight("Slime", true)
	t.check(r.combat.enemy_max == Enemies.max_hp("Slime", 0) * Balance.ELITE_HP_PCT / 100, "more HP")
	t.check(r.combat.hazards.size() == Balance.ELITE_TRAPS, "starts with a trap")
	var c := _beaten_elite()
	t.check(c.phase == "reward" and c.offer.size() == Balance.ELITE_TOWER_CARDS, "towers to choose from: %s" % str(c.offer))
	t.check(c.offer.all(func(o): return LevelUp.TOWERS.has(o)) and c.offer[0] != c.offer[1], "two different towers")
	var id: int = c.run.board.empty_corner_ids()[0]
	t.check(c.choose_reward(c.offer[0], id) and c.run.board.entry(c.run.board.index_of(id))["type"] != "empty", "built")
	t.check(c.phase == "reward" and c.banked == 1 and c.offer.size() == 3, "then the level-up, still to pick")
	c = _beaten_elite()
	c.skip_tower()
	t.check(c.phase == "reward" and c.banked == 1 and not c.tower_due, "a skipped tower leaves the level-up")
	t.check(c.run.board.empty_corner_ids().size() == 3, "nothing built")
	return true

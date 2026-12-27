extends RefCounted
var t
const H := preload("res://tests/helpers.gd")

## The helpers' ring with ice on these indices, and no trap or event space on it.
func _icy(enemy: String, spots: Array, move: int = 0) -> Combat:
	var c := H.fight(1, enemy)
	for i in spots:
		c.run.board.ice[c.run.board.id_at(i)] = true
	c.move_index = move
	c._pick_target()
	return c

func _i(c: Combat, i: int) -> int:
	return c.run.board.id_at(i)

func test_the_keep_has_its_own_monsters() -> bool:
	for s in range(1, 20):
		for n in RunState.new(s, "knight", "frozen").map.nodes:
			if n["type"] == "fight":
				t.check(n["enemy"] in Enemies.NORMAL["frozen"], "at home: " + n["enemy"])
				t.check(n["row"] > 1 or n["enemy"] != "Mammoth", "no Mammoth in the first row")
	return true

func test_spider_webs_the_end_of_a_slide() -> bool:
	var c := _icy("Ice Spider", [2, 5], 1)   # 3 ends a slide; after 5 comes a corner
	t.check(c.target_id == _i(c, 3), "shown first")
	c._enemy_act(false)
	t.check(c.hazards.has(_i(c, 3)) and c.hazards[_i(c, 3)]["kind"] == "web", "built there")
	c.enemy_hp = 90
	var hp := c.run.hp
	var bl := c.run.block
	H.go(t, c, 2, 0, false)
	t.check(c.run.board.player_index() == 3 and c.run.hp == hp - Balance.HAZARDS["web"]["land"], "the slide ends in it")
	t.check(c.run.block == bl + Balance.DEFEND_BLOCK, "the space still works")
	c = _icy("Ice Spider", [5], 1)
	t.check(c.intent() == ["build", "spikes"], "nowhere to spin: Spikes")
	return true

func test_wolf_wind_moves_you_one_further_once() -> bool:
	var c := _icy("Frost Wolf", [], 1)
	c._enemy_act(false)
	c.event_id = -1
	c.dice = [3]
	c.phase = "pick"
	c.enemy_hp = 90
	t.check(c.options()[0]["steps"] == 4 and c.options()[0]["target"] == 4, "3 becomes 4")
	c.play(c.options()[0])
	t.check(c.run.board.player_index() == 4 and c.wind == 0, "and then it is over")
	return true

func test_snowman_walls_stop_you_and_melt() -> bool:
	var c := _icy("Snowman", [], 1)
	var k: int = c.run.board.index_of(c.target_id)
	t.check(k >= Balance.SNOW_AHEAD[0] and k <= Balance.SNOW_AHEAD[1], "ahead of you: %d" % k)
	c._enemy_act(false)
	t.check(c.hazards[_i(c, k)]["kind"] == "snow_wall", "built")
	c.hazards.clear()
	H.put(c, 1, "snow_wall")
	c.event_id = -1
	var hp := c.enemy_hp
	H.go(t, c, 5, 0, false)
	t.check(c.run.board.player_index() == 1 and c.enemy_hp == hp - Balance.ATTACK_BASE, "it stops you, and the space works")
	t.check(not c.hazards.has(_i(c, 1)), "and it breaks")
	c = _icy("Brute", [])
	H.put(c, 8, "snow_wall")
	for n in Balance.SNOW_MELT:
		t.check(c.hazards.has(_i(c, 8)), "stands for turn %d" % n)
		c.move_index = 0
		c._enemy_act(false)
	t.check(not c.hazards.has(_i(c, 8)), "melted")
	return true

func test_mammoth_cracks_hurt_only_a_slide() -> bool:
	var c := _icy("Mammoth", [2])
	t.check(c.target_id == _i(c, 2), "on the ice")
	c._enemy_act(false)
	t.check(c.hazards[_i(c, 2)]["kind"] == "crack", "cracked")
	t.check(c.preview(3)["total"] == 0, "walking over it is safe")
	var dmg: int = Balance.HAZARDS["crack"]["slide"]
	var opt := {"die": 0, "nudge": 0, "steps": 2, "cost": 0, "target": 2}
	t.check(c.preview(2)["total"] == dmg and c.forecast(opt)["hp"] == c.run.hp - dmg, "a slide is not")
	c.event_id = -1
	var hp := c.run.hp
	H.go(t, c, 2, 0, false)
	t.check(c.run.hp == hp - dmg and c.run.board.player_index() == 3, "it hurts, you still slide")
	t.check(c.hazards.get(_i(c, 2), {}).get("kind", "") != "crack" and c.run.board.is_icy(2), "the ice closes")
	return true

func test_mammoth_builds_when_all_ice_is_cracked() -> bool:
	var c := _icy("Mammoth", [2])
	H.put(c, 2, "crack")
	t.check(c.intent() == ["build", "spikes"], "Spikes")
	return true

func test_full_board_never_strengthens_snow_or_cracks() -> bool:
	var c := _icy("Brute", [])
	for id in c.run.board.plot_ids():
		c.hazards[id] = Enemies.new_hazard("snow_wall")
	t.check(c._choose_plot() == -1, "nothing to make stronger")
	return true

## What the forecast says is what happens, over whole fights with every monster of the Keep.
func test_forecast_matches() -> bool:
	for s in range(1, 40):
		var r := RunState.new(s, "knight", "frozen")
		r._start_fight((Enemies.NORMAL["frozen"] + ["Frost Dragon"])[s % 5])
		var c := r.combat
		c.enemy_hp = 500
		r.hp = 400
		r.max_hp = 400
		for turn in 25:
			c.roll()
			c.event_id = -1
			var o: Dictionary = c.options()[turn % c.options().size()]
			var f := c.forecast(o)
			c.play(o)
			t.check(r.hp == f["hp"], "seed %d turn %d: %d HP, forecast %d" % [s, turn, r.hp, f["hp"]])
			if c.phase != "roll":
				break
	return true

func test_dragon_freezes_a_side_and_it_thaws() -> bool:
	var c := _icy("Frost Dragon", [], 1)
	t.check(c.is_boss, "a boss")
	c.target_id = _i(c, 3)
	t.check(c.target_ids().size() == 5, "it shows the whole side")
	c._enemy_act(false)
	var b := c.run.board
	t.check([1, 2, 3, 4, 5].all(func(i): return b.is_icy(i)) and not b.is_icy(7), "one side is ice")
	t.check(c.preview(2)["landed"] == 6, "you slide to the corner")
	t.check(b.ice.is_empty(), "not for good")
	c.run.max_hp = 500
	c.run.hp = 500
	c.move_index = 0
	for n in Balance.BREATH_TURNS:
		t.check(b.is_icy(2), "still ice after %d" % n)
		c.move_index = 0
		c._enemy_act(false)
	t.check(not b.is_icy(2), "thawed")
	return true

func test_no_frost_after_the_fight() -> bool:
	var c := _icy("Frost Dragon", [], 1)
	c._enemy_act(false)
	c.enemy_hp = 0
	c._check_over()
	t.check(c.run.board.frost.is_empty(), "gone with the dragon")
	return true

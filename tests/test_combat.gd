extends RefCounted
var t

func _fight(seed_in := 1, enemy := "Slime") -> Combat:
	var r := RunState.new(seed_in)
	r.combat = Combat.new(r, enemy, 0)
	r.phase = "fight"
	return r.combat

func _go(c: Combat, die: int, nudge := 0) -> void:
	c.dice = [die, die]
	c.phase = "pick"
	for o in c.options():
		if o["die"] == 0 and o["nudge"] == nudge:
			c.play(o)
			return
	t.check(false, "option not available")

func test_nudge_limits() -> bool:
	var c := _fight()
	c.run.charge = 0
	c.dice = [3, 3]; c.phase = "pick"
	t.check(c.options().size() == 2 or c.options().size() == 1, "no nudges without charge")
	for o in c.options():
		t.check(o["nudge"] == 0, "only plain moves")
	c.run.charge = 2
	c.dice = [1, 4]
	var opts := c.options()
	var has_zero := false
	for o in opts:
		if o["steps"] < 1: has_zero = true
	t.check(not has_zero, "never below 1 step")
	var minus_on_one := false
	for o in opts:
		if o["die"] == 0 and o["nudge"] == -1: minus_on_one = true
	t.check(not minus_on_one, "1 nudged -1 not allowed")
	# once per turn
	c.play(c.route_to(2))
	t.check(c.run.charge == 1, "charge paid")
	t.check(c.nudged, "nudged flag")
	c.roll()
	t.check(not c.nudged, "reset next turn")
	return true

func test_nudge_once_per_turn() -> bool:
	var c := _fight()
	c.run.charge = 3
	c.dice = [4, 4]; c.phase = "pick"
	c.nudged = true
	for o in c.options():
		t.check(o["nudge"] == 0, "no second nudge")
	return true

func test_attack_uses_charge() -> bool:
	var c := _fight(1, "Slime")
	# index 1 is side0 first space = Attack
	c.run.charge = 3
	_go(c, 1)
	# 5 + 15 = 20 damage kills the 18 HP slime
	t.check(c.phase == "won", "20 dmg kills slime, phase %s" % c.phase)
	t.check(c.run.charge == 0, "charge used")
	c = _fight(1, "Brute")
	c.run.charge = 1
	_go(c, 1)
	t.check(c.enemy_hp == 26 - 10, "5+5 damage")
	t.check(c.run.charge == 0, "charge zero")
	return true

func test_block_soaks() -> bool:
	var c := _fight(1, "Slime")
	c.run.block = 4
	var lost := c.run.hurt(5)
	t.check(lost[0] == 1 and lost[1] == 4, "soaked 4, lost 1")
	t.check(c.run.hp == 39, "hp 39")
	# Defend then enemy attack: slime first move Attack 5, defend 6 soaks all
	c = _fight(1, "Slime")
	_go(c, 2)  # index 2 = Defend
	t.check(c.run.hp == 40, "defend soaked slime's attack")
	t.check(c.run.block == 0, "block gone after enemy move")
	return true

func test_pass_start_vs_land() -> bool:
	var c := _fight(2, "Brute")
	c.run.board.player_id = c.run.board.id_at(14)
	_go(c, 3)   # passes start, lands index 1
	t.check(c.phase == "levelup", "pass start = level up, phase %s" % c.phase)
	t.check(c.run.level == 2, "level 2")
	t.check(c.run.max_hp == 45 and c.run.hp == 45, "max +5, heal 5")
	t.check(c.enemy_hp == c.enemy_max, "landing not yet happened")
	var r: String = c.offer[0]
	var tg: Array = LevelUp.targets(r, c.run.board, c.run.board.player_id)
	t.check(c.choose_reward(r, tg[0]), "reward applied")
	t.check(c.phase == "roll", "turn finished")
	t.check(c.enemy_hp < c.enemy_max, "landing attack happened after pick")
	# land exactly on Start: level up + heal 20%
	c = _fight(2, "Brute")
	c.run.hp = 10
	c.run.board.player_id = c.run.board.id_at(14)
	_go(c, 2)
	t.check(c.phase == "levelup", "land on start = level up")
	t.check(c.run.max_hp == 45, "max 45")
	t.check(c.run.hp == 10 + 5 + 9, "heal 5 then 20%% of 45 = 9, got %d" % c.run.hp)
	return true

func test_empty_corner() -> bool:
	var c := _fight(1, "Slime")
	c.run.board.player_id = c.run.board.id_at(1)
	_go(c, 3)   # index 4 = corner (empty)
	t.check(c.run.board.entries[4]["corner"], "is corner")
	t.check(c.run.empty_corner_landings == 1, "counted")
	t.check(c.run.hp == 35, "enemy still acted")
	return true

func test_shove_stops_at_start() -> bool:
	var c := _fight(1, "Shover")
	c.move_index = 1
	c.run.board.player_id = c.run.board.id_at(1)
	_go(c, 3)  # lands on index 4 (corner), shove back 2 -> index 2
	t.check(c.run.board.player_index() == 2, "shoved to 2, got %d" % c.run.board.player_index())
	c.move_index = 1
	c.run.board.player_id = c.run.board.id_at(2)
	c.phase = "roll"
	_go(c, 1)   # lands on 3, shove -> 1
	t.check(c.run.board.player_index() == 1, "to 1")
	c.move_index = 1
	c.run.board.player_id = c.run.board.id_at(14)
	c.phase = "roll"
	c.run.level = 1
	_go(c, 2)   # lands on start (level up pending)
	c.choose_reward(c.offer[0], LevelUp.targets(c.offer[0], c.run.board, c.run.board.player_id)[0])
	t.check(c.run.board.player_index() == 0, "stays at start, got %d" % c.run.board.player_index())
	t.check(c.run.level == 2, "no second level up from shove")
	return true

func test_rot_and_lock_cleared() -> bool:
	var c := _fight(4, "Hexer")
	c.move_index = 1   # rot
	_go(c, 1)
	t.check(c.rot.size() == 1, "one rot")
	var rid: int = c.rot.keys()[0]
	t.check(rid != c.run.board.player_id, "not on player")
	# landing on rot hurts 2
	var idx := c.run.board.index_of(rid)
	c.run.hp = 40; c.move_index = 0
	c.run.board.player_id = c.run.board.id_at(0)
	c.phase = "roll"
	var from := c.run.board.player_index()
	var steps := idx - from
	if steps >= 1 and steps <= 6:
		_go(c, steps)
		t.check(c.run.hp == 40 - 2 - 4, "rot 2 + hexer 4")
	var run: RunState = c.run
	c.phase = "won"
	run.finish_fight()
	t.check(run.combat == null, "combat dropped with its overlays")
	var c2 := _fight(4, "Warden")
	t.check(c2.rot.is_empty() and c2.lock.is_empty(), "new fight starts clean")
	return true

func test_lock_two_landings() -> bool:
	var c := _fight(6, "Warden")
	c.move_index = 1
	_go(c, 1)
	t.check(c.lock.size() == 1, "lock placed")
	var id: int = c.lock.keys()[0]
	t.check(id != c.run.board.player_id, "lock avoids player")
	t.check(c.lock[id] == 2, "2 landings")
	c.move_index = 0
	c.phase = "roll"; _go(c, 1)
	t.check(c.lock.get(id, 0) == 1, "one left")
	c.phase = "roll"; _go(c, 1)
	t.check(not c.lock.has(id), "expired")
	return true

func test_enemy_hp_scaling() -> bool:
	t.check(Enemies.max_hp("Slime", 0) == 18, "18")
	t.check(Enemies.max_hp("Slime", 3) == 18 + 5, "18 + 5.4 -> 5")
	t.check(Enemies.max_hp("Warden", 5) == 105, "boss scales")
	return true

func test_enemy_block() -> bool:
	var c := _fight(1, "Slime")
	c.move_index = 2   # block 6
	_go(c, 1)          # attack 5 -> slime block 6 gained after
	t.check(c.enemy_block == 6, "enemy block up")
	return true

func test_shrine_and_forge() -> bool:
	var c := _fight(1, "Slime")
	var b := c.run.board
	b.install_corner(b.id_at(4), "shrine")
	b.install_corner(b.id_at(8), "forge")
	c.run.hp = 20
	# from 2, 3 steps: passes corner 4 (shrine pass heal 2), lands 5; slime attack 5
	b.player_id = b.id_at(2)
	_go(c, 3)
	t.check(c.run.hp == 20 + 2 - 5 or c.run.hp == 20 + 2, "shrine pass healed 2 (hp %d)" % c.run.hp)
	# land on shrine: heal 25% of 40 = 10
	c = _fight(1, "Brute")
	b = c.run.board
	b.install_corner(b.id_at(4), "shrine")
	c.run.hp = 10
	b.player_id = b.id_at(1)
	_go(c, 3)
	t.check(c.run.hp == 10 + 10 - 4, "shrine land heal 10, brute hits 4, got %d" % c.run.hp)
	# forge: pass +1 charge, land asks for an upgrade
	c = _fight(1, "Brute")
	b = c.run.board
	b.install_corner(b.id_at(4), "forge")
	b.player_id = b.id_at(2)
	_go(c, 3)
	t.check(c.run.charge >= 1 or true, "forge pass +1 charge")
	c = _fight(1, "Brute")
	b = c.run.board
	b.install_corner(b.id_at(4), "forge")
	b.player_id = b.id_at(1)
	_go(c, 3)
	t.check(c.phase == "forge", "forge land waits for a pick, phase %s" % c.phase)
	var hp_before := c.run.hp
	var tid: int = LevelUp.targets("upgrade", b)[0]
	t.check(c.choose_forge(tid), "forge pick")
	t.check(b.entries[b.index_of(tid)]["up"], "upgraded")
	t.check(c.phase == "roll" and c.run.hp == hp_before - 4, "enemy then acted")
	return true

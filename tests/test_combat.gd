extends RefCounted
var t
const H := preload("res://tests/helpers.gd")
const P := Balance.PLAYER_HP
var SP: Dictionary = Balance.HAZARDS["spikes"]
var BS: Dictionary = Balance.HAZARDS["big_spikes"]
var RT: Dictionary = Balance.HAZARDS["rot"]

func test_nudge_limits() -> bool:
	var c := H.fight()
	c.run.charge = 0
	c.dice = [3]; c.phase = "pick"
	for o in c.options():
		t.check(o["nudge"] == 0, "only plain moves")
	c.run.charge = 2
	c.dice = [1]
	for o in c.options():
		t.check(o["steps"] >= 1, "never below 1 step")
		t.check(o["nudge"] != -1, "1 nudged -1 not allowed")
	c.play(c.route_to(2))
	t.check(c.run.charge == 1, "charge paid")
	t.check(c.nudged, "nudged flag")
	c.roll()
	t.check(not c.nudged, "reset next turn")
	c.nudged = true
	for o in c.options():
		t.check(o["nudge"] == 0, "no second nudge")
	return true

func test_one_die_and_one_reroll() -> bool:
	var c := H.fight()
	c.roll()
	t.check(c.dice.size() == 1, "one die, got %s" % str(c.dice))
	t.check(c.can_reroll(), "reroll on offer")
	var first: int = c.dice[0]
	c.events = []
	c.reroll()
	t.check(c.dice.size() == 2 and c.dice[0] == first and c.dice[1] >= 1 and c.dice[1] <= 6, "first die kept, new one added")
	var dice_used := {}
	for o in c.options():
		dice_used[o["die"]] = true
	t.check(dice_used.size() == 2, "either die can be used")
	t.check(c.events.any(func(e): return e["t"] == "roll" and e.get("reroll", false)), "reroll event")
	t.check(not c.can_reroll(), "only one reroll")
	t.check(c.phase == "pick", "still picking")
	return true

func test_reroll_costs_a_token() -> bool:
	var c := H.fight()
	t.check(c.run.tokens == Balance.TOKENS_START, "tokens at the start of a run")
	c.roll()
	c.reroll()
	t.check(c.run.tokens == Balance.TOKENS_START - 1, "one spent")
	t.check(c.events.any(func(e): return e["t"] == "tokens" and e["n"] == -1 and e["total"] == c.run.tokens), "token event")
	c.phase = "roll"
	c.run.tokens = 0
	c.roll()
	t.check(not c.can_reroll(), "no token, no reroll")
	t.check(not c.options().is_empty(), "the die can still be used")
	return true

func test_start_gives_tokens() -> bool:
	for landed in [false, true]:
		var c := H.fight()
		c.run.tokens = 0
		H.at(c, 23)
		H.go(t, c, 1 if landed else 2)
		var want: int = Balance.START_LAND_TOKENS if landed else Balance.START_PASS_TOKENS
		t.check(c.run.tokens == want, "%d tokens, got %d" % [want, c.run.tokens])
	var full := H.fight()
	full.run.tokens = Balance.TOKEN_CAP
	full.events = []
	H.at(full, 23)
	H.go(t, full, 1)
	t.check(full.run.tokens == Balance.TOKEN_CAP, "never more than the cap")
	t.check(not full.events.any(func(e): return e["t"] == "tokens"), "no event when nothing was gained")
	return true

func test_tokens_carry_over() -> bool:
	var c := H.fight()
	c.run.tokens = 1
	c.enemy_hp = 0
	c._check_over()
	c.win_picked = true
	c.run.finish_fight()
	t.check(c.run.phase == "map" and c.run.tokens == 1, "kept after a win")
	c.run._start_fight("Slime")
	t.check(c.run.tokens == 1, "and in the next fight")
	return true

func test_nudge_after_reroll() -> bool:
	var c := H.fight()
	c.run.charge = 1
	c.roll()
	c.reroll()
	var nudges := 0
	for o in c.options():
		if o["nudge"] != 0: nudges += 1
	t.check(nudges > 0, "nudge still allowed after a reroll")
	c.event_id = -1; c.move_index = 0; c.target_id = -1
	c.play(c.options()[0])
	c.roll()
	t.check(c.can_reroll(), "next turn gets a fresh reroll")
	return true

func test_attack_uses_charge() -> bool:
	var c := H.fight(1, "Slime")
	c.run.charge = 3
	H.go(t, c, 1)   # index 1 = Attack, 7 + 15 = 22 kills the 14 HP slime
	t.check(c.phase == "won", "22 dmg kills slime, phase %s" % c.phase)
	t.check(c.run.charge == 0, "charge used")
	c = H.fight(1, "Brute")
	c.run.charge = 1
	H.go(t, c, 1)
	t.check(c.enemy_hp == c.enemy_max - Balance.ATTACK_BASE - Balance.ATTACK_PER_CHARGE, "base + 1 Charge")
	t.check(c.run.charge == 0, "charge zero")
	return true

func test_primed_attack_keeps_one() -> bool:
	var c := H.fight()
	H.at(c, 13)
	c.run.charge = 2
	H.go(t, c, 2)   # lands 15, an Attack right after the Charge at 14
	t.check(c.enemy_hp == c.enemy_max - Balance.ATTACK_BASE - 2 * Balance.ATTACK_PER_CHARGE, "2 Charge hit, got %d" % (c.enemy_max - c.enemy_hp))
	t.check(c.run.charge == 1, "primed keeps 1, got %d" % c.run.charge)
	# not primed once the Charge before it is gone
	c = H.fight()
	c.run.board.remove(c.run.board.id_at(14))
	H.at(c, 13)     # 14 is now the Attack
	c.run.charge = 2
	H.go(t, c, 1)
	t.check(c.run.charge == 0, "unprimed uses all")
	# with 0 Charge a primed Attack does not create Charge
	c = H.fight()
	H.at(c, 13)
	H.go(t, c, 2)
	t.check(c.run.charge == 0, "no Charge from nothing")
	return true

func test_plots_do_nothing() -> bool:
	var c := H.fight()
	c.run.charge = 2
	c.run.hp = 30
	H.go(t, c, 2)   # index 2 = empty plot
	t.check(c.run.board.player_index() == 2, "on the plot")
	t.check(c.run.hp == 30 and c.run.charge == 2 and c.run.block == 0, "nothing changed")
	t.check(c.enemy_hp == c.enemy_max, "enemy untouched")
	H.go(t, c, 3)   # passes 3,4 lands 5 (plot); passing plain spaces/plots does nothing
	t.check(c.run.hp == 30 and c.run.charge == 2, "passing nothing changed")
	return true

func test_upgraded_pass_effects() -> bool:
	var c := H.fight()
	var b := c.run.board
	b.upgrade(b.id_at(1)); b.upgrade(b.id_at(3)); b.upgrade(b.id_at(4))
	H.put(c, 5, "spikes")
	# from Start, 5 steps: pass A+ (2 dmg), plot, D+ (+2 Block), C+ (+1 Charge), land on Spikes 8
	H.go(t, c, 5)
	t.check(c.enemy_hp == c.enemy_max - Balance.ATTACK_UP_PASS_DAMAGE, "Attack+ pass hits")
	t.check(c.run.charge == 1, "Charge+ pass +1")
	t.check(c.run.hp == P - (SP["land"] - Balance.DEFEND_UP_PASS_BLOCK), "Defend+ pass Block soaked some of the landing, hp %d" % c.run.hp)
	t.check(c.run.block == 0, "leftover Block lost after landing")
	return true

func test_half_the_block_survives_a_landing() -> bool:
	var c := H.fight()
	H.put(c, 5, "spikes")
	H.put(c, 9, "spikes")
	H.at(c, 2)
	H.go(t, c, 1)   # land Defend at 3
	t.check(c.run.block == 6, "Block 6 after Defend, enemy move does not clear it")
	H.go(t, c, 3)   # passes 4, 5 (spikes 2, soaked), lands 6
	t.check(c.run.hp == P - maxi(0, SP["pass"] - Balance.DEFEND_BLOCK), "pass damage soaked, hp %d" % c.run.hp)
	t.check(c.run.block == (Balance.DEFEND_BLOCK - SP["pass"]) / 2, "half of the rest is left, got %d" % c.run.block)
	var left := c.run.block
	H.go(t, c, 4)   # passes 7, 8, 9 (spikes), lands 10
	t.check(c.run.hp == P - (SP["pass"] - left), "and it soaks on the next move, hp %d" % c.run.hp)
	c = H.fight()
	c.run.block = 5
	H.go(t, c, 2)
	t.check(c.run.block == 2, "rounded down, got %d" % c.run.block)
	return true

func test_level_up_banked() -> bool:
	var c := H.fight()
	H.at(c, 22)
	H.go(t, c, 3)   # passes 23 and Start, lands 1 (Attack)
	t.check(c.phase == "roll", "no reward menu mid-fight, phase %s" % c.phase)
	t.check(c.banked == 1, "1 banked")
	t.check(c.run.level == 2, "level 2")
	t.check(c.run.max_hp == P + Balance.LEVEL_MAX_HP and c.run.hp == P + Balance.LEVEL_HEAL, "max up, heal")
	t.check(c.enemy_hp < c.enemy_max, "landing attack happened")
	c = H.fight()
	c.run.hp = 10
	H.at(c, 22)
	H.go(t, c, 2)
	t.check(c.phase == "roll" and c.banked == 1, "land on start banks")
	t.check(c.run.hp == 10 + Balance.LEVEL_HEAL + (P + Balance.LEVEL_MAX_HP) * Balance.START_LAND_HEAL_PCT / 100, "level heal then Start heal, got %d" % c.run.hp)
	return true

func test_banked_rewards_after_win() -> bool:
	var c := H.fight(3, "Slime")
	var r := c.run
	c.banked = 2
	c.enemy_hp = 1
	H.go(t, c, 1)
	t.check(c.phase == "won", "won")
	r.finish_fight()
	t.check(c.phase == "win_pick", "the new space comes first, phase %s" % c.phase)
	c.skip_win_pick()
	r.finish_fight()
	t.check(r.phase == "fight" and c.phase == "reward", "rewards first, phase %s" % c.phase)
	t.check(c.offer.size() == 3, "3 cards")
	var rw: String = c.offer[0]
	t.check(c.choose_reward(rw, LevelUp.targets(rw, r.board, r.board.player_id)[0]), "pick 1")
	t.check(c.phase == "reward" and c.banked == 1, "second pick waits")
	r.finish_fight()
	t.check(r.phase == "fight", "cannot leave before picking")
	rw = c.offer[0]
	t.check(c.choose_reward(rw, LevelUp.targets(rw, r.board, r.board.player_id)[0]), "pick 2")
	t.check(c.phase == "won" and c.banked == 0, "done")
	r.finish_fight()
	t.check(r.phase == "map" or r.phase == "fight", "back to the map, phase %s" % r.phase)
	t.check(r.combat == null, "combat dropped")
	# dying loses banked rewards
	c = H.fight(3, "Slime")
	r = c.run
	c.banked = 2
	r.hp = 1
	H.put(c, 2, "spikes")
	H.at(c, 1)
	H.go(t, c, 1)   # lands on spikes at 2
	t.check(c.phase == "lost", "dead")
	r.finish_fight()
	t.check(r.phase == "defeat", "defeat, no rewards")
	return true

func test_fight_end_clears_board() -> bool:
	var c := H.fight(2, "Slime")
	H.put(c, 2, "spikes"); H.put(c, 9, "wall")
	c.lock[c.run.board.id_at(8)] = 2
	c.enemy_hp = 1
	H.go(t, c, 1)
	t.check(c.phase == "won", "won")
	t.check(c.hazards.is_empty() and c.lock.is_empty(), "hazards and locks gone")
	t.check(c.event_id == -1 and c.target_id == -1, "event space and target gone")
	t.check(c.hazards_at_end == 2, "counted 2 at end")
	# a fight that is won while the event space is out also removes it
	c = H.fight(2, "Slime")
	c.enemy_hp = 1
	c.dice = [1, 1]; c.phase = "pick"
	c.event_id = c.run.board.id_at(5)
	c.play(c.options()[0])
	t.check(c.phase == "won" and c.event_id == -1, "event removed on win")
	return true

func test_empty_corner() -> bool:
	var c := H.fight()
	H.at(c, 3)
	H.go(t, c, 3)
	t.check(c.run.board.entries[6]["corner"], "is corner")
	t.check(c.run.empty_corner_landings == 1, "counted")
	return true

func test_shove_stops_at_start() -> bool:
	var c := H.fight(1, "Shover")
	c.move_index = 1
	H.at(c, 3)
	H.go(t, c, 1)  # lands 4, shove back 2 -> 2
	t.check(c.run.board.player_index() == 2, "shoved to 2, got %d" % c.run.board.player_index())
	c.move_index = 1
	H.at(c, 22)
	H.go(t, c, 2)   # lands on Start (banked), shove keeps you at Start
	t.check(c.run.board.player_index() == 0, "stays at start")
	t.check(c.run.level == 2 and c.banked == 1, "no second level up from shove")
	return true

func test_lock_two_landings() -> bool:
	var c := H.fight(6, "Warden")
	c.move_index = 3
	H.go(t, c, 1, 0, false)
	t.check(c.lock.size() == 1, "lock placed")
	var id: int = c.lock.keys()[0]
	var e: Dictionary = c.run.board.entries[c.run.board.index_of(id)]
	t.check(id != c.run.board.player_id, "lock avoids player")
	t.check(e["type"] in ["A", "D", "C"], "lock on a space, not a plot or corner")
	t.check(c.lock[id] == 2, "2 landings")
	c.enemy_name = "Brute"   # from here the enemy only winds up
	H.go(t, c, 1)
	t.check(c.lock.get(id, 0) == 1, "one left")
	H.go(t, c, 1)
	t.check(not c.lock.has(id), "expired")
	# a locked space does nothing when landed on
	c = H.fight()
	c.lock[c.run.board.id_at(1)] = 2
	c.run.charge = 2
	H.go(t, c, 1)
	t.check(c.enemy_hp == c.enemy_max and c.run.charge == 2, "locked Attack does nothing")
	return true

func test_enemy_hp_scaling() -> bool:
	t.check(Enemies.max_hp("Slime", 0) == Enemies.DATA["Slime"]["hp"], "base HP")
	t.check(Enemies.max_hp("Slime", 3) == Enemies.DATA["Slime"]["hp"] + Enemies.DATA["Slime"]["hp"] * 3 * Balance.ENEMY_HP_PER_ROW_PCT / 100, "3 clears, rounded down")
	var w: int = Enemies.DATA["Warden"]["hp"]
	t.check(Enemies.max_hp("Warden", 5) == w + w * 5 * Balance.ENEMY_HP_PER_ROW_PCT / 100, "boss scales")
	return true

func test_shrine_and_forge() -> bool:
	var c := H.fight()
	var b := c.run.board
	b.build_tower(b.id_at(6), "shrine")
	c.run.hp = 20
	H.at(c, 4)
	H.go(t, c, 4)   # passes 5, Shrine, 7; lands 8 (Defend)
	t.check(c.run.hp == 20 + Balance.SHRINE_PASS_HEAL, "shrine pass healed (hp %d)" % c.run.hp)
	c.run.hp = 10
	H.at(c, 3)
	H.go(t, c, 3)
	t.check(c.run.hp == 10 + P * Balance.SHRINE_LAND_HEAL_PCT / 100, "shrine land heals a share, got %d" % c.run.hp)
	c = H.fight()
	b = c.run.board
	b.build_tower(b.id_at(6), "forge")
	H.at(c, 4)
	H.go(t, c, 4)
	t.check(c.run.charge == 1, "forge pass +1 charge")
	H.at(c, 3)
	H.go(t, c, 3)
	t.check(c.run.charge == 1 + Balance.FORGE_LAND_CHARGE, "forge land gives Charge too, got %d" % c.run.charge)
	t.check(c.phase == "forge", "forge land waits for a pick, phase %s" % c.phase)
	var tid: int = LevelUp.targets("upgrade", b)[0]
	t.check(c.choose_forge(tid), "forge pick")
	t.check(b.entries[b.index_of(tid)]["up"], "upgraded")
	t.check(c.phase == "roll" and c.turns == 2, "enemy then acted, turns %d" % c.turns)
	return true

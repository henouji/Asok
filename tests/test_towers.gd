extends RefCounted
## Battery and Banner towers. Layout by index: see tests/helpers.gd. The tower stands on corner 6:
## the side before it has one gun (1), the side after it two (7 and 10).
var t
const H = preload("res://tests/helpers.gd")

func _put(c: Combat, i: int, type: String) -> void:
	c.run.board.entries[i]["type"] = type

func _tower(piece: String, enemy_hp: int = 100) -> Combat:
	var c := H.fight()
	c.run.board.build_tower(c.run.board.id_at(6), piece)
	c.enemy_hp = enemy_hp
	return c

## Steps onto space `i` with the Banner's effect ready.
func _after_banner(i: int, type: String = "", charge: int = 0) -> Combat:
	var c := _tower("banner")
	if type != "":
		_put(c, i, type)
	c.run.charge = charge
	c.banner_ready = true
	H.at(c, i - 1)
	H.go(t, c, 1)
	return c

func _hits(c: Combat, src: String) -> Array:
	return c.events.filter(func(e): return e["t"] == "hit_enemy" and e["src"] == src)

# ---- Battery

func test_battery_pass_fires_the_side_before() -> bool:
	var c := _tower("battery")
	_put(c, 2, "R")
	_put(c, 5, "K")
	c.run.charge = 2
	H.at(c, 4)
	H.go(t, c, 5)   # over 5, the Battery, 7, 8; onto the plot at 9
	t.check(c.enemy_hp == 100 - 3 * Balance.BATTERY_PASS_DAMAGE, "Attack, Archer and Cannon, enemy at %d" % c.enemy_hp)
	t.check(c.run.charge == 2, "no Charge spent")
	t.check(_hits(c, "battery").map(func(e): return e["at"]) == [1, 2, 5], "one shot from each gun")
	return true

func test_battery_land_fires_both_sides() -> bool:
	var c := _tower("battery")
	_put(c, 9, "A")   # a set, and upgrades: neither changes a shot
	c.run.board.upgrade(c.run.board.id_at(7))
	c.run.charge = 1
	H.at(c, 5)
	H.go(t, c, 1)
	t.check(c.enemy_hp == 100 - 4 * Balance.BATTERY_LAND_DAMAGE, "guns 1, 7, 9 and 10, enemy at %d" % c.enemy_hp)
	t.check(c.run.charge == 1 and c.set_landings == 0, "no Charge spent, no set bonus")
	return true

func test_battery_on_every_corner() -> bool:
	var b := Board.new()
	t.check(b.battery_guns(6, true) == [1, 7, 10], "corner 6")
	t.check(b.battery_guns(12, true) == [7, 10, 15], "corner 12")
	t.check(b.battery_guns(18, false) == [15] and b.battery_guns(18, true) == [15, 19, 23], "corner 18, up to the last space")
	return true

func test_battery_skips_locked_guns() -> bool:
	var c := _tower("battery")
	c.lock[c.run.board.id_at(7)] = 2
	H.at(c, 5)
	H.go(t, c, 1)
	t.check(c.enemy_hp == 100 - 2 * Balance.BATTERY_LAND_DAMAGE, "two of three fire, enemy at %d" % c.enemy_hp)
	return true

func test_battery_without_guns() -> bool:
	var c := _tower("battery")
	for i in [1, 7, 10]:
		_put(c, i, "D")
	H.at(c, 5)
	H.go(t, c, 1)
	t.check(c.enemy_hp == 100 and c.phase == "roll", "nothing happens")
	return true

func test_battery_can_win_when_passed() -> bool:
	var c := _tower("battery", Balance.BATTERY_PASS_DAMAGE)
	_put(c, 2, "A")
	H.at(c, 4)
	H.go(t, c, 5)
	t.check(c.phase == "won", "the first shot ends the fight")
	t.check(_hits(c, "battery").size() == 1, "the second gun holds its fire")
	t.check(c.run.board.player_index() == 4, "the knight stays where the move began")
	return true

# ---- Banner

func test_banner_pass_gives_block_for_the_move() -> bool:
	var c := _tower("banner")
	H.put(c, 9, "spikes")
	H.put(c, 11, "spikes")
	H.at(c, 5)
	var pv := c.preview(6)   # over the Banner, 7, 8, spikes, 10; onto spikes
	t.check(pv["pass"] == 0 and pv["land"] == 10, "preview: the Banner stops the first spikes, %s" % str(pv))
	var hp := c.run.hp
	H.go(t, c, 6)
	t.check(hp - c.run.hp == pv["total"], "the preview was right: lost %d" % (hp - c.run.hp))
	t.check(c.run.block == 0 and not c.banner_ready, "Block gone on landing, passing readies nothing")
	return true

func test_preview_adds_nothing_before_the_banner() -> bool:
	var c := _tower("banner")
	H.put(c, 5, "spikes")
	H.at(c, 4)
	t.check(c.preview(3)["total"] == 4, "spikes before the Banner still hurt")
	return true

func test_banner_doubles_an_attack() -> bool:
	var c := _after_banner(7, "", 2)
	var dmg := Balance.ATTACK_BASE + 2 * Balance.ATTACK_PER_CHARGE
	t.check(c.enemy_hp == 100 - 2 * dmg - Balance.SET_ATTACK_DAMAGE, "the same damage twice, enemy at %d" % c.enemy_hp)
	t.check(c.run.charge == 0 and not c.banner_ready, "Charge spent, effect used")
	var spent := c.events.filter(func(e): return e["t"] == "charge")
	t.check(spent.size() == 1 and spent[0]["n"] == -2, "Charge spent once")
	return true

func test_banner_with_a_primed_attack() -> bool:
	var c := _tower("banner")
	c.run.charge = 2
	c.banner_ready = true
	H.at(c, 14)
	H.go(t, c, 1)
	t.check(c.enemy_hp == 100 - 2 * (Balance.ATTACK_BASE + 2 * Balance.ATTACK_PER_CHARGE), "twice, enemy at %d" % c.enemy_hp)
	t.check(c.run.charge == Balance.PRIMED_KEEP, "keeps its Charge as usual")
	return true

func test_banner_doubles_every_other_space() -> bool:
	t.check(_after_banner(8).run.block == 2 * Balance.DEFEND_BLOCK, "Defend")
	t.check(_after_banner(9, "C").run.charge == 2 * Balance.CHARGE_GAIN, "Charge")
	t.check(_after_banner(9, "D").run.block == 2 * Balance.DEFEND_BLOCK + Balance.SET_DEFEND_BLOCK,
		"Defend in a set of two: the set's bonus comes once")
	t.check(_after_banner(11, "R").enemy_hp == 100 - 2 * Balance.ARCHER_LAND_DAMAGE - Balance.SET_ATTACK_DAMAGE, "Archer")
	var k := _after_banner(11, "K", 3)
	t.check(k.enemy_hp == 100 - 60 - Balance.SET_ATTACK_DAMAGE and k.run.charge == 0, "Cannon, enemy at %d" % k.enemy_hp)
	var c := _tower("banner")
	_put(c, 9, "H")
	c.run.hp = 5
	c.banner_ready = true
	H.at(c, 8)
	H.go(t, c, 1)
	t.check(c.run.hp == 5 + 2 * Balance.KITCHEN_LAND_HEAL, "Field Kitchen, hp %d" % c.run.hp)
	return true

func test_banner_waits_for_a_space_that_does_something() -> bool:
	t.check(_after_banner(12).banner_ready, "a corner")
	t.check(_after_banner(9).banner_ready, "an empty plot")
	t.check(_after_banner(9, "X").banner_ready, "an Amplifier")
	t.check(_after_banner(9, "K").banner_ready, "a Cannon with no Charge")
	var c := _tower("banner")
	c.banner_ready = true
	H.put(c, 9, "ooze")
	H.at(c, 8)
	H.go(t, c, 1)
	t.check(c.banner_ready, "a hazard")
	c.lock[c.run.board.id_at(10)] = 3
	H.go(t, c, 1)
	t.check(c.banner_ready and c.enemy_hp == 100, "a locked space")
	c.event_id = c.run.board.id_at(15)
	c.run.event_deck = ["patch"]
	H.at(c, 14)
	c.move_index = 0
	H.go(t, c, 1, 0, false)
	t.check(c.cards_drawn == 1 and c.banner_ready, "an event card")
	return true

func test_banner_lands_and_does_not_stack() -> bool:
	var c := _tower("banner")
	for k in 2:
		H.at(c, 5)
		H.go(t, c, 1)
		t.check(c.banner_ready, "ready")
	H.go(t, c, 1)
	t.check(c.enemy_hp == 100 - 2 * Balance.ATTACK_BASE - Balance.SET_ATTACK_DAMAGE, "twice, not three times: %d" % c.enemy_hp)
	H.go(t, c, 3)
	t.check(c.enemy_hp == 100 - 3 * Balance.ATTACK_BASE - 2 * Balance.SET_ATTACK_DAMAGE, "then once again: %d" % c.enemy_hp)
	return true

func test_banner_ends_with_the_fight() -> bool:
	var c := _tower("banner", 1)
	c.banner_ready = true
	_put(c, 9, "R")
	H.at(c, 8)
	H.go(t, c, 3)   # the Attack at 10 is only passed; 9 (Archer) shoots and wins
	t.check(c.phase == "won" and not c.banner_ready, "cleared by the win")
	t.check(not Combat.new(c.run, "Slime", 1).banner_ready, "and not in the next fight")
	return true

func test_first_hit_can_end_the_fight() -> bool:
	var c := _tower("banner", Balance.ATTACK_BASE)
	c.banner_ready = true
	H.at(c, 6)
	H.go(t, c, 1)
	t.check(c.phase == "won" and _hits(c, "attack").size() == 1, "no second shot at a beaten enemy")
	return true

# ---- Banner and sets

func test_banner_makes_sets_of_two() -> bool:
	var b := Board.new()
	t.check(b.side_sets(7).is_empty(), "two Attacks are no set")
	b.build_tower(b.id_at(6), "banner")
	t.check(b.side_sets(7) == ["A"], "next to a Banner they are")
	t.check(b.sets_at(7) == ["A"] and b.sets_at(8).is_empty(), "only the Attacks")
	t.check(b.side_sets(1).is_empty(), "one of each on the side before: never with one")
	t.check(b.side_sets(19).is_empty(), "not on a side away from it")
	b.build_tower(b.id_at(12), "banner")
	b.entries[10]["type"] = "P"
	t.check(b.side_sets(7).is_empty(), "two Banners still need two")
	b.entries[9]["type"] = "X"
	t.check(b.side_sets(7) == ["A", "D"], "an Amplifier counts as any")
	b.jam[b.id_at(9)] = 1
	t.check(b.side_sets(7).is_empty(), "not while jammed")
	return true

func test_banner_before_start_reaches_the_last_side() -> bool:
	var b := Board.new()
	b.build_tower(b.id_at(18), "banner")
	t.check(b.side_sets(19) == ["A"] and b.side_sets(15).is_empty(), "19 and 23 are a set")
	return true

func test_tower_change_only_looks() -> bool:
	var b := Board.new()
	var id := b.id_at(6)
	t.check(b.tower_change(id, "banner") == {"gained": ["A"], "lost": []}, "a Banner completes a set")
	t.check(b.tower_change(id, "forge") == {"gained": [], "lost": []}, "a Forge does not")
	t.check(b.entries[6]["type"] == "empty", "nothing built")
	b.build_tower(id, "banner")
	t.check(b.tower_change(id, "shrine") == {"gained": [], "lost": ["A"]}, "replacing it breaks the set")
	return true

# ---- the screen

func test_every_tower_has_a_model_and_a_card() -> bool:
	var b := Board.new()
	var screen = preload("res://scenes/fight_screen.gd")
	for card in LevelUp.TOWERS:
		b.entries[6]["type"] = LevelUp.TOWERS[card]
		var m: String = BoardLayout.entry_parts(b, 6, 1)["parts"][-1]["m"]
		t.check(m != "tower_stump" and Vox.has(m), "%s has a model" % card)
		t.check(screen.CARD_MODEL.get(card) == m, "%s shows it on its card" % card)
		t.check(LevelUp.label(card) != card, "%s has a name" % card)
	return true

func test_works_twice_matches_the_landing() -> bool:
	for i in range(1, 24):
		for type in ["A", "D", "C", "R", "X", "K", "H", "L", "P"]:
			var c := _tower("banner", 1000)
			if not c.run.board.entries[i]["corner"]:
				_put(c, i, type)
			c.banner_ready = true
			c.event_id = -1
			var said := c.works_twice(i)
			H.at(c, i - 1)
			H.go(t, c, 1)
			t.check(c.banner_ready != said or i == 6, "%s on %d" % [type, i])
	return true

# ---- Wizard Tower, Oil Cauldron, Dragon Roost

func test_wizard_hits_more_per_charge_and_keeps_it() -> bool:
	var c := _tower("wizard")
	c.run.charge = 3
	H.at(c, 5)
	H.go(t, c, 1)
	t.check(c.enemy_hp == 100 - 4 * Balance.WIZARD_LAND_DAMAGE, "land, enemy at %d" % c.enemy_hp)
	t.check(c.run.charge == 3, "the Charge stays")
	c = _tower("wizard")
	c.run.charge = 2
	H.at(c, 5)
	H.go(t, c, 4)   # onto the plot at 9
	t.check(c.enemy_hp == 100 - 3 * Balance.WIZARD_PASS_DAMAGE and c.run.charge == 2, "pass, enemy at %d" % c.enemy_hp)
	c = _tower("wizard")
	H.at(c, 5)
	H.go(t, c, 1)
	t.check(c.enemy_hp == 100 - Balance.WIZARD_LAND_DAMAGE, "once without Charge")
	return true

## Takes a turn that does nothing itself: onto the empty plot at 9.
func _idle_turn(c: Combat) -> void:
	H.at(c, 8)
	H.go(t, c, 1)

func test_cauldron_fire_burns_out() -> bool:
	var c := _tower("cauldron")
	H.at(c, 5)
	H.go(t, c, 1)
	t.check(c.enemy_hp == 100 - Balance.BURN_DAMAGE, "burns before its next move, enemy at %d" % c.enemy_hp)
	for k in Balance.BURN_TURNS + 2:
		_idle_turn(c)
	t.check(c.enemy_hp == 100 - Balance.BURN_TURNS * Balance.BURN_DAMAGE, "then goes out, enemy at %d" % c.enemy_hp)
	return true

func test_cauldron_starts_over_and_never_stacks() -> bool:
	var c := _tower("cauldron")
	for k in 2:
		H.at(c, 5)
		H.go(t, c, 1)
	t.check(c.burn == Balance.BURN_TURNS - 1, "the count starts over")
	t.check(c.enemy_hp == 100 - 2 * Balance.BURN_DAMAGE, "one fire at a time, enemy at %d" % c.enemy_hp)
	return true

func test_cauldron_pass_splashes() -> bool:
	var c := _tower("cauldron")
	H.at(c, 5)
	H.go(t, c, 4)
	t.check(c.enemy_hp == 100 - Balance.CAULDRON_PASS_DAMAGE and c.burn == 0, "no fire on a pass")
	return true

func test_fire_can_win_before_the_enemy_moves() -> bool:
	var c := _tower("cauldron", Balance.BURN_DAMAGE)
	c.burn = 2
	H.at(c, 8)
	H.go(t, c, 1)
	t.check(c.phase == "won" and c.burn == 0, "the fire ends the fight, and goes out")
	t.check(not c.events.any(func(e): return e["t"] == "enemy"), "the enemy never gets its move")
	return true

func test_frenzy_does_not_burn() -> bool:
	var c := _tower("cauldron")
	c.burn = 2
	c._resolve_card("frenzy")
	t.check(c.burn == 2 and c.enemy_hp == 100, "an extra enemy move is not a turn")
	return true

func test_dragon_flies_once_per_fight() -> bool:
	var c := _tower("roost")
	for k in 2:
		H.at(c, 5)
		H.go(t, c, 1)
	t.check(c.enemy_hp == 100 - Balance.ROOST_LAND_DAMAGE, "once, enemy at %d" % c.enemy_hp)
	t.check(Combat.new(c.run, "Brute", 0).roosts_used.is_empty(), "ready again in the next fight")
	c = _tower("roost")
	H.at(c, 5)
	H.go(t, c, 4)
	t.check(c.enemy_hp == 100, "nothing on a pass")
	c.run.board.build_tower(c.run.board.id_at(12), "roost")
	for i in [5, 11]:
		H.at(c, i)
		H.go(t, c, 1)
	t.check(c.enemy_hp == 100 - 2 * Balance.ROOST_LAND_DAMAGE, "two Roosts, a dragon each, enemy at %d" % c.enemy_hp)
	return true

# ---- Ballista

func test_ballista_counts_the_spaces_moved() -> bool:
	for steps in [1, 4, 6]:
		var c := _tower("empty")
		_put(c, 9, "L")
		c.run.charge = 2
		H.at(c, 9 - steps)
		H.go(t, c, steps)
		t.check(_hits(c, "ballista")[0]["dmg"] == steps * Balance.BALLISTA_PER_SPACE, "%d spaces" % steps)
		t.check(c.run.charge == 2, "no Charge spent")
	return true

func test_ballista_is_a_gun() -> bool:
	var c := _tower("battery")
	_put(c, 9, "L")
	t.check(c.run.board.sets_at(9) == ["A"], "counts for an Attack set")
	t.check(9 in c.run.board.battery_guns(6, true), "a Battery fires it")
	t.check("L" in Board.BUFF_TYPES and WinPick.kind_of("L") == "B", "won as a buff space")
	return true

func test_ballista_after_a_banner() -> bool:
	var c := _after_banner(9, "L")
	t.check(_hits(c, "ballista").size() == 2 and not c.banner_ready, "shoots twice")
	return true

func test_ballista_needs_a_move() -> bool:
	var c := _tower("empty")
	for i in c.run.board.size():   # Teleport can only find Ballistas
		if not c.run.board.entries[i]["corner"]:
			_put(c, i, "L")
	c.moved = 5
	c.banner_ready = true
	c._resolve_card("teleport")
	t.check(_hits(c, "ballista").is_empty() and c.banner_ready, "a jump is no move: no shot, and the Banner waits")
	return true

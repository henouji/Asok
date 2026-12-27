extends RefCounted
## Catapult, Frost Tower, Storm Spire and Portal, and the milestones that unlock them. Layout by index: see
## tests/helpers.gd. The tower stands on corner 6.
const H := preload("res://tests/helpers.gd")
var t

func _tower(piece: String, enemy: String = "Brute") -> Combat:
	var c := H.fight(1, enemy)
	c.run.board.build_tower(c.run.board.id_at(6), piece)
	c.enemy_hp = 100
	c.run.hp = 100
	c.run.max_hp = 100
	return c

func _has(c: Combat, i: int) -> bool:
	return c.hazards.has(c.run.board.id_at(i))

func test_catapult_pass_throws_the_next_trap_ahead() -> bool:
	var c := _tower("catapult")
	for i in [5, 9, 11]:
		H.put(c, i, "spikes")
	H.at(c, 5)
	t.check(c.preview(5)["total"] == 0, "preview: the trap on the way is gone before you get there")
	H.go(t, c, 5)   # over the Catapult and 9, onto the Attack on 10
	t.check(_has(c, 5) and not _has(c, 9) and _has(c, 11), "only the first one ahead")
	t.check(c.run.hp == 100, "it never hurt")
	t.check(c.enemy_hp == 100 - Balance.CATAPULT_DAMAGE - Balance.ATTACK_BASE, "enemy at %d" % c.enemy_hp)
	return true

func test_catapult_clears_a_wall_and_the_landing() -> bool:
	var c := _tower("catapult")
	H.put(c, 9, "wall")
	H.at(c, 5)
	H.go(t, c, 5)
	t.check(c.run.board.player_index() == 10, "past the Wall, at %d" % c.run.board.player_index())
	c = _tower("catapult")
	H.put(c, 9, "big_spikes")
	H.at(c, 5)
	H.go(t, c, 4)
	t.check(c.run.hp == 100 and not _has(c, 9), "the trap you would land on is gone too")
	return true

func test_catapult_land_throws_both_sides() -> bool:
	var c := _tower("catapult")
	for i in [2, 5, 9, 13]:
		H.put(c, i, "spikes")
	H.at(c, 4)
	H.go(t, c, 2)
	t.check(c.hazards.size() == 1 and _has(c, 13), "both sides next to it, and no other")
	t.check(c.enemy_hp == 100 - 3 * Balance.CATAPULT_DAMAGE, "a hit each, enemy at %d" % c.enemy_hp)
	return true

func test_frost_stops_the_monster_and_its_move_waits() -> bool:
	var c := _tower("frost", "Shover")   # Spikes, then Shove
	var before := c.intent()
	H.at(c, 5)
	H.go(t, c, 1)
	t.check(c.hazards.is_empty() and c.frozen == Balance.FROST_TURNS - 1, "the first turn is lost at once")
	for k in Balance.FROST_TURNS - 1:
		H.at(c, 7)
		H.go(t, c, 1)
	t.check(c.hazards.is_empty() and c.frozen == 0 and c.intent() == before, "then it makes the move it had shown")
	H.at(c, 7)
	H.go(t, c, 1)
	t.check(c.hazards.size() == 1, "and goes on")
	return true

func test_frost_pass_hits() -> bool:
	var c := _tower("frost")
	H.at(c, 5)
	H.go(t, c, 4)
	t.check(c.enemy_hp == 100 - Balance.FROST_PASS_DAMAGE and c.frozen == 0, "a hit, no ice")
	return true

func test_fire_burns_in_the_ice() -> bool:
	var c := _tower("frost")
	c.burn = 2
	H.at(c, 5)
	H.go(t, c, 1)
	t.check(c.burn == 1 and c.enemy_hp == 100 - Balance.BURN_DAMAGE, "a frozen turn is still a turn for the fire")
	return true

func test_storm_counts_every_trap() -> bool:
	var c := _tower("storm")
	for i in [2, 13, 20]:
		H.put(c, i, "spikes")
	H.at(c, 5)
	H.go(t, c, 1)
	t.check(c.enemy_hp == 100 - 3 * Balance.STORM_LAND_DAMAGE, "land, enemy at %d" % c.enemy_hp)
	t.check(c.hazards.size() == 3, "the traps stay")
	H.at(c, 5)
	H.go(t, c, 4)
	t.check(c.enemy_hp == 100 - 3 * (Balance.STORM_LAND_DAMAGE + Balance.STORM_PASS_DAMAGE), "pass, enemy at %d" % c.enemy_hp)
	return true

func test_portal_uses_the_corner_across() -> bool:
	var c := _tower("portal")
	c.run.board.build_tower(c.run.board.id_at(18), "roost")
	H.at(c, 5)
	H.go(t, c, 1)
	t.check(c.run.board.player_index() == 18, "at %d" % c.run.board.player_index())
	t.check(c.enemy_hp == 100 - Balance.ROOST_LAND_DAMAGE, "the dragon flies, enemy at %d" % c.enemy_hp)
	c = _tower("portal")
	H.at(c, 5)
	H.go(t, c, 4)
	t.check(c.run.board.player_index() == 9, "nothing on a pass")
	return true

func test_portal_across_from_start_levels_up() -> bool:
	var c := _tower("empty")
	c.run.board.build_tower(c.run.board.id_at(12), "portal")
	var tokens := c.run.tokens
	H.at(c, 11)
	H.go(t, c, 1)
	t.check(c.run.board.player_index() == 0 and c.banked == 1, "one level, for landing on Start")
	t.check(c.run.tokens == mini(Balance.TOKEN_CAP, tokens + Balance.START_LAND_TOKENS), "and its tokens")
	return true

func test_portal_jumps_over_start_for_nothing() -> bool:
	var c := _tower("empty")
	c.run.board.build_tower(c.run.board.id_at(18), "portal")
	H.at(c, 17)
	H.go(t, c, 1)
	t.check(c.run.board.player_index() == 6 and c.banked == 0, "a jump over Start is no lap")
	return true

func test_two_portals_do_not_bounce() -> bool:
	var c := _tower("portal")
	c.run.board.build_tower(c.run.board.id_at(18), "portal")
	H.at(c, 5)
	H.go(t, c, 1)
	t.check(c.run.board.player_index() == 18, "across once")
	return true

func test_portal_to_a_forge_waits_for_the_pick() -> bool:
	var c := _tower("portal")
	c.run.board.build_tower(c.run.board.id_at(18), "forge")
	H.at(c, 5)
	H.go(t, c, 1)
	t.check(c.phase == "forge", "pick a space")
	c.choose_forge(LevelUp.targets("upgrade", c.run.board)[0])
	t.check(c.phase == "roll", "then the turn goes on")
	return true

## The forecast knows every tower: the same HP, damage and Charge as the real move.
func test_forecast_matches_the_move() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var towers := ["catapult", "frost", "storm", "portal", "roost", "wizard", "battery", "banner", "empty"]
	for k in 1500:
		var c := _tower("empty", ["Brute", "Shover"][k % 2])
		var b := c.run.board
		for i in [6, 12, 18]:
			b.entries[i]["type"] = towers[rng.randi_range(0, towers.size() - 1)]
		for i in [2, 5, 9, 11, 13, 17, 20]:
			if rng.randi_range(0, 1) == 1:
				H.put(c, i, ["spikes", "wall", "rot"][rng.randi_range(0, 2)])
				if k % 2 == 0 and rng.randi_range(0, 2) == 0:   # a witch's keg takes the trap along
					c.kegs[c.run.board.id_at(i)] = 5
		c.move_index = k / 2 % 2
		c.run.charge = rng.randi_range(0, 3)
		var at := rng.randi_range(0, 23)
		if _has(c, at):
			continue
		H.at(c, at)
		c.event_id = -1
		c.dice = [rng.randi_range(1, 6) + k / 750]   # 7: as far as a nudge goes
		c.phase = "pick"
		var o: Dictionary = c.options()[0]
		var f := c.forecast(o)
		var where := "from %d by %d, towers %s, traps %s" % [at, o["steps"], str([6, 12, 18].map(func(i): return b.entries[i]["type"])),
			str(c.hazards.keys())]
		c.play(o)
		if f["hp"] != c.run.hp or f["dealt"] != 100 - c.enemy_hp or f["charge"] != c.run.charge or f["block"] != c.run.block:
			t.check(false, "%s: said %s, got hp %d dealt %d charge %d block %d" % [where, str(f), c.run.hp, 100 - c.enemy_hp,
				c.run.charge, c.run.block])
			break
	return true

# ---- milestones

func test_locked_towers_stay_off_the_cards() -> bool:
	var b := Board.new()
	var rng := RandomNumberGenerator.new()
	for unlocks in [[], ["tower_storm"]]:
		var seen := {}
		for k in 400:
			seen[LevelUp.offer(b, rng, b.player_id, unlocks)[2]] = true
			for r in LevelUp.tower_offer(b, rng, 2, unlocks):
				seen[r] = true
		t.check(seen.has("corner_storm") == ("tower_storm" in unlocks), "Storm Spire with %s" % str(unlocks))
		t.check(seen.size() == LevelUp.TOWERS.size() - Milestones.ids().size() + unlocks.size(), "all the others: %s" % str(seen.keys()))
	return true

func _win(c: Combat) -> Array:
	c.enemy_hp = 0
	c.phase = "resolving"
	c._check_over()
	return c.run.milestones

func test_each_milestone() -> bool:
	var c := H.fight()
	t.check(_win(c) == ["tower_frost"], "no HP lost: %s" % str(c.run.milestones))
	c = H.fight()
	c.dmg_pass = 1
	t.check(_win(c) == [], "HP lost: nothing")
	c = H.fight()
	c.dmg_land = 1
	for i in [2, 5, 9, 11, 13]:
		H.put(c, i, "spikes")
	t.check(_win(c) == ["tower_storm"], "five traps: %s" % str(c.run.milestones))
	c = H.fight()
	c.dmg_land = 1
	c.is_elite = true
	t.check(_win(c) == ["tower_catapult"], "an Elite: %s" % str(c.run.milestones))
	c = H.fight(1, "Warden")
	c.dmg_land = 1
	for i in [6, 12]:
		c.run.board.build_tower(c.run.board.id_at(i), "forge")
	t.check(_win(c) == [], "the Warden with two towers: nothing")
	c = H.fight(1, "Warden")
	c.dmg_land = 1
	for i in [6, 12, 18]:
		c.run.board.build_tower(c.run.board.id_at(i), "forge")
	t.check(_win(c) == ["tower_portal"], "with three: %s" % str(c.run.milestones))
	return true

func test_milestones_only_once_and_never_in_practice() -> bool:
	var c := H.fight()
	c.run.unlocks_at_start = ["tower_frost"]
	t.check(_win(c) == [], "unlocked before")
	c = H.fight()
	c.run.training = true
	t.check(_win(c) == [], "the practice game")
	return true

func test_a_new_tower_waits_for_the_next_run() -> bool:
	var c := H.fight()
	_win(c)
	t.check("corner_frost" in Milestones.locked_cards(c.run.unlocks_at_start), "not in this run")
	return true

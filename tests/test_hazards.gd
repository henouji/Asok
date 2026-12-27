extends RefCounted
var t
const H := preload("res://tests/helpers.gd")
const P := Balance.PLAYER_HP
var SP: Dictionary = Balance.HAZARDS["spikes"]
var BS: Dictionary = Balance.HAZARDS["big_spikes"]
var RT: Dictionary = Balance.HAZARDS["rot"]

func test_spikes_pass_and_land() -> bool:
	var c := H.fight()
	H.put(c, 2, "spikes")
	H.go(t, c, 3)   # passes 1, 2 (spikes), lands 3
	t.check(c.run.hp == P - SP["pass"], "pass, hp %d" % c.run.hp)
	t.check(c.dmg_pass == SP["pass"], "counted as pass damage")
	c.run.block = 0   # the first move landed on Defend
	H.at(c, 1)
	H.go(t, c, 1)   # lands on 2
	t.check(c.run.hp == P - SP["pass"] - SP["land"], "land, hp %d" % c.run.hp)
	t.check(c.dmg_land == SP["land"], "counted as land damage")
	t.check(c.hazards.is_empty(), "landing on them breaks them")
	return true

func test_big_spikes() -> bool:
	var c := H.fight()
	H.put(c, 2, "big_spikes")
	H.go(t, c, 3)
	t.check(c.run.hp == P - BS["pass"], "pass")
	c.run.block = 0   # the first move landed on Defend
	H.at(c, 1)
	H.go(t, c, 1)
	t.check(c.run.hp == P - BS["pass"] - BS["land"], "land")
	return true

func test_rot() -> bool:
	var c := H.fight()
	H.put(c, 2, "rot")
	c.run.charge = 3
	H.go(t, c, 3)
	t.check(c.run.hp == P and c.run.charge == 3, "passing Rot does nothing")
	c.run.block = 0   # the first move landed on Defend
	H.at(c, 1)
	H.go(t, c, 1)
	t.check(c.run.hp == P - RT["land"] and c.run.charge == 0, "land: damage and lose all Charge")
	return true

func test_ooze() -> bool:
	var c := H.fight()
	H.put(c, 2, "ooze")
	c.run.charge = 3
	H.go(t, c, 3)
	t.check(c.run.hp == P and not c.ooze_next, "passing Ooze does nothing")
	H.at(c, 1)
	H.go(t, c, 1)
	t.check(c.run.hp == P, "Ooze does no damage")
	c.phase = "roll"
	c.roll()
	for o in c.options():
		t.check(o["nudge"] == 0, "no nudge the turn after Ooze")
	c.event_id = -1; c.move_index = 0; c.target_id = -1
	c.play(c.options()[0])
	c.phase = "roll"
	c.roll()
	var has_nudge := false
	for o in c.options():
		if o["nudge"] != 0: has_nudge = true
	t.check(has_nudge, "nudge back the turn after")
	return true

func test_wall_stops_move() -> bool:
	var c := H.fight()
	var wid := H.put(c, 5, "wall")
	H.put(c, 9, "spikes")
	H.go(t, c, 6)   # would land on 6; the Wall at 5 stops it
	t.check(c.run.board.player_index() == 5, "stopped on the Wall, at %d" % c.run.board.player_index())
	t.check(not c.hazards.has(wid), "Wall broke")
	t.check(c.run.hp == P, "Wall deals 0")
	var p := c.preview(6)
	t.check(not p["wall"], "no wall any more")
	# landing exactly on a Wall: same
	c = H.fight()
	wid = H.put(c, 2, "wall")
	H.go(t, c, 2)
	t.check(c.run.board.player_index() == 2 and not c.hazards.has(wid), "land on Wall breaks it")
	# preview knows about the Wall
	c = H.fight()
	H.put(c, 5, "wall")
	var pv := c.preview(9)
	t.check(pv["wall"] and pv["landed"] == 5, "preview stops at the Wall")
	return true

func test_shove_sets_off_the_trap_it_ends_on() -> bool:
	var c := H.fight(1, "Shover")
	H.put(c, 2, "spikes")
	H.at(c, 3)
	c.move_index = 1
	c.dice = [1]
	c.phase = "pick"
	t.check(c.forecast(c.options()[0])["shove"] == SP["land"], "the forecast knows")
	H.go(t, c, 1)   # land 4, shoved back to 2 (spikes)
	t.check(c.run.board.player_index() == 2, "on the spikes plot")
	t.check(c.run.hp == P - SP["land"] and c.hazards.is_empty(), "they hit and break, hp %d" % c.run.hp)
	# spikes on the way back do nothing
	c = H.fight(1, "Shover")
	H.put(c, 2, "spikes")
	H.at(c, 2)
	c.move_index = 1
	H.go(t, c, 1)   # land 3, shoved back over 2 to 1
	t.check(c.run.board.player_index() == 1 and c.run.hp == P, "only the space you end on counts")
	return true

func test_preview_damage() -> bool:
	var c := H.fight()
	H.put(c, 2, "spikes")
	H.put(c, 5, "big_spikes")
	var p := c.preview(5)
	t.check(p["pass"] == SP["pass"] and p["land"] == BS["land"] and p["total"] == SP["pass"] + BS["land"], "preview: %s" % str(p))
	c.run.block = 6
	p = c.preview(5)
	t.check(p["pass"] == maxi(0, SP["pass"] - 6), "Block counted in preview: %s" % str(p))
	t.check(p["land"] == BS["land"] - maxi(0, 6 - SP["pass"]), "leftover Block on the landing: %s" % str(p))
	return true

func test_target_shown_before_acting() -> bool:
	var c := H.fight(5, "Slime")
	t.check(c.target_id >= 0, "first intent has a target")
	var ti := c.run.board.index_of(c.target_id)
	t.check(c.run.board.is_plot(ti), "target is a plot")
	t.check(c.intent_text().begins_with("Builds Spikes: pass %d damage, land %d damage" % [SP["pass"], SP["land"]]), "intent names it: %s" % c.intent_text())
	c.target_id = c.run.board.id_at(9)
	H.go(t, c, 1, 0, false)   # lands on 1
	t.check(c.hazards.has(c.run.board.id_at(9)), "built on the shown plot")
	t.check(c.hazards[c.run.board.id_at(9)]["kind"] == "spikes", "spikes")
	# the shown plot became the player's space: pick again
	c = H.fight(5, "Slime")
	c.target_id = c.run.board.id_at(2)
	H.go(t, c, 2, 0, false)
	t.check(not c.hazards.has(c.run.board.id_at(2)), "not built under the player")
	t.check(c.hazards.size() == 1, "built elsewhere")
	return true

func test_hazards_only_on_plots() -> bool:
	for sd in [1, 2, 3]:
		for en in ["Slime", "Hexer", "Shover", "Brute", "Warden"]:
			var c := H.fight(sd, en)
			c.run.hp = 100000
			c.run.max_hp = 100000
			c.enemy_hp = 100000
			for k in 60:
				if c.phase != "roll": break
				c.roll()
				var os := c.options()
				c.play(os[c.run.rng.randi_range(0, os.size() - 1)])
				if c.phase == "forge": c.choose_forge(LevelUp.targets("upgrade", c.run.board)[0])
				for id in c.hazards:
					t.check(c.run.board.is_plot(c.run.board.index_of(id)) or c.hazards[id]["kind"] == "ooze", "only Ooze leaves the plots")
					t.check(not c.run.board.entry(c.run.board.index_of(id))["corner"], "no hazard on a corner")
				if c.target_id >= 0 and c.intent()[0] == "build":
					t.check(c.run.board.is_plot(c.run.board.index_of(c.target_id)), "target is a plot")
					t.check(c.target_id != c.run.board.player_id, "target is not the player's space")
	return true

func test_strengthen_when_full() -> bool:
	var c := H.fight(4, "Slime")
	var b := c.run.board
	for id in b.plot_ids():
		c.hazards[id] = Enemies.new_hazard("spikes")
	c.target_id = -1
	c._pick_target()
	t.check(c.hazards.has(c.target_id), "target is a taken plot")
	t.check(c.intent_text().begins_with("Strengthen"), "intent says strengthen: %s" % c.intent_text())
	var tid := c.target_id
	H.go(t, c, 1, 0, false)
	t.check(c.hazards.size() == 7, "no new hazard")
	t.check(c.hazards[tid]["pass"] == SP["pass"] + Balance.STRENGTHEN_PASS and c.hazards[tid]["land"] == SP["land"] + Balance.STRENGTHEN_LAND, "strengthened: %s" % str(c.hazards[tid]))
	# a plot that already holds a hazard is strengthened even when others are free
	c = H.fight(4, "Slime")
	var id9 := H.put(c, 9, "spikes")
	c.target_id = id9
	H.go(t, c, 1, 0, false)
	var np: int = SP["pass"] + Balance.STRENGTHEN_PASS
	var nl: int = SP["land"] + Balance.STRENGTHEN_LAND
	t.check(c.hazards.size() == 1 and c.hazards[id9]["land"] == nl, "strengthened the target")
	t.check(Enemies.hazard_label(c.hazards[id9]) == "Spikes  pass %d  land %d" % [np, nl], "label shows new numbers")
	return true

func test_no_plots_build_fizzles() -> bool:
	var c := H.fight(4, "Slime")
	for id in c.run.board.plot_ids():
		c.run.board.fill(id, "D")
	c._pick_target()
	t.check(c.target_id == -1, "no target")
	H.go(t, c, 1, 0, false)
	t.check(c.hazards.is_empty(), "nothing built")
	return true

func test_enemy_moves_table() -> bool:
	t.check(Enemies.DATA["Brute"]["moves"] == [["windup"], ["build", "big_spikes"]], "Brute")
	t.check(Enemies.DATA["Warden"]["moves"].size() == 4, "Warden 4 moves")
	for n in Enemies.DATA:
		for mv in Enemies.DATA[n]["moves"]:
			t.check(mv[0] != "attack" and mv[0] != "block", "no direct attacks or block")
	return true

func test_traps_get_stronger_by_row() -> bool:
	var h := Enemies.new_hazard("spikes", 4)
	t.check(h["land"] == roundi(SP["land"] * (1.0 + 4 * Balance.TRAP_PER_ROW_PCT / 100.0)), "row 5: %s" % str(h))
	t.check(Enemies.new_hazard("spikes")["land"] == SP["land"], "row 1 as listed")
	return true

func test_ooze_spreads_and_covers_a_space() -> bool:
	var c := H.fight(1, "Slime")
	c.enemy_hp = 100
	H.put(c, 2, "ooze")   # its neighbours are the Attack at 1 and the Defend at 3
	c.move_index = 2
	c._pick_target()
	t.check(c.intent()[0] == "spread" and c.run.board.index_of(c.target_id) in [1, 3], "the shown target is beside it")
	c.target_id = c.run.board.id_at(1)
	H.at(c, 4)
	H.go(t, c, 1)
	t.check(c.hazards[c.run.board.id_at(1)]["kind"] == "ooze", "it spread to the Attack")
	H.at(c, 0)
	c.move_index = 1   # builds, so nothing touches the Attack
	H.go(t, c, 1)
	t.check(c.enemy_hp == 100, "the Attack under it does nothing")
	t.check(not c.hazards.has(c.run.board.id_at(1)) and c.ooze_next, "but it is clean again, and no nudge")
	H.at(c, 0)
	c.move_index = 1
	H.go(t, c, 1)
	t.check(c.enemy_hp == 100 - Balance.ATTACK_BASE, "and works the next time")
	c = H.fight(1, "Slime")
	c.move_index = 2
	t.check(c.intent() == ["build", "ooze"], "with no Ooze to spread it builds one")
	return true

func _wound_up() -> Combat:
	var c := H.fight()
	c.enemy_hp = 100
	H.go(t, c, 2)   # onto a plot; the Brute winds up
	return c

func test_enough_damage_staggers_the_brute() -> bool:
	var c := _wound_up()
	t.check(c.brace == Balance.STAGGER_DAMAGE, "wound up, %d to go" % c.brace)
	H.at(c, 0)
	c.run.charge = 1   # 7 + 5 = 12
	H.go(t, c, 1, 0, false)
	t.check(c.hazards.is_empty(), "no Big Spikes")
	t.check(c.intent()[0] == "windup" and c.brace == 0 and not c.staggered, "and it starts over")
	c = _wound_up()
	H.at(c, 0)
	H.go(t, c, 1, 0, false)   # 7 is not enough
	t.check(c.hazards.size() == 1 and c.brace == 0, "Big Spikes built")
	return true

func test_curse_hits_the_space_you_end_on() -> bool:
	var c := H.fight(1, "Hexer")
	c.enemy_hp = 100
	c.move_index = 3
	H.go(t, c, 1)
	t.check(c.lock.get(c.run.board.id_at(1), 0) == Balance.CURSE_LANDINGS, "the Attack is cursed")
	c = H.fight(1, "Hexer")
	c.enemy_hp = 100
	c.move_index = 3
	H.go(t, c, 2)
	t.check(c.lock.is_empty(), "a plot can't be")
	return true

extends RefCounted
var t
const H := preload("res://tests/helpers.gd")

func _witch(enemy: String = "Brute") -> Combat:
	var c := H.fight(1, enemy)
	c.run.hero = "witch"
	c.run.charge = 2
	return c

func _id(c: Combat, i: int) -> int:
	return c.run.board.id_at(i)

func test_she_throws_one_keg_a_turn() -> bool:
	var c := _witch()
	t.check(c.throw_keg(_id(c, 5)) and c.run.charge == 1 and c.kegs == {_id(c, 5): Balance.KEG_DAMAGE}, "a keg for a Charge")
	t.check(not c.throw_keg(_id(c, 7)) and c.run.charge == 1, "one a turn")
	H.go(t, c, 1)
	t.check(c.run.charge == 1, "her Attack uses no Charge")
	t.check(c.can_throw() and not c.throw_keg(_id(c, 5)) and not c.throw_keg(_id(c, 6)) and not c.throw_keg(_id(c, 1)),
		"again next turn, but not on a keg, a corner or her own space")
	c.run.hero = "knight"
	t.check(not c.can_throw(), "the knight can't")
	return true

func test_a_keg_grows_and_blows_when_passed() -> bool:
	var c := _witch()
	c.throw_keg(_id(c, 5))
	H.go(t, c, 2)   # onto a plot
	t.check(c.kegs[_id(c, 5)] == Balance.KEG_DAMAGE + Balance.KEG_GROW, "it grew")
	var hp := c.enemy_hp
	H.go(t, c, 4)   # onto the empty corner, past 5
	t.check(c.enemy_hp == hp - Balance.KEG_DAMAGE - Balance.KEG_GROW and c.kegs.is_empty(), "it went off: %d" % (hp - c.enemy_hp))
	c.kegs[_id(c, 20)] = Balance.KEG_MAX
	H.go(t, c, 1)
	t.check(c.kegs[_id(c, 20)] == Balance.KEG_MAX, "never above the most")
	return true

func test_a_keg_takes_the_trap_along() -> bool:
	for kind in ["spikes", "big_spikes", "rot", "ooze", "wall"]:
		for die in [2, 3]:   # landing on it, passing it
			var c := _witch("Warden")
			H.put(c, 2, kind)
			c.throw_keg(_id(c, 2))
			var hp := c.run.hp
			var opt := {"die": 0, "nudge": 0, "steps": die, "cost": 0, "target": die}
			var pv := c.preview(die)
			t.check(pv["total"] == 0 and pv["landed"] == die and not pv["wall"], "%s: nothing to fear" % kind)
			t.check(c.forecast(opt)["dealt"] == Balance.KEG_DAMAGE, "%s: the forecast counts it" % kind)
			var foe := c.enemy_hp
			H.go(t, c, die)
			t.check(c.run.hp == hp and c.run.charge >= 1 and c.run.board.player_index() == die and c.enemy_hp == foe - Balance.KEG_DAMAGE,
				"%s gone, die %d" % [kind, die])
	return true

func test_a_keg_can_win_the_fight() -> bool:
	var c := _witch()
	c.enemy_hp = 3
	c.throw_keg(_id(c, 2))
	H.go(t, c, 4)
	t.check(c.phase == "won" and c.kegs.is_empty(), "won, and none left over")
	return true

func test_shoved_onto_a_keg() -> bool:
	var c := _witch("Shover")
	H.at(c, 3)
	H.put(c, 2, "spikes")
	c.throw_keg(_id(c, 2))
	c.move_index = 1
	var hp := c.run.hp
	var foe := c.enemy_hp
	H.go(t, c, 1, 0, false)   # to 4, then back to 2
	t.check(c.run.board.player_index() == 2 and c.run.hp == hp and c.kegs.is_empty() and c.enemy_hp < foe, "it clears the trap there too")
	return true

func test_a_character_is_kept_in_the_save() -> bool:
	var r := RunState.new(3, "witch")
	t.check(r.max_hp == Balance.WITCH_HP and r.hp == r.max_hp, "her HP")
	r.map_move(r.map_targets()[0])
	r.charge = 1
	r.combat.throw_keg(r.combat.keg_targets()[3])
	SaveFile.on = true
	SaveFile.write(r)
	var s := SaveFile.read()
	SaveFile.clear()
	SaveFile.on = false
	t.check(s.hero == "witch" and s.combat.kegs == r.combat.kegs and s.combat.threw, "the witch and her keg")
	return true

func test_who_can_be_played() -> bool:
	t.check(Heroes.available() == ["knight"], "the knight at first")
	Unlocks._have = {"witch": true}
	t.check(Heroes.available() == ["knight", "witch"], "the witch once unlocked")
	Unlocks._have = {}
	for id in Heroes.DATA:
		t.check(Vox.has(Heroes.DATA[id]["model"]), "%s has a model" % id)
	return true

func test_a_saved_fight_keeps_her_charge_and_her_kegs() -> bool:
	var run := RunState.new(3, "witch")
	run._start_fight("Brute")
	var id: int = run.combat.keg_targets()[0]
	run.combat.throw_keg(id)
	SaveFile.on = true
	SaveFile.write(run)
	var back := SaveFile.read()
	SaveFile.clear()
	SaveFile.on = false
	t.check(back.hero == "witch" and back.charge == 0, "the Charge she spent stays spent")
	t.check(back.combat.kegs == {id: Balance.KEG_DAMAGE} and not back.combat.can_throw(), "the keg stays, one a turn")
	return true

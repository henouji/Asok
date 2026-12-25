extends RefCounted
var t
const H := preload("res://tests/helpers.gd")

func _fresh(kind: String, i: int) -> Combat:
	var c := H.fight()
	c.run.board.entries[i]["type"] = kind
	return c

func test_archer_pass_and_land() -> bool:
	var c := _fresh("R", 2)
	var hp := c.enemy_hp
	H.go(t, c, 3)   # passes index 1 (A) and 2 (Archer), lands on 3
	t.check(c.enemy_hp == hp - Balance.ARCHER_PASS_DAMAGE, "archer pass hit, hp %d -> %d" % [hp, c.enemy_hp])
	var c2 := _fresh("R", 2)
	var hp2 := c2.enemy_hp
	H.go(t, c2, 2)
	t.check(c2.enemy_hp == hp2 - Balance.ARCHER_LAND_DAMAGE, "archer land hit")
	return true

func test_cannon_spends_charge() -> bool:
	var c := _fresh("K", 2)
	c.run.charge = 2
	var hp := c.enemy_hp
	H.go(t, c, 2)
	t.check(c.enemy_hp == hp - 2 * Balance.CANNON_PER_CHARGE, "20 damage")
	t.check(c.run.charge == 0, "charge used")
	var c2 := _fresh("K", 2)
	var hp2 := c2.enemy_hp
	H.go(t, c2, 2)
	t.check(c2.enemy_hp == hp2, "no charge, no damage")
	return true

func test_cannon_pass_does_nothing() -> bool:
	var c := _fresh("K", 2)
	c.run.charge = 2
	var hp := c.enemy_hp
	H.go(t, c, 3)
	t.check(c.enemy_hp == hp and c.run.charge == 2, "pass nothing")
	return true

func test_kitchen_heals() -> bool:
	var c := _fresh("H", 2)
	c.run.hp = 10
	H.go(t, c, 2)
	t.check(c.run.hp == 10 + Balance.KITCHEN_LAND_HEAL, "land heal")
	var c2 := _fresh("H", 2)
	c2.run.hp = 10
	H.go(t, c2, 3)
	t.check(c2.run.hp == 10 + Balance.KITCHEN_PASS_HEAL, "pass heal")
	return true

func test_amplifier_upgrades_neighbours() -> bool:
	var b := Board.new()
	b.entries[2]["type"] = "X"   # neighbours: 1 (A) and 3 (D)
	t.check(b.up_at(1) and b.up_at(3), "both neighbours upgraded")
	t.check(not b.up_at(4) and not b.up_at(2), "others and itself not")
	b.entries[4]["type"] = "X"   # index 3 (D) now between two
	t.check(b.up_at(3) and b.up_at(5) == false, "plot never upgraded")
	b.jam[b.id_at(2)] = 2
	t.check(not b.up_at(1) and b.up_at(3), "jammed one stops, other still works")
	b.jam[b.id_at(4)] = 2
	t.check(not b.up_at(3), "both jammed: plain")
	b.entries[3]["up"] = true
	t.check(b.up_at(3), "a real upgrade is kept while jammed")
	return true

func test_amplifier_boosts_land_effect() -> bool:
	var c := H.fight()
	c.run.board.entries[2]["type"] = "X"   # index 1 Attack is a neighbour
	var hp := c.enemy_hp
	H.go(t, c, 1)
	t.check(c.enemy_hp == hp - Balance.ATTACK_UP_BASE, "Attack+ damage")
	return true

func test_amplifiers_do_not_chain() -> bool:
	var b := Board.new()
	b.entries[2]["type"] = "X"
	b.entries[3]["type"] = "X"
	t.check(not b.up_at(2) and not b.up_at(3), "amplifiers are not upgraded")
	return true

func test_jam_lasts_two_turns() -> bool:
	var c := H.fight(1, "Hexer")
	c.run.board.entries[2]["type"] = "X"
	c.move_index = 2   # Hexer's third move: jam
	var id := c.run.board.id_at(2)
	c._enemy_act(false)
	t.check(c.run.board.jam.get(id, 0) == Balance.JAM_TURNS, "jammed for 2")
	t.check(not c.run.board.up_at(1), "neighbour loses +")
	c.move_index = 0
	c._enemy_act(false)
	t.check(c.run.board.jam.has(id), "still jammed after one more enemy turn")
	t.check(not c.run.board.up_at(1), "still plain")
	c._enemy_act(false)
	t.check(not c.run.board.jam.has(id), "jam over")
	t.check(c.run.board.up_at(1), "+ is back")
	return true

func test_jam_without_amplifier_builds_instead() -> bool:
	var c := H.fight(1, "Hexer")
	c.move_index = 2
	t.check(c.intent()[0] == "build", "no Amplifier: build instead")
	return true

func test_jam_clears_when_fight_ends() -> bool:
	var c := H.fight()
	c.run.board.jam[c.run.board.id_at(2)] = 2
	c._end("won")
	t.check(c.run.board.jam.is_empty(), "no jam carried to the next fight")
	return true

func test_buff_fills() -> bool:
	var b := Board.new()
	t.check(b.fill(b.id_at(2), "X"), "fill Amplifier")
	t.check(b.entries[2]["type"] == "X", "now an Amplifier")
	t.check(not b.can_upgrade(b.id_at(2)), "the Amplifier has no + tier")
	return true

# ---- upgraded (+) buff spaces

func _up(type: String, charge: int = 0) -> Combat:
	var c := _fresh(type, 2)
	c.run.board.entries[2]["up"] = true
	c.run.charge = charge
	c.enemy_hp = 100
	return c

func test_archer_up() -> bool:
	var c := _up("R")
	H.at(c, 1)
	H.go(t, c, 1)
	t.check(c.enemy_hp == 100 - Balance.ARCHER_UP_LAND_DAMAGE, "land, enemy at %d" % c.enemy_hp)
	c = _up("R")
	H.at(c, 1)
	H.go(t, c, 4)
	t.check(c.enemy_hp == 100 - Balance.ARCHER_UP_PASS_DAMAGE, "pass, enemy at %d" % c.enemy_hp)
	return true

func test_cannon_up_fires_without_charge() -> bool:
	for ch in [0, 2]:
		var c := _up("K", ch)
		H.at(c, 1)
		c.banner_ready = false
		H.go(t, c, 1)
		t.check(c.enemy_hp == 100 - Balance.CANNON_UP_BASE - ch * Balance.CANNON_PER_CHARGE, "%d Charge, enemy at %d" % [ch, c.enemy_hp])
		t.check(c.run.charge == 0, "the Charge is spent")
	var c := _up("K")
	c.banner_ready = true
	H.at(c, 1)
	H.go(t, c, 1)
	t.check(c.enemy_hp == 100 - 2 * Balance.CANNON_UP_BASE and not c.banner_ready, "a Banner doubles it without Charge")
	return true

func test_kitchen_and_ballista_up() -> bool:
	var c := _up("H")
	c.run.hp = 5
	H.at(c, 1)
	H.go(t, c, 1)
	t.check(c.run.hp == 5 + Balance.KITCHEN_UP_LAND_HEAL, "Kitchen+ land")
	c = _up("H")
	c.run.hp = 5
	H.at(c, 1)
	H.go(t, c, 4)
	t.check(c.run.hp == 5 + Balance.KITCHEN_UP_PASS_HEAL, "Kitchen+ pass")
	c = _up("L")
	H.at(c, 0)
	H.go(t, c, 2)
	t.check(c.enemy_hp == 100 - 2 * Balance.BALLISTA_UP_PER_SPACE, "Ballista+")
	return true

func test_amplifier_upgrades_guns() -> bool:
	var b := Board.new()
	b.fill(b.id_at(2), "X")
	b.set_space(b.id_at(1), "K")
	t.check(b.up_at(1) and not b.entry(1)["up"], "a Cannon next to it works as a Cannon+")
	return true

## The forecast shown before a move matches what an upgraded space then does.
func test_forecast_of_upgraded_buffs() -> bool:
	for type in ["R", "K", "H", "L"]:
		for steps in [1, 4]:
			for ch in [0, 2]:
				var c := _up(type, ch)
				c.run.hp = 5
				H.at(c, 1)
				c.dice = [steps]
				c.phase = "pick"
				var f: Dictionary = c.forecast(c.options()[0])
				H.go(t, c, steps)
				t.check(100 - c.enemy_hp == f["dealt"] and c.run.hp == f["hp"] and c.run.charge == f["charge"],
					"%s+ %d steps, %d Charge: dealt %d, said %d" % [type, steps, ch, 100 - c.enemy_hp, f["dealt"]])
	return true

func test_upgraded_spaces_have_their_own_model() -> bool:
	var b := Board.new()
	for type in Board.UPGRADABLE:
		b.set_space(b.id_at(1), type)
		var plain := BoardLayout.icon_of(b, 1)
		b.upgrade(b.id_at(1))
		var up := BoardLayout.icon_of(b, 1)
		t.check(up != plain and Vox.has(up), "%s+ looks different (%s)" % [type, up])
		t.check(Board3D.GUNS.has(up) == Board3D.GUNS.has(plain), "%s+ turns like the plain one" % type)
	return true

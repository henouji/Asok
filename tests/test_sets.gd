extends RefCounted
## Sets: three spaces of one family on one side. Layout by index: see tests/helpers.gd.
var t
const H = preload("res://tests/helpers.gd")

func _put(b: Board, i: int, type: String) -> void:
	b.entries[i]["type"] = type

## Side 1 (7 A, 8 D, 9 ., 10 A, 11 .) with an Attack on 9: an Attack set on 7, 9 and 10.
func _attack_set() -> Combat:
	var c := H.fight()
	_put(c.run.board, 9, "A")
	return c

func test_no_set_at_the_start() -> bool:
	var b := Board.new()
	for i in b.size():
		t.check(b.sets_at(i).is_empty(), "no set at %d" % i)
	return true

func test_three_on_a_side_make_a_put() -> bool:
	var b := _attack_set().run.board
	for i in [7, 9, 10]:
		t.check(b.sets_at(i) == ["A"], "%d is in the Attack set" % i)
	for i in [8, 11, 6, 1, 15]:
		t.check(b.sets_at(i).is_empty(), "%d is not" % i)
	return true

func test_families() -> bool:
	var b := Board.new()
	_put(b, 9, "K")
	t.check(b.side_sets(7) == ["A"], "a Cannon counts as Attack")
	_put(b, 9, "R")
	t.check(b.side_sets(7) == ["A"], "an Archer counts as Attack")
	_put(b, 9, "H")
	_put(b, 11, "D")
	t.check(b.side_sets(7) == ["D"], "a Field Kitchen counts as Defend")
	return true

func test_amplifier_counts_as_any() -> bool:
	var b := Board.new()
	_put(b, 9, "X")
	t.check(b.sets_at(9) == ["A"] and b.sets_at(7) == ["A"], "2 Attacks + Amplifier")
	_put(b, 11, "D")
	t.check(b.sets_at(9) == ["A", "D"], "the Amplifier is in both sets")
	t.check(b.sets_at(8) == ["D"], "a Defend only in its own")
	b.jam[b.id_at(9)] = 1
	t.check(b.side_sets(7).is_empty(), "a jammed Amplifier does not count")
	b.jam.clear()
	for i in [7, 8, 9, 10, 11]:
		_put(b, i, "X")
	t.check(b.side_sets(7).is_empty(), "Amplifiers alone make no set")
	return true

func test_attack_set_bonus() -> bool:
	var c := _attack_set()
	c.enemy_hp = 100
	H.at(c, 6)
	H.go(t, c, 1)
	t.check(c.enemy_hp == 100 - Balance.ATTACK_BASE - Balance.SET_ATTACK_DAMAGE, "Attack + set, enemy at %d" % c.enemy_hp)
	t.check(c.set_landings == 1, "counted once")
	return true

func test_passing_gives_nothing() -> bool:
	var c := _attack_set()
	c.enemy_hp = 100
	H.at(c, 6)
	H.go(t, c, 5)   # over the whole set, onto the plot at 11
	t.check(c.enemy_hp == 100, "no damage for passing")
	return true

func test_defend_and_charge_bonus() -> bool:
	var c := H.fight()
	_put(c.run.board, 9, "D")
	_put(c.run.board, 11, "D")
	H.at(c, 6)
	H.go(t, c, 2)
	t.check(c.run.block == Balance.DEFEND_BLOCK + Balance.SET_DEFEND_BLOCK, "Defend + set, got %d" % c.run.block)
	c = H.fight()
	_put(c.run.board, 9, "C")
	_put(c.run.board, 10, "C")
	_put(c.run.board, 11, "C")
	H.at(c, 6)
	H.go(t, c, 3)
	t.check(c.run.charge == Balance.CHARGE_GAIN + Balance.SET_CHARGE_GAIN, "Charge + set, got %d" % c.run.charge)
	return true

func test_uncharged_cannon_still_gets_the_bonus() -> bool:
	var c := H.fight()
	_put(c.run.board, 9, "K")
	c.enemy_hp = 100
	H.at(c, 6)
	H.go(t, c, 3)
	t.check(c.enemy_hp == 100 - Balance.SET_ATTACK_DAMAGE, "only the set's damage")
	return true

func test_locked_or_event_space_gives_no_bonus() -> bool:
	var c := _attack_set()
	c.enemy_hp = 100
	c.lock[c.run.board.id_at(7)] = 2
	H.at(c, 6)
	H.go(t, c, 1)
	t.check(c.enemy_hp == 100, "locked: nothing")
	c = _attack_set()
	c.enemy_hp = 100
	c.event_id = c.run.board.id_at(7)
	c.run.event_deck = ["patch"]
	H.at(c, 6)
	c.move_index = 0
	H.go(t, c, 1, 0, false)
	t.check(c.enemy_hp == 100, "event card instead of the space")
	return true

func test_the_bonus_can_win() -> bool:
	var c := _attack_set()
	c.enemy_hp = Balance.ATTACK_BASE + 1
	H.at(c, 6)
	H.go(t, c, 1)
	t.check(c.phase == "won", "the set's damage finishes the enemy")
	c = _attack_set()
	c.enemy_hp = Balance.ATTACK_BASE
	H.at(c, 6)
	H.go(t, c, 1)
	t.check(c.phase == "won" and c.set_landings == 0, "no bonus once the enemy is down")
	return true

func test_set_change_only_looks() -> bool:
	var b := Board.new()
	var id := b.id_at(9)
	t.check(b.set_change(id, "A") == {"gained": ["A"], "lost": []}, "an Attack completes the set")
	t.check(b.set_change(id, "C") == {"gained": [], "lost": []}, "a Charge does not")
	t.check(b.is_plot(9), "nothing was built")
	b.fill(id, "A")
	t.check(b.set_change(b.id_at(7), "P") == {"gained": [], "lost": ["A"]}, "taking one away breaks it")
	t.check(b.set_change(b.id_at(6), "A") == {"gained": [], "lost": []}, "corners have no sets")
	return true

func test_defend_set_hits_back() -> bool:
	var c := H.fight()
	_put(c.run.board, 9, "D")
	_put(c.run.board, 10, "D")
	c.enemy_hp = 100
	H.put(c, 5, "spikes")
	c.run.block = 3
	H.at(c, 4)
	t.check(c.preview(2)["blocked"] == 3, "the preview counts it")
	H.go(t, c, 2)   # over the spikes, onto the corner
	t.check(c.enemy_hp == 97, "the 3 blocked damage hits the monster, wherever the set is; at %d" % c.enemy_hp)
	c = H.fight()
	c.enemy_hp = 100
	H.put(c, 5, "spikes")
	c.run.block = 3
	H.at(c, 4)
	H.go(t, c, 2)
	t.check(c.enemy_hp == 100, "not without a set")
	return true

func test_charge_set_raises_the_limit() -> bool:
	var c := H.fight()
	c.run.add_charge(9)
	t.check(c.run.charge == Balance.CHARGE_CAP, "the usual limit")
	for i in [9, 10, 11]:
		_put(c.run.board, i, "C")
	c.run.add_charge(9)
	t.check(c.run.charge == Balance.CHARGE_CAP + Balance.SET_CHARGE_CAP, "one more, got %d" % c.run.charge)
	_put(c.run.board, 9, "A")
	c.run.add_charge(1)
	t.check(c.run.charge == Balance.CHARGE_CAP + Balance.SET_CHARGE_CAP, "a broken set takes none away")
	return true

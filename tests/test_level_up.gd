extends RefCounted
## Level-ups shape the ring: one Upgrade, one Rearrange and one Tower card. Layout by index: see
## tests/helpers.gd.
var t

func _rng(s: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	return rng

func _all_upgraded() -> Board:
	var b := Board.new()
	for id in LevelUp.targets("upgrade", b):
		b.upgrade(id)
	return b

func _types(b: Board) -> Array:
	return b.entries.map(func(e): return e["type"] + ("+" if e["up"] else ""))

func test_one_card_per_kind() -> bool:
	var b := Board.new()
	var rng := _rng(9)
	var seen := {}
	for i in 100:
		var o := LevelUp.offer(b, rng, b.player_id, Milestones.ids())
		t.check(o.size() == 3 and (o[0] == "upgrade" or LevelUp.RECRUITS.has(o[0])) and o[1] in LevelUp.REARRANGE and LevelUp.TOWERS.has(o[2]),
			"one per kind: %s" % str(o))
		for r in o:
			t.check(LevelUp.usable(r, b, b.player_id), "usable")
			seen[r] = true
	t.check(seen.size() == 4 + LevelUp.RECRUITS.size() + LevelUp.TOWERS.size(), "every card turns up: %s" % str(seen.keys()))
	return true

func test_rearrange_weights() -> bool:
	var b := Board.new()
	var rng := _rng(4)
	var n := {"swap": 0, "demolish": 0, "expand": 0}
	for i in 2000:
		n[LevelUp.offer(b, rng)[1]] += 1
	for r in n:
		t.check(absf(n[r] / 20.0 - Balance.REARRANGE_WEIGHT[r]) < 4.0, "%s %d of 2000" % [r, n[r]])
	return true

func test_nothing_to_upgrade_gives_a_second_rearrange() -> bool:
	var b := _all_upgraded()
	for e in b.entries:   # no Attack left to recruit from either
		if e["type"] == "A": e["type"] = "D"
	var rng := _rng(3)
	for i in 50:
		var o := LevelUp.offer(b, rng)
		t.check(o.size() == 3 and o[0] in LevelUp.REARRANGE and o[1] in LevelUp.REARRANGE and o[0] != o[1],
			"two different Rearrange cards: %s" % str(o))
		t.check(LevelUp.TOWERS.has(o[2]), "still a Tower")
	return true

func test_no_demolish_at_the_smallest_ring() -> bool:
	var b := Board.new()
	while b.space_count() > Balance.MIN_SPACES:
		b.remove(b.id_at(b.size() - 1) if not b.entry(b.size() - 1)["corner"] else LevelUp.targets("demolish", b)[0])
	var rng := _rng(5)
	for i in 50:
		t.check(not "demolish" in LevelUp.offer(b, rng), "no demolish at %d" % Balance.MIN_SPACES)
	return true

func test_no_level_up_adds_a_filled_space() -> bool:
	for s in range(1, 21):
		var b := Board.new()
		var rng := _rng(s)
		for i in 30:
			var o := LevelUp.offer(b, rng, b.player_id)
			var r: String = o[rng.randi_range(0, o.size() - 1)]
			var tg := LevelUp.targets(r, b, b.player_id)
			var id: int = tg[rng.randi_range(0, tg.size() - 1)]
			var second: int = LevelUp.swap_partners(b, id)[-1] if r == "swap" else -1
			var filled := b.space_count() - b.plot_ids().size()
			t.check(LevelUp.apply(r, b, id, b.player_id, second), "%s works" % r)
			t.check(b.space_count() - b.plot_ids().size() <= filled, "%s added no space" % r)
			t.check(b.plot_ids().size() >= Balance.KEEP_PLOTS and b.space_count() >= Balance.MIN_SPACES, "limits hold")
	return true

func test_expand_and_demolish() -> bool:
	var b := Board.new()
	t.check(LevelUp.apply("expand", b, b.id_at(3)), "expand")
	t.check(b.entries[4]["type"] == "P" and b.space_count() == 21, "new plot right after clicked")
	var land := b.id_at(6)
	t.check(not LevelUp.apply("demolish", b, land, land), "protected")
	t.check(not (land in LevelUp.targets("demolish", b, land)), "not highlighted")
	t.check(LevelUp.apply("demolish", b, b.id_at(2), land), "demolish a plot")
	return true

func test_upgrade_apply() -> bool:
	var b := Board.new()
	var id := b.id_at(3)
	t.check(LevelUp.apply("upgrade", b, id), "ok")
	t.check(not LevelUp.apply("upgrade", b, id), "no second")
	t.check(not LevelUp.apply("upgrade", b, b.id_at(2)), "not a plot")
	return true

func test_swap_moves_the_whole_space() -> bool:
	var b := Board.new()
	b.upgrade(b.id_at(1))
	b.player_id = b.id_at(1)
	var n := b.size()
	t.check(LevelUp.apply("swap", b, b.id_at(1), b.player_id, b.id_at(8)), "A+ with D")
	t.check(b.entry(8)["type"] == "A" and b.entry(8)["up"], "the upgrade moved along")
	t.check(b.entry(1)["type"] == "D" and not b.entry(1)["up"], "the Defend is plain")
	t.check(b.size() == n and b.player_index() == 1, "same length, the knight stays put")
	t.check(LevelUp.apply("swap", b, b.id_at(8), b.player_id, b.id_at(9)), "with a plot")
	t.check(b.is_plot(8) and b.entry(9)["type"] == "A" and b.entry(9)["up"], "a space and a plot trade places")
	return true

func test_swap_refuses() -> bool:
	var b := Board.new()
	var was := _types(b)
	var a := b.id_at(1)
	for other in [b.id_at(0), b.id_at(6), a, b.id_at(7), -1]:   # Start, a corner, itself, the same space, none
		t.check(not LevelUp.apply("swap", b, a, -1, other), "not with %d" % other)
	t.check(not LevelUp.apply("swap", b, b.id_at(6), -1, a), "a corner can't be the first")
	t.check(_types(b) == was, "nothing changed")
	b.upgrade(a)
	t.check(b.can_swap(a, b.id_at(7)), "Attack+ with Attack")
	return true

func test_swap_change_only_looks() -> bool:
	var b := Board.new()
	var was := _types(b)
	t.check(b.swap_change(b.id_at(1), b.id_at(9)) == {"gained": ["A"], "lost": []}, "a third Attack on side 1")
	t.check(b.swap_change(b.id_at(9), b.id_at(1)) == {"gained": ["A"], "lost": []}, "either way round")
	t.check(b.swap_change(b.id_at(8), b.id_at(9)) == {"gained": [], "lost": []}, "nothing within one side")
	t.check(_types(b) == was, "nothing moved")
	b.swap(b.id_at(1), b.id_at(9))
	t.check(b.side_sets(7) == ["A"], "the set is there")
	t.check(b.swap_change(b.id_at(7), b.id_at(2)) == {"gained": [], "lost": ["A"]}, "taking one away breaks it")
	return true

func test_towers_go_on_empty_corners_first() -> bool:
	var b := Board.new()
	var tg := LevelUp.targets("corner_shrine", b)
	t.check(tg == b.empty_corner_ids() and tg.size() == 3, "3 empty corners")
	t.check(LevelUp.apply("corner_shrine", b, tg[0]), "built")
	t.check(b.entries[b.index_of(tg[0])]["type"] == "shrine", "is a Shrine")
	t.check(not LevelUp.apply("corner_forge", b, tg[0]), "no replacing while a corner is empty")
	t.check(not LevelUp.apply("corner_forge", b, b.id_at(0)), "not on Start")
	t.check(LevelUp.apply("corner_shrine", b, tg[1]), "a second Shrine")
	return true

func test_a_full_ring_replaces_a_different_tower() -> bool:
	var b := Board.new()
	var ids := b.empty_corner_ids()
	for k in 3:
		b.build_tower(ids[k], ["shrine", "shrine", "forge"][k])
	t.check(LevelUp.targets("corner_forge", b) == [ids[0], ids[1]], "a Forge replaces a Shrine only")
	t.check(LevelUp.targets("corner_shrine", b) == [ids[2]], "a Shrine replaces the Forge only")
	t.check(LevelUp.apply("corner_shrine", b, ids[2]), "replaced")
	var rng := _rng(8)
	for i in 50:
		t.check(LevelUp.offer(b, rng)[2] != "corner_shrine", "all Shrines: never another one")
	t.check(b.entry(0)["type"] == "start", "Start stays")
	return true

func test_same_seed_same_offers() -> bool:
	var sig := func(s: int) -> String:
		var b := Board.new()
		var rng := _rng(s)
		var out := []
		for i in 10:
			out.append(LevelUp.offer(b, rng))
		return str(out)
	t.check(sig.call(1) == sig.call(1), "repeats")
	t.check(sig.call(1) != sig.call(2), "seeds differ")
	return true

func test_swap_as_a_banked_reward() -> bool:
	var r := RunState.new(3)
	r.combat = Combat.new(r, "Brute", 0)
	var c := r.combat
	c.phase = "won"
	c.banked = 1
	c.begin_rewards()
	c.offer = ["upgrade", "swap", "corner_forge"]
	var b := r.board
	t.check(not c.choose_reward("swap", b.id_at(1)), "needs a second space")
	t.check(c.phase == "reward" and c.banked == 1, "the level is still there")
	t.check(c.choose_reward("swap", b.id_at(1), b.id_at(3)), "swapped")
	t.check(c.phase == "won" and c.banked == 0, "used up")
	return true

# ---- Recruit

func test_recruit_turns_an_attack_into_a_gun() -> bool:
	for r in LevelUp.RECRUITS:
		var b := Board.new()
		var size := b.size()
		t.check(LevelUp.targets(r, b).size() == b.counts()["A"], "%s: any Attack, nothing else" % r)
		t.check(not LevelUp.apply(r, b, b.id_at(3)), "%s: not a Defend" % r)
		t.check(LevelUp.apply(r, b, b.id_at(1)), r)
		t.check(b.entry(1)["type"] == LevelUp.RECRUITS[r] and not b.entry(1)["up"], "%s: the Attack is gone" % r)
		t.check(b.size() == size and b.counts()["P"] == Board.new().counts()["P"], "%s: no new space" % r)
	return true

func test_recruit_keeps_the_upgrade_and_the_set() -> bool:
	var b := Board.new()
	b.fill(b.id_at(9), "A")
	b.upgrade(b.id_at(9))
	LevelUp.apply("recruit_archer", b, b.id_at(9))
	t.check(b.up_at(9), "an Archer+")
	t.check(b.sets_at(9) == ["A"], "still an Attack set")
	return true

func test_first_card_is_a_recruit_about_half_the_time() -> bool:
	var b := Board.new()
	var rng := _rng(6)
	var n := 0
	for i in 2000:
		n += 1 if LevelUp.RECRUITS.has(LevelUp.offer(b, rng)[0]) else 0
	t.check(absf(n / 20.0 - Balance.RECRUIT_PCT) < 4.0, "%d of 2000" % n)
	var all := _all_upgraded()
	for i in 20:
		t.check(LevelUp.RECRUITS.has(LevelUp.offer(all, rng)[0]), "always, with nothing to upgrade")
	for e in b.entries:
		if e["type"] == "A": e["type"] = "D"
	for i in 20:
		t.check(LevelUp.offer(b, rng)[0] == "upgrade", "never without an Attack")
	return true

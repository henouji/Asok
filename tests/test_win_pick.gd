extends RefCounted
var t
const H = preload("res://tests/helpers.gd")

## A won fight on the first Fight of the map, before finish_fight.
func _won(seed_in: int, kind: String = "") -> RunState:
	var r := RunState.new(seed_in)
	r.map_move(r.map_targets()[0])
	if kind != "":
		r.map.nodes[r.map.pos]["kind"] = kind
	r.combat.enemy_hp = 0
	r.combat.phase = "won"
	return r

func _types(b: Board) -> Array:
	var out: Array = []
	for e in b.entries:
		out.append(e["type"] + ("+" if e["up"] else ""))
	return out

## Fill plots until only the ones that must stay are left.
func _fill_up(b: Board) -> void:
	while b.can_lose_plot():
		b.fill(b.plot_ids()[0], "A")

func test_every_fight_shows_a_kind() -> bool:
	var sum := 0
	for k in Balance.FIGHT_KIND_PCT:
		sum += Balance.FIGHT_KIND_PCT[k]
	t.check(sum == 100, "weights sum to 100")
	var seen := {}
	for s in range(1, 30):
		for e in RunState.new(s).map.nodes:
			if e["type"] == "fight":
				t.check(e["kind"] in WinPick.KINDS, "a fight has a kind")
				seen[e["kind"]] = true
			else:
				t.check(e["kind"] == "", "a %s has none" % e["type"])
	t.check(seen.size() == 4, "all four kinds turn up")
	return true

func test_offer_has_the_shown_kind() -> bool:
	var ups := 0
	for kind in WinPick.KINDS:
		for s in range(1, 40):
			var r := _won(s, kind)
			r.finish_fight()
			var c := r.combat
			t.check(r.phase == "fight" and c.phase == "win_pick", "a win opens the pick")
			t.check(c.offer.size() == 3, "3 cards")
			var kinds := {}
			for card in c.offer:
				kinds[WinPick.kind_of(card)] = true
				if WinPick.is_up(card):
					ups += 1
					t.check(WinPick.type_of(card) in Board.SPACE_TYPES, "buffs never come upgraded")
			t.check(kinds.size() == 3, "3 different kinds, got %s" % str(c.offer))
			t.check(kinds.has(kind), "the kind on the map is there")
	t.check(ups > 0, "some come upgraded")
	return true

func test_boss_and_rest_offer_none() -> bool:
	var c := H.fight(1, "Warden")
	c.phase = "won"
	c.run.finish_fight()
	t.check(c.run.phase == "victory" and c.offer.is_empty(), "the boss gives no pick")
	var r := RunState.new(1)
	r.map.nodes[r.map_targets()[0]]["type"] = "rest"
	r.map_move(r.map_targets()[0])
	r.continue_after_rest()
	t.check(r.phase == "map" and r.combat == null, "a Rest gives no pick")
	return true

func test_death_offers_none() -> bool:
	var r := _won(2)
	r.combat.phase = "lost"
	r.hp = 0
	r.finish_fight()
	t.check(r.phase == "defeat", "no pick when you fall")
	return true

func test_skip_changes_nothing() -> bool:
	var r := _won(3)
	r.finish_fight()
	var before := _types(r.board)
	var state := [r.hp, r.max_hp, r.level, r.charge]
	r.finish_fight()
	t.check(r.combat.phase == "win_pick", "cannot leave without a choice")
	r.combat.skip_win_pick()
	r.finish_fight()
	t.check(_types(r.board) == before, "the ring is the same")
	t.check(state == [r.hp, r.max_hp, r.level, r.charge], "and so is the knight")
	t.check(r.phase == "map" and r.combat == null and r.fights_won == 1, "on to the map")
	return true

func test_place_on_a_plot() -> bool:
	var r := _won(4)
	r.finish_fight()
	var c := r.combat
	c.offer = ["D+", "K", "A"]
	var b := r.board
	var n := b.size()
	var plots := b.plot_ids()
	t.check(WinPick.targets(b) == plots, "any empty plot, and nothing else")
	t.check(not c.choose_win_card("D+", b.id_at(1)), "not on a space while plots are free")
	t.check(not c.choose_win_card("H", plots[0]), "only a card on offer")
	t.check(c.phase == "win_pick" and b.plot_ids() == plots, "nothing changed")
	t.check(c.choose_win_card("D+", plots[0]), "placed")
	var e := b.entry(b.index_of(plots[0]))
	t.check(e["type"] == "D" and e["up"], "an upgraded Defend")
	t.check(b.size() == n and b.plot_ids().size() == plots.size() - 1, "ring length kept, one plot fewer")
	return true

func test_last_plots_stay_and_the_card_replaces() -> bool:
	var r := _won(5)
	r.finish_fight()
	var c := r.combat
	var b := r.board
	_fill_up(b)
	b.upgrade(b.id_at(1))
	c.offer = ["C", "K", "A"]
	var plots := b.plot_ids()
	t.check(plots.size() == Balance.KEEP_PLOTS, "two plots left")
	t.check(WinPick.replaces(b), "now it replaces")
	for id in WinPick.targets(b):
		var e := b.entry(b.index_of(id))
		t.check(not e["corner"] and e["type"] != "P", "ordinary spaces only")
	t.check(not c.choose_win_card("C", b.id_at(0)), "not Start")
	t.check(not c.choose_win_card("C", b.empty_corner_ids()[0]), "not an empty corner")
	t.check(not c.choose_win_card("C", plots[0]), "not a plot that must stay")
	t.check(c.choose_win_card("C", b.id_at(1)), "replaces a space")
	t.check(b.entry(1)["type"] == "C" and not b.entry(1)["up"], "the old upgrade is gone with it")
	t.check(b.size() == 24 and b.plot_ids() == plots, "24 spaces, two plots")
	return true

func test_level_ups_keep_two_plots() -> bool:
	var b := Board.new()
	_fill_up(b)
	for rw in LevelUp.FILLS:
		t.check(not LevelUp.usable(rw, b), "%s not usable" % rw)
	for id in LevelUp.targets("demolish", b):
		t.check(b.entry(b.index_of(id))["type"] != "P", "a last plot can't be demolished")
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	for i in 30:
		var o := LevelUp.offer(b, rng)
		t.check(o.size() == 3, "still 3 rewards")
		for rw in o:
			t.check(not LevelUp.FILLS.has(rw), "no fill on offer")
	# a level-up that adds a plot makes room again
	LevelUp.apply("expand", b, b.id_at(1))
	t.check(LevelUp.usable("fill_A", b) and not WinPick.replaces(b), "a third plot can be filled")
	return true

func test_pick_comes_before_level_ups() -> bool:
	var r := _won(7)
	var c := r.combat
	c.banked = 1
	r.finish_fight()
	t.check(c.phase == "win_pick", "the new space first")
	c.choose_win_card(c.offer[0], WinPick.targets(r.board)[0])
	r.finish_fight()
	t.check(c.phase == "reward" and c.banked == 1, "then the level-up")
	var rw: String = c.offer[0]
	c.choose_reward(rw, LevelUp.targets(rw, r.board, r.board.player_id)[0])
	r.finish_fight()
	t.check(r.phase == "map", "no second pick, phase %s" % r.phase)
	return true

func test_same_seed_same_kinds_and_offers() -> bool:
	var sig := func(s: int) -> String:
		var r := _won(s)
		var kinds: Array = []
		for e in r.map.nodes:
			kinds.append(e["kind"])
		r.finish_fight()
		return "%s %s" % [str(kinds), str(r.combat.offer)]
	var seen := {}
	for s in range(1, 10):
		t.check(sig.call(s) == sig.call(s), "seed %d repeats" % s)
		seen[sig.call(s)] = true
	t.check(seen.size() > 1, "seeds differ")
	return true

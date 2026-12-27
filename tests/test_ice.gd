extends RefCounted
var t
const H := preload("res://tests/helpers.gd")

## The helpers' ring (Start sides: 1 A 2 . 3 D 4 C 5 . 6 corner 7 A ...) with ice on these indices.
func _icy(spots: Array, enemy: String = "Brute") -> Combat:
	var c := H.fight(1, enemy)
	for i in spots:
		c.run.board.ice[c.run.board.id_at(i)] = true
	return c

func test_only_the_frozen_keep_has_ice() -> bool:
	for s in range(1, 30):
		t.check(RunState.new(s).board.ice.is_empty(), "none on the Rampart")
		var b := RunState.new(s, "knight", "frozen").board
		t.check(b.ice.size() == 4, "four spots")
		for i in b.size():
			if b.entries[i]["corner"]:
				t.check(not b.is_icy(i), "never a corner")
				t.check(b.side_indices(i + 1).filter(func(k): return b.is_icy(k)).size() == 1, "one a side")
	return true

func test_the_rampart_plays_as_before() -> bool:
	var a := RunState.new(5)
	var b := RunState.new(5, "knight", "rampart")
	t.check(a.map.nodes == b.map.nodes and a.rng.state == b.rng.state, "same map and dice")
	return true

func test_you_slide_and_the_ice_counts_as_passed() -> bool:
	var c := _icy([1])
	c.run.board.entries[1]["up"] = true   # Attack+: 2 damage when passed
	var hp := c.enemy_hp
	var opt := {"die": 0, "nudge": 0, "steps": 1, "cost": 0, "target": 1}
	t.check(c.preview(1)["landed"] == 2 and c.forecast(opt)["dealt"] == Balance.ATTACK_UP_PASS_DAMAGE, "forecast")
	c.events = []
	H.go(t, c, 1)
	t.check(c.run.board.player_index() == 2, "one further")
	t.check(c.enemy_hp == hp - Balance.ATTACK_UP_PASS_DAMAGE, "passed, not landed on")
	var steps := c.events.filter(func(e): return e["t"] == "step")
	t.check(steps.size() == 2 and not steps[0].has("slide") and steps[1].get("slide", false), "a step, then a slide")
	return true

func test_passing_ice_changes_nothing() -> bool:
	var c := _icy([1])
	H.go(t, c, 3)
	t.check(c.run.board.player_index() == 3, "no slide")
	return true

func test_slides_go_on_over_more_ice_and_onto_corners() -> bool:
	var c := _icy([4, 5])
	H.go(t, c, 4)
	t.check(c.run.board.player_index() == 6, "two spots, onto the corner")
	c = _icy([23])
	H.at(c, 20)
	var lv := c.banked
	H.go(t, c, 3)
	t.check(c.run.board.player_index() == 0 and c.banked == lv + 1, "a slide onto Start lands on it")
	return true

func test_traps_on_ice() -> bool:
	var c := _icy([2])
	H.put(c, 2, "spikes")
	var hp := c.run.hp
	t.check(c.preview(2)["total"] == Balance.HAZARDS["spikes"]["pass"], "forecast: only passed")
	H.go(t, c, 2)
	t.check(c.run.hp == hp - Balance.HAZARDS["spikes"]["pass"] and c.hazards.size() == 1, "it hurts a little and stays")
	for die in [2, 4]:
		c = _icy([2])
		H.put(c, 2, "wall")
		H.go(t, c, die)
		t.check(c.run.board.player_index() == 2 and c.hazards.is_empty(), "a Wall stops you on the ice and breaks")
	return true

func test_pushed_back_onto_ice() -> bool:
	var b := _icy([1, 7, 8]).run.board
	t.check(b.back_target(10, 2) == 6 and b.back_target(3, 2) == 0 and b.back_target(5, 2) == 3, "slides back too")
	return true

func test_events_never_leave_you_on_ice() -> bool:
	for s in range(1, 40):
		var c := _icy([1, 3, 7, 14])
		c.run.rng.seed = s
		t.check(not c.event_spots().any(func(id): return c.run.board.ice.has(id)), "no event space there")
		c._resolve_card("teleport")
		t.check(not c.run.board.is_icy(c.run.board.player_index()), "Teleport")
	var c := _icy([1])
	c._resolve_card("express")
	t.check(c.run.board.player_index() == 7, "Express goes to an Attack it can stop on: %d" % c.run.board.player_index())
	return true

func test_ice_belongs_to_the_place() -> bool:
	var b := _icy([1]).run.board
	b.player_id = b.id_at(0)
	var id := b.id_at(1)
	b.swap(id, b.id_at(3))
	t.check(b.is_icy(1) and b.entries[1]["type"] == "D" and not b.is_icy(3), "a Swap leaves it")
	b.remove(id)
	t.check(b.ice.is_empty(), "Demolish takes it away")
	return true

func test_ice_is_saved() -> bool:
	var r := RunState.new(9, "knight", "frozen")
	SaveFile.on = true
	SaveFile.write(r)
	var back := SaveFile.read()
	SaveFile.clear()
	SaveFile.on = false
	t.check(back.world == "frozen" and back.board.ice == r.board.ice, "world and ice")
	return true

func test_unlocked_by_beating_the_rampart() -> bool:
	var have := Unlocks._have.duplicate()
	Unlocks._have = {}
	var r := RunState.new(1, "knight", "frozen")
	r.phase = "victory"
	t.check(not "frozen" in Unlocks.record(r), "not by winning in the Keep itself")
	r = RunState.new(1)
	r.phase = "victory"
	t.check("frozen" in Unlocks.record(r) and Worlds.available() == ["rampart", "frozen"], "by winning on the Rampart")
	Unlocks._have = have
	return true

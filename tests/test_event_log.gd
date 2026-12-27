extends RefCounted
## The event log (combat.events): the screens play it back, so it must tell the same story as the
## state. Layout by index: see tests/helpers.gd.
var t
const H := preload("res://tests/helpers.gd")
const P := Balance.PLAYER_HP
var SP: Dictionary = Balance.HAZARDS["spikes"]

## Where the player ends up if you replay the steps (and teleports) from `start`.
func _replay_pos(evs: Array, start: int) -> int:
	var p := start
	for e in evs:
		if e["t"] == "step" or e["t"] == "teleport":
			p = e["to"]
		elif e["t"] == "win" or e["t"] == "death":
			p = e["pos"]   # a move cut short by the end leaves you where it started
	return p

func _of(evs: Array, kind: String) -> Array:
	var out: Array = []
	for e in evs:
		if e["t"] == kind:
			out.append(e)
	return out

func _sum(evs: Array, kind: String, key: String) -> int:
	var n := 0
	for e in _of(evs, kind):
		n += e[key]
	return n

## Every check one action must pass, whatever happened.
func _consistent(c: Combat, before: Dictionary, what: String) -> void:
	var evs := c.events
	t.check(_replay_pos(evs, before["pos"]) == c.run.board.player_index(),
		"%s: replayed steps end on the player's space" % what)
	var hp_ev: int = before["hp"] - _sum(evs, "hit_player", "dmg") + _sum(evs, "heal", "n")
	t.check(hp_ev == c.run.hp, "%s: HP in the events (%d) = HP in the state (%d)" % [what, hp_ev, c.run.hp])
	var en_ev: int = before["enemy"] - _sum(evs, "hit_enemy", "dmg")
	t.check(en_ev == c.enemy_hp, "%s: enemy HP in the events (%d) = state (%d)" % [what, en_ev, c.enemy_hp])
	var ch: Array = _of(evs, "charge")
	if not ch.is_empty():
		t.check(ch[-1]["total"] == c.run.charge or c.phase in ["won", "lost"],
			"%s: last charge total = state" % what)
	var wins := _of(evs, "win").size() + _of(evs, "death").size()
	t.check(wins <= 1, "%s: at most one end" % what)
	if wins == 1:
		var k := 0
		while k < evs.size() and not (evs[k]["t"] in ["win", "death"]):
			k += 1
		for j in range(k + 1, evs.size()):
			t.check(evs[j]["t"] in ["clear", "milestone"], "%s: nothing after the end but the clear and unlocks (%s)" % [what, evs[j]["t"]])

func _snap(c: Combat) -> Dictionary:
	return {"pos": c.run.board.player_index(), "hp": c.run.hp, "enemy": c.enemy_hp}

func test_new_fight_starts_empty() -> bool:
	var c := H.fight()
	t.check(c.events.is_empty(), "no events before the first action")
	c.roll()
	t.check(c.events.size() == 1 and c.events[0]["t"] == "roll" and c.events[0]["dice"] == c.dice, "roll event")
	return true

func test_steps_end_on_final_space() -> bool:
	var c := H.fight()
	H.put(c, 2, "spikes")
	H.at(c, 0)
	c.events.clear()
	var b4 := _snap(c)
	H.go(t, c, 4)   # 1, 2 (spikes), 3, lands 4
	var steps := _of(c.events, "step")
	t.check(steps.size() == 4, "one step per space (%d)" % steps.size())
	t.check(steps[0]["to"] == 1 and steps[3]["to"] == 4, "in order")
	_consistent(c, b4, "plain move")
	var passes := _of(c.events, "pass")
	t.check(passes.size() == 1 and passes[0]["what"] == "spikes" and passes[0]["at"] == 2, "spikes pass event")
	var hits := _of(c.events, "hit_player")
	t.check(hits.size() == 1 and hits[0]["dmg"] == SP["pass"], "hit for the pass damage")
	t.check(_of(c.events, "land")[0]["what"] == "C", "landed on Charge")
	t.check(_of(c.events, "charge")[0]["n"] == 1, "+1 Charge")
	return true

func test_hp_matches_with_block() -> bool:
	var c := H.fight()
	H.put(c, 2, "spikes")
	c.run.block = 3
	H.at(c, 1)
	c.events.clear()
	var b4 := _snap(c)
	H.go(t, c, 1)   # land on spikes with 3 Block
	_consistent(c, b4, "landing through Block")
	var h: Dictionary = _of(c.events, "hit_player")[0]
	t.check(h["blocked"] == 3 and h["dmg"] == SP["land"] - 3 and h["land"], "blocked part shown")
	return true

func test_wall_stop_steps() -> bool:
	var c := H.fight()
	H.put(c, 3, "wall")
	H.at(c, 0)
	c.events.clear()
	var b4 := _snap(c)
	H.go(t, c, 5)   # stopped by the Wall at 3
	var steps := _of(c.events, "step")
	t.check(steps.size() == 3 and steps[-1]["to"] == 3, "steps stop at the Wall (%d steps)" % steps.size())
	t.check(_of(c.events, "wall_stop").size() == 1, "wall_stop event")
	t.check(_of(c.events, "trap_break").size() == 1, "trap_break event")
	_consistent(c, b4, "wall")
	return true

func test_shove_steps_back() -> bool:
	var c := H.fight(1, "Shover")
	H.at(c, 7)
	c.move_index = 1   # Shove
	c.events.clear()
	var b4 := _snap(c)
	c.event_id = -1
	c.dice = [1, 1]
	c.phase = "pick"
	c.play(c.options()[0])   # 7 -> 8, then shoved back 2 to 6
	t.check(c.run.board.player_index() == 6, "shoved to 6")
	var back: Array = []
	for e in _of(c.events, "step"):
		if e.get("back", false):
			back.append(e["to"])
	t.check(back == [7, 6], "one back step per space: %s" % str(back))
	t.check(_of(c.events, "shove").size() == 1, "shove event")
	_consistent(c, b4, "shove")
	return true

func test_card_moves() -> bool:
	# Go Back 3: back steps
	var c := H.fight()
	c.run.event_deck = ["go_back"]
	H.at(c, 0)
	c.move_index = 0; c.target_id = -1
	c.event_id = c.run.board.id_at(4)
	c.dice = [4, 4]
	c.phase = "pick"
	c.events.clear()
	var b4 := _snap(c)
	c.play(c.options()[0])
	t.check(_of(c.events, "card")[0]["card"] == "go_back", "card event")
	var steps := _of(c.events, "step")
	t.check(steps.size() == 7 and steps[-1]["to"] == 1 and steps[-1].get("back", false), "4 forward, 3 back")
	_consistent(c, b4, "go back")
	# Advance to Start: forward steps through the rest of the ring
	c = H.fight()
	c.run.event_deck = ["advance_start"]
	c.run.hp = 20
	H.at(c, 20)
	c.move_index = 0; c.target_id = -1
	c.event_id = c.run.board.id_at(22)
	c.dice = [2, 2]
	c.phase = "pick"
	c.events.clear()
	b4 = _snap(c)
	c.play(c.options()[0])
	t.check(c.run.board.player_index() == 0, "at Start")
	t.check(_of(c.events, "step")[-1]["to"] == 0, "last step onto Start")
	t.check(_of(c.events, "level_banked").size() == 1, "level banked event")
	_consistent(c, b4, "advance to Start")
	# Teleport: one teleport event, then the landing
	c = H.fight()
	c.run.event_deck = ["teleport"]
	H.at(c, 1)
	c.move_index = 0; c.target_id = -1
	c.event_id = c.run.board.id_at(3)
	c.dice = [2, 2]
	c.phase = "pick"
	c.events.clear()
	b4 = _snap(c)
	c.play(c.options()[0])
	var tp := _of(c.events, "teleport")
	t.check(tp.size() == 1 and tp[0]["to"] == c.run.board.player_index(), "teleport event to the final space")
	_consistent(c, b4, "teleport")
	return true

func test_win_mid_move_ends_the_list() -> bool:
	var c := H.fight()
	c.run.board.upgrade(c.run.board.id_at(1))   # Attack+ at 1: pass deals 2
	c.enemy_hp = Balance.ATTACK_UP_PASS_DAMAGE
	H.at(c, 0)
	c.events.clear()
	var b4 := _snap(c)
	H.go(t, c, 4)
	t.check(c.phase == "won", "won mid-move")
	var steps := _of(c.events, "step")
	t.check(steps.size() == 1 and steps[0]["to"] == 1, "no steps after the killing pass")
	var ts: Array = []
	for e in c.events:
		ts.append(e["t"])
	t.check(ts.find("win") > ts.find("hit_enemy"), "win after the hit")
	ts = ts.filter(func(x): return x != "milestone")
	t.check(ts[-1] == "clear" and ts[-2] == "win", "the list ends there: %s" % str(ts))
	t.check(c.run.board.player_index() == 0, "the state agrees: the player never left Start")
	return true

func test_enemy_turn_events() -> bool:
	var c := H.fight(3, "Slime")
	c.event_id = -1
	var target := c.target_id
	H.at(c, 0)
	c.events.clear()
	c.dice = [1, 1]
	c.phase = "pick"
	c.play(c.options()[0])
	var b := _of(c.events, "build")
	t.check(b.size() == 1 and b[0]["id"] == target and b[0]["hazard"] == "spikes", "build on the shown plot")
	var it := _of(c.events, "intent")
	t.check(it.size() == 1 and it[0]["target"] == c.target_id, "new intent target")
	var em := _of(c.events, "event_move")
	t.check(em.size() == 1 and em[0]["id"] == c.event_id, "event space jump")
	return true

## Whole fights, every action checked: the events always match the state.
func test_whole_fights_consistent() -> bool:
	for sd in range(1, 41):
		var r := RunState.new(sd)
		r.fights_won = sd % 5
		r._start_fight(Enemies.NORMAL["rampart"][sd % 4] if sd % 7 != 0 else Enemies.BOSSES["rampart"])
		var c := r.combat
		var guard := 0
		while c.phase in ["roll", "pick", "forge"] and guard < 400:
			guard += 1
			c.events.clear()
			var b4 := _snap(c)
			if c.phase == "roll":
				c.roll()
			elif c.phase == "pick":
				var opts := c.options()
				c.play(opts[(sd + guard) % opts.size()])
			else:
				c.choose_forge(LevelUp.targets("upgrade", r.board)[0])
			_consistent(c, b4, "seed %d action %d" % [sd, guard])
	return true

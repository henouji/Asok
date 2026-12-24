extends RefCounted
var t
const H := preload("res://tests/helpers.gd")
const P := Balance.PLAYER_HP
var SP: Dictionary = Balance.HAZARDS["spikes"]
var BS: Dictionary = Balance.HAZARDS["big_spikes"]
var RT: Dictionary = Balance.HAZARDS["rot"]

## Fight where the event space sits on index `ev` and the next card is `card`.
func _setup(card: String, ev: int, enemy: String = "Brute") -> Combat:
	var c := H.fight(1, enemy)
	c.run.event_deck = [card]
	return c

func _land_event(c: Combat, from: int, ev: int) -> void:
	H.at(c, from)
	c.move_index = 0; c.target_id = -1
	c.event_id = c.run.board.id_at(ev)
	c.dice = [ev - from]
	c.phase = "pick"
	c.play(c.options()[0])

func test_event_spot_rules() -> bool:
	for sd in [1, 2, 3, 4]:
		var c := H.fight(sd, "Slime")
		c.run.hp = 100000; c.run.max_hp = 100000; c.enemy_hp = 100000
		c._jump_event()
		for k in 80:
			if c.phase != "roll": break
			var b := c.run.board
			if c.event_id >= 0:
				var i := b.index_of(c.event_id)
				t.check(not b.entries[i]["corner"], "event not on a corner")
				t.check(c.event_id != b.player_id, "event not on player")
				t.check(not c.hazards.has(c.event_id), "event not on a hazard")
			c.roll()
			var os := c.options()
			c.play(os[c.run.rng.randi_range(0, os.size() - 1)])
			if c.phase == "forge": c.choose_forge(LevelUp.targets("upgrade", b)[0])
		t.check(c.cards_drawn > 0, "cards were drawn (seed %d)" % sd)
	return true

func test_event_appears_and_jumps() -> bool:
	var r := RunState.new(8)
	var c := Combat.new(r, "Slime", 0)
	t.check(c.event_id >= 0, "event space appears at fight start")
	var before := c.event_id
	c._enemy_act(false)
	t.check(c.event_id != before, "jumps after an enemy move")
	return true

func test_deck_no_repeats() -> bool:
	var r := RunState.new(3)
	var seen := {}
	for i in 10:
		seen[r.draw_card()] = true
	t.check(seen.size() == 10, "10 different cards")
	seen = {}
	for i in 10:
		seen[r.draw_card()] = true
	t.check(seen.size() == 10, "reshuffled full deck after it ran out")
	return true

func test_card_instead_of_space() -> bool:
	var c := _setup("patch", 1)
	c.run.hp = 20
	_land_event(c, 0, 1)   # event sits on the Attack at 1
	t.check(c.enemy_hp == c.enemy_max, "Attack did not happen")
	t.check(c.run.hp == 20 + Balance.CARD_PATCH_HEAL, "Patch healed")
	t.check(c.cards_drawn == 1 and c.cards_this_turn == ["patch"], "one card")
	t.check(c.turns == 1, "enemy acted after the card")
	return true

func test_advance_to_start() -> bool:
	var c := _setup("advance_start", 3)
	c.run.hp = 20
	H.put(c, 5, "spikes")
	_land_event(c, 0, 3)
	t.check(c.run.board.player_index() == 0, "at Start")
	t.check(c.banked == 1 and c.run.level == 2, "level up")
	t.check(c.run.hp == 20 - SP["pass"] + Balance.LEVEL_HEAL + (P + Balance.LEVEL_MAX_HP) * Balance.START_LAND_HEAL_PCT / 100, "spikes pass, then level and Start heal, got %d" % c.run.hp)
	return true

func test_express() -> bool:
	var c := _setup("express", 2)
	H.put(c, 5, "spikes")
	_land_event(c, 0, 2)
	t.check(c.run.board.player_index() == 7, "on the next Attack (7)")
	t.check(c.enemy_hp == c.enemy_max - Balance.ATTACK_BASE, "Attack landed")
	t.check(c.run.hp == P - SP["pass"], "forward card move passes the spikes")
	return true

func test_double_step() -> bool:
	var c := _setup("double_step", 1)
	c.run.charge = 1
	_land_event(c, 0, 1)
	t.check(c.double_next, "armed")
	c.event_id = -1; c.move_index = 0; c.target_id = -1
	c.phase = "roll"
	c.roll()
	c.dice = [3]
	t.check(c.double_now, "this turn")
	var turns := c.turns
	c.play(c.route_to((1 + 3 + 1) % 24))   # 3, nudged +1 -> 5
	t.check(c.phase == "pick" and c.dice.size() == 1, "second move has its own roll, dice %s" % str(c.dice))
	t.check(c.can_reroll(), "the second roll gets its own reroll")
	t.check(c.turns == turns, "enemy has not acted yet")
	c.dice = [2]
	for o in c.options():
		t.check(o["nudge"] == 0, "only one nudge in total")
	c.play(c.options()[0])
	t.check(c.run.board.player_index() == 7, "moved 4 then 2, at %d" % c.run.board.player_index())
	t.check(c.turns == turns + 1 and c.phase == "roll", "enemy acted once")
	return true

func test_sweep() -> bool:
	var c := _setup("sweep", 3)
	H.put(c, 2, "spikes"); H.put(c, 5, "rot"); H.put(c, 9, "spikes")
	_land_event(c, 1, 3)
	t.check(c.hazards.size() == 1 and c.hazards.has(c.run.board.id_at(9)), "only the other side's hazard left")
	return true

func test_surge_and_patch() -> bool:
	var c := _setup("surge", 3)
	_land_event(c, 1, 3)
	t.check(c.run.charge == 2 and c.run.block == 0, "Surge +2 Charge, Defend did not happen")
	return true

func test_go_back() -> bool:
	var c := _setup("go_back", 4)
	H.put(c, 2, "spikes")
	_land_event(c, 3, 4)
	t.check(c.run.board.player_index() == 1, "back 3 to 1")
	t.check(c.run.hp == P and c.enemy_hp == c.enemy_max, "nothing triggered")
	c = _setup("go_back", 2)
	_land_event(c, 1, 2)
	t.check(c.run.board.player_index() == 0, "stops at Start")
	t.check(c.banked == 0, "no level up going back")
	return true

func test_teleport() -> bool:
	var c := _setup("teleport", 3)
	c.run.hp = 39
	_land_event(c, 2, 3)
	var b := c.run.board
	var i := b.player_index()
	t.check(not b.entries[i]["corner"] and i != 3, "on another ordinary space (%d)" % i)
	t.check(c.banked == 0, "nothing passed")
	return true

func test_draw_two() -> bool:
	var c := H.fight()
	c.run.event_deck = ["patch", "surge", "draw_two"]
	c.run.hp = 20
	_land_event(c, 0, 3)
	t.check(c.cards_drawn == 3, "3 cards")
	t.check(c.cards_this_turn == ["draw_two", "surge", "patch"], "order drawn: %s" % str(c.cards_this_turn))
	t.check(c.run.charge == Balance.CARD_SURGE_CHARGE and c.run.hp == 20 + Balance.CARD_PATCH_HEAL, "both resolved")
	return true

func test_frenzy() -> bool:
	var c := _setup("frenzy", 3)
	H.at(c, 0)
	c.event_id = c.run.board.id_at(3)
	c.move_index = 1   # Big Spikes next
	c.target_id = c.run.board.id_at(9)
	c.dice = [3, 3]; c.phase = "pick"
	c.play(c.options()[0])
	t.check(c.hazards.has(c.run.board.id_at(9)), "Frenzy built the shown Big Spikes now")
	t.check(c.move_index == 3, "and its normal move still happened (2 moves)")
	t.check(c.turns == 1, "one turn")
	return true

func test_card_move_on_event_no_redraw() -> bool:
	var c := H.fight()
	var b := c.run.board
	for e in b.entries:
		if not e["corner"] and e["type"] == "A" and e["id"] != b.id_at(7):
			e["type"] = "D"
	c.run.event_deck = ["patch", "express"]
	_land_event(c, 5, 7)   # the event sits on the only Attack: Express laps back onto it
	t.check(b.player_index() == 7, "back on 7")
	t.check(c.cards_drawn == 1, "no second draw")
	t.check(c.enemy_hp == c.enemy_max - Balance.ATTACK_BASE, "the Attack under it happened")
	t.check(c.banked == 1, "lapped past Start")
	return true

extends RefCounted
var t

func _play_free(c: Combat, die: int) -> void:
	for o in c.options():
		if o["die"] == die and o["nudge"] == 0:
			c.play(o)
			return

## Rolls (and rerolls) and plays the last die thrown without a nudge.
func _turn(c: Combat, again: bool = false) -> void:
	c.roll()
	if again:
		c.reroll()
	_play_free(c, 1 if again else 0)

## The set dice lead through the first two fights the way the lessons tell them.
func test_the_set_dice_teach_what_the_tutorial_says() -> bool:
	var r := Training.make()
	r.map_move(r.map_targets()[0])
	var c := r.combat
	_turn(c)
	t.check(c.enemy_max - c.enemy_hp == Balance.ATTACK_BASE, "the first move fires a cannon")
	t.check(not c.hazards.is_empty(), "then the monster builds a trap")
	_turn(c)
	t.check(r.charge == 1, "the second gives a Charge")
	c.roll()
	t.check(r.board.entry(c.options()[0]["target"])["type"] == "empty" and c.can_reroll(), "the third roll is worth a reroll")
	c.reroll()
	_play_free(c, 1)
	t.check(c.phase == "won", "which wins with the powder")
	r.finish_fight()
	var card := ""
	for o in c.offer:
		if WinPick.type_of(o) == "A":
			card = o
	t.check(card != "", "an Attack is on offer")
	var sets := WinPick.targets(r.board).filter(func(id): return not r.board.set_change(id, "A")["gained"].is_empty())
	t.check(not sets.is_empty(), "and it can complete a set")
	c.choose_win_card(card, sets[0])
	r.finish_fight()
	t.check(r.phase == "map" and r.fights_won == 1, "back on the map")
	r.map_move(r.map_targets()[0])
	c = r.combat
	_turn(c)
	t.check(r.charge == 1, "second fight: a Charge")
	c.roll()
	t.check(c.options().any(func(o): return o["cost"] > 0), "a nudge is in reach")
	_play_free(c, 0)
	t.check(c.banked == 1, "and a lap is done")
	return true

func test_nobody_falls_in_practice_and_it_ends() -> bool:
	var r := Training.make()
	r.hurt(500)
	t.check(r.hp == 1, "one HP is left")
	r.map.pos = r.map.boss_id() - 1
	r.map_move(r.map.boss_id())
	t.check(r.combat.is_boss and r.combat.enemy_name == "Brute" and r.combat.enemy_max == Enemies.max_hp("Brute", 0), "the last fight")
	r.combat.enemy_hp = 0
	r.combat.phase = "won"
	r.finish_fight()
	t.check(r.phase == "victory", "it ends in a win")
	return true

func test_only_newcomers_get_it() -> bool:
	var cf := ConfigFile.new()
	t.check(Settings.is_newcomer(cf, false, false), "nothing on disk: a newcomer")
	t.check(not Settings.is_newcomer(cf, false, true), "a run from before the tutorial: not one")
	t.check(not Settings.is_newcomer(cf, true, false), "settings from before the tutorial: not one")
	cf.set_value("game", "tutorial", true)
	t.check(Settings.is_newcomer(cf, true, true), "quit before the first fight was over: still one")
	cf.set_value("game", "tutorial", false)
	t.check(not Settings.is_newcomer(cf, true, false), "seen or skipped: not one")
	return true

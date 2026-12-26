extends RefCounted
var t

func _fight(set_dice: bool) -> RunState:
	var r := RunState.new(8)
	r.begin_tutorial(set_dice)
	r.map_move(r.map_targets()[0])
	return r

func _play_free(c: Combat, die: int) -> void:
	for o in c.options():
		if o["die"] == die and o["nudge"] == 0:
			c.play(o)
			return

## The set dice lead to a Charge, an empty corner, and with the reroll to an Attack.
func test_set_dice_teach_charge_reroll_and_a_big_shot() -> bool:
	for sd in 30:
		var r := RunState.new(sd)
		r.begin_tutorial(true)
		r.map_move(r.map_targets()[sd % 2])
		var c := r.combat
		c.roll()
		t.check(c.event_id == -1, "no event space in the way")
		_play_free(c, 0)
		t.check(r.charge == 1, "the first move gives a Charge (seed %d)" % sd)
		c.roll()
		t.check(r.board.entry(c.options()[0]["target"])["type"] == "empty", "the second roll leads to an empty corner")
		c.reroll()
		var foe := c.enemy_hp
		_play_free(c, 1)
		t.check(foe - c.enemy_hp == Balance.ATTACK_BASE + Balance.ATTACK_PER_CHARGE, "the reroll fires with the Charge")
		t.check(r.loaded_dice.is_empty() and c.event_id >= 0, "then the game goes on as usual")
	return true

## With a typed seed the tutorial only talks: the run is the same as without it.
func test_a_typed_seed_keeps_its_dice() -> bool:
	var a := _fight(false)
	var b := RunState.new(8)
	b.map_move(b.map_targets()[0])
	for k in 3:
		t.check(a.combat.roll() == b.combat.roll() and a.combat.event_id == b.combat.event_id, "same dice")
		_play_free(a.combat, 0)
		_play_free(b.combat, 0)
	return true

func test_it_is_saved_with_the_run() -> bool:
	SaveFile.on = true
	var r := _fight(true)
	r.combat.roll()
	r.lessons = ["path", "goal", "roll"]
	SaveFile.write(r)
	var back := SaveFile.read()
	SaveFile.clear()
	t.check(back.tutorial and back.lessons == r.lessons and back.loaded_dice == [2, 3], "lessons and dice come back")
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

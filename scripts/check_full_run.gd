extends SceneTree
## godot --headless --path . --script res://scripts/check_full_run.gd
##
## Sensible, not clever: avoid landing on hazards, prefer routes that pass few hazards, take the
## event space when HP is fine, use Charge for strong attacks, fill plots before anything else.

## Best score among the moves the current die allows.
func _best_score(c: Combat) -> float:
	var bs := -1e9
	for o in c.options():
		bs = maxf(bs, _score(c, o))
	return bs

## Reroll when it helps on average: after a reroll the bot can still use the first die.
func _should_reroll(c: Combat) -> bool:
	if not c.can_reroll():
		return false
	var have := _best_score(c)
	var keep: Array = c.dice
	var sum := 0.0
	for v in range(1, 7):
		c.dice = [v]
		sum += maxf(have, _best_score(c))
	c.dice = keep
	return sum / 6.0 > have

func _score(c: Combat, o: Dictionary) -> float:
	var r := c.run
	var b := r.board
	var p := c.preview(o["steps"])
	var li: int = p["landed"]
	var e: Dictionary = b.entry(li)
	var id: int = e["id"]
	var ch: int = r.charge - o["cost"]
	var hp_frac := float(r.hp) / r.max_hp
	var s := 0.0
	# damage this move would take: weigh it more when HP is low
	s -= p["total"] * (1.5 if hp_frac > 0.5 else 3.0)
	if p["total"] >= r.hp:
		s -= 1000.0
	var h = c.hazards.get(id)
	if h != null:
		if h["kind"] == "rot": s -= 2.0 * ch
		if h["kind"] == "ooze": s -= 2.0
	if id == c.event_id:
		s += 6.0 if hp_frac >= 0.5 else -2.0
	elif c.lock.has(id):
		s -= 3.0
	elif e["corner"]:
		match e["type"]:
			"start": s += 12.0 if hp_frac < 0.6 else 7.0
			"shrine": s += 10.0 if hp_frac < 0.7 else 2.0
			"forge": s += 6.0
			"empty": s -= 1.0
	else:
		match e["type"]:
			"A":
				var dmg: int = (Balance.ATTACK_UP_BASE if b.up_at(li) else Balance.ATTACK_BASE) \
					+ Balance.ATTACK_PER_CHARGE * ch
				s += dmg
				if dmg >= c.enemy_hp: s += 100.0
				if ch == 0 and dmg < c.enemy_hp: s -= 2.0
			"D":
				s += 3.0 + (2.0 if b.up_at(li) else 0.0) + (2.0 if c.hazards.size() >= 2 else 0.0)
			"C":
				s += (4.0 + (2.0 if b.up_at(li) else 0.0)) if r.charge < 2 else 1.0
			"R":
				s += Balance.ARCHER_LAND_DAMAGE
				if Balance.ARCHER_LAND_DAMAGE >= c.enemy_hp: s += 100.0
			"K":
				var kd: int = Balance.CANNON_PER_CHARGE * ch
				s += kd if ch > 0 else -3.0
				if kd >= c.enemy_hp: s += 100.0
			"H":
				s += 6.0 if hp_frac < 0.6 else 1.0
			"X":
				s += 0.5
	# passing Start banks a level
	if 0 in p["passed"]:
		s += 4.0
	s -= o["cost"] * 1.5
	if o["cost"] > 0 and not (not e["corner"] and e["type"] == "A") and not (e["corner"] and e["type"] == "start"):
		s -= 3.0
	return s

func _pick_reward(c: Combat) -> String:
	var order := ["fill_A", "fill_X", "fill_R", "fill_C", "fill_D", "fill_H", "fill_K", "upgrade", "corner_forge", "corner_shrine", "expand", "demolish"]
	for o in order:
		if o in c.offer: return o
	return c.offer[0]

func _pick_target(c: Combat, rw: String) -> int:
	var b := c.run.board
	var tg: Array = LevelUp.targets(rw, b, b.player_id)
	match rw:
		"fill_A":
			for id in tg:   # a plot right after a Charge: primed
				var i := b.index_of(id)
				if not b.entry(i - 1)["corner"] and b.entry(i - 1)["type"] == "C": return id
		"fill_X":
			for id in tg:   # a plot between two ordinary spaces: upgrades both
				var i := b.index_of(id)
				var a := b.entry(i - 1)
				var z := b.entry(i + 1)
				if not a["corner"] and a["type"] in Board.SPACE_TYPES and not z["corner"] and z["type"] in Board.SPACE_TYPES:
					return id
		"fill_C":
			for id in tg:   # a plot right before an Attack
				var i := b.index_of(id)
				if not b.entry(i + 1)["corner"] and b.entry(i + 1)["type"] == "A": return id
		"upgrade":
			for id in tg:
				if b.entries[b.index_of(id)]["type"] == "A": return id
		"demolish":
			for id in tg:
				if b.entries[b.index_of(id)]["type"] == "C" and b.counts()["C"] > 2: return id
	return tg[(tg.size() / 2) % tg.size()]

## Map bot: rest when hurt, otherwise fight, and the shorter step (more fights, more levels).
func _map_score(r: RunState, id: int) -> float:
	var t: String = r.map.nodes[id]["type"]
	var hurt := float(r.hp) / r.max_hp < 0.6
	var steps := r.map.row_of(id) - r.map.row_of(r.map.pos)
	match t:
		"rest": return 20.0 - steps if hurt else 5.0 - steps
		"fight": return 5.0 - steps if hurt else 20.0 - steps
	return 0.0   # the boss

func _map_pick(r: RunState) -> int:
	var best := -1
	var bs := -1e9
	for id in r.map_targets():
		var sc := _map_score(r, id)
		if sc > bs:
			bs = sc
			best = id
	return best

func _init() -> void:
	var n := 200
	var wins := 0
	var fights := 0
	var turns_total := 0
	var levels_total := 0
	var dmg_pass := 0
	var dmg_land := 0
	var cards := 0
	var hz_end := 0
	var plots_total := 0
	var spaces_total := 0
	var deaths := {}
	var deaths_enemy := {}
	var timeouts := 0
	var rerolls := 0
	var map_moves := 0
	var map_rests := 0
	var reached_boss := 0
	var per_enemy := {}   # name -> [fights, turns]
	for seed_i in range(1, n + 1):
		var r := RunState.new(seed_i)
		var guard := 0
		while r.phase != "victory" and r.phase != "defeat" and guard < 20000:
			guard += 1
			match r.phase:
				"map":
					r.map_roll()
					map_moves += 1
					if _map_score(r, _map_pick(r)) < 17:   # no fight (or rest when hurt) within 3 steps
						r.map_reroll()
					r.map_move(_map_pick(r))
				"rest":
					r.continue_after_rest()
				"fight":
					var c := r.combat
					if c.phase == "roll":
						c.roll()
					elif c.phase == "pick":
						if _should_reroll(c):
							c.reroll()
							rerolls += 1
						var best: Dictionary = {}
						var bs := -1e9
						for o in c.options():
							var sc := _score(c, o)
							if sc > bs:
								bs = sc
								best = o
						c.play(best)
					elif c.phase == "forge":
						var tg: Array = LevelUp.targets("upgrade", r.board)
						var pick: int = tg[0]
						for id in tg:
							if r.board.entries[r.board.index_of(id)]["type"] == "A":
								pick = id
								break
						c.choose_forge(pick)
					elif c.phase == "reward":
						var rw := _pick_reward(c)
						c.choose_reward(rw, _pick_target(c, rw))
					else:
						if c.phase == "won" and c.banked > 0 and not c.is_boss:
							r.finish_fight()   # opens the rewards
							continue
						fights += 1
						turns_total += c.turns
						levels_total += c.levels_gained
						dmg_pass += c.dmg_pass
						dmg_land += c.dmg_land
						cards += c.cards_drawn
						hz_end += c.hazards_at_end
						var pe: Array = per_enemy.get(c.enemy_name, [0, 0])
						pe[0] += 1
						pe[1] += c.turns
						per_enemy[c.enemy_name] = pe
						r.finish_fight()
						continue
					if c.turns > Balance.BOT_TURN_CAP and c.phase != "won" and c.phase != "lost":
						timeouts += 1
						r.hp = 0
						c._check_over()
		for id in r.map.path:
			if r.map.nodes[id]["type"] == "rest": map_rests += 1
		if r.map.path[-1] == r.map.boss_id(): reached_boss += 1
		if r.phase == "victory":
			wins += 1
		elif r.phase == "defeat":
			var key := "%s (fight %d)" % [r.death_enemy, r.death_fight]
			deaths[key] = deaths.get(key, 0) + 1
			deaths_enemy[r.death_enemy] = deaths_enemy.get(r.death_enemy, 0) + 1
		var cnt := r.board.counts()
		plots_total += cnt["P"]
		spaces_total += cnt["A"] + cnt["D"] + cnt["C"]
	var f: float = max(fights, 1)
	var dead := n - wins
	print("runs: %d  seeds 1..%d" % [n, n])
	print("win rate: %.1f%%" % (100.0 * wins / n))
	print("avg turns per fight: %.2f" % (turns_total / f))
	print("avg level-ups per fight: %.2f" % (levels_total / f))
	print("avg damage taken per fight: %.2f (passing %.2f, landing %.2f)" % [(dmg_pass + dmg_land) / f, dmg_pass / f, dmg_land / f])
	print("event cards drawn per fight: %.2f" % (cards / f))
	print("avg hazards on the board at fight end: %.2f" % (hz_end / f))
	print("avg final board: %.1f plots + %.1f other spaces" % [float(plots_total) / n, float(spaces_total) / n])
	print("timeouts (turn cap): %d" % timeouts)
	print("rerolls per fight: %.2f" % (rerolls / f))
	print("map per run: %.2f moves, %.2f rests; reached the boss %d of %d" % [float(map_moves) / n, float(map_rests) / n, reached_boss, n])
	print("deaths: %d, by enemy: %s" % [dead, str(deaths_enemy)])
	print("boss share of deaths: %.0f%%" % (100.0 * deaths_enemy.get("Warden", 0) / max(dead, 1)))
	print("deaths by enemy/fight: ", deaths)
	var pe_s := ""
	for k in per_enemy:
		pe_s += "%s %.1f  " % [k, float(per_enemy[k][1]) / per_enemy[k][0]]
	print("turns per fight by enemy: ", pe_s)
	quit(0)

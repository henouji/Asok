extends SceneTree
## godot --headless --path . --script res://scripts/check_full_run.gd

# Greedy bot: defend before big hits, save Charge for strong attacks, nudge onto Start.

func _kind(c: Combat, idx: int) -> String:
	var e: Dictionary = c.run.board.entry(idx)
	if c.lock.has(e["id"]): return "dead"
	if c.rot.has(e["id"]): return "rot"
	if e["corner"]: return "start" if e["type"] == "start" else "corner"
	return e["type"]

func _score(c: Combat, o: Dictionary) -> float:
	var r := c.run
	var k := _kind(c, o["target"])
	var e: Dictionary = r.board.entry(o["target"])
	var s := 0.0
	var ch: int = r.charge - o["cost"]
	var mv: Array = c.intent()
	var big: bool = mv[0] == "attack" and mv[1] >= 8
	var from := r.board.player_index()
	var passes_start: bool = o["target"] < from or o["target"] == 0
	match k:
		"A":
			var dmg: int = (8 if e["up"] else 5) + 5 * ch
			s = dmg * 1.0
			if dmg >= c.enemy_hp + c.enemy_block: s += 100
			if ch == 0 and not c.enemy_hp <= dmg: s -= 2
		"D":
			s = 6.0 if not e["up"] else 10.0
			if mv[0] == "attack": s += mv[1] * 0.8 if big else 3
		"C":
			s = 4.0 + (2 if e["up"] else 0) - (3 if r.charge >= 2 else 0)
		"start": s = 12.0 if r.hp < r.max_hp * 0.6 else 7.0
		"rot": s = -5.0
		"dead": s = -3.0
		"corner": s = 0.0
	if passes_start and k != "start": s += 4.0
	s -= o["cost"] * 1.5
	if o["cost"] > 0 and k != "start" and k != "A": s -= 3.0
	return s

func _pick_target(c: Combat, rw: String) -> int:
	var tg: Array = LevelUp.targets(rw, c.run.board, c.run.board.player_id)
	var b := c.run.board
	match rw:
		"remove":
			# prefer removing a Charge/Defend space when many, else first
			for id in tg:
				var e: Dictionary = b.entries[b.index_of(id)]
				if e["type"] == "C" and b.counts()["C"] > 2 and not c.rot.has(id): return id
			return tg[0]
		"corner_forge", "corner_shrine":
			return tg[0]
		"upgrade":
			for id in tg:
				if b.entries[b.index_of(id)]["type"] == "A": return id
			return tg[0]
		_:
			# add after the entry just before the player so it lands soon
			return tg[(tg.size() / 2) % tg.size()]

func _pick_reward(c: Combat) -> String:
	var order := ["corner_forge", "upgrade", "corner_shrine", "add_A", "add_D", "remove", "add_C"]
	for o in order:
		if o in c.offer: return o
	return c.offer[0]

func _init() -> void:
	var n := 200
	var wins := 0
	var fights := 0
	var turns_total := 0
	var levels_total := 0
	var board_total := 0
	var empties := 0
	var landings_total := 0
	var deaths := {}
	var timeouts := 0
	for seed_i in range(1, n + 1):
		var r := RunState.new(seed_i)
		var guard := 0
		while r.phase != "victory" and r.phase != "defeat" and guard < 20000:
			guard += 1
			match r.phase:
				"map":
					r.map_roll()
					r.map_move(r.map_dice[0] if r.map.target(r.map_dice[0]) != 0 else r.map_dice[1])
				"rest":
					r.continue_after_rest()
				"fight":
					var c := r.combat
					if c.phase == "roll":
						c.roll()
					elif c.phase == "pick":
						var best: Dictionary = {}
						var bs := -1e9
						for o in c.options():
							var sc := _score(c, o)
							if sc > bs:
								bs = sc
								best = o
						landings_total += 1
						c.play(best)
					elif c.phase == "levelup":
						var rw := _pick_reward(c)
						c.choose_reward(rw, _pick_target(c, rw))
					elif c.phase == "forge":
						c.choose_forge(LevelUp.targets("upgrade", r.board)[0])
					else:
						fights += 1
						turns_total += c.turns
						levels_total += c.levels_gained
						r.finish_fight()
						continue
					if c.turns > Balance.BOT_TURN_CAP:
						timeouts += 1
						c.phase = "lost"
		if r.phase == "victory":
			wins += 1
		elif r.phase == "defeat":
			var key := "%s (fight %d)" % [r.death_enemy, r.death_fight]
			deaths[key] = deaths.get(key, 0) + 1
		board_total += r.board.space_count()
		empties += r.empty_corner_landings
	var f: float = max(fights, 1)
	print("runs: %d  seeds 1..%d" % [n, n])
	print("win rate: %.1f%%" % (100.0 * wins / n))
	print("avg turns per fight: %.2f" % (turns_total / f))
	print("avg levels gained per fight: %.2f" % (levels_total / f))
	print("avg final board size (ordinary spaces): %.1f" % (float(board_total) / n))
	print("empty-corner landings: %d total, %.1f%% of landings, %.2f per run" % [empties, 100.0 * empties / max(landings_total, 1), float(empties) / n])
	print("timeouts (turn cap): %d" % timeouts)
	print("deaths by enemy/fight: ", deaths)
	quit(0)

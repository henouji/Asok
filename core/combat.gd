class_name Combat
extends RefCounted
## One fight, step by step. Phases: "roll" -> "pick" -> (resolving) -> "levelup"? -> "roll" ...
## ends in "won" or "lost".

var run: RunState
var enemy_name: String
var enemy_hp: int
var enemy_max: int
var enemy_block: int = 0
var move_index: int = 0
var dice: Array = []
var nudged: bool = false
var phase: String = "roll"
var rot: Dictionary = {}    # id -> true
var lock: Dictionary = {}   # id -> landings left
var turns: int = 0
var log: String = "Roll the dice."
var offer: Array = []       # level-up rewards on offer
var queue: Array = []
var levels_gained: int = 0
var is_boss: bool = false

func _init(r: RunState, name: String, cleared: int) -> void:
	run = r
	enemy_name = name
	is_boss = name == Enemies.BOSS
	enemy_max = Enemies.max_hp(name, cleared)
	enemy_hp = enemy_max

func intent() -> Array:
	return Enemies.move(enemy_name, move_index)

func roll() -> Array:
	assert(phase == "roll")
	dice = [run.rng.randi_range(1, 6), run.rng.randi_range(1, 6)]
	nudged = false
	phase = "pick"
	return dice

## All legal moves for the current dice: {die, nudge, steps, target, cost}.
func options() -> Array:
	var out: Array = []
	if phase != "pick":
		return out
	var from := run.board.player_index()
	for di in dice.size():
		for nudge in [0, -1, 1]:
			var cost: int = 0 if nudge == 0 else Balance.NUDGE_COST
			if nudge != 0 and (nudged or run.charge < cost):
				continue
			var steps: int = dice[di] + nudge
			if steps < 1:
				continue
			out.append({"die": di, "nudge": nudge, "steps": steps, "cost": cost,
				"target": (from + steps) % run.board.size()})
	return out

## Cheapest option reaching ring index `target`, or {}.
func route_to(target: int) -> Dictionary:
	var best := {}
	for o in options():
		if o["target"] == target and (best.is_empty() or o["cost"] < best["cost"]):
			best = o
	return best

func play(o: Dictionary) -> void:
	assert(phase == "pick")
	run.charge -= o["cost"]
	if o["cost"] > 0:
		nudged = true
	dice = []
	var from := run.board.player_index()
	var f := run.board.forward(from, o["steps"])
	queue = []
	for ci in f["passed"]:
		queue.append(["pass", run.board.id_at(ci)])
	queue.append(["land", run.board.id_at(f["landed"])])
	queue.append(["enemy"])
	run.board.player_id = run.board.id_at(f["landed"])
	phase = "resolving"
	log = ""
	_advance()

func _advance() -> void:
	while not queue.is_empty():
		var step: Array = queue.pop_front()
		match step[0]:
			"pass":
				var i := run.board.index_of(step[1])
				if _effect(run.board.corner_data(i)["pass"], false):
					return
			"land":
				if _land(step[1]):
					return
				if enemy_hp <= 0:
					queue.clear()
					_win()
					return
			"enemy":
				_enemy_act()
				return_if_over()
	if phase == "resolving":
		phase = "roll"

func return_if_over() -> void:
	if phase == "lost":
		queue.clear()

## Returns true if the effect needs the player to choose something (advance pauses).
func _effect(eff: String, landed: bool) -> bool:
	match eff:
		"level_up":
			_begin_levelup(landed)
			return true
		"level_up_heal":
			_begin_levelup(landed)
			return true
		"heal_2":
			run.heal(2)
			_say("Shrine: heal 2.")
		"heal_25pct":
			run.heal(run.max_hp * 25 / 100)
			_say("Shrine: healed.")
		"charge_1":
			run.add_charge(1)
			_say("Forge: +1 Charge.")
		"upgrade_pick":
			var t := LevelUp.targets("upgrade", run.board)
			if not t.is_empty():
				phase = "forge"
				offer = ["upgrade"]
				_say("Forge: pick a space to upgrade.")
				return true
	return false

func _begin_levelup(landed_on_start: bool) -> void:
	run.level += 1
	levels_gained += 1
	run.max_hp += Balance.LEVEL_MAX_HP
	run.heal(Balance.LEVEL_HEAL)
	var msg := "Level up! Level %d." % run.level
	if landed_on_start:
		var h := run.max_hp * Balance.START_LAND_HEAL_PCT / 100
		run.heal(h)
		msg += " Start heal %d." % h
	_say(msg)
	offer = LevelUp.offer(run.board, run.rng, run.board.player_id)
	phase = "levelup"

## Pick a reward and a target entry id. Returns false if illegal (nothing changes).
func choose_reward(reward: String, target_id: int) -> bool:
	if phase != "levelup" or not (reward in offer):
		return false
	if not LevelUp.apply(reward, run.board, target_id, run.board.player_id):
		return false
	offer = []
	phase = "resolving"
	_say("%s done." % LevelUp.label(reward))
	_advance()
	return true

func choose_forge(target_id: int) -> bool:
	if phase != "forge" or not run.board.upgrade(target_id):
		return false
	offer = []
	phase = "resolving"
	_advance()
	return true

## Returns true if landing pauses for a choice.
func _land(id: int) -> bool:
	var i := run.board.index_of(id)
	var e: Dictionary = run.board.entries[i]
	var pause := false
	if lock.has(id):
		_say("Locked space: nothing happens.")
	elif rot.has(id):
		var lost := run.hurt(Balance.ROT_DAMAGE)
		_say("Rot: %d damage (%d blocked)." % [lost[0], lost[1]])
	elif e["corner"]:
		var d: Dictionary = Board.CORNERS[e["type"]]
		if d["land"] == "":
			run.empty_corner_landings += 1
			_say("Empty corner: nothing.")
		else:
			pause = _effect(d["land"], true)
	else:
		match e["type"]:
			"A":
				var base: int = Balance.ATTACK_UP_BASE if e["up"] else Balance.ATTACK_BASE
				var ch := run.charge
				var dmg: int = base + Balance.ATTACK_PER_CHARGE * ch
				run.charge = 0
				var dealt := _hit_enemy(dmg)
				_say("Attack: %d damage (%d Charge)%s." % [dmg, ch,
					"" if dealt == dmg else ", %d blocked" % (dmg - dealt)])
			"D":
				var b: int = Balance.DEFEND_UP_BLOCK if e["up"] else Balance.DEFEND_BLOCK
				run.block += b
				_say("Defend: +%d Block." % b)
			"C":
				var g: int = Balance.CHARGE_UP_GAIN if e["up"] else Balance.CHARGE_GAIN
				run.add_charge(g)
				_say("Charge: +%d (now %d)." % [g, run.charge])
	# locks tick once per landing
	for k in lock.keys():
		lock[k] -= 1
		if lock[k] <= 0:
			lock.erase(k)
	return pause

func _hit_enemy(dmg: int) -> int:
	var soaked := mini(enemy_block, dmg)
	enemy_block -= soaked
	enemy_hp -= dmg - soaked
	return dmg - soaked

func _enemy_act() -> void:
	turns += 1
	run.turns += 1
	enemy_block = 0
	var mv := intent()
	move_index += 1
	var t := enemy_name + ": "
	match mv[0]:
		"attack":
			var lost := run.hurt(mv[1])
			t += "attacks for %d, %d blocked." % [mv[1], lost[1]]
		"windup":
			t += "winds up."
		"block":
			enemy_block = mv[1]
			t += "blocks %d." % mv[1]
		"rot":
			t += _do_rot()
		"shove":
			var ni := run.board.back_target(run.board.player_index(), Balance.SHOVE_STEPS)
			run.board.player_id = run.board.id_at(ni)
			t += "shoves you back."
		"lock":
			t += _do_lock()
		"block_rot":
			enemy_block = mv[1]
			t += "blocks %d. " % mv[1] + _do_rot()
	_say(t)
	run.block = 0
	if run.hp <= 0:
		phase = "lost"
		queue.clear()
	elif phase == "resolving":
		phase = "roll"

func _free_spaces() -> Array:
	var out: Array = []
	for e in run.board.entries:
		if not e["corner"] and e["id"] != run.board.player_id and not rot.has(e["id"]) \
				and not lock.has(e["id"]):
			out.append(e["id"])
	return out

func _do_rot() -> String:
	var f := _free_spaces()
	if f.is_empty():
		return "Rot fizzles."
	rot[f[run.rng.randi_range(0, f.size() - 1)]] = true
	return "a space rots."

func _do_lock() -> String:
	var f := _free_spaces()
	if f.is_empty():
		return "Lock fizzles."
	lock[f[run.rng.randi_range(0, f.size() - 1)]] = Balance.LOCK_LANDINGS
	return "a space is locked."

func _win() -> void:
	phase = "won"
	_say("%s is defeated!" % enemy_name)

func _say(s: String) -> void:
	log = (log + " " + s).strip_edges()

class_name Combat
extends RefCounted
## One fight, step by step. Phases: "roll" -> "pick" (reroll once for a token, then use either die) -> ("forge")? -> "roll" ...
## ends in "won" or "lost". After a normal win RunState switches to "win_pick" (take
## a new space or skip), then with banked levels to "reward" until every one has been picked. Each
## goes back to "won" when done.
##
## Enemies never attack: each move builds a hazard on a plot (or shoves, locks, curses ...). The plot the
## next build goes on is chosen when the intent is shown (target_id).
##
## The rules are instant: the state is final the moment an action returns. Each action also
## appends what happened, in order, to `events` (small Dictionaries, key "t" = type), so the
## screens can play it back step by step. The screens empty the list as they play it.
## Events never change the state and never use the RNG.
## A win or death partway through a move leaves the player on the space the move started from
## (the rules since 002); the "win"/"death" event says so in "pos".

var run: RunState
var enemy_name: String
var enemy_hp: int
var enemy_max: int
var move_index: int = 0
var dice: Array = []
var nudged: bool = false
var no_nudge: bool = false      # Ooze: no nudge this turn
var ooze_next: bool = false     # landed on Ooze: no nudge next turn
var rerolled: bool = false      # the reroll is used (one per roll); dice = [first, reroll]
var double_next: bool = false   # Double Step drawn: next turn moves twice
var double_now: bool = false    # this turn is a Double Step
var banner_ready: bool = false  # landed on a Banner: the next space that does something does it twice
var burn: int = 0               # enemy moves left that start with fire damage (Oil Cauldron)
var roosts_used: Dictionary = {} # ids of the Dragon Roosts whose dragon has flown this fight
var frozen: int = 0             # turns the enemy still loses (Frost Tower)
var moved: int = 0              # spaces of the current move, up to where it stopped (Ballista)
var legs_left: int = 0          # Double Step: moves still to come after this one
var phase: String = "roll"
var hazards: Dictionary = {}    # id -> {kind, pass, land, level}; on plots, but Ooze spreads to spaces
var kegs: Dictionary = {}       # the witch's: id of the space -> damage it would do now
var threw: bool = false         # she has thrown one this turn
var depth: int = 0              # rows of the map behind you: the traps get stronger with it
var wind: int = 0               # the Frost Wolf: your next move goes this much further
var brace: int = 0              # damage that still cancels a wound-up Brute's next move (0 = nothing to cancel)
var staggered: bool = false     # ... and it was dealt
var lock: Dictionary = {}       # id -> landings left
var target_id: int = -1         # plot the shown intent builds on (-1 = none)
var event_id: int = -1          # entry the event space sits on (-1 = none)
var turns: int = 0
var log: String = "Roll the die."
var offer: Array = []           # cards on offer (phases "win_pick" and "reward")
var win_picked: bool = false    # the new space for this win has been offered
var banked: int = 0             # level-ups waiting for their reward
var levels_gained: int = 0
var is_boss: bool = false
var is_elite: bool = false
var tower_due: bool = false     # the tower for beating an Elite is still to be picked
var cards_this_turn: Array = [] # card ids drawn during the current turn (for the panel)
var events: Array = []          # what happened, in order (see the class comment)
# stats for the bot
var dmg_pass: int = 0
var dmg_land: int = 0
var cards_drawn: int = 0
var set_landings: int = 0
var hazards_at_end: int = 0

var _card_depth: int = 0

func _init(r: RunState, name: String, depth_in: int, elite: bool = false) -> void:
	run = r
	depth = depth_in
	enemy_name = name
	is_boss = name in Enemies.BOSSES.values()
	is_elite = elite
	tower_due = elite
	enemy_max = Enemies.max_hp(name, depth, elite)
	enemy_hp = enemy_max
	if run.hero == "witch":
		run.charge = Balance.WITCH_START_CHARGE
	if elite:
		for k in Balance.ELITE_TRAPS:
			var id := _choose_plot()
			if id >= 0 and not hazards.has(id):
				hazards[id] = Enemies.new_hazard("spikes", depth)
	_jump_event()
	_pick_target()
	events = []   # the screen builds the fight from the state

func intent() -> Array:
	var mv := Enemies.move(enemy_name, move_index)
	if staggered:
		return ["staggered"]
	if mv[0] == "jam" and _jam_targets().is_empty():
		return ["build", "spikes"]   # no working Amplifier to jam: build instead
	if mv[0] == "spread" and _spread_targets().is_empty():
		return ["build", "ooze"]
	if mv[0] == "web" and _web_targets().is_empty():
		return ["build", "spikes"]
	if mv[0] == "crack" and _crack_targets().is_empty():   # all the ice is cracked
		return ["build", "spikes"]
	return mv

## Where a slide ends, if nothing is built there yet. Never a corner.
func _web_targets() -> Array:
	var b := run.board
	var r: Array = []
	for i in b.size():
		var e: Dictionary = b.entries[i]
		if b.is_icy(i - 1) and not b.is_icy(i) and not e["corner"] and e["id"] != b.player_id and not hazards.has(e["id"]):
			r.append(e["id"])
	return r

func _crack_targets() -> Array:
	return run.board.ice.keys().filter(func(id): return not hazards.has(id) and id != run.board.player_id)

## Ordinary entries a little way ahead, where nobody slides past, with nothing built there.
func _snow_targets(from: int, to: int) -> Array:
	var b := run.board
	var r: Array = []
	for k in range(from, mini(to, b.size() - 1) + 1):
		var i := b.player_index() + k
		if not b.entry(i)["corner"] and not b.is_icy(i) and not hazards.has(b.id_at(i)):
			r.append(b.id_at(i))
	return r

## Ordinary entries next to an Ooze that it can spread to.
func _spread_targets() -> Array:
	var b := run.board
	var r: Array = []
	for i in b.size():
		var id := b.id_at(i)
		if b.entries[i]["corner"] or id == b.player_id or hazards.has(id):
			continue
		for d in [-1, 1]:
			if hazards.get(b.id_at(i + d), {}).get("kind", "") == "ooze" and not id in r:
				r.append(id)
	return r

func _jam_targets() -> Array:
	var r: Array = []
	for id in run.board.amplifier_ids():
		if not run.board.jam.has(id):
			r.append(id)
	return r

## The whole rule of the next enemy move in words, for pointing at its bubble: e.g. "Builds Spikes: pass 4 damage, ...".
func intent_text() -> String:
	var mv := intent()
	match mv[0]:
		"build":
			if target_id < 0:
				return "%s, but there is no plot to build on" % Balance.HAZARDS[mv[1]]["name"]
			if hazards.has(target_id):
				return "Strengthens " + Enemies.hazard_words(_stronger(target_id))
			return "Builds " + Enemies.hazard_words(Enemies.new_hazard(mv[1], depth)) \
				+ (". %d damage now cancels it" % brace if brace > 0 else "")
		"windup": return "Wind-up. Then %d damage cancels its next move" % _stagger_damage()
		"staggered": return "Staggered: does nothing"
		"spread": return "Spreads to a space beside it. " + Enemies.hazard_words(Enemies.new_hazard("ooze", depth))
		"curse": return "Curses the space you end on: it does nothing for %d landings" % Balance.CURSE_LANDINGS
		"web": return "Spins a web where a slide ends. " + Enemies.hazard_words(Enemies.new_hazard("web", depth))
		"breath": return "Breathes frost: this whole side is ice for %d turns" % Balance.BREATH_TURNS
		"howl": return "Howls up a wind: your next move goes %d further" % Balance.WIND_STEPS
		"snow": return "Builds " + Enemies.hazard_words(Enemies.new_hazard("snow_wall", depth))
		"crack": return "Cracks an icy spot. " + Enemies.hazard_words(Enemies.new_hazard("crack", depth))
		"rest": return "Catches its breath: does nothing"
		"shove": return "Shoves you back %d, and sets off a trap there" % Balance.SHOVE_STEPS
		"lock": return "Locks a space: it does nothing for %d landings" % Balance.LOCK_LANDINGS
		"jam": return "Jams an Amplifier for %d turns" % Balance.JAM_TURNS
	return "?"

## The trap on `id` as it will be once the enemy has strengthened it.
func _stronger(id: int) -> Dictionary:
	var h: Dictionary = hazards[id].duplicate()
	h["pass"] += Balance.STRENGTHEN_PASS
	h["land"] += Balance.STRENGTHEN_LAND
	return h

## The intent in glyphs (see scenes/glyph.gd), for the bubble over the enemy: what it does and the worst
## of it. A second line has the damage that cancels it. The whole rule is in intent_text.
func intent_glyphs() -> String:
	var mv := intent()
	match mv[0]:
		"build":
			if target_id < 0:
				return "{%s}{no}" % mv[1]
			if hazards.has(target_id):
				var h := _stronger(target_id)
				return "{%s} %s" % [h["kind"], Enemies.hazard_threat(h)]
			return "{%s} %s" % [mv[1], Enemies.hazard_threat(Enemies.new_hazard(mv[1], depth))] \
				+ ("\n%d{hit}{no}" % brace if brace > 0 else "")
		"staggered": return "{no}"
		"spread": return "{ooze}{go}"
		"curse": return "{lock}{land}"
		"windup": return "{dots}"
		"web": return "{web} " + Enemies.hazard_threat(Enemies.new_hazard("web", depth))
		"breath": return "{slick}%d{turn}" % Balance.BREATH_TURNS
		"howl": return "{wind}+%d" % Balance.WIND_STEPS
		"snow": return "{snow_wall} {stop}"
		"crack": return "{crack} " + Enemies.hazard_threat(Enemies.new_hazard("crack", depth))
		"rest": return "{dots}"
		"shove": return "{shove}%d" % Balance.SHOVE_STEPS
		"lock": return "{lock}%d" % Balance.LOCK_LANDINGS
		"jam": return "{nobolt}%d" % Balance.JAM_TURNS
	return "?"

func _throw() -> int:
	var n := run.rng.randi_range(1, 6)
	return n if run.loaded_dice.is_empty() else run.loaded_dice.pop_front()

func roll() -> Array:
	assert(phase == "roll")
	dice = [_throw()]
	rerolled = false
	nudged = false
	no_nudge = ooze_next
	ooze_next = false
	double_now = double_next
	double_next = false
	legs_left = 1 if double_now else 0
	cards_this_turn = []
	phase = "pick"
	_ev({"t": "roll", "dice": dice.duplicate()})
	return dice

func can_reroll() -> bool:
	return phase == "pick" and not rerolled and dice.size() == 1 and run.tokens > 0

## Roll a second die for a reroll token, once per roll. Then either die can be used.
func reroll() -> Array:
	assert(can_reroll())
	dice = [dice[0], _throw()]
	rerolled = true
	run.tokens -= 1
	_ev({"t": "tokens", "n": -1, "total": run.tokens})
	_ev({"t": "roll", "dice": dice.duplicate(), "reroll": true})
	return dice

func can_nudge() -> bool:
	return not nudged and not no_nudge and run.charge >= Balance.NUDGE_COST

## All legal moves for the current dice: {die, nudge, steps, target, cost}.
func options() -> Array:
	var out: Array = []
	if phase != "pick":
		return out
	var from := run.board.player_index()
	for di in dice.size():
		for nudge in [0, -1, 1]:
			var cost: int = 0 if nudge == 0 else Balance.NUDGE_COST
			if nudge != 0 and not can_nudge():
				continue
			var steps: int = dice[di] + nudge + wind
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

# ---- the witch's kegs ----

## The Charge an Attack fires when `ch` is held: all of it, but the witch keeps hers for throwing.
func attack_charge(ch: int) -> int:
	return 0 if run.hero == "witch" else ch

## Spaces and plots a keg can go on: all but the one she stands on and those that hold one. No corners.
func keg_targets() -> Array:
	var out: Array = []
	for e in run.board.entries:
		if not e["corner"] and e["id"] != run.board.player_id and not kegs.has(e["id"]):
			out.append(e["id"])
	return out

func can_throw() -> bool:
	return run.hero == "witch" and phase in ["roll", "pick"] and not threw \
		and run.charge >= Balance.KEG_COST and not keg_targets().is_empty()

## Once a turn, before the move. Returns false if illegal (nothing changes).
func throw_keg(id: int) -> bool:
	if not can_throw() or not id in keg_targets():
		return false
	threw = true
	run.charge -= Balance.KEG_COST
	kegs[id] = Balance.KEG_DAMAGE
	log = "You throw a keg."
	_ev({"t": "charge", "n": -Balance.KEG_COST, "total": run.charge, "why": "throw"})
	_ev({"t": "keg", "at": run.board.index_of(id), "id": id, "dmg": kegs[id]})
	return true

## A keg on index i blows up: it hits the monster and takes a trap there along before the trap does anything.
func _blow(i: int) -> void:
	var id := run.board.id_at(i)
	if not kegs.has(id):
		return
	var dmg: int = kegs[id]
	kegs.erase(id)
	var trap: String = hazards.get(id, {}).get("kind", "")
	hazards.erase(id)
	_ev({"t": "boom", "at": i, "id": id, "trap": trap})
	_hit(dmg, "keg", {"at": i, "id": id})
	_say("Keg: %d damage%s." % [dmg, "" if trap == "" else ", and the %s is gone" % Balance.HAZARDS[trap]["name"]])

## The trap that index i holds for a move: none if a keg there clears it first.
func _trap_at(i: int) -> Variant:
	var id := run.board.id_at(i)
	return null if kegs.has(id) else hazards.get(id)

func _stagger_damage() -> int:
	return Balance.STAGGER_DAMAGE + depth * Balance.STAGGER_PER_ROW

## The path of a forward move, stopping at a Wall and sliding off ice: an icy spot counts as passed, and the
## landing is the next space that has none. {passed:[idx], landed:idx, wall:bool, slid:spaces slid, thrown:[ids]}
## thrown: traps that Catapults on the way clear before you get to them.
func path_of(from: int, steps: int) -> Dictionary:
	var b := run.board
	var n := b.size()
	var passed: Array = []
	var thrown: Array = []
	for k in range(1, steps):
		var i := (from + k) % n
		var h = _trap_at(i)
		if h != null and Enemies.stops(h["kind"]) and not b.id_at(i) in thrown:
			return {"passed": passed, "landed": i, "wall": true, "slid": 0, "thrown": thrown}
		passed.append(i)
		if b.entry(i)["type"] == "catapult":
			thrown.append_array(catapult_traps(i, false))
	var to := (from + steps) % n
	var slid := 0
	while b.is_icy(to):
		var h = _trap_at(to)
		if h != null and Enemies.stops(h["kind"]) and not b.id_at(to) in thrown:   # it stops a slide too
			break
		passed.append(to)
		to = (to + 1) % n
		slid += 1
	return {"passed": passed, "landed": to, "wall": false, "slid": slid, "thrown": thrown}

## Ids of the traps a Catapult on index i throws: the first one on the side ahead, or when landed on
## all of them on both sides next to it.
func catapult_traps(i: int, landed: bool) -> Array:
	var b := run.board
	var spots := (b.side_indices(i - 1) if landed else []) + b.side_indices(i + 1)
	var ids: Array = spots.map(func(k): return b.id_at(k)).filter(func(id): return hazards.has(id))
	return ids if landed else ids.slice(0, 1)

## A Storm Spire's damage with this many traps on the ring.
static func storm_damage(traps: int, landed: bool) -> int:
	return traps * (Balance.STORM_LAND_DAMAGE if landed else Balance.STORM_PASS_DAMAGE)

## HP the player would lose on this move (through Block): {pass, land, total, blocked, landed, wall}.
## Does not change anything. Event cards are not predicted.
func preview(steps: int) -> Dictionary:
	var b := run.board
	var p := path_of(b.player_index(), steps)
	var block := run.block
	var lost_pass := 0
	var blocked := 0
	for k in p["passed"].size():
		var i: int = p["passed"][k]
		var e: Dictionary = b.entry(i)
		if e["corner"] and b.corner_data(i)["pass"] == "banner_block":
			block += Balance.BANNER_PASS_BLOCK
		elif b.up_at(i) and e["type"] == "D":
			block += Balance.DEFEND_UP_PASS_BLOCK
		var h = null if e["id"] in p["thrown"] else _trap_at(i)
		var toll := _toll(h, _slides_over(k, p))
		if toll > 0:
			var s := mini(block, toll)
			block -= s
			blocked += s
			lost_pass += toll - s
	var lost_land := 0
	var hl = null if b.id_at(p["landed"]) in p["thrown"] else _trap_at(p["landed"])
	if hl != null and hl["land"] > 0:
		lost_land = hl["land"] - mini(block, hl["land"])
		blocked += hl["land"] - lost_land
	return {"pass": lost_pass, "land": lost_land, "total": lost_pass + lost_land, "blocked": blocked,
		"landed": p["landed"], "wall": p["wall"], "passed": p["passed"]}

## What a move would leave you with once the enemy has moved too: {hp, max_hp, soaked (Block used up by
## hits), block, charge, tokens, card, dealt (damage to the enemy), shove (HP lost to a trap you are
## shoved onto)}. It follows the same steps as _move (passes, then the landing); it changes nothing.
## Event cards are not predicted (card = true when the move lands on the event space).
func forecast(o: Dictionary) -> Dictionary:
	var b := run.board
	var p := path_of(b.player_index(), o["steps"])
	var hp := run.hp
	var mx := run.max_hp
	var block := run.block
	var soaked := 0
	var dealt := 0
	var ch := run.charge - int(o["cost"])
	var cap := maxi(run.charge, b.charge_cap())
	var tk := run.tokens
	var bites := b.has_set("D")
	var gone := {}   # traps cleared on the way
	for k in p["passed"].size():
		var i: int = p["passed"][k]
		var e: Dictionary = b.entry(i)
		dealt += kegs.get(e["id"], 0)
		if kegs.has(e["id"]) and hazards.has(e["id"]):
			gone[e["id"]] = true
		if e["corner"]:
			match b.corner_data(i)["pass"]:
				"level_up", "level_up_heal":
					mx += Balance.LEVEL_MAX_HP
					hp = mini(mx, hp + Balance.LEVEL_HEAL)
					tk = mini(Balance.TOKEN_CAP, tk + Balance.START_PASS_TOKENS)
				"shrine_pass": hp = mini(mx, hp + Balance.SHRINE_PASS_HEAL)
				"forge_pass": ch = mini(cap, ch + Balance.FORGE_PASS_CHARGE)
				"banner_block": block += Balance.BANNER_PASS_BLOCK
				"fire_before": dealt += battery_shots(i, false) * Balance.BATTERY_PASS_DAMAGE
				"zap": dealt += wizard_damage(ch, false)
				"splash": dealt += Balance.CAULDRON_PASS_DAMAGE
				"chill": dealt += Balance.FROST_PASS_DAMAGE
				"throw_one":
					for id in catapult_traps(i, false):
						gone[id] = true
						dealt += Balance.CATAPULT_DAMAGE
				"lightning": dealt += storm_damage(hazards.size() - gone.size(), false)
		elif e["type"] == "H":
			hp = mini(mx, hp + kitchen_heal(b.up_at(i), false))
		elif e["type"] == "R":
			dealt += archer_damage(b.up_at(i), false)
		elif b.up_at(i):
			match e["type"]:
				"A": dealt += Balance.ATTACK_UP_PASS_DAMAGE
				"D": block += Balance.DEFEND_UP_PASS_BLOCK
				"C": ch = mini(cap, ch + Balance.CHARGE_UP_PASS_GAIN)
		var h = null if gone.has(e["id"]) else _trap_at(i)
		var toll := _toll(h, _slides_over(k, p))
		if toll > 0:
			if h.get("slide", 0) > 0:   # the ice closes again
				gone[e["id"]] = true
			var s := mini(block, toll)
			block -= s
			soaked += s
			hp -= toll - s
			if bites: dealt += s
	var li: int = p["landed"]
	var le: Dictionary = b.entry(li)
	var hl = null if gone.has(le["id"]) else _trap_at(li)
	dealt += kegs.get(le["id"], 0)
	if hl != null:
		if hl["kind"] == "rot":
			ch = 0
		if hl["land"] > 0:
			var s := mini(block, hl["land"])
			block -= s
			soaked += s
			hp -= hl["land"] - s
			if bites: dealt += s
	block = block * Balance.BLOCK_KEEP_PCT / 100
	var card: bool = le["id"] == event_id
	var fire := burn
	var ice := frozen
	var oozed: bool = hl != null and hl["kind"] == "ooze" and le["type"] != "P"
	if hp > 0 and not card and not lock.has(le["id"]) and not oozed:
		if le["corner"]:
			li = b.exit_of(li)
			le = b.entry(li)
			match b.corner_data(li)["land"]:
				"level_up", "level_up_heal":
					mx += Balance.LEVEL_MAX_HP
					hp = mini(mx, hp + Balance.LEVEL_HEAL)
					hp = mini(mx, hp + mx * Balance.START_LAND_HEAL_PCT / 100)
					tk = mini(Balance.TOKEN_CAP, tk + Balance.START_LAND_TOKENS)
				"shrine_land": hp = mini(mx, hp + mx * Balance.SHRINE_LAND_HEAL_PCT / 100)
				"upgrade_pick": ch = mini(cap, ch + Balance.FORGE_LAND_CHARGE)
				"fire_both": dealt += battery_shots(li, true) * Balance.BATTERY_LAND_DAMAGE
				"zap_big": dealt += wizard_damage(ch, true)
				"ignite": fire = Balance.BURN_TURNS
				"dragon": dealt += 0 if roosts_used.has(le["id"]) else Balance.ROOST_LAND_DAMAGE
				"throw_all":
					for id in catapult_traps(li, true):
						if not gone.has(id):
							gone[id] = true
							dealt += Balance.CATAPULT_DAMAGE
				"freeze": ice = Balance.FROST_TURNS
				"lightning_big": dealt += storm_damage(hazards.size() - gone.size(), true)
		else:
			var spaces: int = p["passed"].size() + 1
			var times := 2 if banner_ready and _does_something(le, spaces) else 1
			var up := b.up_at(li)
			match le["type"]:
				"A":
					dealt += times * ((Balance.ATTACK_UP_BASE if up else Balance.ATTACK_BASE) + Balance.ATTACK_PER_CHARGE * attack_charge(ch))
					ch -= attack_charge(ch) if not b.primed(li) else maxi(0, attack_charge(ch) - Balance.PRIMED_KEEP)
				"D": block += times * (Balance.DEFEND_UP_BLOCK if up else Balance.DEFEND_BLOCK)
				"C": ch = mini(cap, ch + times * (Balance.CHARGE_UP_GAIN if up else Balance.CHARGE_GAIN))
				"R": dealt += times * archer_damage(up, true)
				"K":
					dealt += times * cannon_damage(ch, up)
					ch = 0
				"L": dealt += times * ballista_damage(spaces, up)
				"H": hp = mini(mx, hp + times * kitchen_heal(up, true))
			var sets := b.sets_at(li)
			if "A" in sets: dealt += Balance.SET_ATTACK_DAMAGE
			if "D" in sets: block += Balance.SET_DEFEND_BLOCK
			if "C" in sets: ch = mini(cap, ch + Balance.SET_CHARGE_GAIN)
	# then the enemy: a shove onto a trap, if it is still standing
	var shove := 0
	if intent()[0] == "shove" and legs_left == 0 and not card and hp > 0 and ice == 0:
		var to := b.back_target(li, Balance.SHOVE_STEPS)
		var ht = _trap_at(to) if to != li and not gone.has(b.id_at(to)) else null
		if ht != null and dealt + (Balance.BURN_DAMAGE if fire > 0 else 0) < enemy_hp:
			if ht["kind"] == "rot":
				ch = 0
			var s := mini(block, ht["land"])
			block -= s
			soaked += s
			shove = ht["land"] - s
			hp -= shove
			if bites: dealt += s
	return {"hp": hp, "max_hp": mx, "soaked": soaked, "block": block, "charge": ch, "tokens": tk, "card": card,
		"dealt": dealt, "shove": shove}

func play(o: Dictionary) -> void:
	assert(phase == "pick")
	run.charge -= o["cost"]
	if o["cost"] > 0:
		nudged = true
		_ev({"t": "charge", "n": -o["cost"], "total": run.charge, "why": "nudge"})
	_ev({"t": "move", "die": o["die"], "nudge": o["nudge"], "steps": o["steps"]})
	dice = []
	wind = 0
	phase = "resolving"
	log = ""
	if _move(o["steps"], true):
		return   # Forge pick pending; choose_forge continues the turn
	_continue_turn()

## After a move (and any pause): second Double Step leg, or the enemy's turn.
func _continue_turn() -> void:
	if phase == "won" or phase == "lost":
		return
	if legs_left > 0:
		legs_left -= 1
		dice = [run.rng.randi_range(1, 6)]
		rerolled = false
		phase = "pick"
		_say("Double Step: roll again and move a second time.")
		_ev({"t": "double_step", "dice": dice.duplicate()})
		return
	_enemy_act(false)
	if phase == "resolving":
		phase = "roll"

func choose_forge(target_id_in: int) -> bool:
	if phase != "forge" or not run.board.upgrade(target_id_in):
		return false
	_ev({"t": "upgrade", "id": target_id_in, "at": run.board.index_of(target_id_in)})
	offer = []
	phase = "resolving"
	_continue_turn()
	return true

## Forward move. Returns true if it paused for a choice (Forge).
func _move(steps: int, allow_event: bool) -> bool:
	var b := run.board
	var p := path_of(b.player_index(), steps)
	moved = p["passed"].size() + 1
	for k in p["passed"].size():
		var i: int = p["passed"][k]
		_ev(_step_to(k, p))
		_pass(i, _slides_over(k, p))
		if _check_over():
			return false
	b.player_id = b.id_at(p["landed"])
	_ev(_step_to(p["passed"].size(), p))
	if p["slid"] > 0:
		_say("You slide on the ice.")
	if p["wall"]:
		_say("A Wall stops you.")
		_ev({"t": "wall_stop", "at": p["landed"], "id": b.player_id})
	return _land(p["landed"], allow_event)

## The event for space k of the path p ("slide" when the ice carries you there).
func _step_to(k: int, p: Dictionary) -> Dictionary:
	var i: int = p["passed"][k] if k < p["passed"].size() else p["landed"]
	var e := {"t": "step", "to": i, "id": run.board.id_at(i)}
	if k > p["passed"].size() - p["slid"]:
		e["slide"] = true
	return e

## Move backwards to index `to` (a shove or Go Back): one step event per space, nothing triggers.
func _back_to(to: int) -> void:
	var b := run.board
	var i := b.player_index()
	while i > to:
		i -= 1
		_ev({"t": "step", "to": i, "id": b.id_at(i), "back": true})
	b.player_id = b.id_at(to)

## True if space k of the path p is ice that carries you on, not ice you walk over.
func _slides_over(k: int, p: Dictionary) -> bool:
	return k >= p["passed"].size() - p["slid"]

## The damage of a trap (or null) for going past it.
func _toll(h: Variant, slides: bool) -> int:
	return 0 if h == null else h["pass"] + (h.get("slide", 0) if slides else 0)

func _pass(i: int, slides: bool = false) -> void:
	_blow(i)
	var b := run.board
	var e: Dictionary = b.entry(i)
	if e["corner"]:
		if b.corner_data(i)["pass"] != "":
			_ev({"t": "pass", "at": i, "id": e["id"], "what": e["type"]})
		_corner_effect(b.corner_data(i)["pass"], false, i)
	elif e["type"] == "R":
		_ev({"t": "pass", "at": i, "id": e["id"], "what": "archer"})
		var ad := archer_damage(b.up_at(i), false)
		_hit(ad, "archer")
		_say("Archer pass: %d damage." % ad)
	elif e["type"] == "H":
		_ev({"t": "pass", "at": i, "id": e["id"], "what": "kitchen"})
		var kh := kitchen_heal(b.up_at(i), false)
		_heal(kh)
		_say("Field Kitchen pass: heal %d." % kh)
	elif b.up_at(i):
		match e["type"]:
			"A":
				_ev({"t": "pass", "at": i, "id": e["id"], "what": "attack_up"})
				_hit(Balance.ATTACK_UP_PASS_DAMAGE, "attack_up")
				_say("Attack+ pass: %d damage." % Balance.ATTACK_UP_PASS_DAMAGE)
			"D":
				_ev({"t": "pass", "at": i, "id": e["id"], "what": "defend_up"})
				_add_block(Balance.DEFEND_UP_PASS_BLOCK)
				_say("Defend+ pass: +%d Block." % Balance.DEFEND_UP_PASS_BLOCK)
			"C":
				_ev({"t": "pass", "at": i, "id": e["id"], "what": "charge_up"})
				_add_charge(Balance.CHARGE_UP_PASS_GAIN)
				_say("Charge+ pass: +%d Charge." % Balance.CHARGE_UP_PASS_GAIN)
	var h = hazards.get(e["id"])
	var toll := _toll(h, slides)
	if toll > 0:
		_ev({"t": "pass", "at": i, "id": e["id"], "what": h["kind"], "dmg": toll})
		var lost := _hurt(toll, i, h["kind"], false)
		dmg_pass += lost[0]
		_say("Passed %s: %d damage%s." % [Balance.HAZARDS[h["kind"]]["name"], lost[0], _blocked(lost)])
		if h.get("slide", 0) > 0:
			hazards.erase(e["id"])
			_say("The ice closes again.")
			_ev({"t": "trap_break", "at": i, "id": e["id"], "hazard": h["kind"]})

func _blocked(lost: Array) -> String:
	return "" if lost[1] == 0 else " (%d blocked)" % lost[1]

## The hazard on index i goes off as if landed on, through your Block, and breaks.
func _spring(i: int) -> void:
	var id := run.board.id_at(i)
	var h: Dictionary = hazards[id]
	var nm: String = Balance.HAZARDS[h["kind"]]["name"]
	_ev({"t": "land", "at": i, "id": id, "what": h["kind"], "dmg": h["land"]})
	match h["kind"]:
		"rot":
			var had := run.charge
			run.charge = 0
			_say("Rot: lose all Charge.")
			_ev({"t": "rot", "at": i, "id": id})
			if had > 0:
				_ev({"t": "charge", "n": -had, "total": 0, "why": "rot"})
		"ooze":
			ooze_next = true
			_say("Ooze: no nudge next turn.")
			_ev({"t": "ooze", "at": i, "id": id})
	if h["land"] > 0:
		var lost := _hurt(h["land"], i, h["kind"], true)
		dmg_land += lost[0]
		_say("%s: %d damage%s." % [nm, lost[0], _blocked(lost)])
	hazards.erase(id)
	_say("The %s breaks." % nm)
	_ev({"t": "trap_break", "at": i, "id": id, "hazard": h["kind"]})

## Land on index i: hazard first (through the move's Block), half the Block is lost, then the space's
## own effect (or the event card). Returns true if it paused for a choice.
func _land(i: int, allow_event: bool) -> bool:
	_blow(i)
	var b := run.board
	var e: Dictionary = b.entry(i)
	var id: int = e["id"]
	var h = hazards.get(id)
	if h != null:
		_spring(i)
	if run.block > 0:
		var kept := run.block * Balance.BLOCK_KEEP_PCT / 100
		_ev({"t": "block", "n": kept - run.block, "total": kept, "why": "landed"})
		run.block = kept
	if _check_over():
		return false
	var pause := false
	if allow_event and id == event_id:
		_ev({"t": "land", "at": i, "id": id, "what": "event"})
		_tick_locks()
		_draw_card()
		_check_over()
		return false
	if lock.has(id):
		_say("Locked space: nothing happens.")
		_ev({"t": "land", "at": i, "id": id, "what": "locked"})
	elif h != null and h["kind"] == "ooze" and e["type"] != "P":
		_say("The space under the Ooze does nothing this time.")
	elif e["corner"]:
		var d: Dictionary = b.corner_data(i)
		_ev({"t": "land", "at": i, "id": id, "what": e["type"]})
		if d["land"] == "":
			run.empty_corner_landings += 1
			_say("Empty corner: nothing.")
		else:
			pause = _corner_effect(d["land"], true, i)
	else:
		var up := b.up_at(i)
		if h == null or e["type"] != "P":
			_ev({"t": "land", "at": i, "id": id, "what": e["type"], "up": up})
		var again := banner_ready and _does_something(e, moved)
		if again:   # used up now, before the effect can end the fight
			banner_ready = false
			_ev({"t": "banner", "on": false, "at": i, "id": id})
			_say("Banner: twice!")
		match e["type"]:
			"A":
				var base: int = Balance.ATTACK_UP_BASE if up else Balance.ATTACK_BASE
				var ch := attack_charge(run.charge)
				var dmg: int = base + Balance.ATTACK_PER_CHARGE * ch
				var primed := b.primed(i)
				if ch > 0:
					run.charge = mini(ch, Balance.PRIMED_KEEP) if primed else 0
				_hit(dmg, "attack", {"charge_used": ch, "primed": primed})
				if ch > 0 and run.charge != ch:
					_ev({"t": "charge", "n": run.charge - ch, "total": run.charge, "why": "attack"})
				_say("Attack: %d damage (%d Charge)%s." % [dmg, ch,
					", primed: kept %d" % run.charge if primed and run.charge > 0 else ""])
				if again:
					_hit_again(dmg, "attack", i)
			"D":
				var bl: int = Balance.DEFEND_UP_BLOCK if up else Balance.DEFEND_BLOCK
				for k in (2 if again else 1):
					_add_block(bl)
					_say("Defend: +%d Block." % bl)
			"C":
				var g: int = Balance.CHARGE_UP_GAIN if up else Balance.CHARGE_GAIN
				for k in (2 if again else 1):
					_add_charge(g)
					_say("Charge: +%d (now %d)." % [g, run.charge])
			"R":
				var ad := archer_damage(up, true)
				_hit(ad, "archer")
				_say("Archer: %d damage." % ad)
				if again:
					_hit_again(ad, "archer", i)
			"K":
				var kc := run.charge
				var kd := cannon_damage(kc, up)
				if kd <= 0:
					_say("Cannon: no Charge to fire.")
				else:
					run.charge = 0
					_hit(kd, "cannon", {"charge_used": kc})
					if kc > 0:
						_ev({"t": "charge", "n": -kc, "total": 0, "why": "cannon"})
					_say("Cannon: %d damage (%d Charge)." % [kd, kc])
					if again:
						_hit_again(kd, "cannon", i)
			"L":
				var ld := ballista_damage(moved, up)
				if ld <= 0:
					_say("Ballista: you didn't move, so it can't shoot.")
				else:
					_hit(ld, "ballista", {"at": i, "id": id})
					_say("Ballista: %d damage (%d spaces)." % [ld, moved])
					if again:
						_hit_again(ld, "ballista", i)
			"H":
				for k in (2 if again else 1):
					_heal(kitchen_heal(up, true))
					_say("Field Kitchen: heal %d." % kitchen_heal(up, true))
			"X":
				_say("Amplifier: nothing here, it powers its neighbours.")
			"P":
				if h == null:
					_say("Empty plot: nothing.")
		_set_bonus(i)
	_tick_locks()
	_check_over()
	return pause

## Landing on a space of a set: its family's bonus, after the space's own effect. Nothing more
## once the enemy is down.
func _set_bonus(i: int) -> void:
	var sets := run.board.sets_at(i)
	if sets.is_empty() or enemy_hp <= 0:
		return
	set_landings += 1
	_ev({"t": "set", "at": i, "id": run.board.id_at(i), "families": sets})
	for f in sets:
		match f:
			"A":
				_hit(Balance.SET_ATTACK_DAMAGE, "set")
				_say("Attack set: %d damage." % Balance.SET_ATTACK_DAMAGE)
			"D":
				_add_block(Balance.SET_DEFEND_BLOCK)
				_say("Defend set: +%d Block." % Balance.SET_DEFEND_BLOCK)
			"C":
				_add_charge(Balance.SET_CHARGE_GAIN)
				_say("Charge set: +%d Charge." % Balance.SET_CHARGE_GAIN)

func _tick_locks() -> void:
	for k in lock.keys():
		lock[k] -= 1
		if lock[k] <= 0:
			lock.erase(k)
			_ev({"t": "unlock", "id": k})
		else:
			_ev({"t": "lock_tick", "id": k, "n": lock[k]})

## Returns true if the effect needs the player to choose something.
func _corner_effect(eff: String, landed: bool, i: int) -> bool:
	match eff:
		"level_up", "level_up_heal":
			_level_up(landed)
		"shrine_pass":
			_heal(Balance.SHRINE_PASS_HEAL)
			_say("Shrine: heal %d." % Balance.SHRINE_PASS_HEAL)
		"shrine_land":
			_heal(run.max_hp * Balance.SHRINE_LAND_HEAL_PCT / 100)
			_say("Shrine: healed.")
		"forge_pass":
			_add_charge(Balance.FORGE_PASS_CHARGE)
			_say("Forge: +%d Charge." % Balance.FORGE_PASS_CHARGE)
		"fire_before":
			_fire_battery(run.board.battery_guns(i, false), Balance.BATTERY_PASS_DAMAGE)
		"fire_both":
			_fire_battery(run.board.battery_guns(i, true), Balance.BATTERY_LAND_DAMAGE)
		"banner_block":
			_add_block(Balance.BANNER_PASS_BLOCK)
			_say("Banner: +%d Block." % Balance.BANNER_PASS_BLOCK)
		"next_twice":
			banner_ready = true
			_ev({"t": "banner", "on": true, "at": i, "id": run.board.id_at(i)})
			_say("Banner: the next space works twice.")
		"zap":
			_zap(false, i)
		"zap_big":
			_zap(true, i)
		"splash":
			_hit(Balance.CAULDRON_PASS_DAMAGE, "cauldron", {"at": i, "id": run.board.id_at(i)})
			_say("Oil Cauldron: %d damage." % Balance.CAULDRON_PASS_DAMAGE)
		"ignite":
			burn = Balance.BURN_TURNS   # landing again starts the count over, it doesn't stack
			_ev({"t": "burn", "n": burn, "at": i, "id": run.board.id_at(i)})
			_say("Oil Cauldron: the %s burns for %d turns." % [enemy_name, burn])
		"dragon":
			var rid := run.board.id_at(i)
			if roosts_used.has(rid):
				_say("Dragon Roost: the dragon has flown already.")
			else:
				roosts_used[rid] = true
				_hit(Balance.ROOST_LAND_DAMAGE, "dragon", {"at": i, "id": rid})
				_say("Dragon: %d damage." % Balance.ROOST_LAND_DAMAGE)
		"throw_one", "throw_all":
			_throw_traps(catapult_traps(i, landed), i)
		"chill":
			_hit(Balance.FROST_PASS_DAMAGE, "frost", {"at": i, "id": run.board.id_at(i)})
			_say("Frost Tower: %d damage." % Balance.FROST_PASS_DAMAGE)
		"freeze":
			frozen = Balance.FROST_TURNS   # landing again starts the count over, it doesn't stack
			_ev({"t": "freeze", "n": frozen, "at": i, "id": run.board.id_at(i)})
			_say("Frost Tower: the %s is frozen for %d turn%s." % [enemy_name, frozen, "" if frozen == 1 else "s"])
		"lightning", "lightning_big":
			var sd := storm_damage(hazards.size(), landed)
			if sd > 0:
				_hit(sd, "storm", {"at": i, "id": run.board.id_at(i), "land": landed, "traps": hazards.keys()})
			_say("Storm Spire: %d damage (%d traps)." % [sd, hazards.size()])
		"jump":
			return _jump_across(i)
		"upgrade_pick":
			_add_charge(Balance.FORGE_LAND_CHARGE)
			_say("Forge: +%d Charge." % Balance.FORGE_LAND_CHARGE)
			if not LevelUp.targets("upgrade", run.board).is_empty():
				phase = "forge"
				offer = ["upgrade"]
				_say("Forge: pick a space to upgrade.")
				_ev({"t": "forge_pick"})
				return true
	return false

## A Catapult on index i throws these traps back at the enemy.
func _throw_traps(ids: Array, i: int) -> void:
	for id in ids:
		if enemy_hp <= 0:
			break
		var kind: String = hazards[id]["kind"]
		hazards.erase(id)
		_ev({"t": "throw", "id": id, "at": run.board.index_of(id), "from": i, "hazard": kind})
		_hit(Balance.CATAPULT_DAMAGE, "catapult", {"at": run.board.index_of(id), "id": id})
	_say("Catapult: no trap to throw." if ids.is_empty() else "Catapult: %d trap%s thrown back." % [ids.size(), "" if ids.size() == 1 else "s"])

## A Portal on index i: you land on the corner across the ring. It is a jump, so Start in between is not
## passed. Two Portals across from each other carry you over and no further.
func _jump_across(i: int) -> bool:
	var b := run.board
	var to := b.exit_of(i)
	b.player_id = b.id_at(to)
	_ev({"t": "teleport", "to": to, "id": b.player_id})
	var d := b.corner_data(to)
	_say("Portal: to %s." % d["name"])
	if d["land"] in ["", "jump"]:
		return false
	_ev({"t": "land", "at": to, "id": b.player_id, "what": b.entry(to)["type"]})
	return _corner_effect(d["land"], true, to)

## Every gun that isn't locked shoots once, for no Charge, until the enemy is down.
func _fire_battery(guns: Array, dmg: int) -> void:
	var shots := 0
	for g in guns:
		var id := run.board.id_at(g)
		if lock.has(id):
			continue
		if enemy_hp <= 0:
			break
		_hit(dmg, "battery", {"at": g, "id": id})
		shots += 1
	_say("Battery: %d x %d damage." % [shots, dmg] if shots > 0 else "Battery: no guns to fire.")

# What the buff spaces do, plain or upgraded (+), for the rules, the forecast and the screen.

static func archer_damage(up: bool, landed: bool) -> int:
	if landed:
		return Balance.ARCHER_UP_LAND_DAMAGE if up else Balance.ARCHER_LAND_DAMAGE
	return Balance.ARCHER_UP_PASS_DAMAGE if up else Balance.ARCHER_PASS_DAMAGE

static func cannon_damage(charge: int, up: bool) -> int:
	return Balance.CANNON_PER_CHARGE * charge + (Balance.CANNON_UP_BASE if up else 0)

static func ballista_damage(spaces: int, up: bool) -> int:
	return spaces * (Balance.BALLISTA_UP_PER_SPACE if up else Balance.BALLISTA_PER_SPACE)

static func kitchen_heal(up: bool, landed: bool) -> int:
	if landed:
		return Balance.KITCHEN_UP_LAND_HEAL if up else Balance.KITCHEN_LAND_HEAL
	return Balance.KITCHEN_UP_PASS_HEAL if up else Balance.KITCHEN_PASS_HEAL

## A Wizard Tower's damage while holding `charge`: once, and once more per Charge.
static func wizard_damage(charge: int, landed: bool) -> int:
	return (1 + charge) * (Balance.WIZARD_LAND_DAMAGE if landed else Balance.WIZARD_PASS_DAMAGE)

## The Wizard Tower strikes, and the Charge stays.
func _zap(landed: bool, i: int) -> void:
	var dmg := wizard_damage(run.charge, landed)
	_hit(dmg, "wizard", {"at": i, "id": run.board.id_at(i), "land": landed})
	_say("Wizard Tower: %d damage." % dmg)

## True if a Banner is ready and landing on index i would use it up, so the space works twice.
func works_twice(i: int) -> bool:
	var e := run.board.entry(i)
	return banner_ready and e["id"] != event_id and not lock.has(e["id"]) and _does_something(e, spaces_to(i))

## Spaces of a forward move from the knight to index i, for a Ballista there.
func spaces_to(i: int) -> int:
	return posmod(i - run.board.player_index(), run.board.size())

## Guns a Battery on index i would fire now (locked ones don't).
func battery_shots(i: int, landed: bool) -> int:
	return run.board.battery_guns(i, landed).filter(func(g): return not lock.has(run.board.id_at(g))).size()

## True if landing on this space after a move of `spaces` does something, so that a Banner's effect is spent on it.
func _does_something(e: Dictionary, spaces: int) -> bool:
	return e["type"] in Board.FILLABLE and e["type"] != "X" and not (e["type"] == "K" and cannon_damage(run.charge, run.board.up_at(run.board.index_of(e["id"]))) <= 0) \
		and not (e["type"] == "L" and spaces <= 0)

## Passing or landing on Start: reroll tokens now; the reward itself is banked until the fight is won.
func _level_up(landed_on_start: bool) -> void:
	run.level += 1
	levels_gained += 1
	banked += 1
	run.max_hp += Balance.LEVEL_MAX_HP
	_ev({"t": "level_banked", "banked": banked, "level": run.level, "max_hp": run.max_hp,
		"hp": run.hp, "landed": landed_on_start})
	_heal(Balance.LEVEL_HEAL)
	var msg := "Level up! +1 level banked."
	if landed_on_start:
		var hh := run.max_hp * Balance.START_LAND_HEAL_PCT / 100
		_heal(hh)
		msg += " Start heal %d." % hh
	var had := run.tokens
	run.add_tokens(Balance.START_LAND_TOKENS if landed_on_start else Balance.START_PASS_TOKENS)
	if run.tokens != had:
		_ev({"t": "tokens", "n": run.tokens - had, "total": run.tokens})
		msg += " +%d reroll token%s." % [run.tokens - had, "" if run.tokens - had == 1 else "s"]
	_say(msg)

# ---- event cards ----

func _draw_card() -> void:
	var card := run.draw_card()
	cards_drawn += 1
	cards_this_turn.append(card)
	_say("Event: %s! %s" % [EventCards.title(card), EventCards.text(card)])
	_ev({"t": "card", "card": card, "name": EventCards.title(card)})
	_resolve_card(card)

func _resolve_card(card: String) -> void:
	var b := run.board
	match card:
		"advance_start":
			_move(b.size() - b.player_index(), false)
		"express":
			var pi := b.player_index()
			for k in range(1, b.size() + 1):
				var e: Dictionary = b.entry(pi + k)
				if not e["corner"] and e["type"] == "A" and not b.is_icy(pi + k):
					_move(k, false)
					break
		"double_step":
			double_next = true
		"sweep":
			var n := 0
			var gone: Array = []
			for i in b.side_indices(b.player_index()):
				if hazards.erase(b.id_at(i)):
					n += 1
					gone.append(b.id_at(i))
			_ev({"t": "sweep", "ids": gone})
			_say("%d hazard(s) swept away." % n)
		"surge":
			_add_charge(Balance.CARD_SURGE_CHARGE)
		"patch":
			_heal(Balance.CARD_PATCH_HEAL)
		"go_back":
			_back_to(b.back_target(b.player_index(), Balance.CARD_BACK_STEPS))
		"teleport":
			var cand: Array = []
			for i in b.size():
				if not b.entries[i]["corner"] and b.entries[i]["id"] != b.player_id and not b.is_icy(i):
					cand.append(i)
			if not cand.is_empty():
				var ti: int = cand[run.rng.randi_range(0, cand.size() - 1)]
				b.player_id = b.id_at(ti)
				_ev({"t": "teleport", "to": ti, "id": b.player_id})
				moved = 0   # a jump, not a move
				_land(ti, false)
		"draw_two":
			if _card_depth < 3:
				_card_depth += 1
				for k in Balance.CARD_DRAW_MORE:
					if phase == "won" or phase == "lost":
						break
					_draw_card()
				_card_depth -= 1
		"frenzy":
			_enemy_act(true)

# ---- the enemy ----

func _enemy_act(extra: bool) -> void:
	if not extra:
		turns += 1
		run.turns += 1
		_tick_jams()
		_tick_burn()
		if _check_over():
			return
		threw = false
		if not kegs.is_empty():
			for id in kegs:
				kegs[id] = mini(Balance.KEG_MAX, kegs[id] + Balance.KEG_GROW)
			_ev({"t": "keg_tick", "kegs": kegs.duplicate()})
	if not extra:
		_melt()
	if frozen > 0:   # it does nothing, and the move it was about to make waits
		frozen -= 1
		_ev({"t": "frozen", "n": frozen})
		_say("%s is frozen." % enemy_name)
		_jump_event()
		return
	var mv := intent()
	move_index += 1
	brace = 0
	staggered = false
	_ev({"t": "enemy", "name": enemy_name, "move": mv[0], "frenzy": extra})
	var t := enemy_name + (" (Frenzy): " if extra else ": ")
	match mv[0]:
		"build":
			t += _build(mv[1])
		"windup":
			t += "winds up."
			brace = _stagger_damage()
			_ev({"t": "windup"})
		"staggered":
			t += "is staggered and does nothing."
			_ev({"t": "stagger"})
		"spread":
			t += _spread()
		"curse":
			t += _curse()
		"web":
			t += _set_trap("web", _web_targets(), "spins a Frost Web.")
		"crack":
			t += _set_trap("crack", _crack_targets(), "cracks the ice.")
		"snow":
			t += _set_trap("snow_wall", _snow_targets(1, 6), "rolls up a Snow Wall.")
		"breath":
			for i in run.board.side_indices(run.board.index_of(target_id)):
				run.board.frost[run.board.id_at(i)] = Balance.BREATH_TURNS
			_ev({"t": "breath", "ids": run.board.frost.keys()})
			t += "freezes a whole side of the wall."
		"howl":
			wind = Balance.WIND_STEPS
			_ev({"t": "howl", "n": wind})
			t += "howls. The wind takes your next move %d further." % wind
		"rest":
			_ev({"t": "rest"})
			t += "catches its breath."
		"shove":
			var from := run.board.player_index()
			var ni := run.board.back_target(from, Balance.SHOVE_STEPS)
			_ev({"t": "shove", "from": from, "to": ni})
			_back_to(ni)
			t += "shoves you back."
			if ni != from:
				_blow(ni)
			if ni != from and hazards.has(run.board.id_at(ni)):
				_say(t)
				t = ""
				_spring(ni)
		"lock":
			t += _do_lock()
		"jam":
			t += _do_jam()
	_say(t)
	_jump_event()
	_pick_target()
	_ev({"t": "intent", "target": target_id, "text": intent_text(), "glyphs": intent_glyphs()})
	_check_over()

func _valid_target(id: int) -> bool:
	var i := run.board.index_of(id)
	return i >= 0 and run.board.is_plot(i) and id != run.board.player_id

## Free plot if any, else a plot holding a hazard (it will be strengthened), else -1.
func _choose_plot() -> int:
	var free: Array = []
	var taken: Array = []
	for id in run.board.plot_ids():
		if id == run.board.player_id:
			continue
		if hazards.has(id):
			if not hazards[id]["kind"] in ["snow_wall", "crack"]:   # these don't get stronger
				taken.append(id)
		else:
			free.append(id)
	var pool := free if not free.is_empty() else taken
	if pool.is_empty():
		return -1
	return pool[run.rng.randi_range(0, pool.size() - 1)]

func _pick_target() -> void:
	target_id = -1
	match intent()[0]:
		"build": target_id = _choose_plot()
		"spread": target_id = _any(_spread_targets())
		"breath": target_id = _middle(run.rng.randi_range(0, 3))
		"web": target_id = _any(_web_targets())
		"crack": target_id = _any(_crack_targets())
		"snow": target_id = _any(_snow_targets(Balance.SNOW_AHEAD[0], Balance.SNOW_AHEAD[1]))

## The middle entry of side 0 to 3, which stands for the whole side.
func _middle(side: int) -> int:
	var corners := range(run.board.size()).filter(func(i): return run.board.entries[i]["corner"])
	var ids: Array = run.board.side_indices(corners[side] + 1)
	return run.board.id_at(ids[ids.size() / 2]) if not ids.is_empty() else -1

## The entries the shown move is about: the plot it builds on, or the side a Frost Dragon will freeze.
func target_ids() -> Array:
	if target_id < 0:
		return []
	if intent()[0] == "breath":
		return run.board.side_indices(run.board.index_of(target_id)).map(func(i): return run.board.id_at(i))
	return [target_id]

func _any(ids: Array) -> int:
	return -1 if ids.is_empty() else ids[run.rng.randi_range(0, ids.size() - 1)]

## Builds a trap that isn't tied to plots on the shown target, or on another of `spots` if that one is taken by now.
func _set_trap(kind: String, spots: Array, what: String) -> String:
	var id := target_id
	if id < 0 or hazards.has(id) or id == run.board.player_id:
		id = _any(spots)
	if id < 0:
		_ev({"t": "build_fail"})
		return "finds no place to build."
	hazards[id] = Enemies.new_hazard(kind, depth)
	var ev: Dictionary = hazards[id].duplicate()
	ev.merge({"t": "build", "at": run.board.index_of(id), "id": id, "hazard": kind})
	_ev(ev)
	return what

## Snow Walls melt, and so does the Frost Dragon's ice.
func _melt() -> void:
	var f := run.board.frost
	var had := f.size()
	for id in f.keys():
		f[id] -= 1
		if f[id] <= 0:
			f.erase(id)
	if f.size() < had:
		_ev({"t": "thaw"})
	var gone: Array = []
	for id in hazards.keys():
		if hazards[id].has("melt"):
			hazards[id]["melt"] -= 1
			if hazards[id]["melt"] <= 0:
				hazards.erase(id)
				gone.append(id)
	if not gone.is_empty():
		_ev({"t": "sweep", "ids": gone})

func _spread() -> String:
	var spots := _spread_targets()
	if not target_id in spots:   # you landed there, or the Ooze beside it is gone
		target_id = _any(spots)
	hazards[target_id] = Enemies.new_hazard("ooze", depth)
	_ev({"t": "build", "at": run.board.index_of(target_id), "id": target_id, "hazard": "ooze", "pass": 0, "land": 0})
	return "the Ooze spreads."

## The space under the knight stops working for a while. Plots and corners can't be cursed.
func _curse() -> String:
	var i := run.board.player_index()
	if not run.board.entry(i)["type"] in Board.FILLABLE:
		_ev({"t": "lock_fizzle"})
		return "finds nothing to curse."
	lock[run.board.player_id] = Balance.CURSE_LANDINGS
	_ev({"t": "lock", "id": run.board.player_id, "at": i, "n": Balance.CURSE_LANDINGS})
	return "curses the space you stand on."

func _build(kind: String) -> String:
	var t := target_id
	if not _valid_target(t):
		t = _choose_plot()
	if t < 0:
		_ev({"t": "build_fail"})
		return "nowhere to build."
	var at := run.board.index_of(t)
	if hazards.has(t):
		hazards[t]["pass"] += Balance.STRENGTHEN_PASS
		hazards[t]["land"] += Balance.STRENGTHEN_LAND
		hazards[t]["level"] += 1
		_ev({"t": "strengthen", "at": at, "id": t, "hazard": hazards[t]["kind"],
			"pass": hazards[t]["pass"], "land": hazards[t]["land"], "level": hazards[t]["level"]})
		return "strengthens it to %s." % Enemies.hazard_label(hazards[t])
	hazards[t] = Enemies.new_hazard(kind, depth)
	_ev({"t": "build", "at": at, "id": t, "hazard": kind, "pass": hazards[t]["pass"],
		"land": hazards[t]["land"]})
	return "builds %s." % Enemies.hazard_label(hazards[t])

func _tick_burn() -> void:
	if burn <= 0:
		return
	burn -= 1
	_hit(Balance.BURN_DAMAGE, "burn", {"left": burn})
	_say("Fire: %d damage." % Balance.BURN_DAMAGE)

func _tick_jams() -> void:
	var j := run.board.jam
	for k in j.keys():
		j[k] -= 1
		if j[k] <= 0:
			j.erase(k)
			_ev({"t": "unjam", "id": k})
		else:
			_ev({"t": "jam_tick", "id": k, "n": j[k]})

func _do_jam() -> String:
	var f := _jam_targets()
	if f.is_empty():
		return "jams nothing."
	var jid: int = f[run.rng.randi_range(0, f.size() - 1)]
	run.board.jam[jid] = Balance.JAM_TURNS
	_ev({"t": "jam", "id": jid, "at": run.board.index_of(jid), "n": Balance.JAM_TURNS})
	return "an Amplifier is jammed."

func _do_lock() -> String:
	var f: Array = []
	for e in run.board.entries:
		if not e["corner"] and e["type"] in Board.FILLABLE and e["id"] != run.board.player_id \
				and not lock.has(e["id"]):
			f.append(e["id"])
	if f.is_empty():
		_ev({"t": "lock_fizzle"})
		return "Lock fizzles."
	var lid: int = f[run.rng.randi_range(0, f.size() - 1)]
	lock[lid] = Balance.LOCK_LANDINGS
	_ev({"t": "lock", "id": lid, "at": run.board.index_of(lid), "n": Balance.LOCK_LANDINGS})
	return "a space is locked."

## Ordinary entries the event space may sit on.
func event_spots() -> Array:
	var out: Array = []
	for e in run.board.entries:
		if e["corner"] or e["id"] == run.board.player_id or hazards.has(e["id"]) or run.board.is_icy(run.board.index_of(e["id"])):
			continue
		out.append(e["id"])
	return out

func _jump_event() -> void:
	if not run.loaded_dice.is_empty():   # the set turns of the practice game
		return
	var spots := event_spots()
	if spots.size() > 1:
		spots.erase(event_id)   # it always visibly moves when it can
	event_id = -1 if spots.is_empty() else spots[run.rng.randi_range(0, spots.size() - 1)]
	_ev({"t": "event_move", "id": event_id, "to": run.board.index_of(event_id) if event_id >= 0 else -1})

# ---- end ----

func _check_over() -> bool:
	if phase == "won" or phase == "lost":
		return true
	if run.hp <= 0:
		_ev({"t": "death", "pos": run.board.player_index()})
		_end("lost")
		_say("You fell.")
		return true
	if enemy_hp <= 0:
		_ev({"t": "win", "pos": run.board.player_index()})
		_end("won")
		_say("%s is defeated!" % enemy_name)
		_check_milestones()
		return true
	return false

## Notes the milestones this win meets, for the first time and not in the practice game.
func _check_milestones() -> void:
	if run.training:
		return
	for id in Milestones.ids():
		if not id in run.unlocks_at_start and not id in run.milestones and Milestones.is_met(id, self):
			run.milestones.append(id)
			_ev({"t": "milestone", "id": id})

func _end(p: String) -> void:
	phase = p
	dice = []
	legs_left = 0
	banner_ready = false
	burn = 0
	frozen = 0
	hazards_at_end = hazards.size()
	hazards.clear()
	kegs.clear()
	lock.clear()
	run.board.jam.clear()
	run.board.frost.clear()
	event_id = -1
	target_id = -1
	_ev({"t": "clear"})

## After a normal win: offer three new spaces, one of `kind`. Returns false if that was done already.
func begin_win_pick(kind: String) -> bool:
	if phase != "won" or win_picked:
		return false
	win_picked = true
	phase = "win_pick"
	offer = WinPick.offer(kind, run.rng)
	return true

## Take a card and put it on a target entry id. Returns false if illegal (nothing changes).
func choose_win_card(card: String, target: int) -> bool:
	if phase != "win_pick" or not (card in offer) or not WinPick.apply(card, run.board, target):
		return false
	_end_win_pick("%s built." % WinPick.label(card))
	return true

func skip_win_pick() -> void:
	assert(phase == "win_pick")
	run.add_tokens(Balance.SKIP_TOKENS)
	_end_win_pick("Skipped the new space.")

func _end_win_pick(what: String) -> void:
	offer = []
	phase = "won"
	log = what

## Picks still to come after the win pick: an Elite's tower and the banked levels.
func rewards_left() -> int:
	return banked + (1 if tower_due else 0)

## After a win: start picking the rewards, an Elite's tower first. Returns false if there are none.
func begin_rewards() -> bool:
	if phase != "won" or rewards_left() == 0:
		return false
	_next_reward()
	return true

func _next_reward() -> void:
	offer = []
	phase = "won"
	if tower_due:
		offer = LevelUp.tower_offer(run.board, run.rng, Balance.ELITE_TOWER_CARDS, run.unlocks_at_start)
	elif banked > 0:
		offer = LevelUp.offer(run.board, run.rng, run.board.player_id, run.unlocks_at_start)
	if not offer.is_empty():
		phase = "reward"

## An Elite's tower can be left (it may only replace one you want to keep); a level-up can't.
func skip_tower() -> void:
	assert(phase == "reward" and tower_due)
	tower_due = false
	log = "Skipped the tower."
	_next_reward()

## Pick a reward and a target entry id (a Swap needs `second` too). Returns false if illegal (nothing changes).
func choose_reward(reward: String, target: int, second: int = -1) -> bool:
	if phase != "reward" or not (reward in offer):
		return false
	if not LevelUp.apply(reward, run.board, target, run.board.player_id, second):
		return false
	if tower_due:
		tower_due = false
	else:
		banked -= 1
	log = "%s done." % LevelUp.label(reward)
	_next_reward()
	return true

func _say(s: String) -> void:
	log = (log + " " + s).strip_edges()

# ---- event log helpers (they only describe; same state changes as before) ----

func _ev(d: Dictionary) -> void:
	events.append(d)

func _hurt(n: int, at: int, src: String, landed: bool) -> Array:
	var lost := run.hurt(n)
	if run.hp <= 0 and run.death_by == "":
		run.death_by = Balance.HAZARDS[src]["name"]
		run.death_landed = landed
	_ev({"t": "hit_player", "dmg": lost[0], "blocked": lost[1], "hp": run.hp, "block": run.block,
		"at": at, "src": src, "land": landed})
	if lost[1] > 0 and run.hp > 0 and enemy_hp > 0 and run.board.has_set("D"):
		_hit(lost[1], "riposte")
		_say("Defend set: %d damage back." % lost[1])
	return lost

func _hit(dmg: int, src: String, more: Dictionary = {}) -> void:
	enemy_hp -= dmg
	var e := {"t": "hit_enemy", "dmg": dmg, "hp": enemy_hp, "src": src}
	e.merge(more)
	_ev(e)
	if brace > 0:
		brace = maxi(0, brace - dmg)
		if brace == 0 and enemy_hp > 0:
			staggered = true
			_say("The %s staggers!" % enemy_name)

## The second hit of a space on index i after a Banner: the same damage, no more Charge.
func _hit_again(dmg: int, src: String, i: int) -> void:
	if enemy_hp <= 0:
		return
	_hit(dmg, src, {"again": true, "at": i, "id": run.board.id_at(i)})
	_say("Again: %d damage." % dmg)

func _add_block(n: int) -> void:
	run.block += n
	_ev({"t": "block", "n": n, "total": run.block})

func _heal(n: int) -> void:
	var got := run.heal(n)
	if got > 0:
		_ev({"t": "heal", "n": got, "hp": run.hp})

func _add_charge(n: int) -> void:
	var before := run.charge
	run.add_charge(n)
	if run.charge != before:
		_ev({"t": "charge", "n": run.charge - before, "total": run.charge})

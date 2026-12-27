extends SceneTree
## godot --headless --path . --script res://scripts/check_full_run.gd
##
## Sensible, not clever: avoid landing on hazards, prefer routes that pass few hazards, take the
## event space when HP is fine, use Charge for strong attacks, build sets of three.
## After "--": --runs N (default 200), --skip-picks (never take the new space after a win),
## --no-swaps (never take a Swap at a level-up), --towers battery,banner (Tower cards are only these,
## to see what each tower is worth), --worth shrine=0,forge=8 (how much the bot likes them),
## --from N (first seed, to split a long check over processes), --reroll 5,3,1 (see reroll_min),
## --unlocks all or tower_frost,tower_storm (milestone towers that are on offer, see Milestones),
## --map random (see map_policy), --hero witch, --world frozen, --kegs never|near (see keg_policy), --likes D=9 (how much it likes a kind of space, to try a build).

var worth := TOWER_WORTH.duplicate()
var likes := {"A": 5.0, "R": 5.5, "X": 4.0, "H": 4.0, "L": 4.5, "K": 3.0, "C": 2.5, "D": 2.0}

## --towers: the offer's Tower card becomes one of `only` that can be built, or goes if there is none.
func _replace_towers(c: Combat, only: Array) -> void:
	var b := c.run.board
	var can := only.filter(func(o): return LevelUp.usable(o, b, b.player_id))
	var out: Array = []
	for o in c.offer:
		if not LevelUp.TOWERS.has(o):
			out.append(o)
		elif not can.is_empty():
			out.append(can[c.run.rng.randi_range(0, can.size() - 1)])
	c.offer = out

## Best score among the moves the current die allows.
func _best_score(c: Combat) -> float:
	var bs := -1e9
	for o in c.options():
		bs = maxf(bs, _score(c, o))
	return bs

## How much better (in _score points) a reroll has to make the turn on average, by tokens held: a last
## token is saved for when it matters. After a reroll the bot can still use the first die.
var reroll_min := [0.0, 8.0, 5.0, 2.0]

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
	return sum / 6.0 - have > reroll_min[c.run.tokens]

## The witch: the space for a keg this turn, or -1. It weighs the move the bot would then make, and what the keg is
## worth later if that move doesn't set it off, against keeping the Charge.
var keg_later := 0.7
var keg_hold := 1.0
var keg_policy := "plan"   # --kegs: "never", or "near" (only what this move sets off)

func _keg_pick(c: Combat) -> int:
	if keg_policy == "never" or not c.can_throw():
		return -1
	var b := c.run.board
	var best := -1
	var bs := _best_score(c) + keg_hold
	c.run.charge -= Balance.KEG_COST
	for id in c.keg_targets():
		var away := posmod(b.index_of(id) - b.player_index(), b.size())
		c.kegs[id] = Balance.KEG_DAMAGE
		for o in c.options():
			var p := c.path_of(b.player_index(), o["steps"])
			var s := _score(c, o)
			if p["landed"] != b.index_of(id) and not b.index_of(id) in p["passed"]:
				if keg_policy == "near":
					continue
				var turns := maxi(1, away / 4)
				var dmg := mini(Balance.KEG_MAX, Balance.KEG_DAMAGE + Balance.KEG_GROW * turns)
				s += keg_later * minf(dmg, c.enemy_hp) * pow(0.93, turns) * (1.0 if c.enemy_hp > 9 * turns else 0.4)
			if s > bs:
				bs = s
				best = id
		c.kegs.erase(id)
	c.run.charge += Balance.KEG_COST
	return best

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
	var boom: int = c.kegs.get(id, 0)
	for i in p["passed"]:
		boom += c.kegs.get(b.id_at(i), 0)
	s += boom
	if boom >= c.enemy_hp: s += 100.0
	if p["blocked"] > 0 and b.has_set("D"):   # it hits back
		s += p["blocked"]
	if p["total"] >= r.hp:
		s -= 1000.0
	var h = null if c.kegs.has(id) else c.hazards.get(id)
	if h != null:
		if h["kind"] == "rot": s -= 2.0 * ch
		if h["kind"] == "ooze": s -= 2.0
		s += 1.0   # it breaks
	if id == c.event_id:
		s += 6.0 if hp_frac >= 0.5 else -2.0
	elif c.lock.has(id) or (h != null and h["kind"] == "ooze" and e["type"] != "P"):
		s -= 3.0
	elif e["corner"]:
		match e["type"]:
			"start": s += 12.0 if hp_frac < 0.6 else 7.0
			"shrine": s += 10.0 if hp_frac < 0.7 else 2.0
			"forge": s += 6.0 + 2.0 * (mini(b.charge_cap(), ch + Balance.FORGE_LAND_CHARGE) - ch)
			"empty": s -= 1.0
			"battery":
				var bd := _battery_damage(c, li, true)
				s += bd
				if bd >= c.enemy_hp: s += 100.0
			"banner": s += 0.0 if c.banner_ready else 8.0
			"frost":   # worth what the lost move would have done
				s += FROST_WORTH * (Balance.FROST_TURNS - c.frozen)
			"portal":
				s += _corner_worth(c, b.exit_of(li), hp_frac, ch)
			"wizard", "cauldron", "roost", "catapult", "storm":
				var td := _tower_damage(c, e, ch, true)
				s += td if td > 0 else -1.0
				if td >= c.enemy_hp and not e["type"] in ["cauldron", "catapult"]: s += 100.0
				if e["type"] == "catapult": s += TRAP_WORTH * c.catapult_traps(li, true).size()
	else:
		var sets := b.sets_at(li)
		var extra: int = Balance.SET_ATTACK_DAMAGE if "A" in sets else 0
		var twice := 2 if c.banner_ready else 1   # after a Banner
		s += extra
		if "D" in sets: s += 1.5
		if "C" in sets: s += 2.0 if ch < 2 else 0.5
		match e["type"]:
			"A":
				var dmg: int = (Balance.ATTACK_UP_BASE if b.up_at(li) else Balance.ATTACK_BASE) \
					+ Balance.ATTACK_PER_CHARGE * c.attack_charge(ch)
				s += dmg * twice
				if dmg * twice + extra >= c.enemy_hp: s += 100.0
				elif ch == 0 and c.run.hero != "witch": s -= 2.0 * twice
			"D":
				s += 3.0 + (2.0 if b.up_at(li) else 0.0) + (2.0 if c.hazards.size() >= 2 else 0.0)
				s -= 6.0 * (twice - 1)   # Block doesn't last: keep the Banner for more
			"C":
				s += (4.0 + (2.0 if b.up_at(li) else 0.0)) if r.charge < 2 else 1.0
				if twice == 2: s += 3.0 if r.charge == 0 else -5.0
			"R":
				var ad := Combat.archer_damage(b.up_at(li), true)
				s += ad * twice
				if ad * twice + extra >= c.enemy_hp: s += 100.0
			"K":
				var kd: int = Combat.cannon_damage(ch, b.up_at(li))
				s += kd * twice if kd > 0 else -3.0
				if kd * twice + extra >= c.enemy_hp: s += 100.0
			"L":
				var ld: int = Combat.ballista_damage(c.spaces_to(li), b.up_at(li))
				s += ld * twice
				if ld * twice + extra >= c.enemy_hp: s += 100.0
			"H":
				s += 6.0 * twice if hp_frac < 0.6 else 1.0 - 5.0 * (twice - 1)
			"X":
				s += 0.5
	if e["type"] in ["A", "K", "C"] and _wizard_ahead(b, li):   # keep the Charge for the Wizard Tower
		if e["type"] == "C":
			s += WIZARD_HOLD * (mini(b.charge_cap(), ch + 1) - ch)
		elif s < 100.0:
			s -= WIZARD_HOLD * ch
	if c.brace > 0 or c.intent()[0] == "shove":
		var f := c.forecast(o)
		if c.brace > 0 and f["dealt"] >= c.brace: s += STAGGER_WORTH
		s -= f["shove"] * (1.5 if hp_frac > 0.5 else 3.0)
		if p["total"] + f["shove"] >= r.hp: s -= 1000.0
	if c.intent()[0] == "curse" and not e["corner"] and e["type"] in ["A", "R", "K", "L"]:
		s -= CURSE_COST
	for i in p["passed"]:
		if b.entry(i)["type"] == "battery":
			var pd := _battery_damage(c, i, false)
			s += pd
			if pd >= c.enemy_hp: s += 100.0
		elif b.entry(i)["type"] in ["wizard", "cauldron", "catapult", "storm", "frost"]:
			var pd := _tower_damage(c, b.entry(i), ch, false)
			s += pd
			if pd >= c.enemy_hp: s += 100.0
	# passing Start banks a level and earns a token
	if 0 in p["passed"]:
		s += 4.0
		s += TOKEN_WORTH * (mini(Balance.TOKEN_CAP, r.tokens + Balance.START_PASS_TOKENS) - r.tokens)
	elif e["type"] == "start":
		s += TOKEN_WORTH * (mini(Balance.TOKEN_CAP, r.tokens + Balance.START_LAND_TOKENS) - r.tokens)
	s -= o["cost"] * 1.5
	if o["cost"] > 0 and not (not e["corner"] and e["type"] == "A") and not (e["corner"] and e["type"] == "start"):
		s -= 3.0
	return s

## What cancelling Big Spikes is worth, and having a gun cursed.
const STAGGER_WORTH := 6.0
const CURSE_COST := 2.0

## What a reroll token is worth to this bot.
const TOKEN_WORTH := 2.0

## Charge is worth this much more (per Charge) with a Wizard Tower at most a side away.
const WIZARD_HOLD := 3.0

func _wizard_ahead(b: Board, i: int) -> bool:
	for k in range(1, 8):
		if b.entry(i + k)["type"] == "wizard":
			return true
	return false

## Damage of a Wizard Tower, an Oil Cauldron (the fire it adds) or a Dragon Roost.
func _tower_damage(c: Combat, e: Dictionary, ch: int, landed: bool) -> int:
	match e["type"]:
		"wizard": return Combat.wizard_damage(ch, landed)
		"cauldron": return Balance.BURN_DAMAGE * (Balance.BURN_TURNS - c.burn) if landed else Balance.CAULDRON_PASS_DAMAGE
		"catapult": return Balance.CATAPULT_DAMAGE * c.catapult_traps(c.run.board.index_of(e["id"]), landed).size()
		"frost": return 0 if landed else Balance.FROST_PASS_DAMAGE
		"storm": return Combat.storm_damage(c.hazards.size(), landed)
		"roost": return Balance.ROOST_LAND_DAMAGE if landed and not c.roosts_used.has(e["id"]) else 0
	return 0

## What a move the monster loses is worth, and a trap gone from the ring.
const FROST_WORTH := 5.0
const TRAP_WORTH := 2.0

## What landing on corner i is worth, for a Portal that leads there. Roughly as in _score.
func _corner_worth(c: Combat, i: int, hp_frac: float, ch: int) -> float:
	var e: Dictionary = c.run.board.entry(i)
	match e["type"]:
		"start": return 16.0 if hp_frac < 0.6 else 11.0   # a level as well
		"shrine": return 10.0 if hp_frac < 0.7 else 2.0
		"forge": return 6.0
		"battery": return _battery_damage(c, i, true)
		"banner": return 0.0 if c.banner_ready else 8.0
		"frost": return FROST_WORTH * Balance.FROST_TURNS
		"catapult": return _tower_damage(c, e, ch, true) + TRAP_WORTH * c.catapult_traps(i, true).size()
		"wizard", "cauldron", "roost", "storm": return _tower_damage(c, e, ch, true)
	return 0.0

func _battery_damage(c: Combat, i: int, landed: bool) -> int:
	return c.battery_shots(i, landed) * (Balance.BATTERY_LAND_DAMAGE if landed else Balance.BATTERY_PASS_DAMAGE)

## How much a tower on a corner is worth to this bot, on the scale of _space_value. A Battery is also
## worth BATTERY_GUN for each gun it fires, and a Banner the sets it makes.
const TOWER_WORTH := {"empty": 0.0, "shrine": 10.0, "forge": 6.0, "battery": 5.0, "banner": 2.0,
	"wizard": 6.0, "cauldron": 6.0, "roost": 6.0,
	"catapult": 6.0, "frost": 6.0, "storm": 6.0, "portal": 0.0}
const BATTERY_GUN := 1.5

func _tower_value(b: Board, i: int, piece: String) -> float:
	if piece == "portal":   # as good as the corner across the ring
		var across: String = b.entry(b.opposite_corner(i))["type"]
		return 9.0 if across == "start" else 0.0 if across == "portal" else 1.0 + 0.7 * worth[across]
	var v: float = worth[piece]
	if piece == "battery":
		v += BATTERY_GUN * (b.battery_guns(i, false).size() + b.battery_guns(i, true).size()) / 2.0
	return v

## The best use of a level-up: {card, target, second, value}.
func _level_pick(c: Combat, swaps: bool) -> Dictionary:
	var b := c.run.board
	var best := {"value": -1e9}
	for r in c.offer:
		if r == "swap" and not swaps:
			continue
		for id in LevelUp.targets(r, b, b.player_id):
			for second in (LevelUp.swap_partners(b, id) if r == "swap" else [-1]):
				if r == "swap" and second < id:
					continue   # the same pair the other way round
				var v := _level_value(b, r, id, second)
				if v > best["value"]:
					best = {"card": r, "target": id, "second": second, "value": v}
	return best

func _level_value(b: Board, r: String, id: int, second: int) -> float:
	var e: Dictionary = b.entries[b.index_of(id)]
	match r:
		"upgrade":
			return UPGRADE_WORTH[e["type"]]
		"recruit_archer", "recruit_cannon":   # what the new gun is worth more, and the Primed place it loses
			return likes[LevelUp.RECRUITS[r]] - likes["A"] + (1.0 if e["up"] else 0.0) * (UPGRADE_WORTH[LevelUp.RECRUITS[r]] - UPGRADE_WORTH["A"]) \
				- (1.0 if b.primed(b.index_of(id)) else 0.0)
		"swap":
			var before := _ring_value(b)
			b.swap(id, second)
			var v := _ring_value(b) - before
			b.swap(id, second)
			return v
		"demolish":   # a shorter lap, for the price of the space
			return 1.5 + _set_gain(b, id, "P") - 0.5 * _old_value(b, id)
		"expand":
			return 0.5
	var i := b.index_of(id)
	var ch := b.tower_change(id, LevelUp.TOWERS[r])
	var gain := 0.0
	for f in ch["gained"]: gain += SET_WORTH[f]
	for f in ch["lost"]: gain -= SET_WORTH[f]
	return _tower_value(b, i, LevelUp.TOWERS[r]) - _tower_value(b, i, e["type"]) + gain

## How much an upgrade of each kind is worth to this bot.
const UPGRADE_WORTH := {"A": 3.0, "R": 3.0, "K": 3.0, "L": 2.5, "D": 2.0, "C": 2.0, "H": 2.0}

## What the places of the spaces are worth: sets, primed Attacks and spaces next to an Amplifier.
func _ring_value(b: Board) -> float:
	var v := 0.0
	for i in b.size():
		var e: Dictionary = b.entries[i]
		if e["corner"]:   # one look at the side after each corner
			for f in b.side_sets(i + 1):
				v += SET_WORTH[f]
			continue
		if b.primed(i): v += 1.0
		if b.up_at(i) and not e["up"]: v += 2.0
	return v

## How much a space type is worth to this bot.
func _space_value(t: String, up: bool) -> float:
	var v: float = likes[t]
	return v + (2.0 if up else 0.0)

## How much the bot likes completing (or losing) a set of each family.
const SET_WORTH := {"A": 6.0, "D": 3.0, "C": 3.0}

func _set_gain(b: Board, id: int, type: String) -> float:
	var ch := b.set_change(id, type)
	var v := 0.0
	for f in ch["gained"]: v += SET_WORTH[f]
	for f in ch["lost"]: v -= SET_WORTH[f]
	return v

## How good a place is for `type`: sets first, then a side that already holds the family.
func _place_value(b: Board, id: int, type: String) -> float:
	var v := _set_gain(b, id, type)
	if Board.FAMILY.has(type):
		for i in b.side_indices(b.index_of(id)):
			var e: Dictionary = b.entries[i]
			if e["id"] != id and Board.FAMILY.get(e["type"], "") == Board.FAMILY[type]:
				v += 0.4
	return v

func _best_place(b: Board, type: String, ids: Array, liked: int) -> int:
	var best: int = liked
	var bv := _place_value(b, liked, type) + 1.0
	for id in ids:
		var v := _place_value(b, id, type)
		if v > bv:
			bv = v
			best = id
	return best

func _old_value(b: Board, id: int) -> float:
	var e: Dictionary = b.entries[b.index_of(id)]
	if e["type"] == "P":
		return 0.0
	var v := _space_value(e["type"], e["up"])
	if e["type"] == "C" and b.counts()["C"] <= 2:
		v += 3.0   # keep some Charge
	return v

## The new space after a win: the card and place that add the most, counting what is replaced.
## Skips when nothing would be better than the ring as it is. Returns the card taken, "" if skipped.
func _win_pick(c: Combat) -> String:
	var b := c.run.board
	var full := WinPick.replaces(b)
	var card := ""
	var target := -1
	var bv := 0.0
	for o in c.offer:
		var type := WinPick.type_of(o)
		var ids: Array = WinPick.targets(b) if full else [_best_plot(b, type)]
		for id in ids:
			var v := _space_value(type, WinPick.is_up(o)) + _place_value(b, id, type) - _old_value(b, id)
			if v > bv:
				bv = v
				card = o
				target = id
	if card == "":
		c.skip_win_pick()
		return ""
	c.choose_win_card(card, target)
	return card

## The plot for a new space: where it completes a set, else where the space works best.
func _best_plot(b: Board, type: String) -> int:
	return _best_place(b, type, WinPick.targets(b), _liked_plot(b, type))

func _liked_plot(b: Board, type: String) -> int:
	var tg: Array = WinPick.targets(b)
	for id in tg:
		var a := b.entry(b.index_of(id) - 1)
		var z := b.entry(b.index_of(id) + 1)
		match type:
			"A":   # right after a Charge: primed
				if not a["corner"] and a["type"] == "C": return id
			"X":   # between two ordinary spaces: upgrades both
				if not a["corner"] and a["type"] in Board.UPGRADABLE and not z["corner"] and z["type"] in Board.UPGRADABLE:
					return id
			"C":   # right before an Attack
				if not z["corner"] and z["type"] == "A": return id
	return tg[tg.size() / 2]

## Map bot. --map: "plan" looks at the whole way ahead; "random" takes any space; "rest", "fight" and
## "elite" go for that whenever the next row offers it, "safe" keeps away from Elites.
var map_policy := "plan"
var map_rng := RandomNumberGenerator.new()

## How good a stop is, with hp = the share of max HP the knight would get there with.
func _stop_score(e: Dictionary, hp: float) -> float:
	if e["type"] == "rest":
		return 18.0 if hp < 0.5 else 11.0 if hp < 0.7 else 3.0
	if e["type"] != "fight":
		return 0.0   # the boss
	var s: float = 10.0 - (2.0 if e["enemy"] == "Brute" else 0.0) + {"A": 1.0, "B": 0.5, "C": 0.0, "D": -0.5}[e["kind"]]
	if e["elite"]:
		s += 8.0 if hp >= elite_hp else -15.0
	return s

## The bot takes an Elite with at least this share of its HP.
var elite_hp := 0.9

## This stop and the best way on from it. A fight is taken to cost some HP, a Rest gives some back.
func _way_score(m: MapBoard, id: int, hp: float) -> float:
	var e: Dictionary = m.nodes[id]
	var s := _stop_score(e, hp)
	var after := hp - 0.12 if e["type"] == "fight" else minf(1.0, hp + Balance.REST_HEAL_PCT / 100.0)
	if e["elite"]:
		after -= 0.12
	var best := -1e9
	for j in e["next"]:
		best = maxf(best, _way_score(m, j, after))
	return s + (0.0 if e["next"].is_empty() else 0.7 * best)

func _map_pick(r: RunState) -> int:
	var t: Array = r.map_targets()
	if map_policy == "random":
		return t[map_rng.randi_range(0, t.size() - 1)]
	var best := -1
	var bs := -1e9
	for id in t:
		var e: Dictionary = r.map.nodes[id]
		var sc := _way_score(r.map, id, float(r.hp) / r.max_hp)
		match map_policy:
			"rest": sc += 1000.0 if e["type"] == "rest" else 0.0
			"fight": sc += 1000.0 if e["type"] == "fight" else 0.0
			"elite": sc += 1000.0 if e["elite"] else 0.0
			"safe": sc -= 1000.0 if e["elite"] or not r.map.way_around(id) else 0.0
		if sc > bs:
			bs = sc
			best = id
	return best

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[args.find("--runs") + 1]) if "--runs" in args else 200
	var skip_all := "--skip-picks" in args
	var swaps := not "--no-swaps" in args
	var from := int(args[args.find("--from") + 1]) if "--from" in args else 1
	if "--reroll" in args:
		var m := args[args.find("--reroll") + 1].split(",")
		for k in 3:
			reroll_min[k + 1] = float(m[k])
	var world := args[args.find("--world") + 1] if "--world" in args else "rampart"
	var hero := args[args.find("--hero") + 1] if "--hero" in args else "knight"
	if "--keg-hold" in args:
		keg_hold = float(args[args.find("--keg-hold") + 1])
	if "--kegs" in args:
		keg_policy = args[args.find("--kegs") + 1]
	if "--map" in args:
		map_policy = args[args.find("--map") + 1]
	if "--likes" in args:
		for kv in args[args.find("--likes") + 1].split(","):
			likes[kv.get_slice("=", 0)] = float(kv.get_slice("=", 1))
	if "--worth" in args:   # e.g. --worth shrine=0,forge=8
		for kv in args[args.find("--worth") + 1].split(","):
			worth[kv.get_slice("=", 0)] = float(kv.get_slice("=", 1))
	var only: Array = Array(args[args.find("--towers") + 1].split(",")).map(func(p): return "corner_" + p) \
		if "--towers" in args else []
	var unlocks: Array = []
	if "--unlocks" in args:
		unlocks = Array(args[args.find("--unlocks") + 1].split(","))
		if unlocks == ["all"]:
			unlocks = Milestones.ids()
	var met := {}           # milestone -> runs that met it
	var tower_wins := {}    # tower -> [runs that ended with one, how many of those won]
	var offered := {}       # level-up cards offered and taken
	var leveled := {}
	var picks := {}         # win picks taken, by kind
	var picks_up := 0
	var picks_replaced := 0
	var picks_skipped := 0
	var buffs_total := 0
	var len_total := 0
	var wins := 0
	var fights := 0
	var turns_total := 0
	var levels_total := 0
	var dmg_pass := 0
	var dmg_land := 0
	var cards := 0
	var set_lands := 0
	var with_set := 0       # runs that end with a set, and how many of those won
	var with_set_won := 0
	var sets_total := {"A": 0, "D": 0, "C": 0}
	var hz_end := 0
	var plots_total := 0
	var spaces_total := 0
	var deaths := {}
	var deaths_enemy := {}
	var timeouts := 0
	var rerolls := 0
	var no_token := 0
	var thrown := 0
	var map_moves := 0
	var map_rests := 0
	var elites := 0
	var elite_deaths := 0
	var reached_boss := 0
	var per_enemy := {}   # name -> [fights, turns]
	for seed_i in range(from, from + n):
		map_rng.seed = seed_i
		var r := RunState.new(seed_i, hero, world)
		r.unlocks_at_start = unlocks
		var guard := 0
		while r.phase != "victory" and r.phase != "defeat" and guard < 20000:
			guard += 1
			match r.phase:
				"map":
					map_moves += 1
					r.map_move(_map_pick(r))
				"rest":
					r.continue_after_rest()
				"fight":
					var c := r.combat
					if c.phase == "roll":
						if r.tokens == 0: no_token += 1
						c.roll()
					elif c.phase == "pick":
						if _should_reroll(c):
							c.reroll()
							rerolls += 1
						var kt := _keg_pick(c)
						if kt >= 0:
							c.throw_keg(kt)
							thrown += 1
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
					elif c.phase == "win_pick":
						var full := WinPick.replaces(r.board)
						var got := ""
						if skip_all:
							c.skip_win_pick()
						else:
							got = _win_pick(c)
						if got == "":
							picks_skipped += 1
						else:
							var kn := WinPick.kind_name(WinPick.kind_of(got))
							picks[kn] = picks.get(kn, 0) + 1
							if WinPick.is_up(got): picks_up += 1
							if full: picks_replaced += 1
					elif c.phase == "reward":
						if not only.is_empty() and not c.tower_due:
							_replace_towers(c, only)
						for o in c.offer: offered[o] = offered.get(o, 0) + 1
						var lp := _level_pick(c, swaps)
						if c.tower_due and lp["value"] <= 0.0:
							c.skip_tower()
							continue
						leveled[lp["card"]] = leveled.get(lp["card"], 0) + 1
						c.choose_reward(lp["card"], lp["target"], lp["second"])
					else:
						if c.phase == "won" and not c.is_boss and (c.rewards_left() > 0 or not c.win_picked):
							r.finish_fight()   # opens the new space, then the rewards
							continue
						fights += 1
						if c.is_elite:
							elites += 1
							if c.phase == "lost": elite_deaths += 1
						turns_total += c.turns
						levels_total += c.levels_gained
						dmg_pass += c.dmg_pass
						dmg_land += c.dmg_land
						cards += c.cards_drawn
						set_lands += c.set_landings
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
		for id in r.milestones: met[id] = met.get(id, 0) + 1
		if r.map.path[-1] == r.map.boss_id(): reached_boss += 1
		if r.phase == "victory":
			wins += 1
		elif r.phase == "defeat":
			var key := "%s (fight %d)" % [r.death_enemy, r.death_fight]
			deaths[key] = deaths.get(key, 0) + 1
			deaths_enemy[r.death_enemy] = deaths_enemy.get(r.death_enemy, 0) + 1
		var got_set := false
		for i in r.board.size():
			if r.board.entries[i]["corner"]:   # one look at the side after each corner
				for f in r.board.side_sets(i + 1):
					sets_total[f] += 1
					got_set = true
		for piece in LevelUp.TOWERS.values():
			if r.board.entries.any(func(e): return e["type"] == piece):
				var tw: Array = tower_wins.get(piece, [0, 0])
				tower_wins[piece] = [tw[0] + 1, tw[1] + (1 if r.phase == "victory" else 0)]
		if got_set:
			with_set += 1
			if r.phase == "victory": with_set_won += 1
		var cnt := r.board.counts()
		plots_total += cnt["P"]
		spaces_total += r.board.space_count() - cnt["P"]
		buffs_total += cnt["R"] + cnt["X"] + cnt["K"] + cnt["H"] + cnt["L"]
		len_total += r.board.size()
	var f: float = max(fights, 1)
	var dead := n - wins
	print("runs: %d  seeds %d..%d" % [n, from, from + n - 1])
	print("win rate: %.1f%%" % (100.0 * wins / n))
	if hero == "witch":
		print("kegs thrown per fight: %.2f" % (thrown / f))
	print("avg turns per fight: %.2f" % (turns_total / f))
	print("avg level-ups per fight: %.2f" % (levels_total / f))
	print("avg damage taken per fight: %.2f (passing %.2f, landing %.2f)" % [(dmg_pass + dmg_land) / f, dmg_pass / f, dmg_land / f])
	print("event cards drawn per fight: %.2f" % (cards / f))
	print("avg hazards on the board at fight end: %.2f" % (hz_end / f))
	print("avg final board: %.1f plots + %.1f filled spaces (%.1f of them buffs), ring length %.1f" % [float(plots_total) / n,
		float(spaces_total) / n, float(buffs_total) / n, float(len_total) / n])
	var taken := 0
	for k in picks: taken += picks[k]
	print("new spaces after wins: %d taken (%d upgraded, %d replaced a space), %d skipped; by kind %s" % [taken, picks_up,
		picks_replaced, picks_skipped, str(picks)])
	var lt := ""
	for k in ["upgrade"] + LevelUp.RECRUITS.keys() + LevelUp.REARRANGE + LevelUp.TOWERS.keys():
		lt += "  %s %d of %d" % [k, leveled.get(k, 0), offered.get(k, 0)]
	print("level-up cards, taken of offered:" + lt)
	print("sets: %.0f%% of runs end with one (%.0f%% of the won runs); %.2f per run %s; landed on %.2f times per fight" % [
		100.0 * with_set / n, 100.0 * with_set_won / maxi(wins, 1),
		float(sets_total["A"] + sets_total["D"] + sets_total["C"]) / n, str(sets_total), set_lands / f])
	var tws := ""
	for piece in tower_wins:
		tws += "  %s %.1f%% of %d" % [piece, 100.0 * tower_wins[piece][1] / tower_wins[piece][0], tower_wins[piece][0]]
	print("wins of the runs that ended with a tower:" + tws)
	print("runs that met a milestone not unlocked yet: ", met)
	print("timeouts (turn cap): %d" % timeouts)
	print("rerolls per fight: %.2f; turns that started with no token: %.0f%%" % [rerolls / f, 100.0 * no_token / maxi(turns_total, 1)])
	print("map per run: %.2f moves, %.2f rests; reached the boss %d of %d" % [float(map_moves) / n, float(map_rests) / n, reached_boss, n])
	print("elites per run: %.2f; %d fought, %d of those lost" % [float(elites) / n, elites, elite_deaths])
	print("deaths: %d, by enemy: %s" % [dead, str(deaths_enemy)])
	print("boss share of deaths: %.0f%%" % (100.0 * deaths_enemy.get(Enemies.BOSSES[world], 0) / max(dead, 1)))
	print("deaths by enemy/fight: ", deaths)
	var pe_s := ""
	for k in per_enemy:
		pe_s += "%s %.1f  " % [k, float(per_enemy[k][1]) / per_enemy[k][0]]
	print("turns per fight by enemy: ", pe_s)
	var lost_s := ""
	for k in Enemies.DATA:
		if per_enemy.has(k):
			lost_s += "%s %d/%d  " % [k, deaths_enemy.get(k, 0), per_enemy[k][0]]
	print("fights lost by enemy: ", lost_s)
	quit(0)

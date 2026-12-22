class_name RunState
extends RefCounted
## The whole run. phase: "map" "fight" "rest" "victory" "defeat".

var seed_value: int
var rng := RandomNumberGenerator.new()
var hp: int = Balance.PLAYER_HP
var max_hp: int = Balance.PLAYER_HP
var level: int = 1
var charge: int = 0
var block: int = 0
var turns: int = 0
var fights_won: int = 0
var empty_corner_landings: int = 0
var board: Board
var map: MapBoard
var combat: Combat = null
var phase: String = "map"
var map_dice: Array = []
var map_rerolled: bool = false
var message: String = ""
var bag: Array = []
var last_enemy: String = ""
var death_enemy: String = ""
var death_fight: int = 0
var event_deck: Array = []   # event cards left to draw; refilled and shuffled when empty

func _init(seed_in: int = 0) -> void:
	seed_value = seed_in
	rng.seed = seed_in
	board = Board.new()
	map = MapBoard.new(rng)

static func random_seed() -> int:
	var r := RandomNumberGenerator.new()
	r.randomize()
	return r.randi_range(1, 999999)

func heal(n: int) -> int:
	var before := hp
	hp = mini(max_hp, hp + n)
	return hp - before

func add_charge(n: int) -> void:
	charge = mini(Balance.CHARGE_CAP, charge + n)

## Damage through Block. Returns [hp_lost, blocked].
func hurt(n: int) -> Array:
	var soaked := mini(block, n)
	block -= soaked
	hp -= n - soaked
	return [n - soaked, soaked]

## Draw the next event card (no repeats until the deck runs out, then reshuffle).
func draw_card() -> String:
	if event_deck.is_empty():
		event_deck = EventCards.DECK.duplicate()
		for i in range(event_deck.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t = event_deck[i]
			event_deck[i] = event_deck[j]
			event_deck[j] = t
	return event_deck.pop_back()

# ---- map ----
func map_roll() -> Array:
	assert(phase == "map")
	map_dice = [rng.randi_range(1, 6)]
	map_rerolled = false
	return map_dice

func can_map_reroll() -> bool:
	return phase == "map" and map_dice.size() == 1 and not map_rerolled

## Same rule as fights: one free reroll, then either die can be used.
func map_reroll() -> Array:
	assert(can_map_reroll())
	map_dice = [map_dice[0], rng.randi_range(1, 6)]
	map_rerolled = true
	return map_dice

func map_move(steps: int) -> void:
	assert(phase == "map")
	map_dice = []
	map.pos = map.target(steps)
	var t: String = map.entries[map.pos]["type"]
	match t:
		"entrance":
			message = "Back at the Entrance. Nothing happens."
		"fight":
			_start_fight(_next_enemy())
		"rest":
			var h := heal(max_hp * Balance.REST_HEAL_PCT / 100)
			map.clear_here()
			message = "You rest and heal %d HP." % h
			phase = "rest"

func _next_enemy() -> String:
	if bag.is_empty():
		bag = Enemies.NORMAL.duplicate()
		for i in range(bag.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t = bag[i]
			bag[i] = bag[j]
			bag[j] = t
	return bag.pop_back()

func _start_fight(name: String) -> void:
	combat = Combat.new(self, name, fights_won)
	if name == Enemies.BOSS:
		combat.log = "The Warden blocks the way! Roll the die."
	else:
		combat.log = "A %s appears. Roll the die." % name
	last_enemy = name
	phase = "fight"

func continue_after_rest() -> void:
	_after_clear()

func _after_clear() -> void:
	if map.boss_in() == 0:
		message = "The Warden blocks the way!"
		_start_fight(Enemies.BOSS)
	else:
		phase = "map"

## Call when combat.phase is "won" or "lost". After a won normal fight with banked levels it
## first switches the combat to "reward"; call again once the rewards are picked.
func finish_fight() -> void:
	var c := combat
	if c.phase == "reward":
		return
	if c.phase == "won" and not c.is_boss and hp > 0 and c.begin_rewards():
		return
	charge = 0
	block = 0
	if c.phase == "lost" or hp <= 0:
		death_enemy = c.enemy_name
		death_fight = fights_won + 1
		phase = "defeat"
	elif c.is_boss:
		fights_won += 1
		phase = "victory"
	else:
		fights_won += 1
		map.clear_here()
		combat = null
		_after_clear()

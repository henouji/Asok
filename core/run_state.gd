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
var message: String = ""
var bag: Array = []
var last_enemy: String = ""
var death_enemy: String = ""
var death_fight: int = 0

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

# ---- map ----
func map_roll() -> Array:
	assert(phase == "map")
	map_dice = [rng.randi_range(1, 6), rng.randi_range(1, 6)]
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
		combat.log = "The Warden blocks the way! Roll the dice."
	else:
		combat.log = "A %s appears. Roll the dice." % name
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

## Call when combat.phase is "won" or "lost".
func finish_fight() -> void:
	var c := combat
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

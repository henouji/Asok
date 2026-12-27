class_name RunState
extends RefCounted
## The whole run. phase: "map" "fight" "rest" "victory" "defeat".

var seed_value: int
var rng := RandomNumberGenerator.new()
var hero: String = "knight"   # the character (see Heroes)
var world: String = "rampart"   # where the run is played (see Worlds)
var hp: int = Balance.PLAYER_HP
var max_hp: int = Balance.PLAYER_HP
var level: int = 1
var charge: int = 0
var block: int = 0
var tokens: int = Balance.TOKENS_START   # reroll tokens, kept between fights
var turns: int = 0
var fights_won: int = 0
var empty_corner_landings: int = 0
var board: Board
var map: MapBoard
var combat: Combat = null
var phase: String = "map"
var message: String = ""
var last_enemy: String = ""
var death_enemy: String = ""
var death_fight: int = 0
var death_by: String = ""    # the trap that did it, e.g. "Spikes"
var death_landed: bool = false   # landed on it, or passed it
var unlocks_at_start: Array = []   # what the player had unlocked when the run began (ids); it decides the Tower cards
var milestones: Array = []   # tower milestones met in this run (ids, see Milestones)
var training: bool = false   # the practice game (see Training)
var lessons: Array = []      # what the tutorial has said already
var loaded_dice: Array = []  # the next dice, set in advance; the event space waits until they are used up
var unlocked: Array = []     # what winning this run unlocked for the first time (see Unlocks)
var event_deck: Array = []   # event cards left to draw; refilled and shuffled when empty

func _init(seed_in: int = 0, hero_in: String = "knight", world_in: String = "rampart") -> void:
	seed_value = seed_in
	hero = hero_in
	world = world_in
	max_hp = Heroes.DATA[hero]["hp"]
	hp = max_hp
	rng.seed = seed_in
	board = Board.new()
	map = MapBoard.new(rng, world)
	board.freeze_sides(Worlds.DATA[world]["ice"], rng)

static func random_seed() -> int:
	var r := RandomNumberGenerator.new()
	r.randomize()
	return r.randi_range(1, 999999)

func heal(n: int) -> int:
	var before := hp
	hp = mini(max_hp, hp + n)
	return hp - before

func add_charge(n: int) -> void:
	charge = maxi(charge, mini(board.charge_cap(), charge + n))   # a lost Charge set takes none away

func add_tokens(n: int) -> void:
	tokens = mini(Balance.TOKEN_CAP, tokens + n)

## Damage through Block. Returns [hp_lost, blocked].
func hurt(n: int) -> Array:
	var soaked := mini(block, n)
	block -= soaked
	hp -= n - soaked
	if training:   # nobody falls in the practice game
		hp = maxi(hp, 1)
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
## The spaces you can move to: the ones linked from where you stand, in the next row.
func map_targets() -> Array:
	if phase != "map":
		return []
	return map.nodes[map.pos]["next"]

## Moves to one of map_targets() and starts its encounter.
func map_move(id: int) -> void:
	assert(phase == "map" and map_targets().has(id))
	match map.move_to(id):
		"fight":
			_start_fight(map.nodes[id]["enemy"], map.nodes[id]["elite"])
		"boss":
			_start_fight(map.nodes[id]["enemy"])
			message = "The %s blocks the way!" % last_enemy
			combat.is_boss = true
		"rest":
			var h := heal(max_hp * Balance.REST_HEAL_PCT / 100)
			map.clear_here()
			message = "You rest and heal %d HP." % h
			phase = "rest"

func _start_fight(name: String, elite: bool = false) -> void:
	if training:
		loaded_dice = Training.DICE.get(map.row_of(map.pos), []).duplicate()
	combat = Combat.new(self, name, map.depth(map.pos), elite)
	if combat.is_boss:
		combat.log = "The %s blocks the way! Roll the die." % name
	else:
		combat.log = "%s %s appears. Roll the die." % ["An Elite" if elite else "An" if name[0] in "AEIOU" else "A", name]
	last_enemy = name
	phase = "fight"

func continue_after_rest() -> void:
	phase = "map"

## Call when combat.phase is "won" or "lost". After a won normal fight it first switches the combat
## to "win_pick" (a new space), then, with banked levels, to "reward"
## (an Elite's tower comes first there); call again after each.
func finish_fight() -> void:
	var c := combat
	if c.phase == "win_pick" or c.phase == "reward":
		return
	if c.phase == "won" and not c.is_boss and hp > 0:
		if c.begin_win_pick(map.nodes[map.pos]["kind"]) or c.begin_rewards():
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
		phase = "map"

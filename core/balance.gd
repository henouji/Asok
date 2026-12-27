class_name Balance
extends RefCounted
## Every number of the game in one place.

const PLAYER_HP := 30
## The witch starts each fight with some Charge, and her Attacks don't use any. Once a turn she can throw a keg (1 Charge) onto a space. It does KEG_DAMAGE when she
## passes or lands there, KEG_GROW more for each turn it has waited, up to KEG_MAX.
const WITCH_HP := 20
const WITCH_START_CHARGE := 1
const KEG_COST := 1
const KEG_DAMAGE := 3
const KEG_GROW := 3
const KEG_MAX := 12
const LEVEL_MAX_HP := 5
const LEVEL_HEAL := 0
const START_LAND_HEAL_PCT := 20
const REST_HEAL_PCT := 30

const ATTACK_BASE := 7
const ATTACK_PER_CHARGE := 5
const ATTACK_UP_BASE := 10
const DEFEND_BLOCK := 6
## Share of your Block that is still there after a landing.
const BLOCK_KEEP_PCT := 50
const DEFEND_UP_BLOCK := 10
const CHARGE_GAIN := 1
const CHARGE_UP_GAIN := 2
const CHARGE_CAP := 3
const NUDGE_COST := 1

## Reroll tokens: a reroll costs one. They carry over between fights.
const TOKENS_START := 2
const TOKEN_CAP := 3
const START_PASS_TOKENS := 1
const START_LAND_TOKENS := 2

## Pass effects of upgraded spaces (plain spaces have none).
const ATTACK_UP_PASS_DAMAGE := 2
const DEFEND_UP_PASS_BLOCK := 2
const CHARGE_UP_PASS_GAIN := 1
## Buff spaces (won after fights). The Cannon and the Ballista have no pass effect.
const ARCHER_PASS_DAMAGE := 3
const ARCHER_LAND_DAMAGE := 8
const ARCHER_UP_PASS_DAMAGE := 5
const ARCHER_UP_LAND_DAMAGE := 12
const CANNON_PER_CHARGE := 10
## A Cannon+ adds this, so it fires without Charge too.
const CANNON_UP_BASE := 8
## Ballista: damage for each space of the move that landed on it.
const BALLISTA_PER_SPACE := 2
const BALLISTA_UP_PER_SPACE := 3
const KITCHEN_PASS_HEAL := 1
const KITCHEN_LAND_HEAL := 5
const KITCHEN_UP_PASS_HEAL := 2
const KITCHEN_UP_LAND_HEAL := 8
## Jam (enemy move): an Amplifier stops working for this many enemy turns.
const JAM_TURNS := 2
## A Primed Attack (an Attack right after a Charge space) keeps this much Charge.
const PRIMED_KEEP := 1

## Hazards: built by enemies on plots. pass/land = damage.
const HAZARDS := {
	"spikes": {"name": "Spikes", "pass": 4, "land": 10},
	"big_spikes": {"name": "Big Spikes", "pass": 5, "land": 14},
	"rot": {"name": "Rot", "pass": 0, "land": 4},
	"ooze": {"name": "Ooze", "pass": 0, "land": 0},
	"wall": {"name": "Wall", "pass": 0, "land": 0},
	# the Frozen Keep's. slide = damage for sliding over it (only on ice)
	"web": {"name": "Frost Web", "pass": 0, "land": 7},
	"snow_wall": {"name": "Snow Wall", "pass": 0, "land": 0},
	"crack": {"name": "Cracked Ice", "pass": 0, "land": 0, "slide": 7},
}
## A Snow Wall melts after this many enemy moves. It goes up this many spaces ahead of where you stand when it is announced.
const SNOW_MELT := 4
const SNOW_AHEAD := [5, 10]
## The Frost Dragon's breath: a whole side of the wall is ice for this many enemy moves.
const BREATH_TURNS := 3
## The Frost Wolf's wind: your next move goes this much further.
const WIND_STEPS := 1
## Traps get stronger with each row of the map, like monster HP.
const TRAP_PER_ROW_PCT := 8
## When every plot is taken the enemy strengthens a hazard instead.
const STRENGTHEN_PASS := 1
const STRENGTHEN_LAND := 3

const LOCK_LANDINGS := 2
const SHOVE_STEPS := 2
## The Hexer curses the space you stand on: it does nothing for this many landings, about one lap.
const CURSE_LANDINGS := 8
## This much damage between a Brute's wind-up and its next move cancels that move; more with each map row.
const STAGGER_DAMAGE := 12
const STAGGER_PER_ROW := 2
## Monster HP grows with each row of the map, whatever you stopped at on the way.
const ENEMY_HP_PER_ROW_PCT := 15

## Event cards
const CARD_SURGE_CHARGE := 2
const CARD_PATCH_HEAL := 6
const CARD_BACK_STEPS := 3
const CARD_DRAW_MORE := 2

const MIN_SPACES := 8
## Rewards never fill or remove these last plots: enemies need somewhere to build.
const KEEP_PLOTS := 2

## Sets: this many spaces of one family on one side make a set. Landing on any of them gives its
## family's bonus on top of the space's own effect (see Board.sets_at).
const SET_SIZE := 3
const SET_ATTACK_DAMAGE := 3
const SET_DEFEND_BLOCK := 3
const SET_CHARGE_GAIN := 1
## A set also works while it stands: with a Defend set, damage your Block stops hits the monster as
## well, and with a Charge set you can hold this much more Charge.
const SET_CHARGE_CAP := 1

## Towers (corner pieces built by level-ups).
const SHRINE_PASS_HEAL := 1
const SHRINE_LAND_HEAL_PCT := 15
const FORGE_PASS_CHARGE := 1
const FORGE_LAND_CHARGE := 1
## Battery: damage per gun, on the side before it when passed, on both sides when landed on.
const BATTERY_PASS_DAMAGE := 2
const BATTERY_LAND_DAMAGE := 4
## Banner: Block when passed, and this many spaces make a set on the sides next to it.
const BANNER_PASS_BLOCK := 4
const BANNER_SET_SIZE := 2
## Wizard: damage, and as much again for each Charge you hold; none of it is spent.
const WIZARD_PASS_DAMAGE := 3
const WIZARD_LAND_DAMAGE := 7
## Cauldron: damage when passed. Landing sets the enemy on fire: BURN_DAMAGE before each of its next
## BURN_TURNS moves.
const CAULDRON_PASS_DAMAGE := 2
const BURN_DAMAGE := 4
const BURN_TURNS := 3
## Dragon Roost: damage when landed on, once per fight.
const ROOST_LAND_DAMAGE := 25
## Towers unlocked by milestones (see Milestones).
## Catapult: damage for each trap it throws back at the monster.
const CATAPULT_DAMAGE := 2
## Frost: damage when passed, and turns the monster loses when you land on it.
const FROST_PASS_DAMAGE := 4
const FROST_TURNS := 2
## Storm Spire: damage for each trap on the ring.
const STORM_PASS_DAMAGE := 2
const STORM_LAND_DAMAGE := 5
## Traps that have to stand when a fight is won to unlock the Storm Spire.
const MILESTONE_TRAPS := 5

## Level-ups (see LevelUp): how likely each Rearrange card is.
const REARRANGE_WEIGHT := {"swap": 50, "demolish": 25, "expand": 25}
## How often the first card is a Recruit (an Attack becomes an Archer or a Cannon) instead of an Upgrade.
const RECRUIT_PCT := 50

## The pick after a won normal fight (see WinPick).
const WIN_CARDS := 3
## Reroll tokens for skipping it.
const SKIP_TOKENS := 1
## Chance that an Attack, Defend or Charge card comes upgraded (+).
const WIN_UPGRADED_PCT := 25
## The kind of space a Fight on the map promises: A Attack, D Defend, C Charge, B a buff. Sums to 100.
const FIGHT_KIND_PCT := {"A": 35, "D": 25, "C": 15, "B": 25}

## Start layout, per side: A=Attack D=Defend C=Charge .=plot (6 A, 4 D, 3 C, 7 plots)
const START_SIDES := ["A.DC.", "AD.A.", ".CAD.", "A.DCA"]

## The map: rows of spaces between the Entrance and the boss, 2 and 3 wide in turn. Each move
## goes one row on, so this is also the number of encounters before the boss.
const MAP_ROWS := 5
## Rests: none before this row; from it on, each row has this chance of holding one Rest.
const MAP_REST_FROM_ROW := 2
const MAP_REST_CHANCE_PCT := 45
## Elites: a tougher monster that gives a tower on top of the usual reward. None before this row; from
## it on, each row has this chance of one. There is always at least one, and always a way around them.
const MAP_ELITE_FROM_ROW := 3
const MAP_ELITE_CHANCE_PCT := 45
const ELITE_HP_PCT := 150
## Traps an Elite has already built when the fight starts, and towers to choose from for beating it.
const ELITE_TRAPS := 1
const ELITE_TOWER_CARDS := 2
## Chance that a link into or out of a row's middle space is left out, so not every space forks.
const MAP_DROP_LINK_PCT := 35
const BOT_TURN_CAP := 200

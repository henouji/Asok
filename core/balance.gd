class_name Balance
extends RefCounted
## Every number of the game in one place.

const PLAYER_HP := 40
const LEVEL_MAX_HP := 5
const LEVEL_HEAL := 5
const START_LAND_HEAL_PCT := 20
const REST_HEAL_PCT := 30

const ATTACK_BASE := 5
const ATTACK_PER_CHARGE := 5
const ATTACK_UP_BASE := 8
const DEFEND_BLOCK := 6
const DEFEND_UP_BLOCK := 10
const CHARGE_GAIN := 1
const CHARGE_UP_GAIN := 2
const CHARGE_CAP := 3
const NUDGE_COST := 1

const ROT_DAMAGE := 2
const LOCK_LANDINGS := 2
const SHOVE_STEPS := 2
const ENEMY_HP_PER_CLEAR_PCT := 10

const MIN_SPACES := 8
## Start layout, per side, A=Attack D=Defend C=Charge (5 A, 4 D, 3 C)
const START_SIDES := ["ADC", "ADA", "CDA", "ADC"]

const MAP_FIGHTS := 6
const MAP_RESTS := 2
const BOSS_AFTER_CLEARS := 5
const BOT_TURN_CAP := 200

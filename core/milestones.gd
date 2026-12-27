class_name Milestones
extends RefCounted
## The goals that unlock towers (the entries with a "card" in Unlocks.LIST). They are looked at when a fight is
## won, and count at once, also in a run that is lost later. The new tower joins the Tower cards from the next
## run on, so that the cards of a run never change halfway.

static func ids() -> Array:
	return Unlocks.LIST.keys().filter(func(id): return Unlocks.LIST[id].has("card"))

## Whether the fight just won meets this one.
static func is_met(id: String, c: Combat) -> bool:
	match id:
		"tower_frost": return c.dmg_pass + c.dmg_land == 0
		"tower_storm": return c.hazards_at_end >= Balance.MILESTONE_TRAPS
		"tower_catapult": return c.is_elite
		"tower_portal": return c.is_boss and c.run.board.empty_corner_ids().is_empty()
	return false

## Tower cards that are still locked for someone with these unlocks.
static func locked_cards(unlocks: Array) -> Array:
	return ids().filter(func(id): return not id in unlocks).map(func(id): return Unlocks.LIST[id]["card"])

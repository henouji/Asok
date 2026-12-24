class_name EventCards
extends RefCounted
## The fixed deck of 10 event cards. The run keeps the shuffled deck (RunState.event_deck).

const DECK := ["advance_start", "express", "double_step", "sweep", "surge", "patch",
	"go_back", "teleport", "draw_two", "frenzy"]

static func title(c: String) -> String:
	match c:
		"advance_start": return "Advance to Start"
		"express": return "Express"
		"double_step": return "Double Step"
		"sweep": return "Sweep"
		"surge": return "Surge"
		"patch": return "Patch"
		"go_back": return "Go Back %d" % Balance.CARD_BACK_STEPS
		"teleport": return "Teleport"
		"draw_two": return "Draw Two"
		"frenzy": return "Frenzy"
	return c

static func text(c: String) -> String:
	match c:
		"advance_start": return "Move forward to Start and land on it."
		"express": return "Move forward to the next Attack space."
		"double_step": return "Next turn: move twice. Each move gets its own roll."
		"sweep": return "Remove every hazard on this side."
		"surge": return "+%d Charge." % Balance.CARD_SURGE_CHARGE
		"patch": return "Heal %d." % Balance.CARD_PATCH_HEAL
		"go_back": return "Move back %d spaces. Nothing triggers." % Balance.CARD_BACK_STEPS
		"teleport": return "Jump to a random space and land there."
		"draw_two": return "Draw %d more cards." % Balance.CARD_DRAW_MORE
		"frenzy": return "The enemy makes its next move now."
	return ""

## What the card does, in glyphs (see scenes/glyph.gd).
static func glyphs(c: String) -> String:
	match c:
		"advance_start": return "{go}{start}"
		"express": return "{go}{hit}"
		"double_step": return "{turn}{die}{die}"
		"sweep": return "{spikes}{rot}{ooze}{no}"
		"surge": return "+%d{keg}" % Balance.CARD_SURGE_CHARGE
		"patch": return "+%d{heart}" % Balance.CARD_PATCH_HEAL
		"go_back": return "{back}%d" % Balance.CARD_BACK_STEPS
		"teleport": return "{go}{space}?"
		"draw_two": return "+%d{card}" % Balance.CARD_DRAW_MORE
		"frenzy": return "{skull}{go}"
	return ""

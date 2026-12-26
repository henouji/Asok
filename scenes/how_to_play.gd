class_name HowToPlay
extends Overlay
## The rules in a few lines, a glyph beside each, and the key to the glyphs.

var main = null   # set on the main menu only: the practice game can be started from there

const LINES := [
	["die", "Roll, then march that many spaces along the wall."],
	["land", "The space you land on is your move: fire a cannon, take cover, load powder."],
	["spikes", "Monsters build traps on broken plots. Passing one hurts a little, landing hurts a lot."],
	["token", "Spend a reroll token to roll again, then use either die."],
	["level", "Every lap past Start banks a level and earns a token."],
	["chest", "Win a fight to add a space to your ring: your board is your deck."],
	["crown", "Beat the Warden at the end of the map."],
]
const LINE_H := 40.0

func _ready() -> void:
	title = "How to play"
	box = Rect2(210, 30, 860, 660)
	var b := close_button("Got it")
	if main != null:
		b.position.x += 120
		ToyTheme.plain(UI.button(self, "Practice game", Rect2(b.position - Vector2(240, 0), b.size), main.start_training))

func _draw() -> void:
	super()
	var y := box.position.y + 86
	for l in LINES:
		Glyph.draw(self, l[0], Vector2(box.position.x + 54, y + 13), 32)
		UI.text(self, l[1], Vector2(box.position.x + 86, y), 18, UI.TEXT)
		y += LINE_H
	Pnt.rect(self, Rect2(box.position.x + 36, y + 6, box.size.x - 72, 2), Color(UI.EDGE, 0.2))
	UI.key(self, Rect2(box.position.x + 40, y + 22, box.size.x - 60, 180))

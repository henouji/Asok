class_name UnlocksPanel
extends Overlay
## Everything in Unlocks.LIST: what the player has, and how to earn the rest.

const ROW := 84.0
const PIC := 76.0

func _ready() -> void:
	title = "Unlocks"
	var h := 88.0 + ROW * Unlocks.LIST.size() + 96.0
	box = Rect2(290, (720.0 - h) / 2.0, 700, h)
	close_button("Done")

func _draw() -> void:
	super()
	var y := box.position.y + 84
	for id in Unlocks.LIST:
		var u: Dictionary = Unlocks.LIST[id]
		var have := Unlocks.has(id)
		var x := box.position.x + 40
		Pnt.rrect(self, Rect2(x, y, box.size.x - 80, ROW - 8), 14, Color("#fff1c2") if have else Color(UI.EDGE, 0.1))
		var pic := Rect2(x + 14, y, PIC, PIC)
		Pnt.icon(self, UI.model_image(u["model"], int(PIC * 2)), pic, 1.0 if have else 0.35)
		if not have:
			Glyph.draw(self, "lock", pic.get_center(), 30)
		UI.text(self, u["name"], Vector2(x + 108, y + 8), 24, UI.TEXT if have else UI.DIM)
		UI.text(self, _line(id, u), Vector2(x + 108, y + 41), 17, UI.TEXT)
		if have:
			Glyph.draw(self, "ok", Vector2(box.end.x - 72, y + ROW / 2.0 - 4), 30)
		y += ROW

## What a tower does once you have it, else how to earn it.
func _line(id: String, u: Dictionary) -> String:
	if Unlocks.has(id) and u.has("card"):
		return preload("res://scenes/fight_screen.gd").card_text(u["card"])
	return u["how"] + "."

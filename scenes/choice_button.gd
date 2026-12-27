class_name ChoiceButton
extends ToyButton
## One result of a roll as a big button: the die's number, what the move gives, and what it costs.

var number := ""
var gain := ""
var cost := ""
var cost_ink := UI.GOOD_INK
var lit := false:      # the mouse is on the space it leads to
	set(v):
		if v != lit:
			lit = v
			queue_redraw()

func _draw() -> void:
	super()
	if lit:
		Pnt.rrect(self, Rect2(4, 4, size.x - 8, size.y - 8), 12, Color(1, 1, 1, 0.35))
	var face := Rect2(14, 13, 54, 54)
	Pnt.rrect(self, face, 13, UI.EDGE)
	Pnt.rrect(self, face.grow(-3), 10, Color("#fffdf6"))
	_fit(number, face.get_center(), 36, UI.TEXT, face.size.x - 10)
	var x := (face.end.x + size.x) / 2.0
	var room := size.x - face.end.x - 24
	_fit(gain, Vector2(x, 27), 29, UI.TEXT, room)
	_fit(cost, Vector2(x, 56), 21, cost_ink, room)

## Text centred at `at`, smaller if it is wider than `room`.
func _fit(s: String, at: Vector2, px: int, ink: Color, room: float) -> void:
	while px > 12 and UI.text_w(s, px) > room:
		px -= 1
	UI.text_c(self, s, at, px, ink)

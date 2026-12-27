class_name UnlockPanel
extends Overlay
## "Unlocked!": what a finished run earned, one panel after another. All of it comes from Unlocks.LIST.

var ids: Array = []

func _ready() -> void:
	title = "Unlocked!"
	box = Rect2(420, 130, 440, 460)
	Sfx.play("level_up")
	UI.button(self, "Got it", Rect2(box.get_center().x - 110, box.end.y - 86, 220, 60), _next)

func _next() -> void:
	ids = ids.slice(1)
	if ids.is_empty():
		close()
	else:
		Sfx.play("level_up")
		queue_redraw()

func _draw() -> void:
	super()
	if ids.is_empty():
		return
	var d: Dictionary = Unlocks.LIST[ids[0]]
	var x := box.get_center().x
	Pnt.image(self, UI.model_image(d["model"], 180), Vector2(x - 90, box.position.y + 76))
	UI.text_c(self, d["name"], Vector2(x, box.position.y + 284), 32, UI.TEXT)
	UI.text_c(self, "{ok} " + d["how"], Vector2(x, box.position.y + 318), 18, UI.GOOD_INK)
	UI.text_c(self, d["text"], Vector2(x, box.position.y + 348), 19, UI.TEXT)

class_name ToyButton
extends Button
## A big toy button that squashes a little and clicks when pressed.

var glyphs := ""   # a label with glyphs in it, drawn here instead of `text`

func _draw() -> void:
	if glyphs != "":
		UI.text_c(self, glyphs, size / 2.0, get_theme_font_size("font_size"), UI.TEXT)

func _ready() -> void:
	resized.connect(func(): pivot_offset = size / 2.0)
	pivot_offset = size / 2.0
	pressed.connect(Sfx.play.bind("click"))
	button_down.connect(func():
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2(1.06, 0.88), 0.06))
	button_up.connect(func():
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT))

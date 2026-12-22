class_name ToyButton
extends Button
## A big toy button that squashes a little when pressed.

func _ready() -> void:
	resized.connect(func(): pivot_offset = size / 2.0)
	pivot_offset = size / 2.0
	button_down.connect(func():
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2(1.06, 0.88), 0.06))
	button_up.connect(func():
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT))

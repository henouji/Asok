class_name ToyButton
extends Button
## A big toy button that squashes a little and clicks when pressed.

var glyphs := ""   # a label with glyphs in it, drawn here instead of `text`

## Light along the top edge and shade along the bottom, so that it stands up from the screen.
func _draw() -> void:
	if not disabled:
		draw_style_box(_strip(Color(1, 1, 1, 0.4), 3), Rect2(13, 6, size.x - 26, 5))
		draw_style_box(_strip(Color(0.23, 0.13, 0.05, 0.16), 12, true), Rect2(3, size.y - 15, size.x - 6, 12))
	if glyphs != "":
		UI.text_c(self, glyphs, size / 2.0, get_theme_font_size("font_size"), UI.TEXT)

static func _strip(col: Color, radius: int, low: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	if low:
		sb.corner_radius_top_left = 0
		sb.corner_radius_top_right = 0
	return sb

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

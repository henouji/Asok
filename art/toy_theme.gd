class_name ToyTheme
extends RefCounted
## The one shared Godot Theme (built in code, in this one place): bold rounded font, thick
## rounded buttons with a dark outline and a drop shadow, bright fills. main.gd sets it on the
## root, so every screen uses it.

static func make() -> Theme:
	var t := Theme.new()
	t.default_font = UI.bold()
	t.default_font_size = 20
	t.set_stylebox("normal", "Button", _box(UI.GOLD))
	t.set_stylebox("hover", "Button", _box(UI.GOLD.lightened(0.25)))
	t.set_stylebox("pressed", "Button", _box(UI.GOLD.darkened(0.12), 2))
	t.set_stylebox("disabled", "Button", _box(Color("#d8d4cc")))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", UI.TEXT)
	t.set_color("font_disabled_color", "Button", UI.DIM)
	var le := _box(UI.PANEL)
	le.content_margin_left = 14
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", _box(Color("#fffdf6")))
	t.set_color("font_color", "LineEdit", UI.TEXT)
	t.set_color("font_placeholder_color", "LineEdit", UI.DIM)
	t.set_color("caret_color", "LineEdit", UI.TEXT)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "CheckBox", UI.TEXT)
	t.set_stylebox("normal", "CheckBox", _box(UI.PANEL))
	t.set_stylebox("hover", "CheckBox", _box(Color("#fffdf6")))
	t.set_stylebox("pressed", "CheckBox", _box(UI.PANEL))
	t.set_stylebox("hover_pressed", "CheckBox", _box(Color("#fffdf6")))
	t.set_stylebox("focus", "CheckBox", StyleBoxEmpty.new())
	t.set_stylebox("panel", "TooltipPanel", _box(UI.PANEL))
	t.set_color("font_color", "TooltipLabel", UI.TEXT)
	t.set_font_size("font_size", "TooltipLabel", 17)
	return t

## A chunky rounded box. sink = shadow height (smaller when pressed).
static func _box(fill: Color, sink: int = 5) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = UI.EDGE
	sb.shadow_color = Color(0.1, 0.12, 0.25, 0.28)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(0, sink)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	sb.anti_aliasing = true
	return sb

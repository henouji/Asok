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
	t.set_stylebox("focus", "Button", _ring())   # only the keyboard shows it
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
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		t.set_stylebox(st, "CheckBox", StyleBoxEmpty.new())
	t.set_stylebox("focus", "CheckBox", _ring())
	t.set_icon("unchecked", "CheckBox", _svg(BOX, 28))
	t.set_icon("checked", "CheckBox", _svg(BOX + TICK, 28))
	t.set_color("font_color", "Label", UI.TEXT)
	t.set_stylebox("slider", "HSlider", _track(Color("#d8d4cc")))
	t.set_stylebox("grabber_area", "HSlider", _track(UI.GOLD))
	t.set_stylebox("grabber_area_highlight", "HSlider", _track(UI.GOLD.lightened(0.25)))
	for g in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(g, "HSlider", _svg(KNOB, 28))
	t.set_stylebox("panel", "TooltipPanel", _box(UI.PANEL))
	t.set_color("font_color", "TooltipLabel", UI.TEXT)
	t.set_font_size("font_size", "TooltipLabel", 17)
	return t

const BOX := "<rect x='3' y='3' width='26' height='26' rx='7' fill='#ffffff' stroke='#3a3550' stroke-width='3'/>"
const TICK := "<path d='M9 16l5 6 9-12' stroke='#3fb35a' stroke-width='5' fill='none' stroke-linecap='round' stroke-linejoin='round'/>"
const KNOB := "<circle cx='16' cy='16' r='13' fill='#fff8ea' stroke='#3a3550' stroke-width='3'/>"

## A small picture for a control, from the inside of a 32 x 32 SVG.
static func _svg(art: String, px: int) -> Texture2D:
	var im := Image.new()
	im.load_svg_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='32' height='32' viewBox='0 0 32 32'>%s</svg>" % art, px / 32.0)
	return ImageTexture.create_from_image(im)

static func _track(fill: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(7)
	sb.set_border_width_all(2)
	sb.border_color = UI.EDGE
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	return sb

## The outline of the button the keyboard is on.
static func _ring() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.set_corner_radius_all(20)
	sb.set_border_width_all(4)
	sb.border_color = Color.WHITE
	sb.set_expand_margin_all(4)
	return sb

## A cream button, for the choices beside the main (gold) one.
static func plain(b: Button) -> void:
	b.add_theme_stylebox_override("normal", _box(UI.PANEL))
	b.add_theme_stylebox_override("hover", _box(Color("#fff1c2")))
	b.add_theme_stylebox_override("pressed", _box(Color("#efe4c8"), 2))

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

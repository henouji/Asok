class_name UI
extends RefCounted
## Small drawing helpers shared by the screens (default font, plain shapes).

const BG := Color(0.11, 0.12, 0.15)
const PANEL := Color(0.17, 0.18, 0.23)
const TEXT := Color(0.93, 0.93, 0.95)
const DIM := Color(0.6, 0.62, 0.68)
const COL_A := Color(0.82, 0.3, 0.3)
const COL_D := Color(0.3, 0.5, 0.85)
const COL_C := Color(0.6, 0.4, 0.85)
const GOLD := Color(1.0, 0.85, 0.2)
const NUDGE := Color(0.35, 0.8, 1.0)
const GOOD := Color(0.4, 0.9, 0.5)

static func text(ci: CanvasItem, s: String, pos: Vector2, size: int = 18, col: Color = TEXT) -> void:
	var f := ThemeDB.fallback_font
	ci.draw_string(f, pos + Vector2(0, f.get_ascent(size)), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

static func text_c(ci: CanvasItem, s: String, center: Vector2, size: int = 18, col: Color = TEXT) -> void:
	var f := ThemeDB.fallback_font
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var h := f.get_height(size)
	ci.draw_string(f, Vector2(center.x - w / 2.0, center.y - h / 2.0 + f.get_ascent(size)), s,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

static func wrapped(ci: CanvasItem, s: String, rect: Rect2, size: int = 18, col: Color = TEXT) -> void:
	var f := ThemeDB.fallback_font
	ci.draw_multiline_string(f, rect.position + Vector2(0, f.get_ascent(size)), s,
		HORIZONTAL_ALIGNMENT_LEFT, rect.size.x, size, -1, col)

static func bar(ci: CanvasItem, rect: Rect2, frac: float, col: Color, label: String) -> void:
	ci.draw_rect(rect, Color(0.07, 0.07, 0.09))
	ci.draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(frac, 0, 1), rect.size.y)), col)
	ci.draw_rect(rect, DIM, false, 1.0)
	text_c(ci, label, rect.get_center(), 15)

static func pips(ci: CanvasItem, pos: Vector2, have: int, cap: int) -> void:
	for i in cap:
		var c := pos + Vector2(i * 28 + 10, 10)
		if i < have:
			ci.draw_circle(c, 10, COL_C)
		else:
			ci.draw_arc(c, 10, 0, TAU, 20, DIM, 2.0)

static func button(parent: Control, label: String, rect: Rect2, cb: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.position = rect.position
	b.size = rect.size
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

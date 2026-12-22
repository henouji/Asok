class_name UI
extends RefCounted
## The chunky toy look, shared by every screen: colours, the rounded bold font (Fredoka, OFL,
## art/fonts), rounded panels with a dark outline and a drop shadow, pills, badges and buttons.
## Everything draws through Pnt, so the CPU shots look like the game.

const BG := Color("#a8dcf7")        # daylight sky
const SKY_TOP := Color("#78c2ef")
const PANEL := Color("#fff8ea")     # cream panels
const EDGE := Color("#3a3550")      # dark outline
const TEXT := Color("#2a2838")      # ink (13:1 on cream)
const DIM := Color("#4f4c66")       # secondary ink (7:1 on cream, 5:1 on sky)
const COL_A := Color("#e0523f")     # Attack red
const COL_D := Color("#2f5fb8")     # Defend blue (darkest)
const COL_C := Color("#b48ae8")     # Charge purple (lightest)
const GOLD := Color("#f2b724")
const GOLD_INK := Color("#8a5a00")  # gold-ish text on cream (5.6:1)
const NUDGE := Color("#27a7d8")
const NUDGE_INK := Color("#0d6a93")
const GOOD := Color("#3fb35a")
const GOOD_INK := Color("#1d6e30")
const HURT := Color("#d63a2f")
const HURT_INK := Color("#a3241b")
const BLOCK_INK := Color("#244a91")
const CHARGE_INK := Color("#6a3bb0")

static var _font: Font = null
static var _bold: Font = null

static func font() -> Font:
	if _font == null:
		_font = _variant(500)
	return _font

static func bold() -> Font:
	if _bold == null:
		_bold = _variant(650)
	return _bold

static func _variant(w: int) -> Font:
	var base = load("res://art/fonts/Fredoka.ttf")
	if base == null:
		return ThemeDB.fallback_font
	var fv := FontVariation.new()
	fv.base_font = base
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
	return fv

static func text_w(s: String, size: int, f: Font = null) -> float:
	if f == null:
		f = bold()
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

## Text, top-left at pos. outline > 0 draws a dark rim (for text over the 3D view).
static func text(ci: CanvasItem, s: String, pos: Vector2, size: int = 18, col: Color = TEXT, outline: int = 0, ocol: Color = EDGE) -> void:
	var f := bold()
	var base := pos + Vector2(0, f.get_ascent(size))
	if outline > 0:
		Pnt.string_outline(ci, f, base, s, size, col, outline, ocol)
	else:
		Pnt.string(ci, f, base, s, size, col)

static func text_c(ci: CanvasItem, s: String, center: Vector2, size: int = 18, col: Color = TEXT, outline: int = 0, ocol: Color = EDGE) -> void:
	var f := bold()
	var w := text_w(s, size, f)
	var h := f.get_height(size)
	text(ci, s, Vector2(center.x - w / 2.0, center.y - h / 2.0), size, col, outline, ocol)

static func wrapped(ci: CanvasItem, s: String, rect: Rect2, size: int = 18, col: Color = TEXT) -> void:
	var f := font()
	Pnt.mstring(ci, f, rect.position + Vector2(0, f.get_ascent(size)), s, rect.size.x, size, col)

## A chunky panel: drop shadow, dark outline, bright fill.
static func panel(ci: CanvasItem, r: Rect2, fill: Color = PANEL, radius: float = 18.0, edge: float = 3.0) -> void:
	Pnt.rrect(ci, Rect2(r.position + Vector2(0, 5), r.size), radius, Color(0.1, 0.12, 0.25, 0.22))
	Pnt.rrect(ci, r, radius, EDGE)
	Pnt.rrect(ci, r.grow(-edge), maxf(radius - edge, 2.0), fill)

## A rounded pill bar. trail = the white "lost HP" part (fraction), shown behind the fill.
static func pill(ci: CanvasItem, r: Rect2, frac: float, col: Color, label: String, trail: float = -1.0) -> void:
	var rad := r.size.y / 2.0
	Pnt.rrect(ci, Rect2(r.position + Vector2(0, 4), r.size), rad, Color(0.1, 0.12, 0.25, 0.22))
	Pnt.rrect(ci, r, rad, EDGE)
	var inner := r.grow(-3)
	Pnt.rrect(ci, inner, inner.size.y / 2.0, Color("#4a4560"))
	if trail > frac:
		var tw := maxf(inner.size.x * clampf(trail, 0, 1), inner.size.y)
		Pnt.rrect(ci, Rect2(inner.position, Vector2(tw, inner.size.y)), inner.size.y / 2.0, Color("#fffbe8"))
	if frac > 0.0:
		var w := maxf(inner.size.x * clampf(frac, 0, 1), inner.size.y)
		Pnt.rrect(ci, Rect2(inner.position, Vector2(w, inner.size.y)), inner.size.y / 2.0, col)
		Pnt.rrect(ci, Rect2(inner.position + Vector2(inner.size.y * 0.3, 3), Vector2(maxf(w - inner.size.y * 0.6, 0), inner.size.y * 0.22)), 3, Color(1, 1, 1, 0.35))
	text_c(ci, label, r.get_center(), int(r.size.y * 0.55), Color.WHITE, 2, EDGE)

## A small rounded tag with text (cream, dark outline, coloured ink).
static func badge(ci: CanvasItem, center: Vector2, s: String, ink: Color = TEXT, fill: Color = PANEL, size: int = 16) -> Rect2:
	var w := text_w(s, size) + 18
	var h := size + 12.0
	var r := Rect2(center - Vector2(w, h) / 2.0, Vector2(w, h))
	Pnt.rrect(ci, Rect2(r.position + Vector2(0, 3), r.size), h / 2.0, Color(0.1, 0.12, 0.25, 0.22))
	Pnt.rrect(ci, r, h / 2.0, EDGE)
	Pnt.rrect(ci, r.grow(-2), h / 2.0 - 2, fill)
	text_c(ci, s, center + Vector2(0, 1), size, ink)
	return r

## Charge as crystal pips.
static func pips(ci: CanvasItem, pos: Vector2, have: int, cap: int) -> void:
	for i in cap:
		var c := pos + Vector2(i * 34 + 14, 14)
		var d := PackedVector2Array([c + Vector2(0, -15), c + Vector2(11, 0), c + Vector2(0, 15), c + Vector2(-11, 0)])
		var d2 := PackedVector2Array([c + Vector2(0, -11), c + Vector2(7.5, 0), c + Vector2(0, 11), c + Vector2(-7.5, 0)])
		Pnt.poly(ci, d, EDGE)
		Pnt.poly(ci, d2, COL_C if i < have else Color("#e8e2f2"))
		if i < have:
			Pnt.poly(ci, PackedVector2Array([c + Vector2(0, -11), c + Vector2(3.5, -4), c + Vector2(0, 0), c + Vector2(-3.5, -4)]), Color(1, 1, 1, 0.6))

## Block as a shield badge with the number.
static func shield(ci: CanvasItem, c: Vector2, n: int) -> void:
	var outer := PackedVector2Array([c + Vector2(-17, -18), c + Vector2(17, -18), c + Vector2(17, 2), c + Vector2(0, 20), c + Vector2(-17, 2)])
	var inner := PackedVector2Array([c + Vector2(-13, -14), c + Vector2(13, -14), c + Vector2(13, 0), c + Vector2(0, 15), c + Vector2(-13, 0)])
	Pnt.poly(ci, outer, EDGE)
	Pnt.poly(ci, inner, COL_D if n > 0 else Color("#c9cfdb"))
	text_c(ci, str(n), c + Vector2(0, -2), 18, Color.WHITE if n > 0 else DIM)

static func button(parent: Control, label: String, rect: Rect2, cb: Callable) -> Button:
	var b := ToyButton.new()
	b.text = label
	b.position = rect.position
	b.size = rect.size
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

## Sky gradient behind the 2D screens.
static func sky(ci: CanvasItem) -> void:
	for k in 48:
		var t := k / 47.0
		Pnt.rect(ci, Rect2(0, k * 15, 1280, 16), SKY_TOP.lerp(Color("#d4f0ff"), t))

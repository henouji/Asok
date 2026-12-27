class_name UI
extends RefCounted
## The chunky toy look, shared by every screen: colours, the rounded bold font (Fredoka, OFL,
## art/fonts), rounded panels with a dark outline and a drop shadow, pills, badges and buttons.
## Everything draws through Pnt, so the CPU shots look like the game.

const BG := Color("#a8dcf7")        # daylight sky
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
	var w := 0.0
	for p in Glyph.parts(s):
		w += _glyph_px(size) + GLYPH_GAP if p[1] else f.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	return w

const GLYPH_GAP := 3.0

## How big a glyph is in a line of text of this size.
static func _glyph_px(size: int) -> int:
	return roundi(size * 1.25)

## Text, top-left at pos. outline > 0 draws a dark rim (for text over the 3D view). "{name}" in the
## text draws that glyph (see Glyph).
static func text(ci: CanvasItem, s: String, pos: Vector2, size: int = 18, col: Color = TEXT, outline: int = 0, ocol: Color = EDGE) -> void:
	var f := bold()
	var base := pos + Vector2(0, f.get_ascent(size))
	for p in Glyph.parts(s):
		if p[1]:
			var px := _glyph_px(size)
			Glyph.draw(ci, p[0], Vector2(base.x + px / 2.0, pos.y + f.get_height(size) / 2.0), px, col.a)
			base.x += px + GLYPH_GAP
			continue
		if outline > 0:
			Pnt.string_outline(ci, f, base, p[0], size, col, outline, ocol)
		else:
			Pnt.string(ci, f, base, p[0], size, col)
		base.x += f.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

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

## A label with glyphs in it is drawn by the button itself; tip is the words, shown on hover.
static func button(parent: Control, label: String, rect: Rect2, cb: Callable, tip: String = "") -> Button:
	var b := ToyButton.new()
	if "{" in label:
		b.glyphs = label
	else:
		b.text = label
	b.tooltip_text = tip
	b.position = rect.position
	b.size = rect.size
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

const HELP := Rect2(16, 660, 44, 44)

## The "?" at the bottom left. With the mouse on it, it opens a panel with the lines of words given
## and the key to the glyphs.
static func help(ci: CanvasItem, mouse: Vector2, lines: Array) -> void:
	var over := HELP.has_point(mouse)
	panel(ci, HELP, Color("#fff1c2") if over else PANEL, 22)
	text_c(ci, "?", HELP.get_center(), 26, TEXT)
	if not over:
		return
	var w := 640.0
	var f := font()
	lines = lines.map(Touch.words)
	var heights: Array = lines.map(func(s): return f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, w - 44, 17).y + 8.0)
	var total: float = heights.reduce(func(a, b): return a + b, 0.0)
	var r := Rect2(HELP.position.x, HELP.position.y - 14 - total - 208, w, total + 208)
	panel(ci, r)
	var y := r.position.y + 16
	for k in lines.size():
		wrapped(ci, lines[k], Rect2(r.position.x + 22, y, w - 44, heights[k]), 17, TEXT)
		y += heights[k]
	key(ci, Rect2(r.position.x + 22, y + 6, w - 44, 170))

## The key: every glyph with its words, in three columns.
static func key(ci: CanvasItem, r: Rect2) -> void:
	var rows := ceili(Glyph.KEY.size() / 3.0)
	for k in Glyph.KEY.size():
		var at := r.position + Vector2(r.size.x / 3.0 * (k / rows), r.size.y / rows * (k % rows))
		text(ci, "{%s}  %s" % Glyph.KEY[k], at, 18, TEXT)

## Sky gradient behind the 2D screens: top, middle and bottom colour.
static func sky(ci: CanvasItem, cols: Array = Daylight.SKY) -> void:
	for k in 72:
		var t := k / 71.0
		var col: Color = cols[0].lerp(cols[1], t / 0.55) if t < 0.55 else cols[1].lerp(cols[2], (t - 0.55) / 0.45)
		Pnt.rect(ci, Rect2(0, k * 10, 1280, 10), col)

## A gunpowder keg (Charge), centred at c, scaled by s, turned by ang (it rolls).
## state: "lit" (a filled keg, fuse sparking), "empty" (a dim slot), "ghost" (a keg you'd gain).
static func keg(ci: CanvasItem, c: Vector2, s: float = 1.0, ang: float = 0.0, state: String = "lit", alpha: float = 1.0) -> void:
	var shape := [Vector2(-9, -15), Vector2(9, -15), Vector2(12, -8), Vector2(13, 0), Vector2(12, 8),
		Vector2(9, 15), Vector2(-9, 15), Vector2(-12, 8), Vector2(-13, 0), Vector2(-12, -8)]
	var tf := func(pts: Array, grow: float = 1.0) -> PackedVector2Array:
		var out := PackedVector2Array()
		for p in pts:
			out.append(c + (p * grow * s).rotated(ang))
		return out
	if state == "empty":
		Pnt.poly(ci, tf.call(shape, 1.12), Color(0.23, 0.21, 0.31, 0.35 * alpha))
		Pnt.poly(ci, tf.call(shape, 0.92), Color(0.93, 0.9, 0.84, 0.9 * alpha))
		for y in [-8.0, 8.0]:
			Pnt.poly(ci, tf.call([Vector2(-11, y - 1.5), Vector2(11, y - 1.5), Vector2(11, y + 1.5), Vector2(-11, y + 1.5)]), Color(0.72, 0.68, 0.62, 0.9 * alpha))
		return
	var a := alpha * (0.55 if state == "ghost" else 1.0)
	Pnt.poly(ci, tf.call(shape, 1.16), Color(EDGE, a))
	Pnt.poly(ci, tf.call(shape), Color(Color("#b5773c"), a))
	for x in [-5.0, 0.0, 5.0]:   # staves
		Pnt.poly(ci, tf.call([Vector2(x - 0.8, -14), Vector2(x + 0.8, -14), Vector2(x + 0.8, 14), Vector2(x - 0.8, 14)]), Color(Color("#8c5527"), a))
	Pnt.poly(ci, tf.call([Vector2(-8, -14), Vector2(-2, -14), Vector2(-3, 14), Vector2(-8, 14)]), Color(1, 1, 1, 0.16 * a))
	for y in [-8.0, 8.0]:        # iron hoops
		Pnt.poly(ci, tf.call([Vector2(-12, y - 2), Vector2(12, y - 2), Vector2(12.5, y + 2), Vector2(-12.5, y + 2)]), Color(Color("#3f3a4c"), a))
	Pnt.poly(ci, tf.call([Vector2(-9, -15), Vector2(9, -15), Vector2(7, -12), Vector2(-7, -12)]), Color(Color("#d89b5a"), a))
	if state == "lit":
		var tip: Vector2 = c + (Vector2(5, -22) * s).rotated(ang)
		Pnt.line(ci, c + (Vector2(1, -15) * s).rotated(ang), tip, Color(EDGE, a), 2.0 * s)
		var flick := 0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.03 + c.x)
		Pnt.circle(ci, tip, 6.0 * s * flick, Color(1.0, 0.6, 0.15, 0.45 * a))
		Pnt.circle(ci, tip, 3.2 * s, Color(Color("#ffd45e"), a))
		Pnt.circle(ci, tip, 1.5 * s, Color(1, 1, 0.9, a))

## A five-pointed star (the "levels banked" badge).
static func star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var rad := r if k % 2 == 0 else r * 0.48
		var a := -PI / 2.0 + k * PI / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * rad)
	Pnt.poly(ci, pts, col)

static var _faces := {}

## The player's head and shoulders as a small voxel portrait (painted once on the CPU with the
## same model and cube painter as the board, from a lower, front-on angle).
static func portrait(px: int = 72, hero: String = "knight") -> Image:
	return _face(Heroes.DATA[hero]["model"], Color.WHITE, px)

## The part of each model that makes its portrait: the lowest and highest cube kept.
const FACES := {
	"knight": [Vector3i(0, 3, 0), Vector3i(9, 30, 2)],   # down to the belt: the blue tabard tells it from a tower; no sword
	"witch": [Vector3i(0, 5, 0), Vector3i(7, 16, 3)],    # hat and hair; no flask
	"enemy_slime": [Vector3i(0, 0, 0), Vector3i(16, 12, 14)],
	"enemy_brute": [Vector3i(6, 10, 3), Vector3i(16, 18, 12)],
	"enemy_hexer": [Vector3i(3, 10, 0), Vector3i(14, 23, 14)],
	"enemy_shover": [Vector3i(4, 2, 17), Vector3i(14, 11, 22)],
	"enemy_warden": [Vector3i(8, 16, 0), Vector3i(20, 27, 14)],
	"enemy_ice_spider": [Vector3i(5, 2, 4), Vector3i(17, 15, 19)],
	"enemy_frost_wolf": [Vector3i(5, 13, 0), Vector3i(17, 26, 18)],
	"enemy_snowman": [Vector3i(7, 11, 0), Vector3i(19, 27, 14)],
	"enemy_mammoth": [Vector3i(2, 6, 10), Vector3i(18, 25, 27)],
	"enemy_frost_dragon": [Vector3i(13, 12, 8), Vector3i(25, 31, 23)],
	"enemy": [Vector3i(0, 9, 0), Vector3i(8, 15, 5)],
}

## The enemy's face, painted the same way as the knight's portrait. col tints a monster that has
## no model of its own.
static func enemy_portrait(nm: String, col: Color, px: int = 72) -> Image:
	return _face(Board3D.enemy_model(nm), col, px)

static func _face(model: String, col: Color, px: int) -> Image:
	var key := "%s|%s|%d" % [model, col.to_html(), px]
	if _faces.has(key):
		return _faces[key]
	var full := Vox.grid(model, col)
	var sz := Vox.size_of(model)
	var lo: Vector3i = FACES[model][0] if FACES.has(model) else Vector3i.ZERO
	var hi: Vector3i = FACES[model][1] if FACES.has(model) else sz
	var cells := {}
	for p in full["cells"]:
		if p.clamp(lo, hi) == p:
			cells[p] = full["cells"][p]
	_faces[key] = _paint_face(cells, Vector3(sz.x / 2.0, 0, sz.z / 2.0), px)
	return _faces[key]

## A whole board model as a picture (for the cards).
static func model_image(model: String, px: int) -> Image:
	var key := "model|%s|%d" % [model, px]
	if not _faces.has(key):
		var sz := Vox.size_of(model)
		_faces[key] = _paint_face(Vox.grid(model)["cells"], Vector3(sz.x / 2.0, 0, sz.z / 2.0), px)
	return _faces[key]

static func _paint_face(cells: Dictionary, origin: Vector3, px: int) -> Image:
	var g := {"cells": cells, "glow": {}}
	var oy := IsoCam.yaw_deg
	var op := IsoCam.pitch_deg
	IsoCam.yaw_deg = 28.0   # VoxPaint draws the top, +z and +x faces
	IsoCam.pitch_deg = 18.0
	var ic := IsoCam.new()
	ic.view = Vector2(px, px)
	var pts: Array = []
	for p in cells:
		pts.append((Vector3(p) - origin) * Vox.UNIT)
		pts.append((Vector3(p) + Vector3(1, 1, 1) - origin) * Vox.UNIT)
	ic.fit(pts, Rect2(px * 0.1, px * 0.08, px * 0.8, px * 0.84))
	IsoCam.yaw_deg = oy
	IsoCam.pitch_deg = op
	var im := Image.create(px, px, false, Image.FORMAT_RGBA8)
	im.fill(Color(0, 0, 0, 0))
	VoxPaint.paint(im, ic, [{"grid": g, "xform": Transform3D.IDENTITY, "origin": origin}])
	return im

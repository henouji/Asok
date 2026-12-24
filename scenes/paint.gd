class_name Pnt
extends RefCounted
## All screen drawing goes through here. In the game it just calls the CanvasItem draw_* functions.
## For screenshots on a machine with no display (no X server, no GPU), scripts/shot_screens.gd
## sets `img`, and everything is painted on the CPU into that Image instead. Text uses Godot's own
## font glyph cache, so sizes and wrapping match the game; there is no anti-aliasing on shapes.

static var img: Image = null

static func rect(ci: CanvasItem, r: Rect2, col: Color, filled: bool = true, width: float = -1.0) -> void:
	if img == null:
		ci.draw_rect(r, col, filled, width)
		return
	if filled:
		_fill(r, col)
		return
	var w := maxf(width, 1.0)
	var h := w / 2.0
	_fill(Rect2(r.position - Vector2(h, h), Vector2(r.size.x + w, w)), col)
	_fill(Rect2(Vector2(r.position.x - h, r.end.y - h), Vector2(r.size.x + w, w)), col)
	_fill(Rect2(r.position - Vector2(h, h), Vector2(w, r.size.y + w)), col)
	_fill(Rect2(Vector2(r.end.x - h, r.position.y - h), Vector2(w, r.size.y + w)), col)

static func line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, width: float = -1.0) -> void:
	if img == null:
		ci.draw_line(a, b, col, width)
		return
	var w := maxf(width, 1.0)
	var n := maxi(int(a.distance_to(b)), 1)
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		_fill(Rect2(p - Vector2(w, w) / 2.0, Vector2(w, w)), col)

static func circle(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	if img == null:
		ci.draw_circle(c, r, col)
		return
	for y in range(int(-r), int(r) + 1):
		var hw := sqrt(maxf(r * r - y * y, 0.0))
		_fill(Rect2(c.x - hw, c.y + y, hw * 2.0, 1), col)

static func arc(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, pts: int, col: Color, width: float = -1.0) -> void:
	if img == null:
		ci.draw_arc(c, r, a0, a1, pts, col, width)
		return
	var w := maxf(width, 1.0)
	var n := maxi(int(r * absf(a1 - a0)), 8)
	for k in n + 1:
		var a := lerpf(a0, a1, float(k) / n)
		var p := c + Vector2(cos(a), sin(a)) * r
		_fill(Rect2(p - Vector2(w, w) / 2.0, Vector2(w, w)), col)

static func poly(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	if img == null:
		ci.draw_colored_polygon(pts, col)
		return
	var bb := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		bb = bb.expand(p)
	for y in range(int(bb.position.y), int(bb.end.y) + 1):
		for x in range(int(bb.position.x), int(bb.end.x) + 1):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), pts):
				_px(x, y, col)

## Text with its baseline at pos (same as CanvasItem.draw_string, left aligned).
static func string(ci: CanvasItem, f: Font, pos: Vector2, s: String, fs: int, col: Color) -> void:
	if img == null:
		ci.draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		return
	var ts := TextServerManager.get_primary_interface()
	var sid := ts.create_shaped_text()
	ts.shaped_text_add_string(sid, s, f.get_rids(), fs)
	var x := pos.x
	for g in ts.shaped_text_get_glyphs(sid):
		var frid: RID = g["font_rid"]
		var idx: int = g["index"]
		var size := Vector2i(g["font_size"], 0)
		if frid.is_valid() and idx != 0:
			ts.font_render_glyph(frid, size, idx)
			var ti := ts.font_get_glyph_texture_idx(frid, size, idx)
			if ti >= 0:
				var atlas := ts.font_get_texture_image(frid, size, ti)
				var uv := ts.font_get_glyph_uv_rect(frid, size, idx)
				var gsz := ts.font_get_glyph_size(frid, size, idx)
				var top: Vector2 = Vector2(x, pos.y) + g["offset"] + ts.font_get_glyph_offset(frid, size, idx)
				if atlas != null and gsz.x > 0 and gsz.y > 0:
					for yy in int(gsz.y):
						for xx in int(gsz.x):
							var u := int(uv.position.x + xx * uv.size.x / gsz.x)
							var v := int(uv.position.y + yy * uv.size.y / gsz.y)
							if u < 0 or v < 0 or u >= atlas.get_width() or v >= atlas.get_height():
								continue
							var a := atlas.get_pixel(u, v).a
							if a > 0.02:
								_px(int(top.x) + xx, int(top.y) + yy, Color(col, col.a * a))
		x += g["advance"]
	ts.free_rid(sid)

## Word-wrapped text, first baseline at pos (same as CanvasItem.draw_multiline_string).
static func mstring(ci: CanvasItem, f: Font, pos: Vector2, s: String, width: float, fs: int, col: Color) -> void:
	if img == null:
		ci.draw_multiline_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, width, fs, -1, col)
		return
	var lh := f.get_height(fs)
	var y := pos.y
	for para in s.split("\n"):
		var cur := ""
		for word in para.split(" "):
			var trial := word if cur == "" else cur + " " + word
			if cur != "" and f.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
				string(ci, f, Vector2(pos.x, y), cur, fs, col)
				y += lh
				cur = word
			else:
				cur = trial
		string(ci, f, Vector2(pos.x, y), cur, fs, col)
		y += lh

static func _fill(r: Rect2, col: Color) -> void:
	var x0 := maxi(int(round(r.position.x)), 0)
	var y0 := maxi(int(round(r.position.y)), 0)
	var x1 := mini(int(round(r.end.x)), img.get_width())
	var y1 := mini(int(round(r.end.y)), img.get_height())
	if x1 <= x0 or y1 <= y0:
		return
	if col.a >= 0.999:
		img.fill_rect(Rect2i(x0, y0, x1 - x0, y1 - y0), col)
		return
	for y in range(y0, y1):
		for x in range(x0, x1):
			_px(x, y, col)

static func _px(x: int, y: int, col: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	if col.a >= 0.999:
		img.set_pixel(x, y, col)
	else:
		img.set_pixel(x, y, img.get_pixel(x, y).blend(col))

static var _boxes: Dictionary = {}
static var _tex: Dictionary = {}

## An Image drawn with its top-left at pos (a texture in the game, blended on the CPU).
static func image(ci: CanvasItem, src: Image, pos: Vector2) -> void:
	if img == null:
		var key := src.get_instance_id()
		if not _tex.has(key):
			_tex[key] = ImageTexture.create_from_image(src)
		ci.draw_texture(_tex[key], pos)
		return
	img.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(roundi(pos.x), roundi(pos.y)))

## An Image scaled into r, with an alpha (the glyphs, see Glyph).
static func icon(ci: CanvasItem, src: Image, r: Rect2, alpha: float = 1.0) -> void:
	if img == null:
		var key := src.get_instance_id()
		if not _tex.has(key):
			_tex[key] = ImageTexture.create_from_image(src)
		ci.draw_texture_rect(_tex[key], r, false, Color(1, 1, 1, alpha))
		return
	var small := src.duplicate() as Image
	small.resize(roundi(r.size.x), roundi(r.size.y), Image.INTERPOLATE_LANCZOS)
	var at := Vector2i(r.position.round())
	for y in small.get_height():
		for x in small.get_width():
			var c := small.get_pixel(x, y)
			if c.a > 0.02:
				_px(at.x + x, at.y + y, Color(c, c.a * alpha))

## Rounded rectangle. In the game a StyleBoxFlat (anti-aliased); on the CPU, row by row.
static func rrect(ci: CanvasItem, r: Rect2, radius: float, col: Color) -> void:
	radius = minf(radius, minf(r.size.x, r.size.y) / 2.0)
	if img == null:
		var key := "%s|%d" % [col.to_html(), int(radius)]
		if not _boxes.has(key):
			var sb := StyleBoxFlat.new()
			sb.bg_color = col
			sb.set_corner_radius_all(int(radius))
			sb.anti_aliasing = true
			_boxes[key] = sb
		ci.draw_style_box(_boxes[key], r)
		return
	var y0 := int(round(r.position.y))
	var y1 := int(round(r.end.y))
	for y in range(y0, y1):
		var yc := y + 0.5
		var inset := 0.0
		var dy := 0.0
		if yc < r.position.y + radius:
			dy = r.position.y + radius - yc
		elif yc > r.end.y - radius:
			dy = yc - (r.end.y - radius)
		if dy > 0.0:
			inset = radius - sqrt(maxf(radius * radius - dy * dy, 0.0))
		_fill(Rect2(r.position.x + inset, y, r.size.x - 2.0 * inset, 1), col)

## Text with an outline (baseline at pos).
static func string_outline(ci: CanvasItem, f: Font, pos: Vector2, s: String, fs: int, col: Color, ow: int, ocol: Color) -> void:
	if img == null:
		ci.draw_string_outline(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ow * 2, ocol)
		ci.draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		return
	for k in 8:
		var a := TAU * k / 8.0
		string(ci, f, pos + Vector2(cos(a), sin(a)) * ow, s, fs, ocol)
	string(ci, f, pos, s, fs, col)

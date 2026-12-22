class_name VoxPaint
extends RefCounted
## CPU preview of the voxel scene, for shots on a machine with no GPU: the same model grids and
## the same IsoCam as the 3D view, painted far-to-near as isometric cubes with flat face shading
## (top lit, the z face toward the camera a bit darker, the x face darker, a soft darker edge on the side faces).
## It checks models and layout, not lighting or shadows.

const SHADE_TOP := 1.0
const SHADE_Z := 0.84
const SHADE_X := 0.70

static var _sprites: Dictionary = {}

## items: [{grid, xform: Transform3D, origin: Vector3 (in cubes)}]. Cubes hidden on all sides are
## skipped.
static func paint(img: Image, cam: IsoCam, items: Array) -> void:
	var cubes: Array = []
	for it in items:
		var g: Dictionary = it["grid"]
		var xf: Transform3D = it["xform"]
		var origin: Vector3 = it.get("origin", Vector3.ZERO)
		var sc: float = xf.basis.get_scale().x
		var cells: Dictionary = g["cells"]
		for p in cells:
			if cells.has(p + Vector3i(1, 0, 0)) and cells.has(p + Vector3i(-1, 0, 0)) \
					and cells.has(p + Vector3i(0, 1, 0)) and cells.has(p + Vector3i(0, 0, 1)) \
					and cells.has(p + Vector3i(0, 0, -1)):
				continue
			var w := xf * ((Vector3(p) + Vector3(0.5, 0.5, 0.5) - origin) * Vox.UNIT)
			cubes.append([cam.depth(w), cam.project(w), cells[p], g["glow"].has(p), sc])
	cubes.sort_custom(func(a, b): return a[0] < b[0])
	for c in cubes:
		var spr: Dictionary = _sprite(cam, c[2], c[3], c[4])
		var im: Image = spr["img"]
		var at: Vector2 = c[1] - spr["center"]
		img.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(roundi(at.x), roundi(at.y)))

static func _sprite(cam: IsoCam, col: Color, glow: bool, sc: float) -> Dictionary:
	var px := Vox.UNIT * sc * cam.scale()
	var key := "%s|%s|%.2f|%s" % [col.to_html(), glow, px, str(cam.basis)]   # the portrait uses its own angle
	if _sprites.has(key):
		return _sprites[key]
	var h := 0.5 * Vox.UNIT * sc * 1.04   # a hair bigger: no seams between cubes
	var corner := func(x: float, y: float, z: float) -> Vector2:
		var o := Vector3(x, y, z) * h
		return Vector2(o.dot(cam.basis.x), -o.dot(cam.basis.y)) * cam.scale()
	# the two side faces turned toward the camera (the fight camera turns round the board)
	var sx := 1.0 if cam.basis.z.x >= 0.0 else -1.0
	var sz := 1.0 if cam.basis.z.z >= 0.0 else -1.0
	var faces := [
		[PackedVector2Array([corner.call(-1, 1, -1), corner.call(1, 1, -1), corner.call(1, 1, 1), corner.call(-1, 1, 1)]), SHADE_TOP, false],
		[PackedVector2Array([corner.call(-1, -1, sz), corner.call(1, -1, sz), corner.call(1, 1, sz), corner.call(-1, 1, sz)]), SHADE_Z, true],
		[PackedVector2Array([corner.call(sx, -1, -1), corner.call(sx, -1, 1), corner.call(sx, 1, 1), corner.call(sx, 1, -1)]), SHADE_X, true],
	]
	var bb := Rect2(faces[0][0][0], Vector2.ZERO)
	for f in faces:
		for p in f[0]:
			bb = bb.expand(p)
	var w := int(ceil(bb.size.x)) + 2
	var hh := int(ceil(bb.size.y)) + 2
	var im := Image.create(maxi(w, 1), maxi(hh, 1), false, Image.FORMAT_RGBA8)
	im.fill(Color(0, 0, 0, 0))
	var off := -bb.position + Vector2(1, 1)
	for f in faces:
		var poly: PackedVector2Array = f[0]
		var moved := PackedVector2Array()
		for p in poly:
			moved.append(p + off)
		var shade: float = f[1]
		if glow:
			shade = lerpf(1.0, shade, 0.25)
		for y in hh:
			for x in w:
				var q := Vector2(x + 0.5, y + 0.5)
				if not Geometry2D.is_point_in_polygon(q, moved):
					continue
				var s := shade
				if f[2] and not glow and _near_edge(q, moved, 0.9):
					s *= 0.86
				im.set_pixel(x, y, Color(col.r * s, col.g * s, col.b * s, 1.0))
	var spr := {"img": im, "center": off}
	_sprites[key] = spr
	return spr

static func _near_edge(q: Vector2, poly: PackedVector2Array, d: float) -> bool:
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		if q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)) < d:
			return true
	return false

## Fill a convex polygon (screen pixels) with one colour, fast (one fill_rect per row).
static func fill_poly(img: Image, pts: PackedVector2Array, col: Color) -> void:
	var y0 := INF
	var y1 := -INF
	for p in pts:
		y0 = minf(y0, p.y); y1 = maxf(y1, p.y)
	for y in range(maxi(int(y0), 0), mini(int(y1) + 1, img.get_height())):
		var yc := y + 0.5
		var xs: Array = []
		for i in pts.size():
			var a := pts[i]
			var b := pts[(i + 1) % pts.size()]
			if (a.y <= yc and b.y > yc) or (b.y <= yc and a.y > yc):
				xs.append(a.x + (yc - a.y) / (b.y - a.y) * (b.x - a.x))
		if xs.size() < 2:
			continue
		xs.sort()
		var xa := maxi(int(round(xs[0])), 0)
		var xb := mini(int(round(xs[-1])), img.get_width())
		if xb > xa:
			if col.a >= 0.999:
				img.fill_rect(Rect2i(xa, y, xb - xa, 1), col)
			else:
				for x in range(xa, xb):
					img.set_pixel(x, y, img.get_pixel(x, y).blend(col))

## A flat world quad (e.g. the ground) on the image.
static func quad(img: Image, cam: IsoCam, corners: Array, col: Color) -> void:
	var pts := PackedVector2Array()
	for c in corners:
		pts.append(cam.project(c))
	fill_poly(img, pts, col)

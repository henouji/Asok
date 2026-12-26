class_name VoxelMesh
extends RefCounted
## Builds one ArrayMesh per voxel grid: hidden faces are skipped, colours are vertex colours (no
## textures), nooks are shaded, side faces get a soft darker edge (a tiny shared edge texture) so cubes read as
## cubes. "glow" cubes go in a second, unshaded surface. Meshes are cached by key, so the board
## costs one draw call per space, not one per cube.

static var _cache: Dictionary = {}
static var _mat: StandardMaterial3D = null
static var _glow_mat: StandardMaterial3D = null

const DIRS := [
	[Vector3i(1, 0, 0), [Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(1, 1, 1), Vector3(1, 0, 1)]],
	[Vector3i(-1, 0, 0), [Vector3(0, 0, 1), Vector3(0, 1, 1), Vector3(0, 1, 0), Vector3(0, 0, 0)]],
	[Vector3i(0, 1, 0), [Vector3(0, 1, 0), Vector3(0, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, 0)]],
	[Vector3i(0, -1, 0), [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(0, 0, 1)]],
	[Vector3i(0, 0, 1), [Vector3(1, 0, 1), Vector3(1, 1, 1), Vector3(0, 1, 1), Vector3(0, 0, 1)]],
	[Vector3i(0, 0, -1), [Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 0, 0)]],
]
## How light a corner of a face is with 0 to 3 of the cubes round it filled: soft shade in every nook.
const NOOK := [1.0, 0.87, 0.76, 0.66]
const SIDE_UV := [Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)]

static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true   # else every colour comes out pale
		_mat.albedo_texture = _edge_texture()
		_mat.roughness = 1.0
		_mat.metallic_specular = 0.15
	return _mat

static func glow_material() -> StandardMaterial3D:
	if _glow_mat == null:
		_glow_mat = StandardMaterial3D.new()
		_glow_mat.vertex_color_use_as_albedo = true
		_glow_mat.vertex_color_is_srgb = true
		_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _glow_mat

## White in the middle, a soft darker rim. Top faces sample the middle only.
static func _edge_texture() -> ImageTexture:
	var n := 16
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := mini(mini(x, n - 1 - x), mini(y, n - 1 - y))
			var v := 1.0 if d >= 2 else (0.80 if d == 0 else 0.90)
			img.set_pixel(x, y, Color(v, v, v))
	return ImageTexture.create_from_image(img)

## Mesh of a grid, cached under `key`. `origin` (in cubes) is placed at the node's origin.
static func build(key: String, g: Dictionary, origin: Vector3) -> ArrayMesh:
	if _cache.has(key):
		return _cache[key]
	var cells: Dictionary = g["cells"]
	var glow: Dictionary = g["glow"]
	var mesh := ArrayMesh.new()
	for pass_glow in [false, true]:
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var cols := PackedColorArray()
		var uvs := PackedVector2Array()
		var idx := PackedInt32Array()
		for p in cells:
			if glow.has(p) != pass_glow:
				continue
			var col: Color = cells[p]
			var base := (Vector3(p) - origin) * Vox.UNIT
			for dd in DIRS:
				var dir: Vector3i = dd[0]
				if cells.has(p + dir):
					continue
				var n0 := verts.size()
				var corners: Array = dd[1]
				var nook := _nooks(cells, p + dir, dir, corners) if not pass_glow else [1.0, 1.0, 1.0, 1.0]
				for k in 4:
					verts.append(base + corners[k] * Vox.UNIT)
					norms.append(Vector3(dir))
					cols.append(Color(col.r * nook[k], col.g * nook[k], col.b * nook[k]))
					uvs.append(Vector2(0.5, 0.5) if dir.y != 0 else SIDE_UV[k])
				# corners run counter-clockwise seen from outside; Godot's front faces are clockwise
				if nook[0] + nook[2] >= nook[1] + nook[3]:
					idx.append_array([n0, n0 + 2, n0 + 1, n0, n0 + 3, n0 + 2])
				else:   # split the other way, so the shade is the same shape in all four corners
					idx.append_array([n0 + 1, n0 + 3, n0 + 2, n0 + 1, n0, n0 + 3])
		if verts.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = norms
		arr[Mesh.ARRAY_COLOR] = cols
		arr[Mesh.ARRAY_TEX_UV] = uvs
		arr[Mesh.ARRAY_INDEX] = idx
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(mesh.get_surface_count() - 1, glow_material() if pass_glow else material())
	_cache[key] = mesh
	return mesh

## The shade at the four corners of a face: `out` is the empty cell in front of it, `dir` its normal.
static func _nooks(cells: Dictionary, out: Vector3i, dir: Vector3i, corners: Array) -> Array:
	var u := Vector3i(0, 0, 1) if dir.z == 0 else Vector3i(1, 0, 0)
	var v := Vector3i(0, 1, 0) if dir.y == 0 else Vector3i(1, 0, 0)
	var un := cells.has(out - u)
	var up := cells.has(out + u)
	var vn := cells.has(out - v)
	var vp := cells.has(out + v)
	var shade := []
	for c in corners:
		var hu: bool = c.dot(Vector3(u)) > 0.5
		var hv: bool = c.dot(Vector3(v)) > 0.5
		var a := up if hu else un
		var b := vp if hv else vn
		var n := 3 if a and b else int(a) + int(b) + int(cells.has(out + (u if hu else -u) + (v if hv else -v)))
		shade.append(NOOK[n])
	return shade

## One model, its footprint centred on the origin, standing on y = 0.
static func model(name: String, tint: Color = Color.WHITE, variant: int = 0) -> ArrayMesh:
	var sz := Vox.size_of(name)
	return build("m|%s|%s|%d" % [name, tint.to_html(), variant], Vox.grid(name, tint, variant),
		Vector3(sz.x / 2.0, 0, sz.z / 2.0))

extends RefCounted
var t

func test_every_enemy_has_a_model() -> bool:
	for nm in Enemies.DATA:
		var key := Board3D.enemy_model(nm)
		t.check(key != "enemy", "%s has its own model" % nm)
		t.check(UI.FACES.has(key), "%s has a portrait crop" % nm)
	t.check(Board3D.enemy_model("Nobody") == "enemy", "an unknown enemy uses the plain figure")
	return true

func test_model_rows_line_up() -> bool:
	for nm in Vox.defs():
		var sz := Vox.size_of(nm)
		var pal: Dictionary = Vox.defs()[nm]["palette"]
		for L in Vox.defs()[nm]["layers"]:
			var rows: Array = L["rows"] if L is Dictionary else L
			t.check(rows.size() == sz.z, "%s: every layer has %d rows" % [nm, sz.z])
			for row in rows:
				t.check(row.length() == sz.x, "%s: every row has %d cubes" % [nm, sz.x])
				for ch in row:
					t.check(ch == "." or pal.has(ch), "%s: colour %s is in the palette" % [nm, ch])
	return true

## Without this every model comes out pale (Godot takes the colours of a mesh as linear light).
func test_model_colours_show_as_written() -> bool:
	t.check(VoxelMesh.material().vertex_color_is_srgb, "model colours are screen colours")
	t.check(VoxelMesh.glow_material().vertex_color_is_srgb, "glowing colours too")
	return true

## A cube against a wall is darker at its foot, and one that stands free isn't.
func test_nooks_are_shaded() -> bool:
	var floor_cell := Vector3i.ZERO
	var up := Vector3i(0, 1, 0)
	var face: Array = VoxelMesh.DIRS[2][1]
	var free := VoxelMesh._nooks({floor_cell: Color.WHITE}, up, up, face)
	t.check(free == [1.0, 1.0, 1.0, 1.0], "no shade in the open")
	var by_wall := VoxelMesh._nooks({floor_cell: Color.WHITE, Vector3i(1, 1, 0): Color.WHITE}, up, up, face)
	for k in 4:
		t.check((by_wall[k] < 1.0) == (face[k].x > 0.5), "shade on the wall's side only (corner %d)" % k)
	return true

func test_guns_have_models() -> bool:
	for nm in Board3D.GUNS:
		t.check(Vox.has(nm), "%s has a model" % nm)
	return true

## Frames on neighbouring spaces must not touch, even at the widest point of their pulse.
func test_frames_stay_inside_their_space() -> bool:
	var widest := Board3D.FRAME_SIZE + Board3D.FRAME_PULSE
	t.check(widest < 1.0, "a frame is narrower than its space")
	for corner in [false, true]:
		var box := Board3D._frame_mesh(corner).get_aabb()
		t.check(box.size.x * widest < 1.0 and box.size.z * widest < 1.0, "frame mesh fits one space (corner %s)" % corner)
	return true


## Neighbours on a side stand one space plus the gap apart, corners included, on every board size.
func test_spaces_keep_their_gap() -> bool:
	var b := Board.new()
	for grow in 3:
		var lay := BoardLayout.make(b)
		var at: Array = []
		for e in lay["cells"] + lay["fillers"]:
			at.append(e["pos"])
		for i in at.size():
			var near := INF
			for j in at.size():
				if j != i:
					near = minf(near, at[i].distance_to(at[j]))
			t.check(is_equal_approx(near, 1.0 + BoardLayout.GAP), "space %d has its gap (board of %d)" % [i, b.size()])
		b.insert_after(b.id_at(1), "P")
	return true

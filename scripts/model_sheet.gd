extends SceneTree
## godot --headless --path . --script res://scripts/model_sheet.gd
## docs/shots/003/00-models.png: every voxel model in a grid with its name (CPU preview).

const OUT := "res://docs/shots/003/00-models.png"

func _init() -> void:
	var names: Array = Vox.defs().keys()
	var cols := 6
	var cw := 300
	var ch := 250
	var rows := int(ceil(names.size() / float(cols)))
	var img := Image.create(cols * cw, rows * ch, false, Image.FORMAT_RGBA8)
	img.fill(Color("#cfeeff"))
	var cam := IsoCam.new()
	cam.view = Vector2(cw, ch)
	var font := ThemeDB.fallback_font
	for k in names.size():
		var nm: String = names[k]
		var sz := Vox.size_of(nm)
		var tint := Color("#e0523f") if nm.begins_with("plate") else Color("#59c46b")
		var g := Vox.grid(nm, tint, 1)
		var c2 := IsoCam.new()
		c2.view = Vector2(cw, ch - 40)
		var ext := Vector3(sz) * Vox.UNIT
		var pts: Array = []
		for x in [0.0, ext.x]:
			for y in [0.0, ext.y]:
				for z in [0.0, ext.z]:
					pts.append(Vector3(x, y, z))
		c2.fit(pts, Rect2(20, 20, cw - 40, ch - 80))
		if c2.size < 2.0:   # small models: same zoom as a 2-unit view, centred
			c2.size = 2.0
			c2.target = (pts[0] + pts[-1]) / 2.0
		var cell := Image.create(cw, ch, false, Image.FORMAT_RGBA8)
		cell.fill(Color("#cfeeff") if (k + k / cols) % 2 == 0 else Color("#bfe4f7"))
		VoxPaint.paint(cell, c2, [{"grid": g, "xform": Transform3D.IDENTITY}])
		img.blit_rect(cell, Rect2i(0, 0, cw, ch), Vector2i((k % cols) * cw, (k / cols) * ch))
		Pnt.img = img
		UI.text(null, nm, Vector2((k % cols) * cw + 10, (k / cols) * ch + ch - 34), 20, Color("#2a2838"))
		Pnt.img = null
	DirAccess.make_dir_recursive_absolute("res://docs/shots/003")
	img.save_png(OUT)
	print("saved ", OUT, " ", names.size(), " models")
	quit(0)


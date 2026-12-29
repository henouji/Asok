extends SceneTree
## xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --script res://scripts/make_icon.gd
## The app icon in art/icon/, from the game's own cannon: foreground and background for Android (432, only the middle 288 are
## sure to show), one flat icon for the launcher (192) and one for the store page (512).

const DIR := "res://art/icon"
const N := 1024

func _init() -> void:
	_run.call_deferred()

func _render(fill: float) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(N, N)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var world := Node3D.new()
	vp.add_child(world)
	Daylight.light(world, 40.0)
	var sz := Vector3(Vox.size_of("cannon_siege_up"))
	var m := MeshInstance3D.new()
	m.mesh = VoxelMesh.build("icon", Vox.grid("cannon_siege_up"), Vector3(sz.x / 2.0, 0, sz.z / 2.0))
	m.rotation_degrees.y = 25
	world.add_child(m)
	var box := m.transform * m.mesh.get_aabb()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.rotation_degrees = Vector3(-24, 0, 0)
	cam.size = 1.0
	world.add_child(cam)
	# the box as the camera sees it
	var lo := Vector2(INF, INF)
	var hi := -lo
	for k in 8:
		var p := cam.basis.inverse() * box.get_endpoint(k)
		lo = lo.min(Vector2(p.x, p.y))
		hi = hi.max(Vector2(p.x, p.y))
	var mid := (lo + hi) / 2.0
	cam.size = maxf(hi.x - lo.x, hi.y - lo.y) / fill
	cam.position = cam.basis * Vector3(mid.x, mid.y, 20.0)
	cam.current = true
	for k in 6:
		await process_frame
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	vp.queue_free()
	return img

func _sky(n: int) -> Image:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		var t := y / float(n - 1)
		var c: Color = Daylight.SKY[0].lerp(Daylight.SKY[2], t)
		for x in n:
			img.set_pixel(x, y, c)
	return img

func _save(img: Image, n: int, name: String) -> void:
	var out: Image = img.duplicate()
	out.resize(n, n, Image.INTERPOLATE_LANCZOS)
	out.save_png("%s/%s.png" % [DIR, name])

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_save(await _render(0.62), 432, "foreground")
	var sky := _sky(N)
	_save(sky, 432, "background")
	var gun := await _render(0.86)
	sky.blend_rect(gun, Rect2i(0, 0, N, N), Vector2i.ZERO)
	_save(sky, 192, "icon_192")
	_save(sky, 512, "icon")
	quit(0)

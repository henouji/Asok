extends Control
## Start: title, a small spinning voxel knight, the seed field, Start, and Reduce shake.
var main
var field: LineEdit
var shake_box: CheckBox
var knight_pivot: Node3D

const KNIGHT_RECT := Rect2(110, 250, 220, 300)

func _ready() -> void:
	_make_knight_view()
	field = LineEdit.new()
	field.placeholder_text = "blank = random"
	field.text = main.last_seed_text
	field.position = Vector2(540, 430)
	field.size = Vector2(200, 48)
	field.add_theme_font_size_override("font_size", 22)
	field.text_submitted.connect(func(_t): _go())
	add_child(field)
	if SaveFile.exists():
		UI.button(self, "Continue", Rect2(410, 500, 220, 66), main.continue_run, "Go on with your last run")
		UI.button(self, "New run", Rect2(650, 500, 220, 66), _go, "Your last run will be lost")
	else:
		UI.button(self, "Start", Rect2(530, 500, 220, 66), _go)
	shake_box = CheckBox.new()
	shake_box.text = "Reduce shake"
	shake_box.button_pressed = Settings.reduce_shake
	shake_box.position = Vector2(545, 590)
	shake_box.size = Vector2(190, 44)
	shake_box.add_theme_font_size_override("font_size", 18)
	shake_box.toggled.connect(func(on):
		Settings.reduce_shake = on
		Settings.save())
	add_child(shake_box)
	var bl := Label.new()
	bl.text = "Brightness"
	bl.position = Vector2(440, 640)
	bl.add_theme_font_size_override("font_size", 18)
	add_child(bl)
	var sl := HSlider.new()
	sl.min_value = 0.5
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = Settings.brightness
	sl.position = Vector2(560, 646)
	sl.size = Vector2(240, 24)
	sl.value_changed.connect(func(v):
		Settings.brightness = v
		main.apply_brightness()
		Settings.save())
	add_child(sl)

## A small 3D view: the knight on a walkway block, turning slowly.
func _make_knight_view() -> void:
	var vpc := SubViewportContainer.new()
	vpc.stretch = true
	vpc.position = KNIGHT_RECT.position
	vpc.size = KNIGHT_RECT.size
	vpc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vpc)
	var vp := SubViewport.new()
	vp.size = Vector2i(KNIGHT_RECT.size)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	vpc.add_child(vp)
	var root := Node3D.new()
	vp.add_child(root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#d6e6ff")
	e.ambient_light_energy = 0.62
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff0d4")
	sun.rotation_degrees = Vector3(-52, 18, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var block := MeshInstance3D.new()
	block.mesh = VoxelMesh.model("walkway", Color.WHITE, 2)
	root.add_child(block)
	knight_pivot = Node3D.new()
	knight_pivot.position = Vector3(0, BoardLayout.TOP, 0)
	var k := MeshInstance3D.new()
	k.mesh = VoxelMesh.model("knight")
	knight_pivot.add_child(k)
	root.add_child(knight_pivot)
	var cam := Camera3D.new()
	var ic := _iso()
	ic.apply(cam)
	cam.current = true
	root.add_child(cam)

func _iso() -> IsoCam:
	var ic := IsoCam.new()
	ic.view = KNIGHT_RECT.size
	ic.fit([Vector3(-0.6, 0, -0.6), Vector3(0.6, 0, 0.6), Vector3(-0.6, 0, 0.6), Vector3(0.6, 0, -0.6),
		Vector3(0, 2.3, 0)], Rect2(Vector2(10, 10), KNIGHT_RECT.size - Vector2(20, 20)))
	return ic

func _process(dt: float) -> void:
	if knight_pivot != null:
		knight_pivot.rotation.y += dt * 1.1

func _go() -> void:
	main.start_run(field.text)

func refresh() -> void:
	queue_redraw()

func _draw() -> void:
	UI.sky(self)
	UI.text_c(self, "ASOK", Vector2(640, 100), 104, UI.GOLD, 6, UI.EDGE)
	UI.text_c(self, "your board is your deck", Vector2(640, 182), 26, UI.TEXT, 3, Color("#fffdf6"))
	var pr := Rect2(390, 222, 560, 168)
	UI.panel(self, pr)
	UI.wrapped(self, "Walk the walls of a besieged keep. Roll a die (or spend a token to reroll and use either) and march around the rampart: the space you land on is your action. Enemies build traps on the broken plots: passing one hurts a little, landing on it hurts a lot. Every lap past Start banks a level and earns a token. Beat the Warden.",
		Rect2(pr.position + Vector2(22, 16), pr.size - Vector2(44, 24)), 17, UI.TEXT)
	UI.text_c(self, "Seed (number)", Vector2(640, 412), 17, UI.DIM)
	# the knight stands on a little shadow
	Pnt.rrect(self, Rect2(KNIGHT_RECT.position.x + 40, KNIGHT_RECT.end.y - 26, KNIGHT_RECT.size.x - 80, 22), 11, Color(0.1, 0.2, 0.35, 0.18))

## For shots: paint the knight the way the 3D view shows it.
func paint_knight(img: Image) -> void:
	var tmp := Image.create(int(KNIGHT_RECT.size.x), int(KNIGHT_RECT.size.y), false, Image.FORMAT_RGBA8)
	tmp.fill(Color(0, 0, 0, 0))
	var ic := _iso()
	var kx := Transform3D(Basis(Vector3.UP, 0.0), Vector3(0, BoardLayout.TOP, 0))
	VoxPaint.paint(tmp, ic, [
		{"grid": Vox.grid("walkway", Color.WHITE, 2), "xform": Transform3D.IDENTITY, "origin": Vector3(4, 0, 4)},
		{"grid": Vox.grid("knight"), "xform": kx, "origin": Vector3(3, 0, 2)},
	])
	img.blend_rect(tmp, Rect2i(Vector2i.ZERO, tmp.get_size()), Vector2i(KNIGHT_RECT.position))

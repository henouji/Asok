class_name Daylight
extends RefCounted
## The light every 3D view shares (the fight, the map, the menu and the end screens), and the sky behind it.
## The Compatibility renderer adds a light with shadows on top of the picture after it is turned to screen colours, so the two
## energies add up as brightness ^ 0.45: these make a face that looks up show its own colour, and shade 2/3 of it.

const SUN := Color("#fff0d4")
const SUN_ENERGY := 0.22
const FILL := Color("#cfdcff")      # the shade is a little blue
const FILL_ENERGY := 0.45
const SKY := [Color("#6fbbeb"), Color("#a9dbf7"), Color("#dcf3ff")]   # top, middle, bottom
const DUSK := [Color("#2c3566"), Color("#75619a"), Color("#f0a583")]

## Adds the sun and the ambient light to a 3D scene. reach = how far from the camera shadows are drawn. dusk = the sun is
## nearly down.
static func light(to: Node3D, reach: float, dusk: bool = false) -> DirectionalLight3D:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR   # the view itself is see-through: view() puts a sky behind it
	e.background_color = SKY[1]
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#8f8fd0") if dusk else FILL
	e.ambient_light_energy = 0.3 if dusk else FILL_ENERGY
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	to.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#ff9d6b") if dusk else SUN
	sun.light_energy = 0.05 if dusk else SUN_ENERGY
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = reach
	sun.rotation_degrees = Vector3(-52, 18, 0)
	to.add_child(sun)
	return sun

## A 3D view over the whole screen with a sky behind it, under what the screen draws itself.
static func view(screen: Control, sky: Array = SKY) -> SubViewport:
	screen.add_child(backdrop(sky))
	var vpc := SubViewportContainer.new()
	vpc.stretch = true
	vpc.size = Vector2(1280, 720)
	vpc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vpc.show_behind_parent = true
	screen.add_child(vpc)
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.handle_input_locally = false
	vpc.add_child(vp)
	return vp

static func backdrop(sky: Array) -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray(sky)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_to = Vector2(0, 1)
	tex.height = 256
	var r := TextureRect.new()
	r.texture = tex
	r.size = Vector2(1280, 720)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.show_behind_parent = true
	return r

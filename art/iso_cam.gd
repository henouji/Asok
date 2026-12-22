class_name IsoCam
extends RefCounted
## The orthographic fight camera as plain maths: 45 degrees round and 55 down, so the square ring
## reads as a diamond (asked for in brief 004; 003 used 25 degrees round), a 3/4
## view from above, so every side of the ring shows its spaces (the classic 45/35 isometric view
## hid the near sides behind their parapets).
## The 3D Camera3D is set from it (apply), and the HUD and the CPU preview use project(), so
## labels sit exactly over the 3D objects and shots match the game's layout.

static var yaw_deg := 45.0      # round the board: the ring is a diamond
static var pitch_deg := 55.0    # down from level

var view := Vector2(1280, 720)
var size := 10.0             # world units from the bottom to the top of the view
var target := Vector3.ZERO   # world point at the view centre
var basis := Basis.IDENTITY
var yaw := yaw_deg           # this camera's own turn round the board (the fight turns it to follow the knight)

func _init() -> void:
	yaw = yaw_deg
	basis = make_basis(yaw)

static func make_basis(y: float = yaw_deg) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(y)) * Basis(Vector3.RIGHT, -deg_to_rad(pitch_deg))

## Pixels per world unit.
func scale() -> float:
	return view.y / size

func project(p: Vector3) -> Vector2:
	var d := p - target
	return view / 2.0 + Vector2(d.dot(basis.x), -d.dot(basis.y)) * scale()

## Where a screen point hits the horizontal plane at height y.
func plane_point(s: Vector2, y: float) -> Vector3:
	var o := target + basis.x * ((s.x - view.x / 2.0) / scale()) - basis.y * ((s.y - view.y / 2.0) / scale())
	var dir := -basis.z
	var t := (y - o.y) / dir.y
	return o + dir * t

## Distance towards the camera (bigger = nearer). Used to paint far things first.
func depth(p: Vector3) -> float:
	return p.dot(basis.z)

## Size and aim the view so every point lands inside `rect` (screen pixels).
func fit(points: Array, rect: Rect2) -> void:
	basis = make_basis(yaw)
	var rmin := INF
	var rmax := -INF
	var umin := INF
	var umax := -INF
	for p in points:
		var r: float = p.dot(basis.x)
		var u: float = p.dot(basis.y)
		rmin = minf(rmin, r); rmax = maxf(rmax, r)
		umin = minf(umin, u); umax = maxf(umax, u)
	size = maxf((umax - umin) / rect.size.y, (rmax - rmin) / rect.size.x) * view.y
	var k := scale()
	var rt := (rmin + rmax) / 2.0 - (rect.get_center().x - view.x / 2.0) / k
	var ut := (umin + umax) / 2.0 + (rect.get_center().y - view.y / 2.0) / k
	target = basis.x * rt + basis.y * ut

func copy_from(o: IsoCam) -> void:
	size = o.size
	target = o.target
	basis = o.basis
	yaw = o.yaw
	view = o.view

func apply(cam: Camera3D, shake: Vector2 = Vector2.ZERO) -> void:
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = size
	cam.near = 0.1
	cam.far = 200.0
	var t := target + (basis.x * shake.x - basis.y * shake.y) / scale()
	cam.transform = Transform3D(basis, t + basis.z * 60.0)

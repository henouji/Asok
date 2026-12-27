extends SceneTree
## godot --headless --path . --script res://scripts/smoke_touch.gd
## Fingers on the map and in a fight, as real touch events: taps, the first tap that only shows, pinch and drag.

var main
var bad := 0

func _init() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		bad += 1

func _wait(sec: float) -> void:
	await create_timer(sec).timeout

func _touch(at: Vector2, down: bool, finger: int = 0) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = finger
	ev.position = root.get_final_transform() * at   # headless, the window is tiny
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func _drag(from: Vector2, to: Vector2, finger: int = 0) -> void:
	for k in 5:
		var ev := InputEventScreenDrag.new()
		ev.index = finger
		ev.position = root.get_final_transform() * from.lerp(to, (k + 1) / 5.0)
		Input.parse_input_event(ev)
	Input.flush_buffered_events()

func _tap(at: Vector2) -> void:
	_touch(at, true)
	await _wait(0.05)
	_touch(at, false)
	await _wait(0.1)

func _until(done: Callable) -> void:
	for k in 200:
		if done.call():
			return
		await _wait(0.1)
	_check(false, "waited too long")

func _run() -> void:
	Settings.tutorial = false
	Unlocks._have = {"frozen": true}
	main.start_run("4242", "knight", "frozen")
	await _wait(0.3)
	var m = main.screen
	var fork: Array = main.run.map_targets()
	var spot := func(id): return m.b3.cam.project(m.b3.tile_top(id))
	_check(fork.size() > 1, "the map starts at a fork")
	await _tap(spot.call(fork[0]))
	_check(not m.marching and m.b3.hover == fork[0] and Touch.used, "a first tap shows what waits there")
	await _tap(spot.call(fork[1]))
	_check(not m.marching and m.b3.hover == fork[1], "a tap on the other space shows that one")
	await _tap(Vector2(640, 60))
	_check(not m.marching and m.b3.hover == -1, "a tap beside the spaces shows nothing")
	await _tap(spot.call(fork[1]))
	await _tap(spot.call(fork[1]))
	_check(m.marching, "a second tap marches")
	await _until(func(): return main.kind == "fight" and not main.screen.playing)
	await _wait(0.3)

	var s = main.screen
	main.run.charge = 2   # so that a nudge can be paid
	await _tap(s.ROLL.get_center())
	await _until(func(): return s.c.phase == "pick" and not s.playing)
	await _wait(0.5)
	var t: Dictionary = s._targets()
	var free: int = t.keys().filter(func(i): return t[i]["cost"] == 0)[0]
	var nudges: Array = t.keys().filter(func(i): return t[i]["cost"] > 0)
	_check(not nudges.is_empty(), "there is a space to nudge to")

	# two fingers, one of them on a space the dice reach
	var at: Vector2 = s.screen_pos_of(free)
	_touch(at, true, 0)
	_touch(at + Vector2(100, 0), true, 1)
	_drag(at + Vector2(100, 0), at + Vector2(180, 0), 1)
	_touch(at + Vector2(180, 0), false, 1)
	_touch(at, false, 0)
	await _wait(0.1)
	_check(is_equal_approx(s.b3.user_zoom, 100.0 / 180.0) and s.c.phase == "pick", "a pinch zooms in (%.2f) and makes no move" % s.b3.user_zoom)
	await _wait(1.5)
	_check(s.screen_pos_of(free).distance_to(at) < 12.0, "the space stays under the finger (%.0f px off)" % s.screen_pos_of(free).distance_to(at))

	var pan: Vector3 = s.b3.user_pan
	at = s.screen_pos_of(free)
	_touch(at, true)
	_drag(at, at + Vector2(-90, -40))
	_touch(at + Vector2(-90, -40), false)
	await _wait(0.1)
	_check(s.b3.user_pan != pan and s.c.phase == "pick", "zoomed in, one finger drags the view and makes no move")

	_touch(Vector2(400, 300), true, 0)
	_touch(Vector2(700, 300), true, 1)
	_drag(Vector2(700, 300), Vector2(450, 300), 1)
	_touch(Vector2(400, 300), false, 0)
	_touch(Vector2(450, 300), false, 1)
	_check(s.b3.user_zoom == 1.0 and s.b3.user_pan == Vector3.ZERO, "pinched back out, the view is as it was")
	await _wait(1.5)

	# a finger left down when the game pauses must not make the next tap half of a pinch
	_touch(Vector2(640, 200), true)
	main.open_pause()
	_touch(Vector2(640, 200), false)
	main.get_children().filter(func(n): return n is PauseMenu)[0].close()
	await _wait(0.2)

	var on: int = nudges[0]
	at = s.screen_pos_of(on)
	_touch(at, true)
	var mv := InputEventMouseMotion.new()   # a finger is never quite still, and a browser moves the mouse with it
	mv.position = root.get_final_transform() * (at + Vector2(3, 1))
	Input.parse_input_event(mv)
	_drag(at, at + Vector2(6, 3))
	_touch(at + Vector2(6, 3), false)
	await _wait(0.1)
	_check(s.hover == on and s.c.phase == "pick", "a first tap on a blue space shows its price")
	await _tap(at)
	_check(s.c.phase != "pick" or s.playing, "a second tap goes there")
	print("%d failed" % bad)
	quit(1 if bad else 0)

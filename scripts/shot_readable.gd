extends "res://scripts/shot_polish.gd"
## xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --fixed-fps 60 --script res://scripts/shot_readable.gd -- --out=DIR
## Real shots of the buttons beside the wall, the bubble over the monster with its whole rule, and the
## map's badges. They go in docs/shots/028/ unless --out names another folder.

func _init() -> void:
	dir = "res://docs/shots/028"
	super()

func _point(at: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	root.push_input(mv, true)

func _tap(at: Vector2) -> void:
	for down in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.position = at
		ev.pressed = down
		Input.parse_input_event(ev)
	Input.flush_buffered_events()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for world in ["rampart", "frozen"]:
		main.start_run("5", "knight", world)
		await _shot("01-map-" + world, 1.5)
	_point(main.screen.b3.cam.project(main.screen.b3.tile_top(main.run.map_targets()[0])))
	await _shot("02-map-pointed-at", 0.5)
	_point(Vector2(2, 400))
	var c := _fight("Slime", 3)
	_traps(c, ["ooze", "spikes"])
	c._pick_target()
	c.dice = [3, 5]
	c.rerolled = true
	c.phase = "pick"
	main.refresh()
	await _shot("03-slime", 3.0)
	_tap(main.screen.intent_rect.get_center())
	await _shot("04-slime-rule-tapped", 0.5)
	c = _fight("Brute", 9)
	c._enemy_act(false)   # winds up: Big Spikes next, unless you stop it
	c.events.clear()
	c.phase = "roll"
	main.refresh()
	await _shot("05-brute-second-line", 3.0)
	c = _fight("Slime", 3)
	var b: Board = main.run.board
	for k in 8:   # a long, lopsided ring
		LevelUp.apply("expand", b, LevelUp.targets("expand", b, b.player_id)[0], b.player_id)
	for at in [2, b.size() / 2]:
		b.player_id = b.id_at(at)
		c.dice = [3, 5]
		c.rerolled = true
		c.phase = "pick"
		main.refresh()
		await _shot("06-long-ring-%d" % at, 4.0)
	quit()

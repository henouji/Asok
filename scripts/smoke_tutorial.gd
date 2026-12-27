extends SceneTree
## godot --headless --path . --script res://scripts/smoke_tutorial.gd
## Plays the practice game with real clicks, doing what each bubble says, and checks that the lessons come
## in order, that no bubble lies over what it asks you to click, that it leads on to a real run, that it
## can be skipped and played again, and that it leaves a saved run alone. With a display (xvfb-run -s
## "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 ...) and "-- --shots" it saves a
## picture of each lesson in docs/shots/022/.

const DIR := "res://docs/shots/022"
var main
var bad := 0
var seen: Array = []
var shots := "--shots" in OS.get_cmdline_user_args()

func _init() -> void:
	SaveFile.on = true
	SaveFile.clear()
	Settings.tutorial = true
	Engine.time_scale = 3.0 if shots else 6.0
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
	print(("ok   " if ok else "FAIL ") + what)

func _click(at: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	root.push_input(mv, true)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = at
		ev.global_position = at
		ev.pressed = down
		root.push_input(ev, true)
	await process_frame

func _press(label: String) -> void:
	for b in main.find_children("*", "Button", true, false):
		if b.text == label and b.is_visible_in_tree() and not b.is_queued_for_deletion():
			await _click(b.get_global_rect().get_center())
			return
	_check(false, "there is a button " + label)

func _idle() -> void:
	for k in 900:
		await process_frame
		if not main.tutorial._busy() or main.kind not in ["map", "fight"]:
			break
	await create_timer(1.0).timeout   # the camera settles, and the bubble takes clicks
	for k in 60:   # one slow frame can use up that whole second
		if main.tutorial.shown == "" or main.tutorial._age > Tutorial.DEAF:
			break
		await process_frame

## The bubble must leave free what you need to click or look at.
func _look(id: String) -> void:
	var tu: Tutorial = main.tutorial
	var b := tu._box(tu._dock)
	_check(Rect2(0, 0, 1280, 720).encloses(b), "%s: on the screen" % id)
	var c: Combat = main.run.combat
	if c != null:
		for i in main.run.board.size() if c.phase in ["pick", "win_pick", "reward"] else 0:
			if (c.phase != "pick" or tu._targets().has(i)) and b.has_point(main.screen.screen_pos_of(i)):
				_check(false, "%s: the bubble covers space %d" % [id, i])
		for btn in main.screen.dyn:
			if btn.get_global_rect().intersects(b):
				_check(false, "%s: the bubble covers a button" % id)
	if shots:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%02d-%s.png" % [DIR, seen.size(), id])

## One action a new player would take.
func _act() -> void:
	var s = main.screen
	var r: RunState = main.run
	match main.kind:
		"map": await _click(s.b3.cam.project(s.b3.tile_top(r.map_targets()[0])))
		"rest": await _press("Continue")
		"fight":
			var c := r.combat
			match c.phase:
				"roll", "won", "lost": await _click(s.ROLL.get_center())
				"pick":
					if main.tutorial.shown == "reroll":
						await _click(s.REROLL.get_center())
						return
					var best: int = s._targets().keys()[0]
					if r.lessons.size() < 9:   # the first fight: the space the die leads to, or the Attack
						best = main.tutorial._free_target()
					for i in s._targets():
						if s._targets()[i]["cost"] == 0 and r.board.entry(i)["type"] == "A":
							best = i
					await _click(s.screen_pos_of(best))
				"win_pick", "reward":
					if s.chosen == "":
						var pick := 0
						for i in c.offer.size():
							if c.phase == "win_pick" and WinPick.type_of(c.offer[i]) == "A":
								pick = i
						await _click(s._rcard_rect(pick).get_center())
					else:
						await _click(s.screen_pos_of(r.board.index_of(s._place_targets()[0])))
				"forge": await _click(s.screen_pos_of(r.board.index_of(s._place_targets()[0])))

## Doing what is asked: the space the arrow points at, else an Attack, else any.
func _play_through() -> void:
	var tu: Tutorial = main.tutorial
	for k in 150:
		await _idle()
		if bad > 5 or main.run == null or main.kind == "trained":
			return
		if tu.shown == "":
			await _act()
			continue
		var id := tu.shown
		if not id in seen:
			seen.append(id)
			print("     %s: %s" % [id, tu.said])
			await _look(id)
		if tu._is_info(id):
			await _click(Vector2(640, 300))
			await process_frame
			_check(tu.shown != id, "%s: a click goes on" % id)
		else:
			await _act()

func _shot(name: String) -> void:
	if shots:
		await create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [DIR, name])

func _run() -> void:
	var tu: Tutorial = main.tutorial
	await create_timer(0.5).timeout
	await _press("New run")
	_check(main.run.training and not SaveFile.exists(), "a newcomer gets the practice game, which is not saved")
	await _play_through()
	print("lessons: ", seen)
	_check(seen.slice(0, 14) == ["path", "goal", "roll", "move", "trap", "keg", "reroll", "either", "card", "place", "next",
		"intent", "nudge", "lap"], "the lessons come in order")
	for id in ["level", "camp", "last", "alone", "stagger"]:
		_check(id in seen, "%s was told" % id)
	_check(main.kind == "trained" and not Settings.tutorial, "it ends, and the next run has none")
	await _shot("90-ready")
	await _press("Start a run")
	_check(main.kind == "map" and not main.run.training and main.run.loaded_dice.is_empty(), "on to a real run")
	await _idle()
	_check(not tu.visible, "without bubbles")
	# again from the main menu, with a saved run
	var sd: int = main.run.seed_value
	main.show_start()
	await create_timer(0.3).timeout
	await _press("How to play")
	await _shot("91-how-to-play")
	await _press("Practice game")
	await _idle()
	_check(main.run.training and tu.shown == "path", "How to play starts it again")
	await _press("Skip tutorial")
	await create_timer(0.3).timeout
	_check(main.kind == "start" and SaveFile.exists(), "Skip goes back to the menu, and the saved run is still there")
	await _press("Continue")
	_check(main.run.seed_value == sd and not main.run.training, "and goes on")
	# a newcomer who skips gets the run they asked for
	main.show_start()
	SaveFile.clear()
	main.show_start()
	Settings.tutorial = true
	await create_timer(0.3).timeout
	await _press("New run")
	await _idle()
	await _press("Skip tutorial")
	await _idle()
	_check(main.kind == "map" and not main.run.training and main.screen.run == main.run and not Settings.tutorial, "a newcomer who skips goes on to a real run")
	SaveFile.clear()
	print("tutorial: %d wrong" % bad)
	quit(1 if bad > 0 else 0)

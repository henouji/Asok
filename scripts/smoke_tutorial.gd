extends SceneTree
## godot --headless --path . --script res://scripts/smoke_tutorial.gd
## Plays the first fights of a tutorial run with real clicks, doing what each bubble says, and checks that
## the lessons come in order, that no bubble lies over what it asks you to click, and that the tutorial
## can be skipped, saved and switched off. With a display (xvfb-run -s "-screen 0 1280x720x24" godot
## --path . --rendering-driver opengl3 ...) and "-- --shots" it saves a picture of each lesson in
## docs/shots/021/.

const DIR := "res://docs/shots/021"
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
	for k in 1500:
		await process_frame
		if not main.tutorial._busy() or main.kind not in ["map", "fight"]:
			break
	await create_timer(1.0).timeout   # the camera settles, and the bubble takes clicks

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
						await _click(s.ROLL.get_center())
						return
					var best: int = s._targets().keys()[0]
					for i in s._targets():
						if s._targets()[i]["cost"] == 0 and r.board.entry(i)["type"] == "A":
							best = i
					await _click(s.screen_pos_of(best))
				"win_pick", "reward":
					if s.chosen == "":
						await _click(s._rcard_rect(0).get_center())
					else:
						await _click(s.screen_pos_of(r.board.index_of(s._place_targets()[0])))
				"forge": await _click(s.screen_pos_of(r.board.index_of(s._place_targets()[0])))

func _run() -> void:
	await create_timer(0.5).timeout
	await _press("New run")
	var tu: Tutorial = main.tutorial
	for k in 150:
		if bad > 5:
			break
		if main.run != null and not main.tutorial._busy():
			main.run.hp = main.run.max_hp   # this player is careless
			main.refresh()
		await _idle()
		if main.run == null or main.run.phase in ["victory", "defeat"] or main.run.fights_won >= 3:
			break
		if tu.shown == "":
			await _act()
			continue
		var id := tu.shown
		if not id in seen:
			seen.append(id)
			print("     %s: %s" % [id, tu.said])
			await _look(id)
		if id == "keg":   # close the game here and go on
			main.show_start()
			await create_timer(0.5).timeout
			await _press("Continue")
			await _idle()
			_check(tu.shown == "keg", "the saved run goes on with the same lesson")
		if tu._is_info(id):
			await _click(Vector2(640, 300))
			await process_frame
			_check(tu.shown != id, "%s: a click goes on" % id)
		else:
			await _act()
	print("lessons: ", seen)
	_check(seen.slice(0, 9) == ["path", "goal", "roll", "move", "trap", "keg", "reroll", "either", "intent"] \
		or seen.slice(0, 8) == ["path", "goal", "roll", "move", "trap", "keg", "reroll", "either"], "the first turns come in order")
	for id in ["card", "place", "elite", "end"]:
		_check(id in seen, "%s was told" % id)
	_check(not Settings.tutorial, "the next run has no tutorial")
	main.show_start()
	SaveFile.clear()
	main.show_start()
	await create_timer(0.3).timeout
	await _press("New run")
	await _idle()
	_check(not main.run.tutorial and not tu.visible and main.run.loaded_dice.is_empty(), "and it has none")
	# losing the first fight ends it too
	Settings.tutorial = true
	main.start_run("")
	_check(main.run.tutorial, "a newcomer gets it")
	main.run.map_move(main.run.map_targets()[0])
	main.run.hp = 0
	main.run.combat.phase = "lost"
	main.run.finish_fight()
	main.refresh()
	_check(not Settings.tutorial and main.run.phase == "defeat", "a lost first fight ends it")
	main.start_run("")
	await _idle()
	_check(not main.run.tutorial and not tu.visible, "and the run after that has none")
	# switched on in the options during a run, then skipped
	main.open_pause()
	await process_frame
	main.open_options(main)
	await process_frame
	for b in main.find_children("*", "CheckBox", true, false):
		if b.tooltip_text.begins_with("Tips"):
			await _click(b.get_global_rect().get_center())
	if shots:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(DIR + "/00-options.png")
	await _press("Done")
	await _press("Resume")
	await _idle()
	_check(tu.shown == "path", "switched on in the options, it starts over")
	await _press("Skip tutorial")
	await _idle()
	_check(not tu.visible and not Settings.tutorial and main.kind == "map", "Skip ends it")
	SaveFile.clear()
	print("tutorial: %d wrong" % bad)
	quit(1 if bad > 0 else 0)
